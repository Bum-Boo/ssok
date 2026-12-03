extends SceneTree

## Derive canvas test anchors from the same controls and fonts as the exported client.
const DEADLINE_SECONDS: int = 90

var _points: Dictionary = {}
var _native_solutions: Dictionary = {}
var _course_builds: Dictionary = {}
var _wire_choices: Dictionary = {}
var _started_ms: int = 0
var _failed: bool = false


func _fail(message: String) -> void:
	_failed = true
	push_error(message)
	quit(1)


func _watchdog() -> void:
	if Time.get_ticks_msec() - _started_ms > DEADLINE_SECONDS * 1000:
		_fail("Browser layout exceeded its %d second deadline" % DEADLINE_SECONDS)


func _initialize() -> void:
	_started_ms = Time.get_ticks_msec()
	process_frame.connect(_watchdog)
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Expected browser layout output path")
		quit(1)
		return
	root.size = Vector2i(1400, 950)
	root.gui_embed_subwindows = true
	SsokLocale.select_locale("en", false)
	await _native_routes()
	if _failed:
		return
	print("Browser layout: legacy opt-in workshop compatibility")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _settle()
	_point("starter", main.examples_menu)
	_point("projects", main.projects_button)
	_point("run_mode", main.mode_button)
	_point("stop", main.stop_button)
	_points["world_focus"] = [root.size.x * 0.5, root.size.y * 0.5]
	_point("run_code", main.run_button)
	main._load_lineup("arm")
	await _settle()
	var tab_bar: TabBar = main.program_tabs.get_tab_bar()
	_rect("blocks_tab", tab_bar, tab_bar.get_tab_rect(2))
	_rect("wiring_tab", tab_bar, tab_bar.get_tab_rect(3))
	_rect("code_tab", tab_bar, tab_bar.get_tab_rect(0))
	_rect("stages_tab", tab_bar, tab_bar.get_tab_rect(4))
	var right_width: float = tab_bar.get_theme_icon("increment").get_width()
	var left_width: float = tab_bar.get_theme_icon("decrement").get_width()
	_rect("tabs_scroll_right", tab_bar, Rect2(Vector2(tab_bar.size.x - right_width, 0), Vector2(right_width, tab_bar.size.y)))
	_rect("tabs_scroll_left", tab_bar, Rect2(Vector2(tab_bar.size.x - right_width - left_width, 0), Vector2(left_width, tab_bar.size.y)))
	# A scrolled-out tab's cached rect can alias a different visible tab.
	# Browser/native gates first scroll through real arrow buttons to these endpoints.
	tab_bar.ensure_tab_visible(tab_bar.tab_count - 1)
	await _settle()
	var stage_tab_rect: Rect2 = tab_bar.get_tab_rect(4)
	if tab_bar.get_tab_idx_at_point(stage_tab_rect.get_center()) != 4:
		_fail("Stages tab did not scroll into view")
		return
	_rect("stages_tab_scrolled", tab_bar, stage_tab_rect)
	main.program_tabs.current_tab = 4
	await _settle()
	_point("stage_picker", main.stages._picker)
	var challenge_ids: Array = main.stages._catalog.map(func(stage: Dictionary) -> String: return stage.id)
	_point("stage_load", _button(main.stages, "Load challenge"))
	_point("stage_answer", _button(main.stages, "Try author solution"))
	main.stages.get_child(0).scroll_vertical = 1000000
	await _settle()
	_point("stage_export", _button(main.stages, "Export verified challenge"))
	main.stages.get_child(0).scroll_vertical = 0
	main._replace_dialog.popup_centered()
	await _settle()
	_point("stage_confirm", main._replace_dialog.get_ok_button())
	main._replace_dialog.hide()
	main.program_tabs.current_tab = 0
	await _settle()
	tab_bar.ensure_tab_visible(0)
	await _settle()
	var code_tab_rect: Rect2 = tab_bar.get_tab_rect(0)
	if tab_bar.get_tab_idx_at_point(code_tab_rect.get_center()) != 0:
		_fail("Code tab did not scroll into view")
		return
	_rect("code_tab_scrolled", tab_bar, code_tab_rect)
	_point("code_editor", main.code_edit)
	main.program_tabs.current_tab = 3
	await _settle()
	await _arm_wiring(main)
	if _failed:
		return
	main.program_tabs.current_tab = 0
	main._open_projects(ProjectPanel.TAB_MINE)
	var requested_size: Vector2i = root.size - 2 * main.projects.position
	await _settle()
	# Recover popup_centered's requested size when the headless backend reports its minimum.
	main.projects.size = requested_size
	await _settle()
	_point("project_name", main.projects.title_edit)
	_point("save", main.projects.save_button)
	_point("export", main.projects.find_child("ProjectFiles", true, false))
	# Save and Export live on the My robots tab of the Load window (ADR 0046).
	var load_tabs: TabBar = main.projects.catalog_tabs
	_rect("projects_mine_tab", load_tabs, load_tabs.get_tab_rect(2))
	_point("close_projects", _button(main.projects, "Close"))
	main.projects.title_edit.text = "Browser saved arm"
	main.projects.save_current()
	await _settle()
	if main.projects.library.item_count != 1:
		push_error("Layout capture requires isolated user data and one saved project")
		quit(1)
		return
	_point("saved_first", main.projects.library.get_child(0).find_children("*", "Button", true, false)[0])
	_point("open", main.projects.open_button)
	# Use the same bounded confirmation sizing as an actual saved-project Open.
	main.projects.library.select(0)
	main.projects._refresh_actions()
	main.projects.request_open()
	var confirmation: ConfirmationDialog = main.projects._confirmation
	var confirmation_size: Vector2i = root.size - 2 * confirmation.position
	await _settle()
	# The headless backend reports 200px despite the requested width. Reflow first,
	# then center at that width before restoring its requested rect, as above.
	confirmation.size = confirmation_size
	await _settle()
	confirmation.popup_centered(Vector2i(confirmation_size.x, 0))
	confirmation_size = root.size - 2 * confirmation.position
	await _settle()
	# Prevent the dummy backend's stale wrapped-content minimum from expanding it.
	confirmation.wrap_controls = false
	confirmation.min_size = Vector2i.ZERO
	confirmation.size = confirmation_size
	await _settle()
	_point("project_confirm", confirmation.get_ok_button())
	main.projects._confirmation.hide()
	main.projects.tabs.current_tab = ProjectPanel.TAB_TRANSFER
	await _settle()
	_point("transfer_text", main.projects.transfer_edit)
	_point("import", main.projects.import_button)
	main.projects.close_panel()
	main.program_tabs.current_tab = 2
	await _settle()
	_point("blocks_scroll", main.blocks.scroll)
	var sleep_chip: Control = main.blocks.palette.find_child("BlockChip_sleep", true, false) as Control
	var scroll_bar: VScrollBar = main.blocks.scroll.get_v_scroll_bar()
	main.blocks.scroll.scroll_vertical = 0
	await _settle()
	var thumb_center: float = scroll_bar.size.y * scroll_bar.page / (2.0 * scroll_bar.max_value)
	_rect("blocks_palette_thumb", scroll_bar, Rect2(0, thumb_center, scroll_bar.size.x, 0))
	main.blocks.scroll.ensure_control_visible(sleep_chip)
	await _settle()
	var thumb_end: float = thumb_center + scroll_bar.size.y * scroll_bar.value / scroll_bar.max_value
	_rect("blocks_palette_target", scroll_bar, Rect2(0, thumb_end, scroll_bar.size.x, 0))
	_point("add_block", sleep_chip)
	main.blocks._add_block("sleep")
	await create_timer(0.35).timeout
	await _settle()
	main.blocks.scroll.scroll_vertical = 1000000
	await _settle()
	var last_card: Control = main.blocks.rows.get_child(main.blocks.rows.get_child_count() - 1)
	_point("block_seconds", last_card.find_child("Argument_seconds", true, false) as LineEdit)
	_point("settings_button", main.settings_button)
	main._open_settings()
	var settings_requested_size: Vector2i = root.size - 2 * main.settings.position
	await _settle()
	main.settings.size = settings_requested_size
	await _settle()
	_point("settings_language", main.settings.language_picker)
	_point("settings_appearance", main.settings.appearance_picker)
	_point("settings_text", main.settings.text_picker)
	_point("settings_code", main.settings.code_picker)
	_point("settings_mute", main.settings.mute_button)
	_point("settings_volume", main.settings.volume_slider)
	_point("settings_close", main.settings.close_button)
	main.settings.close_panel()
	var program_tab_count: int = tab_bar.tab_count
	main.free()
	await _settle()
	if _failed:
		return
	var output: FileAccess = FileAccess.open(args[0], FileAccess.WRITE)
	if output == null:
		_fail("Cannot write browser layout: " + args[0])
		return
	var layout := {"viewport": [root.size.x, root.size.y], "points": _points, "wire_choices": _wire_choices,
		"challenge_ids": challenge_ids,  "program_tab_count": program_tab_count,
		"native_solutions": _native_solutions, "course_builds": _course_builds}
	output.store_string(JSON.stringify(layout, "  ") + "\n")
	print("Browser layout: %d control anchors" % _points.size())
	quit()


func _arm_wiring(main: Node3D) -> void:
	var graph: ConnectionGraph = main.assembly.graph
	var panel: WiringPanel = main.wiring_panel
	var motor: Dictionary = Wiring.pin_map(graph)[3]
	var disconnect: Button
	for row: Control in panel.connections.get_children():
		if motor in row.get_meta("endpoints", []):
			disconnect = row.find_child("DisconnectWire", true, false) as Button
			break
	if disconnect == null:
		_fail("Missing Arm shoulder signal wire")
		return
	_point("wire_disconnect_shoulder", disconnect)
	disconnect.pressed.emit()
	await _settle()
	var source: int = panel.sources.find(motor)
	if source < 0:
		_fail("Disconnected shoulder signal is not available in Wiring")
		return
	var alternate: Button = panel.find_child("AlternateWiring", true, false) as Button
	_point("wiring_alternate", alternate)
	alternate.button_pressed = true
	await _settle()
	_point("wire_source", panel.source_choice)
	_wire_choices.source_steps = source + 1
	panel.source_choice.select(source)
	panel.source_choice.item_selected.emit(source)
	var board: int = PowerNet.board_part(graph)
	var pin: int = panel.pins.find({"part": board, "port": &"pin_8"})
	if pin < 0 or panel.pin_choice.is_item_disabled(pin):
		_fail("Board pin 8 is not available for the shoulder signal")
		return
	# Keyboard navigation skips occupied pins in the open menu.
	var steps: int = 0
	for index: int in range(pin + 1):
		steps += int(not panel.pin_choice.is_item_disabled(index))
	_wire_choices.pin_steps = steps
	_point("wire_pin", panel.pin_choice)
	_point("wire_connect", panel.connect_button)
	main.assembly.undo()
	await _settle()


func _native_routes() -> void:
	# Default exported clients enter through this router, with current session layouts.
	StageProgress.path = "user://native-layout-progress.json"
	DirAccess.remove_absolute(StageProgress.path)
	var router: Node = load("res://scenes/app.tscn").instantiate()
	root.add_child(router)
	await _settle()
	print("Browser layout: router title")
	_point("game_title_play", router.current.play_button)
	_point("game_title_lab", _button(router.current, "Free building"))
	router.show_stages()
	await _settle()
	for level: Dictionary in StageLevels.all():
		_point("game_stage_" + level.id, router.current.play_buttons[level.id])
	var catalog: Array[PartDef] = []
	for level: Dictionary in StageLevels.all():
		print("Browser layout: stage " + level.id)
		router.start_stage(level.id)
		if not await _workshop_ready(router, "stage"):
			return
		var workshop: Node3D = router.current
		if catalog.is_empty():
			catalog.assign(workshop._part_catalog)
		if workshop.coach != null:
			_point("game_coach_next_" + level.id, workshop.coach.next)
			_point("game_coach_toggle_" + level.id, workshop.coach.pill)
			if workshop.highlight.target is Control:
				_point("game_coach_card_" + level.id, workshop.highlight.target)
			if workshop.highlight.world_point is Vector3:
				var hole: Vector2 = workshop.highlight.camera.unproject_position(workshop.highlight.world_point)
				_points["game_coach_hole_" + level.id] = [roundi(hole.x), roundi(hole.y)]
		if workshop.stage_hud.hint_action.visible:
			_point("game_hint_" + level.id, workshop.stage_hud.hint_action)
			workshop.stage_hud.hint_action.button_pressed = true
			await _settle()
			_point("game_hint_load_" + level.id, workshop.stage_hud.hint_answer_action)
			workshop.stage_hud.close_hint()
			await _settle()
		_point("game_solution_" + level.id, workshop.stage_hud.find_child("SolutionMenu", true, false))
		workshop.stage_hud.solution_requested.emit()
		await _confirmation_point("game_confirm_" + level.id, workshop._stage_replace_dialog)
		workshop._stage_replace_dialog.confirmed.emit()
		workshop._stage_replace_dialog.hide()
		await _settle()
		if "Blocks" in level.tabs:
			_point("game_program_" + level.id, workshop.stage_hud.chips[2])
		if "Code" in level.tabs:
			workshop.stage_hud.phase_requested.emit(2)
			workshop.program_tabs.current_tab = 0
			await _settle()
			var bar: TabBar = workshop.program_tabs.get_tab_bar()
			_tab("game_code_tab_" + level.id, bar, 0)
			_point("game_code_editor_" + level.id, workshop.code_edit)
		_point("game_run_" + level.id, workshop.stage_hud.run_action)
		# Run becomes Reset robot in this session; no separate Stop button is visible.
		_point("game_stop_" + level.id, workshop.stage_hud.run_action)
		_native_solutions[level.id] = workshop.code_edit.text
		var practice: ConnectionGraph = StageLevels.practice_graph(level, StageLevels.stage_definition(level))
		var removed: Array[int] = []
		var assemble_parts: Array[String] = []
		var cursor: int = 0
		if level.has("assemble"):
			for index: int in workshop.assembly.graph.parts.size():
				var part: Dictionary = workshop.assembly.graph.parts[index]
				if cursor < practice.parts.size() and part == practice.parts[cursor]:
					cursor += 1
				else:
					removed.append(index)
					assemble_parts.append(part.part_def.id)
		_course_builds[level.id] = {"starter_code": level.starter_code, "assemble_parts": assemble_parts, "assemble_indices": removed,
			"answer_parts": workshop.assembly.graph.parts.map(func(part: Dictionary) -> String: return part.part_def.id)}
		router.show_stages()
		await _settle()
	print("Browser layout: Lab")
	router.start_workshop({"mode": "lab"})
	if not await _workshop_ready(router, "lab"):
		return
	var lab: Node3D = router.current
	_point("lab_run", lab.stage_hud.run_action)
	_point("lab_stop", lab.stage_hud.run_action)
	_point("lab_help", lab.stage_hud.help_action)
	lab._on_learned_biped_pressed()
	await _settle()
	_point("lab_manual_start", lab._manual_start)
	# Use the same Help example action to populate wiring and blocks for their anchors.
	lab._load_example_id(0)
	await _settle()
	# Stage authoring opens from Help in free building; the browser gate needs its tab on screen.
	lab._reveal_tab("Stages")
	lab.program_tabs.current_tab = 0
	await _settle()
	_point("lab_code_editor", lab.code_edit)
	var bar: TabBar = lab.program_tabs.get_tab_bar()
	_tab("lab_code_tab", bar, 0)
	_tab("lab_blocks_tab", bar, 2)
	_tab("lab_wiring_tab", bar, 3)
	_tab("lab_stages_tab", bar, 4)
	lab.program_tabs.current_tab = 3
	await _settle()
	var alternate: Button = lab.wiring_panel.find_child("AlternateWiring", true, false) as Button
	_point("lab_wiring_alternate", alternate)
	alternate.button_pressed = true
	await _settle()
	_point("lab_wire_pin", lab.wiring_panel.pin_choice)
	_point("lab_wire_connect", lab.wiring_panel.connect_button)
	if lab.wiring_panel.connections.get_child_count() == 0:
		_fail("Lab example has no wiring rows")
		return
	_point("lab_wire_disconnect_first", lab.wiring_panel.connections.get_child(0).find_child("DisconnectWire", true, false))
	lab.program_tabs.current_tab = 4
	await _settle()
	lab.stages.get_child(0).scroll_vertical = 1000000
	await _settle()
	_point("lab_stage_export", _button(lab.stages, "Export verified challenge"))
	lab._open_projects(ProjectPanel.TAB_MINE)
	var projects_size: Vector2i = root.size - 2 * lab.projects.position
	await _settle()
	lab.projects.size = projects_size
	await _settle()
	_point("lab_project_name", lab.projects.title_edit)
	_point("lab_save", lab.projects.save_button)
	_point("lab_export", lab.projects.find_child("ProjectFiles", true, false))
	_point("lab_close_projects", _button(lab.projects, "Close"))
	lab.projects.close_panel()
	router.free()
	await _settle()


func _confirmation_point(name: String, dialog: ConfirmationDialog) -> void:
	# As with the legacy project confirmation, reflow at the requested width before
	# recovering the rect that the dummy headless window backend discards.
	var requested_size: Vector2i = root.size - 2 * dialog.position
	await _settle()
	dialog.size = requested_size
	await _settle()
	dialog.popup_centered(Vector2i(requested_size.x, 0))
	requested_size = root.size - 2 * dialog.position
	await _settle()
	dialog.wrap_controls = false
	dialog.min_size = Vector2i.ZERO
	dialog.size = requested_size
	await _settle()
	_point(name, dialog.get_ok_button())


func _workshop_ready(router: Node, mode: String) -> bool:
	for frame: int in 120:
		await process_frame
		if router.current is Node3D and router.current.session.get("mode") == mode:
			await _settle()
			return true
	_fail("Router did not load " + mode + " session within 120 frames")
	return false


func _tab(name: String, bar: TabBar, index: int) -> void:
	var rectangle: Rect2 = bar.get_tab_rect(index)
	if bar.is_tab_hidden(index) or bar.get_tab_idx_at_point(rectangle.get_center()) != index:
		_fail("Browser tab is hidden or scrolled out: " + name)
		return
	_rect(name, bar, rectangle)


func _settle() -> void:
	await process_frame
	await process_frame
	await process_frame


func _button(parent: Node, text: String) -> Button:
	for child: Node in parent.get_children():
		if child is Button and child.text == text:
			return child
		var found: Button = _button(child, text)
		if found != null:
			return found
	return null


func _point(name: String, control: Control) -> void:
	if control == null:
		_fail("Missing browser control: " + name)
		return
	if not control.is_visible_in_tree():
		_fail("Hidden browser control: " + name)
		return
	_rect(name, control, Rect2(Vector2.ZERO, control.size))


func _rect(name: String, control: Control, rectangle: Rect2) -> void:
	var center: Vector2 = control.get_global_transform_with_canvas() * rectangle.get_center()
	var window: Window = control.get_window()
	if window != root:
		center += Vector2(window.position)
	if not Rect2(Vector2.ZERO, root.size).has_point(center):
		_fail("Control outside browser viewport: " + name)
		return
	_points[name] = [center.x, center.y]
