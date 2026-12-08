extends SceneTree

## Run with --headless --fixed-fps 60. Exercise normal controls and the stage evaluator.
var checks: int = 0
var failures: int = 0
var _prefs: InterfacePreferences
var _workshop: PackedScene
var _catalog: Array[PartDef] = []
var _active_workshop: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL " + description)


func _settle(count: int = 6) -> void:
	for frame: int in count:
		await process_frame
	while is_instance_valid(_active_workshop) and Time.get_ticks_msec() < _active_workshop._coach_hold_until:
		await process_frame
	await process_frame


func _open(id: String) -> Node3D:
	var main: Node3D = _workshop.instantiate()
	main.session = {"mode": "lab"} if id == "lab" else {"mode": "stage", "level": StageLevels.find(id)}
	root.add_child(main)
	_active_workshop = main
	if _catalog.is_empty():
		_catalog.assign(main._part_catalog)
	return main


func _run() -> void:
	_workshop = load("res://scenes/main.tscn")
	StageProgress.path = "user://stage_coach_check_%d.json" % OS.get_process_id()
	_prefs = root.get_node("Preferences")
	var preferences_before: Dictionary = _prefs.values.duplicate()
	root.size = Vector2i(1280, 720)
	_check_data()
	for id: String in ["light-on", "finish-line", "raise-flag"]:
		var main: Node3D = _open(id)
		await _settle(10)
		_check_start(main)
		await _check_layout(main)
		await _check_navigation(main)
		await _check_assembly(main)
		if id == "light-on":
			await _check_led(main)
			_check(main._save_stage_workspace(), "learner graph saved through the workshop")
			var brightness: float = await _run_to_result(main)
			_check(brightness >= 0.5 and main.stages.evaluator.success and main.coach.action.text == StageCoach.COMPLETE, "the learner-built LED completes the observation step")
			main.free()
			await _settle()
			main = _open(id)
			await _settle(10)
			_check(main._coach_index in [3, 4] and main.stage_hud.chip_grid._checks[0].visible and main.stage_hud.chip_grid._checks[1].visible, "restored attachments and wiring are evaluated again")
		elif id == "finish-line":
			await _check_rover(main)
		else:
			await _check_arm(main)
		main.free()
		await _settle()
		print("Coach checks complete for ", id)
	var cleared: Node3D = _open("finish-line")
	await _settle()
	_check(cleared.coach.collapsed and cleared.coach.pill.is_visible_in_tree() and not cleared.highlight.visible, "a cleared stage opens with the guide collapsed")
	cleared.free()
	for id: String in ["wall-brake", "first-robot", "lab"]:
		var main: Node3D = _open(id)
		await _settle()
		_check(main.coach == null and main._ui_root.get_node_or_null("GuideHighlight") == null, id + " has no coach or overlay")
		main.free()
		await _settle()
	_prefs.values = preferences_before
	_prefs.changed.emit()
	DirAccess.remove_absolute(StageProgress.path)
	print("stage_coach_check: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check_data() -> void:
	for index: int in StageLevels.all().size():
		var level: Dictionary = StageLevels.all()[index]
		var lesson: Array[Dictionary] = StageTutorials.steps(level.id)
		_check(lesson.size() == [6, 5, 5, 0, 0][index], level.id + " lesson length")
		for locale: String in ["ko", "ja", "zh_CN"]:
			var catalog: Translation = load("res://assets/locales/%s.po" % locale)
			for step: Dictionary in lesson:
				_check(not catalog.get_message(step.action).is_empty() and not catalog.get_message(step.why).is_empty(), locale + " actions and principles " + step.id)


func _check_start(main: Node3D) -> void:
	var id: String = main.session.level.id
	var graph: ConnectionGraph = main.assembly.graph
	var expected: Dictionary = {"light-on": 1, "finish-line": 2, "raise-flag": 3}
	_check(main._coach_answer.parts.size() - graph.parts.size() == expected[id], id + " omits the assembly exercise parts")
	_check(main._coach_index == 0, id + " starts on first coach step")
	_check(is_instance_valid(main._overview) and main._overview.is_visible_in_tree() and not main.coach.is_visible_in_tree(), id + " shows an unobstructed overview on a new visit")
	_check(main._parts_panel.visible and not main._side_panel.visible, id + " starts with the tray only")
	var spec: Dictionary = main.session.level.assemble[0]
	var parent: PartNode = main.assembly._part_nodes[StageTutorials.parent_index(graph, spec)]
	_check(main.highlight.target is Button and main.highlight.target.name == "Part_" + spec.part, id + " highlights the specific tray tile")
	_check(main.highlight.world_point is Vector3 and main.highlight.world_point.is_equal_approx(parent.get_port_global_position(StringName(spec.ports[0]))), id + " projects the real snap port")


func _check_layout(main: Node3D) -> void:
	var hud: StageHud = main.stage_hud
	var coach: StageCoach = main.coach
	if is_instance_valid(main._overview):
		main._overview.dismiss()
	_check(coach.is_visible_in_tree(), main.session.level.id + " restores the coach when the overview closes")
	for locale: String in SsokLocale.LOCALES:
		SsokLocale.select_locale(locale, false)
		for appearance: String in ["light", "dark"]:
			_prefs.values.appearance = appearance
			for viewport: Array in [[1280, 720, 1.0], [1152, 648, 2.0], [420, 720, 1.0]]:
				root.size = Vector2i(viewport[0], viewport[1])
				_prefs.values.text_scale = viewport[2]
				_prefs.changed.emit()
				await _settle()
				var label: String = "%s %s %s %s" % [main.session.level.id, locale, appearance, root.size]
				var card: Rect2 = hud.goal_card.get_global_rect()
				var pill: Rect2 = coach.pill.get_global_rect()
				_check(Rect2(Vector2.ZERO, root.size).encloses(card) and Rect2(Vector2.ZERO, root.size).encloses(coach.get_global_rect()) and not card.intersects(coach.get_global_rect()), label + " coach and goal fit")
				_check((not coach.pill.visible or (not pill.intersects(hud.run_action.get_global_rect()) and not pill.intersects(hud.hint_action.get_global_rect()))) and not hud.hint_action.get_global_rect().intersects(hud.run_action.get_global_rect()), label + " visible action buttons do not overlap")
				_check(main.work_drawer.panel.get_global_rect().position.y >= card.end.y, label + " program panel starts below the card")
				_check(coach.badge.get_line_count() == 1 and coach.pill.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, label + " step counter and guide button show their full labels")
				_check(coach.action.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and coach.action.tooltip_text.contains(coach.action.text), label + " full action available")
				for line: Label in [coach.action, coach.why, coach.tip]:
					for character: String in line.text:
						_check(SsokLocale.ui_font.has_char(character.unicode_at(0)), locale + " coach glyph " + character)
	root.size = Vector2i(1280, 720)
	_prefs.values.text_scale = 1.0
	_prefs.changed.emit()
	SsokLocale.select_locale("en", false)
	await _settle()


func _check_navigation(main: Node3D) -> void:
	var coach: StageCoach = main.coach
	root.gui_release_focus()
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	root.push_input(tab, true)
	_check(root.gui_get_focus_owner() == main.stage_hud.find_child("ExitButton", true, false), "Tab enters the visible goal card")
	var graph: Dictionary = MotionSnapshot.encode(main.assembly.graph)
	var source: String = main.code_edit.text
	var blocks: Array = main.blocks.instructions.duplicate(true)
	var power: bool = main.wiring_panel.power_switch.button_pressed
	coach.next.pressed.emit()
	_check(main._coach_index == 1, "Next skips current step for this visit")
	coach.previous.pressed.emit()
	_check(coach.index == 0 and coach.current.visible, "Previous previews earlier work")
	coach.next.pressed.emit()
	coach.current.pressed.emit()
	coach.pill.pressed.emit()
	_check(coach.collapsed and not main.highlight.visible, "collapse hides highlight")
	main._on_help_selected(main.HELP_STAGE_GUIDE)
	_check(not coach.collapsed and coach.index == main._coach_index, "Stage guide Help opens the current step")
	_check(main._parts_panel.visible and not main._side_panel.visible, "coach navigation does not move panels")
	_check(graph == MotionSnapshot.encode(main.assembly.graph) and source == main.code_edit.text and blocks == main.blocks.instructions and power == main.wiring_panel.power_switch.button_pressed, "navigation leaves graph, source, draft and power alone")
	main._coach_skipped.clear()
	main._refresh_coach()
	main._set_cinema(true)
	await _settle()
	_check(not main.highlight.visible, "cinema hides highlight")
	main._set_cinema(false)
	main._open_settings()
	await _settle()
	_check(not main.highlight.visible, "settings hides highlight")
	main.settings.close_panel()
	await _settle()


func _attach(main: Node3D, spec: Dictionary, port_id: StringName, anchor: StringName) -> PartNode:
	var graph: ConnectionGraph = main.assembly.graph
	var parent: int = StageTutorials.parent_index(graph, spec)
	var definition: PartDef = main._coach_answer.parts[BeginnerBuilds._first(main._coach_answer, StringName(spec.part))].part_def
	var child: PartNode = main.assembly.spawn_part(definition, Transform3D.IDENTITY)
	_check(main.assembly.connect_parts(child.graph_index, anchor, parent, port_id), "%s snaps to %s" % [spec.part, port_id])
	return child


func _check_assembly(main: Node3D) -> void:
	var specs: Array = main.session.level.assemble
	var anchors: Dictionary = {"light-on": &"mount_0_back", "finish-line": &"hub", "raise-flag": &"mount_0_back"}
	var id: String = main.session.level.id
	if id != "raise-flag":
		var wrong: StringName = &"head_0_front" if id == "light-on" else &"shaft_left"
		_attach(main, specs.front(), wrong, anchors[id])
		await _settle()
		_check(main._coach_index == 0 and main.coach.notice.text == StageTutorials.WRONG_HOLE, id + " detects wrong target")
		main.assembly.undo()
		main.assembly.undo()
		await _settle()
	for index: int in specs.size():
		var spec: Dictionary = specs[index]
		_place_exercise_part(main, spec, index == 0)
		await _settle()
		if specs.size() == 2 and index == 0:
			_check(main._coach_index == 0 and main.coach.action.text.contains("(1/2)"), "one rear wheel counts as half of assembly")
	_check(main._coach_index == 1 and main.stage_hud.chip_grid._checks[0].visible, id + " correct assembly advances and checks the chip")
	_check(main.work_drawer.visible and main.work_drawer.tabs.current_tab == 1, id + " opens Wiring once after the actual assembly requirement is met")


func _place_exercise_part(main: Node3D, spec: Dictionary, from_camera: bool) -> void:
	var parent: PartNode = main.assembly._part_nodes[StageTutorials.parent_index(main.assembly.graph, spec)]
	var port: StringName = StringName(spec.ports[0])
	var point: Vector3 = parent.get_port_global_position(port)
	var normal: Vector3 = parent.get_port_global_normal(port)
	var tile: Button = main._ui_root.find_child("Part_" + spec.part, true, false)
	main._on_palette_pressed(tile.get_meta("part_definition"))
	if from_camera:
		var camera: Camera3D = main.get_node("Camera3D")
		var screen_point: Vector2 = camera.unproject_position(point)
		main.assembly.update_place_ray(camera.project_ray_origin(screen_point), camera.project_ray_normal(screen_point))
	else:
		# View the other shaft head-on, as when orbiting around the Rover.
		main.assembly.update_place_ray(point + normal * 0.1, -normal)
	var state: Dictionary = main.assembly.placement_state()
	_check(state.target_part == parent.graph_index and state.target_port == port and not state.blocked, "%s is reachable from the placement ray" % port)
	_check(main.assembly.commit_place() >= 0, "%s can be attached through the normal placement check" % spec.part)


func _choose(entries: Array[Dictionary], picker: OptionButton, endpoint: Dictionary) -> bool:
	var index: int = entries.find({"part": endpoint.part, "port": endpoint.port})
	if index < 0:
		_check(false, "wiring dropdown includes " + str(endpoint))
		return false
	picker.select(index)
	picker.item_selected.emit(index)
	return true


func _wire_current(main: Node3D, verify_chain: bool = false) -> void:
	var wiring: WiringPanel = main.wiring_panel
	var pair: Dictionary = main._coach_wire(main._coach_steps[main._coach_index])
	var action: Button = wiring.recommended_button(pair)
	_check(action != null, "checklist offers the live recommended connection")
	if action == null:
		return
	if verify_chain:
		_check(main.highlight.target is Control and main.highlight.target == action, "coach points straight to the checklist action")
		_check(not wiring.source_choice.is_visible_in_tree() and not wiring.pin_choice.is_visible_in_tree(), "two-step wiring stays collapsed")
	action.pressed.emit()
	await _settle()


func _check_led(main: Node3D) -> void:
	main.stage_hud.chips[1].pressed.emit()
	await _settle()
	var wiring: WiringPanel = main.wiring_panel
	var pair: Dictionary = main._coach_wire(main._coach_steps[main._coach_index])
	var wrong_wire: bool = main.assembly.connect_wire(pair.a.part, pair.a.port, pair.b.part, &"pin_1")
	_check(wrong_wire, "a different compatible pin can be wired")
	if wrong_wire:
		await _settle()
		_check(main._coach_index == 1 and main.coach.notice.text == StageTutorials.WRONG_PIN, "LED coach explains why the wrong pin must change")
		var wrong_link: Dictionary = main.assembly.graph.links.back()
		main.assembly.disconnect_wire(wrong_link)
		await _settle()
	for locale: String in SsokLocale.LOCALES:
		SsokLocale.select_locale(locale, false)
		await _settle()
		_check(RegEx.create_from_string("#[0-9]+").search(main.coach.action.text) == null, locale + " coach omits graph indices")
		var input: int = wiring.sources.find({"part": pair.a.part, "port": pair.a.port})
		_check(input >= 0 and main.coach.action.text.contains(wiring.source_choice.get_item_text(input)), locale + " live input label matches the readable port")
		if _choose(wiring.sources, wiring.source_choice, pair.a):
			var output: int = wiring.pins.find({"part": pair.b.part, "port": pair.b.port})
			_check(output >= 0 and main.coach.action.text.contains(wiring.pin_choice.get_item_text(output)), locale + " live pin label matches the readable port")
	SsokLocale.select_locale("en", false)
	main._coach_source_confirmed = false
	main._guide_dirty = true
	await _settle()
	await _wire_current(main, true)
	_check(main._coach_index == 2, "connecting LED signal advances to power")
	main._drawer_closed_by_learner = true
	await _wire_current(main)
	main.work_drawer.hide()
	await _settle()
	_check(main._coach_index == 3 and main.highlight.target is Control and main.highlight.target == main.stage_hud.chips[2], "LED code step points to the Code chip when the panel is closed")
	main.stage_hud.chips[2].pressed.emit()
	await _settle()
	_check(main._coach_index == 4 and main.highlight.target is Control and main.highlight.target == main.stage_hud.run_action, "opening Blocks completes the read step")


func _run_to_result(main: Node3D) -> float:
	main.stage_hud.run_action.pressed.emit()
	await _settle(2)
	_check(main.highlight.target == null or main.highlight.target is Control and main.highlight.target == main.stage_hud.run_action or main.highlight.target is Control and main.highlight.target == main.stage_hud.retry_button, "only Run and result targets may highlight during physics")
	var maximum: float = -INF
	for tick: int in 720:
		await physics_frame
		var evaluator: StageEvaluator = main.stages.evaluator
		if not evaluator.measurements.is_empty():
			maximum = maxf(maximum, evaluator.measurements[0].value)
		if evaluator.status in ["success", "not_met", "cancelled", "indeterminate"]:
			break
	await _settle()
	return maximum


func _check_rover(main: Node3D) -> void:
	main.stage_hud.chips[1].pressed.emit()
	await _settle()
	await _wire_current(main)
	await _wire_current(main)
	_check(main._coach_index == 3, "wired rover points to Run")
	var distance: float = await _run_to_result(main)
	print("Rover learner starter peak m: ", distance)
	_check(main.stages.evaluator.status == "not_met" and distance <= 0.4, "learner starter stays at least 10 cm short of the finish")
	_check(main._coach_index == 4 and main.highlight.target is Control and main.highlight.target == main.stage_hud.retry_button, "unmet run points to Try again")
	main.stage_hud.retry_button.pressed.emit()
	await _settle()
	main.stage_hud.chips[2].pressed.emit()
	main.program_tabs.current_tab = 2
	await _settle()
	var argument: Control = main.highlight.target if main.highlight.target is Control else null
	_check(argument != null and argument.name == "Argument_seconds", "retry points to the Wait argument")
	_change_number(argument, 3000)
	await create_timer(0.45).timeout
	await _settle()
	_check(main.highlight.target is Control and main.highlight.target == main.stage_hud.run_action, "applied Wait guides to Run")
	distance = await _run_to_result(main)
	print("Rover learner answer peak m: ", distance)
	_check(main.stages.evaluator.success and distance >= 0.5 and main.coach.badge.text == "✓" and main.coach.action.text == StageCoach.COMPLETE, "longer Wait succeeds and completes the guide")


func _check_arm(main: Node3D) -> void:
	main.stage_hud.chips[1].pressed.emit()
	await _settle()
	await _wire_current(main)
	_check(main.coach.action.text.contains("(1/2)"), "Arm tracks the two power cables")
	await _wire_current(main)
	_check(main._coach_index == 2 and main.work_drawer.tabs.current_tab == 2, "Arm code step offers the Code drawer")
	main.program_tabs.current_tab = 2
	await _settle()
	var argument: Control = main.highlight.target if main.highlight.target is Control else null
	_check(argument != null and argument.name == "Argument_angle", "Arm points to the angle control")
	_change_number(argument, 90)
	await create_timer(0.45).timeout
	await _settle()
	_check(main._coach_index == 3, "applied angle completes the coding step")
	var height: float = await _run_to_result(main)
	print("Arm learner gripper without jaws peak m: ", height)
	_check(main.stages.evaluator.success, "the gripper clears with optional jaws left off")


func _change_number(argument: Control, value: int) -> void:
	if argument is SpinBox:
		argument.value = value
	elif argument is LineEdit:
		argument.text = str(value)
		argument.text_changed.emit(argument.text)
