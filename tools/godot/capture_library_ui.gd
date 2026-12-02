extends SceneTree

## Windowed capture of the Load window for review (ADR 0046). Uses a mocked library server
## whose thumbnails are rendered from real example robots; nothing contacts the network.
##
##   godot --path . --script tools/godot/capture_library_ui.gd -- --out <dir> [--old-panel <file>]
##
## --old-panel loads a previous project_panel.gd (with its class_name line removed) to capture
## the window as it was before this change, in the same run and the same workbench.
const URL: String = "https://example-project.supabase.co"
const KEY: String = "sb_publishable_capture_only"
const USER: String = "00000000-0000-4000-8000-00000000000a"

var _out: String = ""
var _old_panel: String = ""
var _main: Node3D
var _pictures: Array[PackedByteArray] = []
var _rows: Array = []
var _project: Dictionary


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for index: int in args.size():
		if args[index] == "--out" and index + 1 < args.size():
			_out = args[index + 1]
		elif args[index] == "--old-panel" and index + 1 < args.size():
			_old_panel = args[index + 1]
	_run.call_deferred()


func _frames(count: int) -> void:
	for frame: int in count:
		await process_frame


func _shot(name: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image != null and not _out.is_empty():
		DirAccess.make_dir_recursive_absolute(_out)
		image.save_png(_out.path_join(name + ".png"))
		print("captured ", name)


func _run() -> void:
	root.size = Vector2i(1400, 900)
	SsokLocale.select_locale("ko", false)
	_main = load("res://scenes/main.tscn").instantiate() as Node3D
	_main.set("session", {"mode": "lab"})
	root.add_child(_main)
	await _frames(20)
	# Thumbnails from real example robots, rendered by the workshop itself.
	var robots: Array = [
		["라인 따라가는 차", "robo", KitCarPreset.build(), ["race"]],
		["깃발 드는 팔", "maker", KitFlagArmPreset.build(), ["mission"]],
		["걷는 로봇 1호", "jun", BipedPreset.build(), ["dance", "free"]],
		["서보 팔", "minji", ServoArmPreset.build(), ["carry"]],
	]
	for entry: Array in robots:
		_main._load_preset(entry[2], "", "")
		_main._auto_frame = true
		_main._framing_dirty = true
		await _frames(30)
		var image: Image = await _main._grab_scene()
		_pictures.append(image.save_png_to_buffer() if image != null else PackedByteArray())
	for index: int in robots.size():
		var entry: Array = robots[index]
		_rows.append({"id": "11111111-2222-4333-8444-55555555555%d" % index, "share_code": ["K7Q-29M", "Q2W-8RT", "H4N-7XC", "B9D-3PL"][index],
			"title": entry[0], "nickname": entry[1], "owner_id": USER if index == 1 else "00000000-0000-4000-8000-0000000000cc",
			"auto_tags": RobotTags.auto_tags(MotionSnapshot.encode(entry[2])), "user_tags": entry[3], "like_count": [12, 7, 3, 0][index],
			"created_at": "2026-12-0%dT10:00:00+00:00" % (2 - mini(index, 1)), "thumbnail_path": "%s/thumb%08d.png" % [USER, index], "parent_id": null})
	_project = ProjectStore.document("라인 따라가는 차", KitCarPreset.build(), "")
	# Two local snapshots so My robots is not empty (custom user dir; see the caller).
	_main._load_preset(KitCarPreset.build(), "# 라인 따라가기\n", "")
	_main.project_title = "내 자동차"
	await _frames(20)
	for title: String in ["내 자동차", "깃발 팔 연습"]:
		ProjectStore.save(ProjectStore.document(title, KitCarPreset.build(), ""))

	if not _old_panel.is_empty():
		await _capture_before()

	# Offline build: the default for the repository.
	_main._open_projects()
	await _frames(4)
	await _shot("after-offline-ko-mine")
	_main.projects.tabs.current_tab = ProjectPanel.TAB_LIBRARY
	await _shot("after-offline-ko-library")
	_main.projects.close_panel()

	# Configured build over the mocked server.
	var client: SupabaseLibrary = _main.library
	client.config = LibraryConfig.create(URL, KEY)
	client.session = LibrarySession.load_from("user://capture_session.cfg")
	client.session.user_id = USER
	client.session.refresh_token = "capture"
	client.session.access_token = "capture"
	client.session.expires_at = Time.get_unix_time_from_system() + 3600
	client.session.nickname = "maker"
	client.transport = _mock
	_main.projects.configure_library(client, _main._share_state)
	_main._open_projects()
	await _frames(10)
	await _shot("after-ko-library")
	SsokLocale.select_locale("en", false)
	await _frames(4)
	_main.projects.browser.refresh()
	await _frames(10)
	await _shot("after-en-library")
	SsokLocale.select_locale("ko", false)
	_main.projects.browser.refresh()
	await _frames(10)
	_main.projects.browser.open_code("K7Q-29M")
	await _frames(10)
	await _shot("after-ko-detail")
	# A clean run of the current build enables sharing.
	_main._run_key = _main._workspace_key()
	_main._clean_run_key = _main._run_key
	var card := Image.new()
	card.load_png_from_buffer(_pictures[0])
	_main._run_thumbnail = card
	_main.projects.tabs.current_tab = ProjectPanel.TAB_MINE
	await _frames(6)
	await _shot("after-ko-mine")
	_main.projects.open_share()
	await _frames(4)
	_main.projects.upload_dialog.tag_boxes["race"].button_pressed = true
	await _shot("after-ko-share-form")
	_main.projects.upload_dialog.close_dialog()
	_main.projects.close_panel()
	await _frames(4)
	_main.stage_hud.show_run_finished()
	await _shot("after-ko-run-finished")
	print("capture done")
	quit(0)


func _capture_before() -> void:
	var script: GDScript = load(_old_panel) as GDScript
	if script == null:
		push_error("could not load the previous panel " + _old_panel)
		return
	var old: Window = script.new()
	old.theme = _main._ui_root.theme
	old.configure(_main._project_document, _main._prepare_project_document)
	_main.add_child(old)
	await _frames(2)
	old.open_panel()
	await _shot("before-ko-projects")
	SsokLocale.select_locale("en", false)
	await _frames(4)
	await _shot("before-en-projects")
	SsokLocale.select_locale("ko", false)
	old.close_panel()
	old.queue_free()
	await _frames(4)


func _mock(request: Dictionary) -> Dictionary:
	var url: String = request.url
	if url.contains("/storage/v1/object/public/"):
		var index: int = int(url.get_file().trim_prefix("thumb").left(8))
		return {"status": 200, "body": _pictures[clampi(index, 0, _pictures.size() - 1)]}
	if url.contains("/rest/v1/robot_likes"):
		return _json([{"robot_id": _rows[0].id}])
	if url.contains("/rest/v1/robots"):
		if url.contains("owner_id=eq."):
			return _json([_rows[1]])
		if url.contains("parent_id=eq."):
			return _json([_rows[2]])
		if url.contains("share_code=eq.") or url.contains("id=eq."):
			var row: Dictionary = _rows[0].duplicate()
			row["project"] = _project
			row["parent"] = {"id": _rows[3].id, "share_code": _rows[3].share_code, "title": _rows[3].title, "nickname": _rows[3].nickname}
			return _json([row])
		return _json(_rows)
	return {"status": 404}


func _json(value: Variant) -> Dictionary:
	return {"status": 200, "body": JSON.stringify(value).to_utf8_buffer()}
