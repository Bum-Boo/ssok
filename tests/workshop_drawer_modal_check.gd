extends SceneTree

var _checks: int
var _failures: int


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var original_progress: String = StageProgress.path
	StageProgress.path = "user://drawer-modal-%d.json" % OS.get_process_id()
	var main: Node3D = _workshop("light-on")
	await _settle()
	var drawer: KitDrawer = main.work_drawer
	_check(drawer.visible and drawer.tabs.current_tab == 0, "stage offers Parts once on entry")
	_check(is_instance_valid(main._overview) and main._overview.visible, "first visit shows the stage overview")
	_check(KitStageOverview.LIFETIME_MSEC == 3000 and main._overview._expires_at_msec > Time.get_ticks_msec(), "overview uses a three-second wall-clock deadline")
	_check(drawer.panel.size.x == 360 and main._camera_framing_rect().size.x >= 850, "1280 layout preserves at least 850 pixels of the viewport")
	print("1280 work area width: ", main._camera_framing_rect().size.x)
	_key(KEY_F9)
	await _settle()
	_check(main._overview == null, "first input dismisses the non-blocking overview")
	root.size = Vector2i(1152, 648)
	await _settle()
	for index: int in 4:
		var number: Label = main.stage_hud.chip_grid._numbers[index]
		_check(number.is_visible_in_tree() and number.text == KitStepper.NUMBERS[index], "compact viewport keeps the numbered step")
	for action: Button in [main.coach.pill, main.coach.previous, main.coach.next, main.coach.current, main.coach.collapse]:
		_check(not action.text.is_empty() and action.icon == null, "coach controls have text labels")
	drawer.set_pinned(true)
	main._show_drawer(1, true)
	_check(drawer.tabs.current_tab == 0, "pin blocks automatic tab selection")
	main._show_drawer(1)
	_check(drawer.tabs.current_tab == 1 and main.wiring_panel.is_visible_in_tree(), "manual tab selection works while pinned")
	main._panels_for_run(true)
	_check(not drawer.visible, "running hides the work drawer")
	main._panels_for_run(false)
	_check(drawer.visible and drawer.tabs.current_tab == 1, "stopping restores the work drawer and its tab")
	main._show_drawer(1, false, true)
	_check(not drawer.visible and main._drawer_closed_by_learner, "manually closing records learner intent")
	var toasts: Array[String] = []
	main._phase_toast.announced.connect(func(text: String) -> void: toasts.append(text))
	main._guide_results.assign([false, false, false, false])
	var progress: Dictionary = {"completed": [true, false, false, false]}
	main._show_guide_progress(progress)
	main._show_guide_progress(progress)
	_check(toasts.size() == 1 and is_equal_approx(main._phase_toast._timer.wait_time, 2.5), "one completion toast lasts 2.5 seconds")
	await _settle()
	_check(toasts.front() == tr("Assembly done! Let’s connect the wires.") and not main._phase_toast._card.get_global_rect().intersects(main.stage_hud.goal_card.get_global_rect()), "localized completion toast stays below the goal")
	main._coach_browse = 0
	main._show_guide_progress({"completed": [true, true, false, false]})
	_check(toasts.size() == 1, "browsing does not play completion feedback")
	main._open_settings()
	await _settle()
	var settings: KitModal = main.settings
	_check(settings.is_ancestor_of(root.gui_get_focus_owner()), "settings starts with focus inside the modal")
	for _step: int in range(15):
		_key(KEY_TAB)
		_check(settings.is_ancestor_of(root.gui_get_focus_owner()), "Tab remains within settings")
	_key(KEY_ESCAPE)
	_check(not settings.visible, "Escape closes settings")
	main.free()
	var revisit: Node3D = _workshop("light-on")
	await _settle()
	_check(revisit._overview == null, "revisiting does not show the overview again")
	revisit.free()
	var timed: Node3D = _workshop("finish-line")
	await _settle()
	timed._overview._expires_at_msec = Time.get_ticks_msec()
	await _settle()
	_check(timed._overview == null and timed.coach.is_visible_in_tree(), "wall-clock expiry hands the view to the coach")
	timed.free()
	await _check_selection_tools_yield_to_wiring()
	var lab: Node3D = _workshop("")
	await _settle()
	_check(not lab.work_drawer.visible, "Lab waits for manual drawer selection")
	lab._show_drawer(0)
	root.gui_release_focus()
	_key(KEY_W)
	_check(lab.work_drawer.tabs.current_tab == 0, "W is reserved for driving and does not change the drawer")
	for locale: String in SsokLocale.LOCALES:
		SsokLocale.select_locale(locale, false)
		await _settle()
		for tile: KitPartTile in lab.part_buttons:
			_check(tile.caption.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and tile.caption.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, locale + " tile names wrap without ellipsis")
	lab.free()
	DirAccess.remove_absolute(StageProgress.path)
	StageProgress.path = original_progress
	SsokLocale.select_locale("en", false)
	print("workshop_drawer_modal_check: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


## The move, rotate and delete buttons float beside the selected part, where the wiring
## view draws its port rings and guide. Wiring hides them without dropping the selection.
func _check_selection_tools_yield_to_wiring() -> void:
	var main: Node3D = _workshop("light-on")
	await _settle()
	main._show_drawer(0)
	var tools: Control = main._selection_tools
	var assembly: AssemblyMode = main.assembly
	var part: PartNode = null
	for candidate: PartNode in assembly._part_nodes:
		assembly.select_part(candidate)
		await _settle()
		if tools.visible:
			part = candidate
			break
	_check(part != null, "Parts shows the selected-part tools beside a selected part")
	main._show_drawer(1)
	await _settle()
	_check(main.work_drawer.tabs.current_tab == 1 and assembly.selected_part == part, "opening Wiring keeps the selection")
	_check(not tools.visible, "Wiring hides the selected-part tools")
	main._show_drawer(2)
	await _settle()
	_check(tools.visible, "leaving Wiring shows the selected-part tools again")
	main.free()


func _workshop(id: String) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.session = {"mode": "lab"} if id.is_empty() else {"mode": "stage", "level": StageLevels.find(id)}
	root.add_child(main)
	return main


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


func _settle() -> void:
	for _frame: int in range(8):
		await process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL " + message)
