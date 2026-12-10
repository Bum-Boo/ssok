extends Node

## Screen router. Menus are separate 2D scenes; each stage loads a fresh workshop with its
## own level scene, so nothing from a previous stage or free build leaks into the next one.
## The title also offers the independent community library route (ADR 0050).

const WORKSHOP: String = "res://scenes/main.tscn"
const SCREENS: Dictionary = {
	"title": "res://scenes/screens/title.tscn",
	"stages": "res://scenes/screens/stage_select.tscn",
	"loading": "res://scenes/screens/loading.tscn",
}

var current: Node
var current_name: String = ""
var _last_world: int = -1


func _ready() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.__ssokLoad) window.__ssokLoad.appReady = performance.now();", true)
	set_process(BrowserEvidence.is_web_probe())
	SsokTheme.configure(Preferences.dark_appearance(), Preferences.values.text_scale, Preferences.values.code_scale)
	Preferences.changed.connect(_on_preferences_changed)
	if _direct_workshop_requested():
		_replace((load(WORKSHOP) as PackedScene).instantiate(), "workshop")
		return
	var shared_code: String = _shared_robot_requested()
	if not shared_code.is_empty():
		# A share link opens the Lab on that robot; the Load window still asks before loading.
		start_workshop({"mode": "lab", "library_code": shared_code})
		return
	show_title()


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 12 != 0 or not is_instance_valid(current):
		return
	var points: Dictionary = {}
	if current is TitleScreen:
		points.play = BrowserEvidence.point(current.play_button)
		points.lab = BrowserEvidence.point(current.lab_button)
		points.language = BrowserEvidence.point(current.language_picker)
	elif current is StageSelectScreen:
		for index: int in current.world_buttons.size():
			points["world_%d" % index] = BrowserEvidence.point(current.world_buttons[index])
		for id: String in current.play_buttons:
			var button: Button = current.play_buttons[id]
			if button.is_visible_in_tree() and not button.disabled:
				points[id] = BrowserEvidence.point(button)
	JavaScriptBridge.eval("window.__ssokRoute = " + JSON.stringify({
		"screen": current_name, "points": points, "locale": SsokLocale.normalize(TranslationServer.get_locale())}) + ";", true)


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
	var screen: StageSelectScreen = _screen("stages") as StageSelectScreen
	screen.selected_world = _last_world
	screen.back_requested.connect(show_title)
	screen.stage_chosen.connect(start_stage)
	screen.lab_requested.connect(start_workshop.bind({"mode": "lab"}))
	_replace(screen, "stages")


func start_stage(level_id: String) -> void:
	var level: Dictionary = StageLevels.find(level_id)
	if level.is_empty() or level.get("campaign", false) and not CampaignMissions.unlocked(level, StageProgress.load_cleared(), StageProgress.load_opened()):
		show_stages()
		return
	_last_world = level.get("world", -1)
	start_workshop({"mode": "stage", "level": level})


func show_library() -> void:
	var screen := LibraryScreen.new()
	screen.back_requested.connect(show_title)
	screen.robot_opened.connect(_open_library_copy)
	_replace(screen, "library")


func _open_library_copy(record: Dictionary, origin: Dictionary) -> void:
	start_workshop({"mode": "lab", "project_record": record, "project_origin": origin})


func start_workshop(session: Dictionary) -> void:
	var loading: LoadingScreen = _screen("loading") as LoadingScreen
	loading.level = session.get("level", {})
	_replace(loading, "loading")
	# Draw the loading screen before the synchronous scene build.
	await get_tree().process_frame
	await get_tree().process_frame
	if current != loading:
		return
	var workshop: Node3D = (load(WORKSHOP) as PackedScene).instantiate() as Node3D
	workshop.set("session", session)
	var back_to: Callable = show_stages if session.mode == "stage" else show_title
	workshop.connect("exit_requested", back_to)
	workshop.connect("next_stage_requested", start_stage)
	workshop.connect("library_lab_requested", _open_library_copy)
	_replace(workshop, session.mode)


func _on_preferences_changed() -> void:
	if current is MenuScreen:
		SsokTheme.configure(Preferences.dark_appearance(), Preferences.values.text_scale, Preferences.values.code_scale)
		current.refresh_theme()
