extends SceneTree

## The Load window with a configured library over a mocked server: library first, cards,
## code lookup, confirmed copy with author/remix origin, sharing gated on a clean run, and
## the offline fallback. No network is used.
const URL: String = "https://example-project.supabase.co"
const KEY: String = "sb_publishable_test_key_not_secret"
const USER: String = "00000000-0000-4000-8000-00000000000a"
const AUTHOR: String = "00000000-0000-4000-8000-0000000000cc"
const ROBOT: String = "11111111-2222-4333-8444-555555555555"
const OTHER: String = "11111111-2222-4333-8444-666666666666"

var _checks: int = 0
var _failures: int = 0
var _requests: Array[Dictionary] = []
var _session_path: String = "user://library_ui_session_%d.cfg" % OS.get_process_id()
var _picture: PackedByteArray
var _project: Dictionary
## Frames the mocked server waits before answering, like a real network.
var _delay_frames: int = 0
var _empty_community: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1400, 950)
	var picture := Image.create(480, 270, false, Image.FORMAT_RGB8)
	picture.fill(Color(0.3, 0.5, 0.7))
	_picture = picture.save_png_to_buffer()
	_project = ProjectStore.document("Line racer", RoverPreset.build(), "# shared code\
")
	await _check_offline()
	await _check_embedded_confirmation()
	await _check_online()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_session_path))
	print("library_ui_check: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)


func _workshop() -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate() as Node3D
	main.set("session", {"mode": "lab"})
	root.add_child(main)
	await process_frame
	await process_frame
	return main


func _check_embedded_confirmation() -> void:
	var screen: Control = load("res://src/screens/library_screen.gd").new()
	root.add_child(screen)
	await process_frame
	var dialog: KitConfirm = screen.projects._confirmation
	dialog.ask()
	await process_frame
	await process_frame
	_check(dialog.get_parent() == screen and dialog.get_global_rect().encloses(screen.get_global_rect()), "embedded project confirmations cover the library screen instead of a row")
	_check(dialog.confirm_button.is_visible_in_tree() and screen.get_global_rect().encloses(dialog.confirm_button.get_global_rect()), "embedded confirmation action can receive focus on screen")
	dialog.close()
	screen.free()


func _check_offline() -> void:
	var main: Node3D = await _workshop()
	var panel: ProjectPanel = main.projects
	_check(not main.library.enabled(), "library stays offline under a test script")
	main._open_projects()
	await process_frame
	_check(panel.visible and panel.title_label.text == "Robot library", "the window is called Robot library")
	_check(panel.tabs.current_tab == ProjectPanel.TAB_LIBRARY and panel.catalog_tabs.current_tab == 1, "offline opens the Featured robots tab")
	_check(panel.share_button.disabled, "upload waits for eligibility")
	_check(not panel._shared_section.visible, "no sharing controls offline")
	panel.tabs.current_tab = ProjectPanel.TAB_LIBRARY
	await process_frame
	_check(panel.browser._unavailable.visible and panel.browser._browse.visible, "library tab explains it is not set up")
	var browser: LibraryBrowser = panel.browser
	var previous: Array = ProjectStore.list_projects().map(func(item: Dictionary) -> String: return item.id)
	_check(browser._featured_grid.get_child_count() == 5, "all five featured cards appear offline")
	for robot: Dictionary in RobotLineup.ROBOTS:
		browser._open_featured(robot)
		await process_frame
		_check(browser.detail.visible and browser.current.title == robot.title and browser._detail_thumb.texture != null,
			robot.title + " opens its bundled description and thumbnail")
		_check(not browser.like_button.visible and not browser.report_button.visible and not browser.delete_button.visible,
			robot.title + " has only read-only actions and copy")
		_check(browser._featured_grid.get_node("Featured_" + str(robot.id)).find_child("OpenAndPlay", true, false) != null, "featured card offers one-click copy")
		browser.load_button.pressed.emit()
		await process_frame
		_check(not panel.copy_confirmation.visible and main._library_parent.is_empty() and not main.runtime.is_running(),
			robot.title + " opens a clean copy without confirmation or a server")
		var preset: Dictionary = RobotLineup.build(robot.id)
		_check(MotionSnapshot.encode(main.assembly.graph) == MotionSnapshot.encode(preset.graph)
			and main.code_edit.text == preset.code and not main.runtime.is_running() and main._library_parent.is_empty(),
			robot.title + " confirmed copy loads the graph and code without starting it")
		main._open_projects(ProjectPanel.TAB_LIBRARY)
		browser.show_list()
		await process_frame
	var workspace: Dictionary = MotionSnapshot.encode(main.assembly.graph)
	var filler: Dictionary = ProjectStore.document("Temporary library capacity fixture", ConnectionGraph.new(), "")
	var fixture_ids: Array[String] = []
	for _index: int in range(ProjectStore.list_projects().size(), ProjectStore.MAX_FILES):
		var saved: Dictionary = ProjectStore.save(filler)
		if saved.has("id"):
			fixture_ids.append(saved.id)
	_check(ProjectStore.list_projects().size() == ProjectStore.MAX_FILES, "capacity fixture fills local storage")
	browser._open_featured(RobotLineup.ROBOTS[0])
	browser.load_button.pressed.emit()
	await process_frame
	_check(panel.visible and MotionSnapshot.encode(main.assembly.graph) == workspace
		and panel.message.text == TranslationServer.translate("Your project library is full. Export or delete a saved project first."),
		"copy failure keeps the existing workspace and displays the storage error")
	for id: String in fixture_ids:
		ProjectStore.remove(id)
	for item: Dictionary in ProjectStore.list_projects():
		if item.id not in previous and item.record.title in RobotLineup.ROBOTS.map(func(robot: Dictionary) -> String: return robot.title):
			ProjectStore.remove(item.id)
	_check(_requests.is_empty(), "no request offline")
	panel.open_panel(ProjectPanel.TAB_MINE)
	panel._files_menu.id_pressed.emit(2)
	_check(panel.tabs.current_tab == ProjectPanel.TAB_TRANSFER, "the project menu opens the JSON transfer view")
	panel.catalog_tabs.tab_clicked.emit(2)
	_check(panel.tabs.current_tab == ProjectPanel.TAB_MINE, "clicking My robots again returns from JSON transfer")
	var help: PopupMenu = main._help_menu.get_popup()
	_check(help.get_item_text(help.get_item_index(main.HELP_PROJECTS)) == "Robot library", "Help entry uses Robot library")
	panel.close_panel()
	main.free()
	await process_frame


func _check_online() -> void:
	var main: Node3D = await _workshop()
	var client: SupabaseLibrary = main.library
	client.config = LibraryConfig.create(URL, KEY)
	client.session = LibrarySession.load_from(_session_path)
	client.transport = _mock
	var panel: ProjectPanel = main.projects
	panel.configure_library(client, main._share_state)
	main.code_edit.text += "\n# unsaved learner edit"
	var before_source: String = main.code_edit.text

	main._open_projects()
	for frame: int in 4:
		await process_frame
	_check(panel.tabs.current_tab == ProjectPanel.TAB_LIBRARY, "library tab opens first")
	_check(root.gui_get_focus_owner() == panel.browser.search_edit, "search has focus")
	_check(_count("/rest/v1/robots?") >= 1 and _requests[0].url.contains("hidden=is.false"), "opening the library lists robots")
	_check(not _requested("/auth/v1/"), "browsing does not sign in")
	_check(panel.browser.grid.get_child_count() == 2, "two community cards shown")
	_check(not panel.browser._featured_grid.visible, "community results show only user robots")
	var card: Control = panel.browser.grid.get_child(0)
	_check(card.get_child(0).get_child(0) is TextureRect and (card.get_child(0).get_child(0) as TextureRect).texture != null, "card thumbnail downloaded")
	_check((card.get_child(0).get_child(1) as Label).text == "Line racer", "card title is user text, untranslated")

	_empty_community = true
	panel.browser.refresh()
	await process_frame
	await process_frame
	_check(panel.browser.rows.is_empty() and panel.browser._featured_grid.get_child_count() == 5
		and panel.browser._empty_state.visible, "a configured library with zero shares shows the upload prompt and all featured cards")
	_empty_community = false
	panel.browser.refresh()
	await process_frame

	# Sort and tag filters rebuild the query.
	_requests.clear()
	panel.browser.sort_picker.select(1)
	panel.browser.sort_picker.item_selected.emit(1)
	await process_frame
	_check(_requests.size() >= 1 and _requests[0].url.contains("order=like_count.desc"), "popular sort")

	# Share code lookup -> detail -> confirmation -> copy.
	_requests.clear()
	panel.browser.code_edit.text = "k7q 29m"
	panel.browser.code_edit.text_submitted.emit(panel.browser.code_edit.text)
	for frame: int in 4:
		await process_frame
	_check(_requested("share_code=eq.K7Q-29M"), "code normalized for lookup")
	_check(panel.browser.detail.visible and panel.browser.current.get("id") == ROBOT, "detail view open")
	_check(panel.browser._parent_button.visible and panel.browser._parent_button.text.contains("Original bot"), "remix lineage links to the parent")
	_check(panel.browser._remix_heading.visible and panel.browser._remix_list.get_child_count() == 1, "remixes listed")
	_check(not panel.browser.delete_button.visible and panel.browser.report_button.visible, "others' robots can be reported, not deleted")
	panel.browser.load_button.pressed.emit()
	await process_frame
	_check(panel.copy_confirmation.visible and panel._copy_message.text.contains("Line racer") and panel._copy_message.text.contains("robo"), "a dirty workspace asks first and names the author")
	_check(main.code_edit.text == before_source, "nothing replaced before confirmation")
	panel.copy_confirmation.actions.get_child(0).pressed.emit()
	await process_frame
	_check(not panel.visible, "window closes after loading")
	_check(main.code_edit.text == _project.source and not main.runtime.is_running(), "copy loaded; its code is not running")
	_check(main._library_parent.get("robot_id") == ROBOT and main._library_parent.get("nickname") == "robo", "remix parent remembered")
	var copy_id: String = ""
	for id: String in client.session.origins:
		if client.session.origins[id].robot_id == ROBOT:
			copy_id = id
	_check(not copy_id.is_empty() and not ProjectStore.load_project(copy_id).is_empty(), "local copy saved in My robots with its origin")

	# A later snapshot of the copy keeps the origin, so reopening it still shares as a remix.
	main._open_projects(ProjectPanel.TAB_MINE)
	await process_frame
	panel.title_edit.text = "My edited racer"
	panel.save_current()
	var snapshot_id: String = ""
	for id: String in client.session.origins:
		if id != copy_id and client.session.origins[id].robot_id == ROBOT:
			snapshot_id = id
	_check(not snapshot_id.is_empty(), "new snapshot of a library copy keeps its origin")
	main._library_parent = {}
	for index: int in panel._records.size():
		if panel._records[index].id == snapshot_id:
			panel.library.select(index)
	panel.request_open()
	await process_frame
	panel._confirmation.close()
	panel._confirmation.confirmed.emit()
	await process_frame
	_check(main._library_parent.get("robot_id") == ROBOT, "reopening that snapshot restores the remix parent")

	# Sharing needs a clean run of exactly this build.
	_check(not main._share_state().eligible, "not shareable before a clean run")
	main._open_projects(ProjectPanel.TAB_MINE)
	await process_frame
	_check(panel._shared_section.visible and panel.share_button.disabled, "share button waits for a clean run")
	_check(panel.library.get_item_count() >= 1, "copy listed")
	panel.close_panel()
	main._run_key = main._workspace_key()
	main._clean_run_key = main._run_key
	_check(main._share_state().eligible, "clean run makes the build shareable")
	main.code_edit.text += "\
# edited"
	_check(not main._share_state().eligible, "editing after the run requires another run")
	main.code_edit.text = _project.source
	_check(main._share_state().eligible, "restoring the exact build is shareable again")

	# Re-running edited code without leaving physics mode records the new run.
	main._clean_run_key = ""
	main._on_run_pressed()
	for frame: int in 30:
		await process_frame
	_check(main.mode_button.button_pressed and main._share_state().eligible, "a clean program run makes the build shareable")
	main.code_edit.text = _project.source + "# second try\n"
	main._on_run_pressed()
	for frame: int in 30:
		await process_frame
	_check(main._share_state().eligible, "a clean rerun of edited code in physics mode is shareable")
	main._ensure_assembly_mode()
	main.code_edit.text = _project.source
	main._clean_run_key = main._workspace_key()

	# Run-finished screen offers sharing in the Lab.
	main.stage_hud.show_run_finished()
	_check(main.stage_hud.result.visible and main.stage_hud.share_button.visible, "run-finished screen has Share")
	main.stage_hud.share_button.pressed.emit()
	await process_frame
	_check(panel.visible and panel.tabs.current_tab == ProjectPanel.TAB_MINE and panel.upload_dialog.visible, "Share opens the share form")
	main.stage_hud.result.visible = false
	var dialog: LibraryUploadDialog = panel.upload_dialog
	_check(dialog._remix_label.visible, "share form says it is a remix")
	_check(dialog._auto_label.text.contains(TranslationServer.translate("Wheels")), "automatic tags from parts")
	var shot := Image.create(1280, 720, false, Image.FORMAT_RGB8)
	shot.fill(Color(0.2, 0.6, 0.4))
	dialog.set_image(shot)
	dialog.title_edit.text = "Faster racer"
	dialog.nickname_edit.text = "me@example.com"
	_requests.clear()
	dialog.share()
	await process_frame
	_check(_requests.is_empty() and dialog.message.text == TranslationServer.translate(LibraryRules.ERROR_PERSONAL), "personal info stopped locally")
	dialog.nickname_edit.text = "maker"
	dialog.share()
	await process_frame
	_check(_requests.is_empty() and dialog.message.text == TranslationServer.translate(LibraryRules.ERROR_TAGS), "a tag is required")
	for tag: String in ["race", "carry", "dance"]:
		dialog.tag_boxes[tag].button_pressed = true
	_check(dialog.tag_boxes["art"].disabled, "no more than three tags")
	dialog.close_dialog()
	main.projects.open_share()
	await process_frame
	_check(dialog.visible and dialog.selected_tags().is_empty() and not dialog.tag_boxes["art"].disabled,
		"reopening the share form clears and enables every tag")
	dialog.set_image(shot)
	dialog.title_edit.text = "Faster racer"
	dialog.nickname_edit.text = "maker"
	for tag: String in ["race", "carry", "dance"]:
		dialog.tag_boxes[tag].button_pressed = true
	dialog.share()
	for frame: int in 3:
		await process_frame
	_check(_requested("/auth/v1/signup") and _requested("/storage/v1/object/robot-thumbnails/" + USER + "/"), "first share signs in anonymously and uploads the picture")
	var insert: Dictionary = _find("POST", "/rest/v1/robots?")
	var fields: Dictionary = JSON.parse_string(insert.get("body", PackedByteArray()).get_string_from_utf8()) if not insert.is_empty() else {}
	_check(fields.get("parent_id") == ROBOT and fields.get("user_tags") == ["race", "carry", "dance"], "upload records the remix parent and tags")
	_check(dialog.result_box.visible and dialog._code_label.text.contains("Q2W-8RT"), "share code shown after upload")
	_check(client.session.nickname == "maker", "nickname remembered on this device")
	dialog.close_dialog()
	await process_frame
	_check(panel.shared_list.item_count == 1 and panel.shared_list.get_item_text(0).contains("Q2W-8RT"), "my shared robots listed")

	# Own robot in the library shows Delete; deleting asks first.
	panel.tabs.current_tab = ProjectPanel.TAB_LIBRARY
	panel.browser.open_robot(OTHER)
	for frame: int in 3:
		await process_frame
	_check(panel.browser.delete_button.visible and not panel.browser.report_button.visible, "own robot can be deleted, not reported")
	panel.browser.delete_button.pressed.emit()
	await process_frame
	_check(panel._confirmation.visible and not _requested("DELETE"), "delete asks first")
	panel._confirmation.close()

	# Copy puts the code and the share link on the clipboard.
	panel.browser.copy_button.pressed.emit()
	# The headless display server has no clipboard; reading it would log an engine error.
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_check(DisplayServer.clipboard_get() == "Q2W-8RT https://bum-boo.github.io/ssok/?r=Q2W-8RT", "copy gives code and link")

	# A share link opens the robot while the list is still loading; going back shows the list.
	panel.close_panel()
	await process_frame
	# Fresh boot: no cards, list view, nothing loaded yet.
	panel.browser.show_list()
	panel.browser.rows.clear()
	for stale: Node in panel.browser.grid.get_children():
		stale.free()
	panel.browser._loaded_once = false
	_delay_frames = 1
	panel.open_shared_code("K7Q-29M")
	for frame: int in 12:
		await process_frame
	_check(panel.browser.detail.visible and panel.browser.current.get("share_code") == "K7Q-29M", "share link opens the robot")
	_check(panel.copy_confirmation.visible, "share link asks before loading")
	panel.copy_confirmation.close()
	panel.browser.show_list()
	await process_frame
	_check(panel.browser.grid.get_child_count() == 2, "the list loaded behind the share link is shown after going back")
	_delay_frames = 0

	# Each language has the new strings.
	for locale: String in ["ko", "ja", "zh_CN"]:
		var translation: Translation = load("res://assets/locales/" + locale + ".po") as Translation
		for source: String in ["Load", "Library", "My robots", "Code · JSON", "Share this robot", "Load a copy", "Run finished", ProjectPanel.NOT_ELIGIBLE, LibraryBrowser.UNAVAILABLE]:
			_check(not translation.get_message(source).is_empty(), locale + " translates " + source)

	panel.close_panel()
	if not copy_id.is_empty():
		ProjectStore.remove(copy_id)
	if not snapshot_id.is_empty():
		ProjectStore.remove(snapshot_id)
	main.free()
	await process_frame


func _mock(request: Dictionary) -> Dictionary:
	_requests.append(request)
	for frame: int in _delay_frames:
		await process_frame
	var url: String = request.url
	var method: int = request.method
	if url.contains("/storage/v1/object/public/"):
		return {"status": 200, "body": _picture}
	if url.ends_with("/auth/v1/signup"):
		return _json(200, {"access_token": "token", "refresh_token": "refresh", "expires_in": 3600, "user": {"id": USER}})
	if url.contains("/storage/v1/object/robot-thumbnails/"):
		return _json(200, {"Key": "ok"})
	if url.contains("/rest/v1/robot_likes"):
		return _json(200, [])
	if url.contains("/rest/v1/robots"):
		if method == HTTPClient.METHOD_POST:
			return _json(201, [_row(OTHER, "Q2W-8RT", "Faster racer", "maker", USER)])
		if method == HTTPClient.METHOD_DELETE:
			return _json(200, [{"id": OTHER, "thumbnail_path": null}])
		if url.contains("owner_id=eq."):
			return _json(200, [_row(OTHER, "Q2W-8RT", "Faster racer", "maker", USER)])
		if url.contains("parent_id=eq."):
			return _json(200, [_row(OTHER, "Q2W-8RT", "Faster racer", "maker", USER)])
		if url.contains("share_code=eq.") or url.contains("id=eq."):
			var id: String = OTHER if url.contains("id=eq." + OTHER) else ROBOT
			var row: Dictionary = _row(id, "K7Q-29M" if id == ROBOT else "Q2W-8RT", "Line racer" if id == ROBOT else "Faster racer", "robo" if id == ROBOT else "maker", AUTHOR if id == ROBOT else USER)
			row["project"] = _project
			row["parent"] = {"id": "11111111-2222-4333-8444-777777777777", "share_code": "ABC-234", "title": "Original bot", "nickname": "first"}
			return _json(200, [row])
		if _empty_community:
			return _json(200, [])
		return _json(200, [_row(ROBOT, "K7Q-29M", "Line racer", "robo", AUTHOR), _row(OTHER, "Q2W-8RT", "Faster racer", "maker", USER)])
	return {"status": 404}


func _row(id: String, code: String, title: String, nickname: String, owner: String) -> Dictionary:
	return {"id": id, "share_code": code, "title": title, "nickname": nickname, "owner_id": owner,
		"auto_tags": ["wheeled"], "user_tags": ["race"], "like_count": 3, "created_at": "2026-12-02T10:00:00+00:00",
		"thumbnail_path": owner + "/abcdefgh12345678.png", "parent_id": null}


func _json(status: int, value: Variant) -> Dictionary:
	return {"status": status, "body": JSON.stringify(value).to_utf8_buffer()}


func _requested(fragment: String) -> bool:
	for request: Dictionary in _requests:
		if request.url.contains(fragment) or (fragment == "DELETE" and request.method == HTTPClient.METHOD_DELETE):
			return true
	return false


func _count(fragment: String) -> int:
	return _requests.filter(func(request: Dictionary) -> bool: return request.url.contains(fragment)).size()


func _find(method: String, fragment: String) -> Dictionary:
	var code: int = HTTPClient.METHOD_POST if method == "POST" else HTTPClient.METHOD_GET
	for request: Dictionary in _requests:
		if request.method == code and request.url.contains(fragment):
			return request
	return {}


func _check(condition: bool, explanation: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL " + explanation)
