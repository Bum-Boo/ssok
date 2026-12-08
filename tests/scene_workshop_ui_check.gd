extends SceneTree

var checks: int = 0
var failures: int = 0
var shots: bool = false
var _prefs: InterfacePreferences
const MESSAGES: String = "res://tools/localization/workshop_guide_messages.json"


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL " + message)


func _settle() -> void:
	for index: int in 5:
		await process_frame


func _capture(name: String) -> void:
	if not shots:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://scene_workshop_previews/" + name + ".png")


func _run() -> void:
	_prefs = root.get_node("Preferences")
	shots = "--screenshots" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute("user://scene_workshop_previews")
	root.size = Vector2i(1440, 900)
	for locale: String in ["ko", "ja", "zh_CN"]:
		var translation: Translation = load("res://assets/locales/" + locale + ".po")
		for item: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(MESSAGES)):
			_check(not translation.get_message(item.en).is_empty(), locale + " explicit new key " + item.en)
	var runtime := MiniRuntime.new()
	var empty := ConnectionGraph.new()
	var state: Dictionary = WorkshopGuide.snapshot(empty, "", runtime, false)
	_check(state.current == 0 and state.completed == [false, false, false, false], "empty build starts at assembly")
	var arm: ConnectionGraph = ArmPreset.beginner()
	_check(WorkshopGuide.snapshot(arm, "arm = Servo(pin0)\narm.write_relative(90)", runtime, false).completed == [true, true, true, false], "graph-wired arm and valid source checked independently")
	arm.links = arm.links.filter(func(link: Dictionary) -> bool: return link.a_port != &"pin_0" and link.b_port != &"pin_0")
	_check(WorkshopGuide.snapshot(arm, "invalid???", runtime, false).current == 1, "removing the servo wire returns to wiring")
	var car: ConnectionGraph = RoverPreset.build()
	_check(WorkshopGuide.snapshot(car, RoverPreset.ANSWER_CODE, runtime, false).completed[1], "DC motors resolve both driver channels through graph wiring")
	car.links = car.links.filter(func(link: Dictionary) -> bool: return link.a_port != &"pin_8" and link.b_port != &"pin_8")
	_check(not WorkshopGuide.snapshot(car, RoverPreset.ANSWER_CODE, runtime, false).completed[1], "an incomplete driver input pair is not a completed wire step")
	runtime.free()
	# Saved workspaces from other runs must not change the opening state.
	StageProgress.path = "user://scene_workshop_ui_check.json"
	DirAccess.remove_absolute(StageProgress.path)
	var catalog: Array[PartDef] = []
	for level: Dictionary in StageLevels.all():
		var main: Node3D = load("res://scenes/main.tscn").instantiate()
		main.session = {"mode": "stage", "level": level}
		root.add_child(main)
		if catalog.is_empty():
			catalog.assign(main._part_catalog)
		await _settle()
		_check(not main.stage_hud.briefing.visible, level.id + " the overview does not use the old modal")
		if is_instance_valid(main._overview):
			main._overview.dismiss()
		if level.get("start", "empty") == "partial" and not level.has("assemble"):
			# ADR 0044: a semi-assembled start opens the power wiring step.
			_check(main._side_panel.visible and main._guide_phase == 1, level.id + " semi-assembled stage opens wiring (phase %d, panel %s)" % [main._guide_phase, main._side_panel.visible])
		else:
			_check(main._parts_panel.visible and not main._side_panel.visible, level.id + " assembly exercise opens the parts tray")
			_check(main.stage_hud.chips.size() == 4 and main._guide_phase == 0, level.id + " starts on assembly")
		_check(main.goal_display.label != null and not main.goal_display.label.text.is_empty(), level.id + " goal label exists in screen space")
		main._load_preset(StageLevels.starting_graph(level, StageLevels.stage_definition(level)), StageLevels.stage_definition(level).author_solution.source, "")
		await _settle()
		main.work_drawer.hide()
		main.stage_hud.program_requested.emit()
		_check(main.work_drawer.visible and main.work_drawer.tabs.current_tab == 2, "Code can open in the work drawer")
		main.stage_hud.program_requested.emit()
		_check(not main.work_drawer.visible, "the work drawer can collapse")
		main.code_edit.text = "invalid???"
		await _settle()
		_check(not StageLevels.has_code(level) or (not main.work_drawer.visible), "invalid source marks the code step without moving panels")
		main.code_edit.text = StageLevels.stage_definition(level).author_solution.source
		main.blocks.reset_source(main.code_edit.text)
		await _settle()
		main.program_tabs.current_tab = 2
		main.stage_hud.run_requested.emit()
		await _settle()
		_check(main.mode_button.button_pressed and not main.work_drawer.visible, "run mode completes run chip and exposes scene")
		_check(main.program_tabs.current_tab == 2, "running blocks never changes to code")
		for index: int in 5:
			await physics_frame
		await _settle()
		main._process(0.0)
		_check(not main.goal_display.samples.is_empty(), "goal display receives real evaluator samples")
		_check(main.goal_display.samples == main.stages.evaluator.measurements, "displayed values equal evaluator observations")
		_check(main.goal_display.label.text.contains("/"), "actual held time accompanies thresholds")
		main._reset_attempt()
		await _settle()
		_check(main.goal_display.samples.is_empty() and not main.stage_hud.result.visible, "retry clears observations and result")
		if level.id == "wall-brake":
			main.code_edit.text = RoverPreset.BRAKE_CODE
			main.blocks.reset_source(main.code_edit.text)
		for locale: String in ["en", "ko", "ja", "zh_CN"]:
			SsokLocale.select_locale(locale, false)
			for appearance: String in ["light", "dark"]:
				_prefs.values.appearance = appearance
				_prefs.changed.emit()
				await _settle()
				_check(Rect2(Vector2.ZERO, root.size).encloses(main.stage_hud.goal_card.get_global_rect()), "strip fits " + locale + appearance)
				main.work_drawer.hide()
				main.stage_hud.parts_requested.emit()
				main.stage_hud.program_requested.emit()
				_check(not main._parts_panel.is_visible_in_tree() and main._side_panel.is_visible_in_tree(), "even a wide viewport shows one work drawer page")
				main.program_tabs.current_tab = 2
				await _settle()
				for card: Control in main.blocks.rows.get_children():
					if card is not VBoxContainer:
						continue
					var line: HFlowContainer = card.get_child(0)
					var bounds: Rect2 = line.get_global_rect().grow(1.0)
					for token: Control in line.get_children():
						if token.visible:
							_check(bounds.encloses(token.get_global_rect()), "block labels and controls fit their action row " + level.id + locale)
				await _capture(level.id + "-" + locale + "-" + appearance)
				if main.stage_hud.hint_action.visible:
					root.size = Vector2i(420, 720)
					main._reveal_tab("Wiring")
					main.stage_hud.hint_action.button_pressed = true
					await _settle()
					var hud: StageHud = main.stage_hud
					var screen := Rect2(Vector2.ZERO, root.size)
					_check(screen.encloses(hud.goal_card.get_global_rect()) and screen.encloses(hud.hint_answer_action.get_global_rect()), "narrow screen fits the hint and answer action " + level.id + locale + appearance)
					_check(not hud.hint_action.get_global_rect().intersects(hud.run_action.get_global_rect()), "hint and Run remain separate " + locale + appearance)
					_check(screen.encloses(main.coach.get_global_rect()) and not hud.goal_card.get_global_rect().intersects(main.coach.get_global_rect()), "narrow screen fits the coach " + locale + appearance)
					_check(not main.coach.pill.visible or (not main.coach.pill.get_global_rect().intersects(hud.hint_action.get_global_rect()) and not main.coach.pill.get_global_rect().intersects(hud.run_action.get_global_rect())), "visible coach toggle, hint and Run remain separate " + locale + appearance)
					_check(main.wiring_view_open() and main.work_drawer.panel.get_global_rect().position.y >= hud.hint_panel.get_global_rect().end.y, "Wiring stays available below the open hint " + locale + appearance)
					hud.close_hint()
					root.size = Vector2i(1440, 900)
					await _settle()
			root.size = Vector2i(1152, 648)
			_prefs.values.text_scale = 2.0
			_prefs.changed.emit()
			await _settle()
			_check(main.work_drawer.panel.get_global_rect().position.y >= main.stage_hud.goal_card.get_global_rect().end.y, "enlarged compact panels remain below strip")
			_check(Rect2(Vector2.ZERO, root.size).encloses(main.stage_hud.run_action.get_global_rect()), "enlarged compact run action fits " + locale)
			await _capture(level.id + "-" + locale + "-compact")
			root.size = Vector2i(1440, 900)
			_prefs.values.text_scale = 1.0
			_prefs.changed.emit()
		main.stage_hud.show_failure("The program stopped with an error. Fix the highlighted code and try again.")
		await _settle()
		_check(not main.stage_hud.run_action.visible and main.stage_hud.retry_button.theme_type_variation == &"PrimaryButton", "result has a single primary action")
		_check(main.stage_hud.find_child("ListButton", true, false) == null, "result only offers retry and next")
		main.stage_hud.retry_button.pressed.emit()
		main._open_settings()
		await _settle()
		main.settings.close_panel()
		await _settle()
		_check(main.stage_hud.help_action.has_focus(), "settings returns keyboard focus to visible Help")
		main.free()
		await _settle()
	var lab: Node3D = load("res://scenes/main.tscn").instantiate()
	lab.session = {"mode": "lab"}
	root.add_child(lab)
	await _settle()
	_check(lab._guide_phase == 0 and not lab.work_drawer.visible, "Lab leaves empty assembly unobstructed until the learner opens the drawer")
	_check(not lab.stage_hud.hint_action.visible and lab.stage_hud.hint_panel == null, "the answer hint is absent in the Lab")
	_check(not lab.examples_menu.visible, "starter answers leave the parts tray")
	lab._load_lineup("arm")
	await _settle()
	_check(lab._guide_phase == 3, "a help example retains the scene layout and advances actual steps")
	await _capture("lab")
	lab.free()
	await _settle()
	print("scene_workshop_ui_check: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
