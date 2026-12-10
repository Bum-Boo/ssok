extends Node

## Screen router. Menus are separate 2D scenes; each stage loads a fresh workshop with its
## own level scene, so nothing from a previous stage or free build leaks into the next one.
## The title also offers the independent community library route (ADR 0050).

const WORKSHOP: String = "res://scenes/main.tscn"
const STAGE_LEVELS: String = "res://src/core/stage_levels.gd"
const LIBRARY_SCREEN: String = "res://src/screens/library_screen.gd"
const ROUTE_EVIDENCE: String = "res://src/ui/browser_route_evidence.gd"
const WORKSHOP_PACK_PATH: String = "user://.web-workshop.pck"
const SCREENS: Dictionary = {
	"title": "res://scenes/screens/title.tscn",
	"stages": "res://scenes/screens/stage_select.tscn",
	"loading": "res://scenes/screens/loading.tscn",
}

var current: Node
var current_name: String = ""
var _last_world: int = -1
var _workshop_pack: JavaScriptObject
var _workshop_pack_callback: JavaScriptObject
var _workshop_pack_mounted: bool = false
signal workshop_pack_resolved(success: bool)


func _ready() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.__ssokLoad) window.__ssokLoad.appReady = performance.now();", true)
		if bool(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('ssok_verify') === '1'", true)):
			var observer: Node = (load(ROUTE_EVIDENCE) as GDScript).new()
			add_child(observer)
		_workshop_pack = JavaScriptBridge.get_interface("__ssokWorkshop")
	SsokTheme.configure(Preferences.dark_appearance(), Preferences.values.text_scale, Preferences.values.code_scale)
	Preferences.changed.connect(_on_preferences_changed)
	if _direct_workshop_requested():
		_open_direct_workshop()
		return
	var shared_code: String = _shared_robot_requested()
	if not shared_code.is_empty():
		# A share link opens the Lab on that robot; the Load window still asks before loading.
		start_workshop({"mode": "lab", "library_code": shared_code})
		return
	show_title()


## Evidence-only URLs historically opened the standalone workshop. An explicit
## ssok_workshop=0 keeps the title, course and Lab available to the same observer.
func _direct_workshop_requested() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("(() => { const q = new URLSearchParams(window.location.search); return (q.get('ssok_workshop') ?? q.get('ssok_verify')) === '1'; })()", true))


## Share links point at the web build with ?r=CODE (ADR 0046). The parameter is removed
## from the address so a reload does not ask again.
func _shared_robot_requested() -> String:
	if not OS.has_feature("web") or not LibraryConfig.from_project().enabled():
		return ""
	var value: Variant = JavaScriptBridge.eval("(() => { const u = new URL(window.location.href); const r = u.searchParams.get('r') || ''; if (r) { u.searchParams.delete('r'); window.history.replaceState(null, '', u.toString()); } return r; })()", true)
	return ShareCode.normalize(str(value)) if value is String else ""


func _replace(node: Node, screen_name: String) -> void:
	if is_instance_valid(current):
		remove_child(current)
		current.queue_free()
	current = node
	current_name = screen_name
	add_child(node)


func _screen(screen_name: String) -> MenuScreen:
	return (load(SCREENS[screen_name]) as PackedScene).instantiate() as MenuScreen


func show_title() -> void:
	var screen: TitleScreen = _screen("title") as TitleScreen
	screen.stages_requested.connect(show_stages)
	screen.lab_requested.connect(start_workshop.bind({"mode": "lab"}))
	screen.library_requested.connect(show_library)
	_replace(screen, "title")
	if OS.has_feature("web") and bool(JavaScriptBridge.eval(
		"Boolean(window.__ssokLoad && !window.__ssokLoad.titleFrame)", true)):
		RenderingServer.frame_post_draw.connect(_mark_title_frame.bind(screen), CONNECT_ONE_SHOT)


## Cold-load evidence only. Sample the first actual draw with the Play button laid
## out and available, not the loader splash or the app node's _ready.
func _mark_title_frame(screen: TitleScreen) -> void:
	if current != screen or screen.play_button.disabled or screen.play_button.size.x <= 0.0:
		return
	JavaScriptBridge.eval("window.__ssokLoad.titleFrame = performance.now()", true)


func show_stages() -> void:
	if _workshop_pack != null and not _workshop_pack_mounted:
		if not await _prepare_workshop_route():
			return
	# Static references to a route script compile its dependency tree at boot.
	var screen: MenuScreen = _screen("stages")
	screen.set("selected_world", _last_world)
	screen.connect("back_requested", show_title)
	screen.connect("stage_chosen", start_stage)
	screen.connect("lab_requested", start_workshop.bind({"mode": "lab"}))
	_replace(screen, "stages")


func start_stage(level_id: String) -> void:
	var levels: GDScript = load(STAGE_LEVELS) as GDScript
	var level: Dictionary = levels.call("find_playable", level_id)
	if level.is_empty():
		show_stages()
		return
	_last_world = level.get("world", -1)
	start_workshop({"mode": "stage", "level": level})


func show_library() -> void:
	# A local project copy can resolve PartDefs before opening the Lab.
	if _workshop_pack != null and not _workshop_pack_mounted:
		if not await _prepare_workshop_route():
			return
	var screen: Node = (load(LIBRARY_SCREEN) as GDScript).new()
	screen.connect("back_requested", show_title)
	screen.connect("robot_opened", _open_library_copy)
	_replace(screen, "library")


func _open_library_copy(record: Dictionary, origin: Dictionary) -> void:
	start_workshop({"mode": "lab", "project_record": record, "project_origin": origin})


func _open_direct_workshop() -> void:
	if _workshop_pack != null:
		if not await _prepare_workshop_route():
			return
	_replace((load(WORKSHOP) as PackedScene).instantiate(), "workshop")


func _prepare_workshop_route() -> bool:
	# Route scripts can resolve PartDefs while compiling, before they enter the tree.
	var loading: LoadingScreen = _screen("loading") as LoadingScreen
	_replace(loading, "loading")
	var ready: bool = await _mount_workshop_pack()
	if not ready and current == loading:
		loading.show_asset_error(show_title)
	return ready and current == loading


func start_workshop(session: Dictionary) -> void:
	var loading: LoadingScreen = _screen("loading") as LoadingScreen
	loading.level = session.get("level", {})
	_replace(loading, "loading")
	# Draw the loading screen before the synchronous scene build.
	await get_tree().process_frame
	await get_tree().process_frame
	if current != loading:
		return
	var back_to: Callable = show_stages if session.mode == "stage" else show_title
	if not await _mount_workshop_pack():
		if current == loading:
			loading.show_asset_error(back_to)
		return
	if current != loading:
		return
	var workshop: Node3D = (load(WORKSHOP) as PackedScene).instantiate() as Node3D
	workshop.set("session", session)
	workshop.connect("exit_requested", back_to)
	workshop.connect("next_stage_requested", start_stage)
	workshop.connect("library_lab_requested", _open_library_copy)
	_replace(workshop, session.mode)


func _mount_workshop_pack() -> bool:
	if _workshop_pack == null or _workshop_pack_mounted:
		return true
	if _workshop_pack_callback == null:
		# Hold the callback until copyToFS finishes. The mounted file must remain
		# available because Godot opens its entries lazily.
		_workshop_pack_callback = JavaScriptBridge.create_callback(_on_workshop_pack_copied)
		_workshop_pack.prepare(ProjectSettings.globalize_path(WORKSHOP_PACK_PATH), _workshop_pack_callback)
	return await workshop_pack_resolved


func _on_workshop_pack_copied(args: Array) -> void:
	# Return to the JS caller before releasing its callback reference.
	_finish_workshop_pack.call_deferred(not args.is_empty() and bool(args[0]))


func _finish_workshop_pack(copied: bool) -> void:
	_workshop_pack_mounted = copied and ProjectSettings.load_resource_pack(WORKSHOP_PACK_PATH, false)
	_workshop_pack_callback = null
	workshop_pack_resolved.emit(_workshop_pack_mounted)


func _on_preferences_changed() -> void:
	if current is MenuScreen:
		SsokTheme.configure(Preferences.dark_appearance(), Preferences.values.text_scale, Preferences.values.code_scale)
		current.refresh_theme()
