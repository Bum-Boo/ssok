extends Node3D

## Emitted when the learner leaves this workshop for the menus (router sessions only).
signal exit_requested
signal library_lab_requested(record: Dictionary, origin: Dictionary)
signal next_stage_requested(level_id: String)

## Slice-1 prototype shell: assembly view on the left, learner code on the right,
## one toggle between kinematic assembly and physics run mode (ADR 0003).

const PART_COLORS := {
	&"base": Color(0.35, 0.35, 0.4),
	&"servo": Color(0.15, 0.35, 0.85),
	&"arm_link": Color(0.95, 0.55, 0.15),
	&"board": Color(0.1, 0.55, 0.3),
}

const PARTS_DIR := "res://assets/parts"
## Window width from which the parts tray and the program panel fit side by side.
const WIDE_LAYOUT: float = 1280.0
const CONTROL_MANUAL: int = 0
const CONTROL_CODE: int = 1
## Help menu item ids. Experiments exist only in free building (ADR 0043).
const HELP_TUTORIAL: int = 0
const HELP_SETTINGS: int = 1
const HELP_PROJECTS: int = 2
const HELP_CONTROLS: int = 10
const HELP_STAGES: int = 11
const HELP_AI_CAMERA: int = 12
const HELP_MOTION_LAB: int = 13
const HELP_STAGE_GUIDE: int = 14

var assembly: AssemblyMode
var run_mode: RunMode
var runtime: MiniRuntime
var code_edit: CodeEdit
var status: Label
var mode_button: Button
var run_button: Button
var navigation: BlenderCamera
var manual_controller: ManualController
var motion_program: RobotMotionProgram
var control_source: OptionButton
var stop_button: Button
var motion_lab_button: Button
var motion_lab: MotionLabPanel
var pickup_lab: PickupLabPanel
var tutorial: TutorialPanel
var _highlighted_line: int = -1
var stages: StagePanel
var tutorial_button: Button
var _manual_status: Label
var _manual_start: Button
var _movement_instructions: Label
var _help_label: Label
var _delete_dialog: KitConfirm
var _applied_motion_fingerprint: String = ""
var _applied_pickup_fingerprint: String = ""
var _follow_body: RigidBody3D
var _follow_position: Vector3
var _follow_offset: Vector3 = Vector3.ZERO

var _ui_root: Control
var settings: SettingsPanel
var settings_button: Button
var _settings_manual_enabled: bool = false
var language_picker: OptionButton
var _palette_drag: bool = false
var _palette_dragged: bool = false
var _palette_press_position: Vector2 = Vector2.ZERO
var _port_indicators: PortIndicators
var _port_wire: PortWireController
## 3D cables, port highlights and the see-through frame of the wiring view.
var wire_visuals: WireVisuals
var program_tabs: TabContainer
var part_search: LineEdit
var part_category: OptionButton
var part_buttons: Array[Button] = []
var _part_catalog: Array[PartDef] = []
var delete_button: Button
## Describes the tray part under the pointer: picture, real product and ratings.
var part_card: PartCard
## category index -> [header Label, HFlowContainer of that category's tiles]
var _tray_sections: Dictionary = {}
var _workspace_state: Label
var _side_panel: PanelContainer
var _parts_panel: PanelContainer
var work_drawer: KitDrawer
var _drawer_closed_by_learner: bool = false
var _offered_phases: Array[int] = []
var _guide_results: Array[bool] = []
var _phase_toast: KitToast
var _selection_tools: KitCard
var _part_segments: KitSegmented
var _empty_panel: PanelContainer
var _help_panel: PanelContainer
var _camera_pad: CameraPad
var _placement_toolbar: PlacementToolbar
var _attachment_feedback: AttachmentFeedback
var _no_parts: Label
var _transform_buttons: Array[Button] = []
var projects: ProjectPanel
var projects_button: Button
var _wire_toast: KitToast
## Optional public robot library (ADR 0046); offline unless configured.
var library: SupabaseLibrary
## The library robot the open work was copied from, for remix lineage.
var _library_parent: Dictionary = {}
## Workspace key of the last run that ended without an error; sharing requires a match.
var _clean_run_key: String = ""
var _run_key: String = ""
var _run_failed: bool = false
var _run_entered_msec: int = 0
var _run_thumbnail: Image
var _capturing: bool = false
var project_title: String = "My robot"
var blocks: BlockProgramPanel
var wiring_panel: WiringPanel
## Lab examples and saved builds made before batteries existed keep running unpowered.
var _power_free_preset: bool = false
var _power_on: bool = true
## A power problem is on screen; rewiring clears it instead of waiting for the next Run.
var _power_notice: bool = false
var examples_menu: MenuButton
var _parts_scroll: ScrollContainer
var _part_population: VBoxContainer
var _clean_workspace: String = ""
var _pending_starter: Callable
var _replace_dialog: KitConfirm
## Set by the app router before entering the tree: {"mode": "stage"|"lab", ...}.
## Empty keeps the full legacy workshop that tests and older entry points use.
var session: Dictionary = {}
var _used_solution: bool = false
var _stage_replace_dialog: KitConfirm
var _stage_reset_dialog: KitConfirm
var stage_hud: StageHud
var coach: StageCoach
var highlight: GuideHighlight
var _coach_steps: Array[Dictionary] = []
var _coach_answer: ConnectionGraph
var _coach_required: Array = []
var _coach_index: int = -1
var _coach_browse: int = -1
var _coach_skipped: Dictionary = {}
var _coach_tabs_seen: Dictionary = {}
var _coach_runs: int = 0
var _coach_attempt_arg: Variant
var _coach_wire_pair: Dictionary = {}
var _coach_source_confirmed: bool = false
var _coach_pin_confirmed: bool = false
var _coach_target_shown: Control
var _workbench_environment: Environment
var _auto_frame: bool = true
var _framing_dirty: bool = true
var _framing_area: Rect2
var goal_display: StageGoalDisplay
var _guide_phase: int = -1
## The checklist opens a panel once; afterwards panels change only when the learner asks.
var _overview: KitStageOverview
var _coach_hold_until: int = 0
var _coach_held_index: int = -1
var _notified_phases: Array[int] = []
var _framing_viewport: Vector2 = Vector2.ZERO
var _panels_before_run: Array[bool] = []
## Scene-only view: every panel hidden so the robot can simply be watched.
var _cinema: bool = false
var _cinema_button: Button
var _panels_before_cinema: Array[bool] = []
var _guide_dirty: bool = true
var _scene_ui: bool = false
var _guide_draft: String = ""
var _guide_source: String = ""
var _help_menu: MenuButton
var exit_button: Button
var _level: StageLevel
var _mission_trial: int = 0
var _mission_trials: Array[Dictionary] = []
var _exit_dialog: KitConfirm
var _starter_section: Array[Control] = []
var app_controller: AppController
var agent_loop: AgentCameraLoop
var agent_panel: AgentTracePanel
var agent_bridge: AgentDesktopBridge
var agent_goal_inbox: AgentGoalInbox


func _build_agent_tools() -> void:
	app_controller = AppController.new()
	app_controller.app = self
	agent_loop = AgentCameraLoop.new()
	agent_loop.app = self
	agent_loop.controller = app_controller
	add_child(agent_loop)
	agent_panel = AgentTracePanel.new()
	agent_panel.name = "AI"
	program_tabs.add_child(agent_panel)
	agent_panel.enable_requested.connect(_enable_agent)
	agent_panel.observe_requested.connect(func() -> void: _show_agent_result("observe", agent_loop.observe()))
	agent_panel.step_requested.connect(func(ticks: int) -> void:
		_show_agent_result("drive_step", agent_loop.drive_step({"episode_id": agent_loop.episode_id, "frame_id": agent_loop.frame_id, "revision": agent_loop.metadata.get("revision", -1), "control_generation": agent_loop.control_generation, "ticks": ticks, "action": "forward"})))
	agent_panel.stop_requested.connect(_on_stop_pressed)
	agent_loop.state_changed.connect(_agent_panel_state)
	agent_loop.frame_ready.connect(func(bytes: PackedByteArray, meta: Dictionary) -> void:
		var panel_meta: Dictionary = meta.duplicate()
		panel_meta.tick = meta.physics_tick
		agent_panel.set_frame(bytes, panel_meta))
	agent_loop.event_recorded.connect(agent_panel.append_event)
	assembly.graph_changed.connect(func() -> void: _agent_panel_state(agent_loop.describe()))
	_agent_panel_state(agent_loop.describe())
	agent_bridge = AgentDesktopBridge.new()
	agent_bridge.loop = agent_loop
	agent_goal_inbox = AgentGoalInbox.new()
	agent_goal_inbox.loop = agent_loop
	add_child(agent_goal_inbox)
	agent_goal_inbox.status_changed.connect(agent_panel.set_goal_status)
	agent_panel.goal_requested.connect(_on_agent_goal_requested)
	agent_bridge.goal_inbox = agent_goal_inbox
	add_child(agent_bridge)
	if "--ssok-agent-bridge" in OS.get_cmdline_user_args():
		var error: Error = agent_bridge.start()
		if error != OK:
			push_error("Agent desktop bridge unavailable: %d" % error)
	_agent_panel_state(agent_loop.describe())


func _agent_panel_state(snapshot: Dictionary) -> void:
	var panel_state: Dictionary = snapshot.duplicate()
	if not snapshot.get("can_step", false):
		panel_state.frame_id = -1
	agent_panel.set_state(panel_state)


func _enable_agent() -> void:
	runtime.stop()
	control_source.select(CONTROL_CODE)
	_apply_control_source()
	if not mode_button.button_pressed:
		mode_button.button_pressed = true
	_show_agent_result("enable", agent_loop.begin())


func _on_agent_goal_requested(goal: String) -> void:
	if not agent_goal_inbox.connected() or agent_goal_inbox.busy() or (agent_loop.enabled and agent_loop.state not in ["ready", "stopped", "fault"]):
		agent_panel.set_goal_status(agent_goal_inbox.connected(), agent_goal_inbox.busy(), "Goal run failed. Check the recent events.")
		return
	_enable_agent()
	var result: Dictionary = agent_goal_inbox.submit(goal)
	_show_agent_result("goal", result)
	if result.has("error"):
		agent_loop.cancel("invalid_goal")
		agent_panel.set_goal_status(agent_goal_inbox.connected(), false, "Goal run failed. Check the recent events.")


func _show_agent_result(tool: String, result: Dictionary) -> void:
	if result.has("error"):
		agent_panel.append_event({"tool": tool, "args": {}, "result": result})


func _cancel_agent(reason: String) -> void:
	if agent_loop != null and agent_loop.enabled:
		agent_loop.cancel(reason)


func _ready() -> void:
	var camera := $Camera3D as Camera3D
	camera.look_at_from_position(Vector3(0.2, 0.18, 0.26), Vector3(0.05, 0.09, 0))
	camera.fov = 45.0
	navigation = BlenderCamera.new(camera)
	add_child(navigation)
	navigation.user_navigated.connect(func() -> void: _auto_frame = false)
	_dress_scene()

	assembly = AssemblyMode.new()
	add_child(assembly)
	navigation.bounds_provider = _selection_bounds
	navigation.scene_bounds_provider = _scene_bounds
	assembly.status_changed.connect(_set_status)
	assembly.placement_status_changed.connect(func(message: String, arguments: Array, translated_arguments: Array[int]) -> void:
		_set_status(message, false, arguments, translated_arguments))
	assembly.navigation = navigation
	_port_indicators = PortIndicators.new()
	_port_indicators.placement_source = assembly
	add_child(_port_indicators)
	_port_wire = PortWireController.new(assembly, camera)
	_port_wire.port_wire_rejected.connect(func(reason: String) -> void:
		_set_status(reason, true)
		if _wire_toast != null:
			_wire_toast.show_message(tr(reason)))
	_port_wire.port_wire_started.connect(func(_endpoint: Dictionary) -> void: _refresh_wire_visuals())
	_port_wire.port_hovered.connect(func(_endpoint: Dictionary) -> void: _refresh_wire_visuals())
	_port_wire.port_wire_connected.connect(func(_first: Dictionary, _second: Dictionary) -> void:
		if stage_hud != null:
			stage_hud.show_problem(""))
	add_child(_port_wire)
	wire_visuals = WireVisuals.new()
	wire_visuals.name = "WireVisuals"
	add_child(wire_visuals)
	assembly.graph_changed.connect(func() -> void:
		_colorize(assembly)
		_refresh_port_indicators())
	assembly.selection_changed.connect(func(_part: PartNode) -> void: _refresh_port_indicators())
	assembly.placement_changed.connect(func() -> void:
		_refresh_port_indicators()
		_refresh_workspace())

	run_mode = RunMode.new()
	add_child(run_mode)

	runtime = MiniRuntime.new()
	runtime.hardware = run_mode
	runtime.line_started.connect(func(n: int) -> void:
		_set_status("running line %d", false, [n])
		if is_instance_valid(code_edit):
			if _highlighted_line >= 0 and _highlighted_line < code_edit.get_line_count():
				code_edit.set_line_background_color(_highlighted_line, Color.TRANSPARENT)
			_highlighted_line = n - 1
			if n > 0 and n <= code_edit.get_line_count():
				code_edit.set_line_background_color(n - 1, Color(0.18, 0.3, 0.4, 0.6))
			if is_instance_valid(blocks):
				blocks.highlight_line(n))
	runtime.finished.connect(func() -> void:
		_on_clean_run_finished()
		if stages != null and stages.evaluator.success:
			_set_status("Challenge cleared. Change your build and try another solution.")
		elif stages != null and stages.evaluator.status in ["not_met", "cancelled", "indeterminate"]:
			stages._show_result()
		else:
			_set_status("finished")
		if stage_hud != null:
			_schedule_program_end_check())
	runtime.failed.connect(func(n: int, msg: String) -> void:
		_run_failed = true
		_show_code_failure(n, msg, int(runtime.last_failure.get("column", 1)))
		if is_instance_valid(stages):
			stages.on_program_error())
	runtime.stopped.connect(func() -> void:
		# Stopping a program that ran cleanly for a while still counts as a run.
		if mode_button.button_pressed and not _run_failed and Time.get_ticks_msec() - _run_entered_msec >= 1000:
			_clean_run_key = _run_key)
	add_child(runtime)
	manual_controller = ManualController.new()
	add_child(manual_controller)
	motion_program = BipedMotion.new()
	add_child(motion_program)
	manual_controller.movement_changed.connect(func(throttle: float, turn: float) -> void: motion_program.set_move_input(Vector2(turn, throttle)))
	manual_controller.state_changed.connect(_refresh_manual_status)
	manual_controller.sprint_changed.connect(func(pressed: bool) -> void:
		if motion_program is HumanoidMotion:
			motion_program.set_sprint_requested(pressed)
		elif motion_program is QuadrupedGait:
			motion_program.set_gait(QuadrupedGait.Gait.TROT if pressed else QuadrupedGait.Gait.CRAWL))
	manual_controller.interaction_requested.connect(func() -> void:
		if motion_program is HumanoidMotion:
			motion_program.interact())

	SsokTheme.configure(Preferences.dark_appearance(), Preferences.values.text_scale, Preferences.values.code_scale)
	_build_ui()
	_build_agent_tools()
	add_child(preload("res://src/ui/web_clipboard.gd").new())
	add_child(preload("res://src/ui/browser_evidence.gd").new())
	_build_palette()
	_build_help_hud()
	navigation.framing_rect_provider = _camera_framing_rect
	get_viewport().size_changed.connect(_adapt_layout)
	Preferences.changed.connect(_apply_preferences)
	_adapt_layout()
	_refresh_control_ui()
	_set_status("Drag a part onto a hole to attach it")
	get_viewport().gui_release_focus()
	_apply_session()
	if session.get("mode", "") in ["stage", "lab"]:
		_setup_scene_ui()
	_clean_workspace = _workspace_key()
	# A share link (?r=CODE) opens the library on that robot and asks before loading it.
	var shared_code: String = str(session.get("library_code", ""))
	if not shared_code.is_empty():
		_open_projects.call_deferred(-1, shared_code)


func _process(_delta: float) -> void:
	_update_selection_tools()
	# A tray button owns GUI input until release; placement still follows the pointer.
	if assembly.placement_active and not navigation.is_navigating():
		_update_placement_ray()
	elif assembly.transform_active:
		_refresh_port_indicators()
	_refresh_manual_status()
	_follow_running_robot()
	if _scene_ui and _guide_source != code_edit.text:
		_guide_source = code_edit.text
		_guide_dirty = true
	if _scene_ui and blocks != null:
		var draft: String = JSON.stringify(blocks.instructions)
		if draft != _guide_draft:
			_guide_draft = draft
			_guide_dirty = true
	if _scene_ui and _guide_dirty:
		_refresh_guide()
	# The camera is framed on load and on window resize, never because a part or panel moved.
	if _scene_ui and _auto_frame and not run_mode.is_built():
		if _framing_dirty or get_viewport().get_visible_rect().size != _framing_viewport:
			_frame_workshop()
		elif _camera_framing_rect() != _framing_area:
			_framing_area = _camera_framing_rect()
			if _interest_hidden():
				_frame_workshop()
	if goal_display != null:
		var observed: Array[Dictionary] = []
		if run_mode.is_built():
			observed = stages.evaluator.measurements
		goal_display.show_samples(observed, stages.evaluator.status if run_mode.is_built() else "idle")
	if stage_hud != null and run_mode.is_built() and not stages.evaluator.measurements.is_empty():
		stage_hud.show_measurement(stages.evaluator.measurements[0].value)


func _follow_running_robot() -> void:
	if _scene_ui and not _auto_frame:
		return
	if not run_mode.is_built() or not motion_program.is_supported():
		_follow_body = null
		return
	var body_part: int = int(motion_program.get("body_part"))
	if body_part < 0 or body_part >= run_mode.bodies.size():
		return
	var body: RigidBody3D = run_mode.bodies[body_part]
	if not is_instance_valid(_follow_body) or _follow_body != body:
		_follow_body = body
		_follow_position = body.global_position
		return
	var moved: Vector3 = body.global_position - _follow_position
	_follow_position = body.global_position
	moved.y = 0.0
	if not moved.is_finite():
		return
	_follow_offset += moved
	navigation.track_displacement(moved)


func _selection_bounds() -> AABB:
	if mode_button != null and mode_button.button_pressed:
		return _scene_bounds()
	var bounds: AABB = assembly.get_selection_bounds()
	return assembly.get_scene_bounds() if bounds.size.is_zero_approx() else bounds


func _scene_bounds() -> AABB:
	if run_mode == null or not run_mode.is_built():
		return assembly.get_scene_bounds()
	var bounds: AABB = AABB()
	var first: bool = true
	for body: RigidBody3D in run_mode.bodies:
		for child: Node in body.get_children():
			if child is MeshInstance3D:
				var visual: MeshInstance3D = child as MeshInstance3D
				var part_bounds: AABB = visual.global_transform * visual.mesh.get_aabb()
				bounds = part_bounds if first else bounds.merge(part_bounds)
				first = false
	return bounds


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.theme = SsokTheme.build()
	layer.add_child(_ui_root)
	var top := PanelContainer.new()
	top.name = "WorkspaceHeader"
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 12
	top.offset_right = -12
	top.offset_top = 12
	top.offset_bottom = 74
	_ui_root.add_child(top)
	var bar := HBoxContainer.new()
	top.add_child(bar)
	var brand := Label.new()
	brand.text = "ssok"
	brand.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	brand.theme_type_variation = &"BrandDisplay"
	brand.custom_minimum_size.x = 94
	bar.add_child(brand)
	exit_button = SsokTheme.button("Menu", "arrow-left")
	exit_button.name = "ExitButton"
	exit_button.visible = false
	exit_button.clip_text = false
	exit_button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	exit_button.pressed.connect(_request_exit)
	bar.add_child(exit_button)
	projects_button = Kit.button("Robot library", "library-big")
	projects_button.pressed.connect(_open_projects)
	bar.add_child(projects_button)
	_workspace_state = Label.new()
	_workspace_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workspace_state.theme_type_variation = &"SectionLabel"
	bar.add_child(_workspace_state)
	mode_button = SsokTheme.button("Run", "play")
	mode_button.toggle_mode = true
	mode_button.toggled.connect(_on_mode_toggled)
	bar.add_child(mode_button)
	stop_button = SsokTheme.button("Stop", "square")
	stop_button.tooltip_text = "Stop input / code"
	stop_button.pressed.connect(_on_stop_pressed)
	bar.add_child(stop_button)
	motion_lab_button = SsokTheme.button("AI motion lab", "flask-conical")
	motion_lab_button.pressed.connect(_open_motion_lab)
	bar.add_child(motion_lab_button)
	tutorial_button = SsokTheme.button("", "book-open")
	tutorial_button.name = "TutorialButton"
	tutorial_button.custom_minimum_size.x = 36
	tutorial_button.tooltip_text = "Tutorial"
	tutorial_button.focus_mode = Control.FOCUS_ALL
	tutorial_button.pressed.connect(_open_tutorial)
	bar.add_child(tutorial_button)
	language_picker = OptionButton.new()
	language_picker.name = "LanguagePicker"
	language_picker.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	language_picker.focus_mode = Control.FOCUS_ALL
	for language_name: String in SsokLocale.NAMES:
		language_picker.add_item(language_name)
	language_picker.select(SsokLocale.LOCALES.find(SsokLocale.normalize(TranslationServer.get_locale())))
	language_picker.tooltip_text = tr("Language")
	language_picker.item_selected.connect(_on_language_selected)
	bar.add_child(language_picker)
	settings_button = SsokTheme.button("", "cog")
	settings_button.name = "SettingsButton"
	settings_button.custom_minimum_size.x = 36
	settings_button.tooltip_text = "Settings"
	settings_button.pressed.connect(_open_settings)
	bar.add_child(settings_button)

	_side_panel = PanelContainer.new()
	_side_panel.name = "ProgramPanel"
	_side_panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_side_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_side_panel.offset_left = -364
	_side_panel.offset_top = 86
	_side_panel.offset_right = -12
	_side_panel.offset_bottom = -58
	_ui_root.add_child(_side_panel)
	var box := VBoxContainer.new()
	_side_panel.add_child(box)
	var title := Label.new()
	title.name = "ProgramTitle"
	title.text = "Robot program"
	title.theme_type_variation = &"TypeSection"
	box.add_child(title)
	control_source = OptionButton.new()
	control_source.fit_to_longest_item = false
	control_source.clip_text = true
	control_source.add_item("Control: WASD / gamepad movement", CONTROL_MANUAL)
	control_source.add_item("Control: Learner code", CONTROL_CODE)
	control_source.focus_mode = Control.FOCUS_ALL
	control_source.item_selected.connect(_on_control_source_selected)
	box.add_child(control_source)

	program_tabs = TabContainer.new()
	program_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(program_tabs)
	var code_box := VBoxContainer.new()
	code_box.name = "Code"
	program_tabs.add_child(code_box)
	var caption := Label.new()
	caption.text = "Code"
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.theme_type_variation = &"TypeSection"
	code_box.add_child(caption)
	code_edit = CodeEdit.new()
	code_edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	code_edit.tooltip_text = "Esc leaves the code editor. Tab moves between controls."
	code_edit.gutters_draw_line_numbers = true
	code_edit.highlight_current_line = true
	code_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	code_edit.custom_minimum_size.y = 100
	code_edit.syntax_highlighter = SsokTheme.code_highlighter()
	code_box.add_child(code_edit)
	var controls_scroll := ScrollContainer.new()
	controls_scroll.follow_focus = true
	controls_scroll.name = "Controls"
	controls_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	program_tabs.add_child(controls_scroll)
	var controls := VBoxContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_scroll.add_child(controls)
	var controls_title := Label.new()
	controls_title.text = "Move your robot"
	controls_title.theme_type_variation = &"TypeSection"
	controls.add_child(controls_title)
	_manual_start = SsokTheme.button("Drive with keyboard", "gamepad-2")
	_manual_start.visible = session.get("mode", "") == "lab"
	_manual_start.pressed.connect(func() -> void:
		control_source.select(CONTROL_MANUAL)
		_on_control_source_selected(CONTROL_MANUAL)
		if not mode_button.button_pressed:
			mode_button.button_pressed = true
		get_viewport().gui_release_focus())
	controls.add_child(_manual_start)
	_manual_status = Label.new()
	_manual_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(_manual_status)
	var instructions := Label.new()
	_movement_instructions = instructions
	instructions.text = "W / S   Forward / backward\nA / D   Turn left / right\nSpace   Brake\nEsc   Stop input"
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(instructions)
	var note := Label.new()
	note.text = "Choose WASD control, then enable Run mode. Click the 3D view before using the keyboard."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.theme_type_variation = &"SectionLabel"
	controls.add_child(note)
	blocks = BlockProgramPanel.new()
	blocks.dialog_host = _ui_root
	blocks.name = "Blocks"
	blocks.stage_mode = session.get("mode", "") == "stage"
	program_tabs.add_child(blocks)
	blocks.source_requested.connect(func() -> void: blocks.read_source(code_edit.text))
	blocks.apply_source = _apply_blocks
	blocks.read_editor = func() -> String: return code_edit.text
	blocks.auto_apply_allowed = func() -> bool:
		return blocks.is_visible_in_tree() and not mode_button.button_pressed and not runtime.is_running()
	code_edit.text_changed.connect(blocks.update_conflict)
	blocks.visibility_changed.connect(func() -> void:
		if blocks.is_visible_in_tree() and blocks.has_draft():
			blocks._changed())
	blocks.read_source(code_edit.text)
	wiring_panel = WiringPanel.new()
	wiring_panel.name = "Wiring"
	wiring_panel.assembly = assembly
	wiring_panel.can_edit = func() -> bool: return not mode_button.button_pressed
	wiring_panel.power_toggled.connect(_on_power_toggled)
	wiring_panel.power_tier = _power_tier
	wiring_panel.recommend = _recommended_wires
	program_tabs.add_child(wiring_panel)
	_wire_toast = KitToast.create()
	_ui_root.add_child(_wire_toast)
	wiring_panel.focus_changed.connect(func(_endpoints: Array[Dictionary]) -> void: _refresh_wire_visuals())
	wiring_panel.xray_toggled.connect(func(_on: bool) -> void: _refresh_wire_visuals())
	wiring_panel.visibility_changed.connect(_refresh_wire_visuals)
	program_tabs.tab_changed.connect(func(_tab: int) -> void: _refresh_wire_visuals())
	stages = StagePanel.new()
	stages.name = "Stages"
	stages.assembly = assembly
	stages.run_mode = run_mode
	stages.attempt_terminated.connect(func() -> void: runtime.stop())
	stages.source = func() -> String: return code_edit.text
	stages.pending_blocks = blocks.has_draft
	stages.outcome_changed.connect(func(message: String) -> void: _set_status(message))
	stages.context_provider = func() -> Dictionary:
		var context: Dictionary = StageDefinition.runtime_context(run_mode, assembly.graph, stages._resource_identity)
		context.environment_walls = _level.wall_bounds() if _level != null else []
		context.board = blocks.profile.id
		context.board_api = blocks.profile.api.duplicate(true)
		context.pin_constants = blocks.profile.pin_constants.duplicate(true)
		context.sleep_unit_seconds = blocks.profile.sleep_unit_seconds
		return context
	stages.stage_requested.connect(func(stage: Dictionary) -> void:
		_request_starter(func() -> void:
			_load_preset(ProjectStore.graph_from(stage.scene), stage.scene.source, "Challenge loaded. Build your own solution.")
			stages.load_goal(stage)))
	stages.lab_requested.connect(_ensure_assembly_mode)
	program_tabs.add_child(stages)
	program_tabs.current_tab = 2
	run_button = SsokTheme.button("Run", "play")
	run_button.theme_type_variation = &"PrimaryButton"
	run_button.pressed.connect(_on_run_button_pressed)
	box.add_child(run_button)
	motion_lab = MotionLabPanel.new()
	motion_lab.configure(_motion_snapshot, _motion_policy, _motion_editing, _apply_motion_policy)
	_ui_root.add_child(motion_lab)
	motion_lab.panel_closed.connect(_close_motion_lab)
	pickup_lab = PickupLabPanel.new()
	pickup_lab.configure(_motion_snapshot, _motion_editing, _apply_pickup_policy)
	_ui_root.add_child(pickup_lab)
	pickup_lab.panel_closed.connect(_close_motion_lab)
	tutorial = TutorialPanel.new()
	_ui_root.add_child(tutorial)
	tutorial.panel_closed.connect(_close_tutorial)
	settings = SettingsPanel.new()
	_ui_root.add_child(settings)
	settings.panel_closed.connect(_close_settings)
	projects = ProjectPanel.new()
	projects.configure(_project_document, _prepare_project_document)
	projects.can_copy_directly = func() -> bool: return _workspace_key() == _clean_workspace
	projects.copy_to_lab = session.get("mode") == "stage"
	projects.prepare_library_copy = _save_stage_workspace
	_ui_root.add_child(projects)
	projects.panel_closed.connect(_close_projects)
	projects.project_loaded.connect(_load_project)
	projects.library_copy_opened.connect(func(record: Dictionary, origin: Dictionary) -> void:
		library_lab_requested.emit(record, origin))
	library = SupabaseLibrary.new()
	library.name = "RobotLibrary"
	add_child(library)
	projects.configure_library(library, _share_state)
	projects.project_origin.connect(func(origin: Dictionary) -> void: _library_parent = origin)
	projects.recapture_requested.connect(_recapture_thumbnail)
	projects.project_saved.connect(func(record: Dictionary) -> void:
		project_title = record.title
		_clean_workspace = _workspace_key())
	assembly.graph_changed.connect(motion_lab.refresh_apply_state)
	assembly.graph_changed.connect(_on_motion_graph_changed)
	assembly.graph_changed.connect(_refresh_workspace)
	assembly.selection_changed.connect(func(_part: PartNode) -> void: _refresh_workspace())
	assembly.transform_active_changed.connect(func(_active: bool) -> void: _refresh_workspace())

	var footer := PanelContainer.new()
	footer.name = "WorkspaceFooter"
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 12
	footer.offset_right = -12
	footer.offset_top = -46
	footer.offset_bottom = -8
	_ui_root.add_child(footer)
	status = Label.new()
	status.theme_type_variation = &"TypeCaption"
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(status)
	_delete_dialog = KitConfirm.create_confirmation("Delete selected part?", "Remove the part and its connections? Ctrl+Z restores them.")
	_delete_dialog.confirmed.connect(_on_delete_pressed)
	_ui_root.add_child(_delete_dialog)
	_replace_dialog = KitConfirm.create_confirmation("Keep your changes?", "This example will replace your assembly and code. Save a snapshot to keep your changes.", "Replace without saving")
	var save_and_switch: KitButton = Kit.button("Save and switch")
	_replace_dialog.actions.add_child(save_and_switch)
	_replace_dialog.confirmed.connect(_replace_with_starter)
	save_and_switch.pressed.connect(func() -> void:
		var record: Dictionary = _prepare_project_document()
		if record.has("error"):
			_set_status(record.error, true)
			return
		var result: Dictionary = ProjectStore.save(record)
		if result.has("error"):
			_set_status(result.error, true)
			return
		_replace_dialog.close()
		_replace_with_starter())
	_ui_root.add_child(_replace_dialog)
	_exit_dialog = KitConfirm.create_confirmation("Leave this screen?", "Your build and code here are not saved. Save a project first to keep them.", "Leave without saving")
	_exit_dialog.confirmed.connect(func() -> void: exit_requested.emit())
	_ui_root.add_child(_exit_dialog)


func _build_help_hud() -> void:
	var tools_panel := PanelContainer.new()
	tools_panel.name = "ViewportTools"
	tools_panel.position = Vector2(260, 86)
	_ui_root.add_child(tools_panel)
	var tools := HBoxContainer.new()
	tools_panel.add_child(tools)
	for command: Array in [["Move", "move", &"translate"], ["Rotate", "rotate-3d", &"rotate"]]:
		var button := SsokTheme.button("", command[1])
		button.custom_minimum_size.x = 36
		button.tooltip_text = command[0]
		button.pressed.connect(_begin_toolbar_transform.bind(command[2]))
		_transform_buttons.append(button)
		tools.add_child(button)
	_camera_pad = CameraPad.new(navigation)
	_camera_pad.area_provider = _viewport_hud_area
	_ui_root.add_child(_camera_pad)
	_placement_toolbar = PlacementToolbar.new(assembly, _camera_pad)
	_placement_toolbar.area_provider = _viewport_hud_area
	_ui_root.add_child(_placement_toolbar)
	_attachment_feedback = AttachmentFeedback.new(assembly, _attachment_hud_area)
	_ui_root.add_child(_attachment_feedback)
	var help := SsokTheme.button("", "gamepad-2")
	help.custom_minimum_size.x = 36
	help.tooltip_text = "Controls"
	help.toggle_mode = true
	help.toggled.connect(func(show: bool) -> void: _help_panel.visible = show)
	tools.add_child(help)
	_help_panel = PanelContainer.new()
	_help_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_help_panel.offset_left = 260
	_help_panel.offset_right = -376
	_help_panel.offset_bottom = -70
	_help_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help_panel.visible = false
	_ui_root.add_child(_help_panel)
	_help_label = Label.new()
	_help_label.theme_type_variation = &"TypeCaption"
	_help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_panel.add_child(_help_label)

	_empty_panel = PanelContainer.new()
	_empty_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_empty_panel.size = Vector2(400, 200)
	_ui_root.add_child(_empty_panel)
	var box := VBoxContainer.new()
	Kit.spacing(box, SsokTokens.S4)
	_empty_panel.add_child(box)
	var title := Label.new()
	title.text = "Start with SSOK Arm"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.theme_type_variation = &"TypeTitle"
	box.add_child(title)
	var detail := Label.new()
	detail.text = "Load a robot to inspect its parts, wiring and code."
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(detail)
	var start := SsokTheme.button("Load SSOK Arm", "box")
	start.theme_type_variation = &"PrimaryButton"
	start.pressed.connect(func() -> void: _load_example_id(0))
	box.add_child(start)
	_refresh_workspace()
	_empty_panel.minimum_size_changed.connect(_adapt_layout.call_deferred)


func _build_palette() -> void:
	var panel := PanelContainer.new()
	panel.name = "PartsLibrary"
	_parts_panel = panel
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 12
	panel.offset_top = 86
	panel.offset_right = 304
	panel.offset_bottom = -58
	_ui_root.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "Parts"
	title.theme_type_variation = &"TypeSection"
	box.add_child(title)
	var placement_hint := Label.new()
	placement_hint.name = "PlacementHint"
	placement_hint.text = "Drag a part onto a hole to attach it"
	placement_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	placement_hint.theme_type_variation = &"TypeCaption"
	part_search = LineEdit.new()
	part_search.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	part_search.placeholder_text = tr("Search parts...")
	part_search.clear_button_enabled = true
	part_search.right_icon = SsokTheme.icon("search")
	part_search.text_changed.connect(func(_query: String) -> void: _filter_parts())
	box.add_child(part_search)
	part_category = OptionButton.new()
	for category: String in PartTray.TABS:
		part_category.add_item(category)
	part_category.focus_mode = Control.FOCUS_ALL
	part_category.item_selected.connect(func(_index: int) -> void: _filter_parts())
	box.add_child(part_category)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	_parts_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var parts_box := VBoxContainer.new()
	parts_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.spacing(parts_box, SsokTokens.S1)
	scroll.add_child(parts_box)
	# Keep guidance at the top of the tray list without reducing its compact viewport.
	parts_box.add_child(placement_hint)
	_part_population = parts_box
	# Hidden definitions used to stay loaded through their palette buttons. Keep those
	# references so legacy snapshot validation does not reload their meshes every frame.
	_part_catalog = _load_part_defs()
	for definition: PartDef in PartTray.definitions(_part_catalog):
		var category: int = _part_category(definition)
		var icon_name: String = ["box", "box", "cog", "cpu", "box", "box", "box"][category]
		if not _tray_sections.has(category):
			var header := Label.new()
			header.text = PartTray.TABS[category]
			header.theme_type_variation = &"SectionLabel"
			parts_box.add_child(header)
			var flow := GridContainer.new()
			flow.columns = 2
			Kit.spacing(flow, SsokTokens.S2, SsokTokens.S2)
			parts_box.add_child(flow)
			_tray_sections[category] = [header, flow]
		var button: KitPartTile = KitPartTile.for_part(definition, icon_name)
		var show_hover: Callable = func() -> void: part_card.show_part(definition)
		var show_focus: Callable = func() -> void: part_card.show_part(definition)
		button.mouse_entered.connect(show_hover)
		button.focus_entered.connect(show_focus)
		button.set_meta("show_part_hover", show_hover)
		button.set_meta("show_part_focus", show_focus)
		button.set_meta("part_definition", definition)
		button.set_meta("category", category)
		button.button_down.connect(_begin_palette_drag.bind(definition))
		(_tray_sections[category][1] as Control).add_child(button)
		part_buttons.append(button)
	_no_parts = Label.new()
	_no_parts.text = "No matching parts"
	_no_parts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_no_parts.visible = false
	parts_box.add_child(_no_parts)
	var starter_separator := HSeparator.new()
	box.add_child(starter_separator)
	var examples := Label.new()
	examples.text = "STARTER ROBOTS"
	examples.theme_type_variation = &"SectionLabel"
	box.add_child(examples)
	_starter_section = [starter_separator, examples]
	examples_menu = MenuButton.new()
	examples_menu.text = "Load an example"
	examples_menu.focus_mode = Control.FOCUS_ALL
	examples_menu.custom_minimum_size.y = 36
	for robot: Dictionary in RobotLineup.ROBOTS:
		examples_menu.get_popup().add_item(robot.title)
	examples_menu.get_popup().id_pressed.connect(_load_example_id)
	box.add_child(examples_menu)
	part_card = PartCard.new()
	part_card.name = "PartCard"
	box.add_child(part_card)
	delete_button = SsokTheme.button("Delete selected", "trash")
	delete_button.theme_type_variation = &"QuietButton"
	delete_button.pressed.connect(_on_delete_pressed)
	box.add_child(delete_button)


func _load_example_id(index: int) -> void:
	if index >= 0 and index < RobotLineup.ROBOTS.size():
		var id: String = RobotLineup.ROBOTS[index].id
		_request_starter(_load_lineup.bind(id))


func _load_lineup(id: String) -> void:
	var preset: Dictionary = RobotLineup.build(id)
	if not preset.is_empty():
		_load_preset(preset.graph, preset.code, "Example loaded.")


func _add_research_robots(experiments: PopupMenu) -> void:
	var research := PopupMenu.new()
	research.name = "ResearchRobots"
	var titles: Array[String] = ["Biped", "Learned biped", "Humanoid", "Construction-kit humanoid", "Kit bridge"]
	var actions: Array[Callable] = [_on_biped_pressed, _on_learned_biped_pressed, _on_humanoid_pressed,
		_on_modular_pressed, _on_kit_bridge_pressed]
	for title: String in titles:
		research.add_item(title)
	research.id_pressed.connect(func(index: int) -> void: _request_starter(actions[index]))
	experiments.add_submenu_node_item("Research robots", research)


func _workspace_key() -> String:
	var draft: String = JSON.stringify(blocks.instructions, "", true, true) if blocks != null and blocks.has_draft() else ""
	return (JSON.stringify(MotionSnapshot.encode(assembly.graph), "", true, true) + "\n" + code_edit.text + "\n" + draft).sha256_text()


func _request_starter(action: Callable) -> void:
	if projects.visible or tutorial.visible or motion_lab.visible or pickup_lab.visible:
		return
	_pending_starter = action
	if _workspace_key() != _clean_workspace:
		runtime.stop()
		manual_controller.set_enabled(false)
		motion_program.set_enabled(false)
		_replace_dialog.ask()
	else:
		_replace_with_starter()


func _replace_with_starter() -> void:
	if _pending_starter.is_valid():
		var action: Callable = _pending_starter
		_pending_starter = Callable()
		action.call()


func _adapt_layout() -> void:
	if examples_menu == null:
		return
	if _scene_ui:
		_layout_scene_ui()
		return
	var header: Control = _ui_root.get_node("WorkspaceHeader")
	header.offset_bottom = 12.0 + maxf(62.0, 36.0 * SsokTheme.ui_scale + 24.0)
	var compact_header: bool = get_viewport().get_visible_rect().size.x < 1200.0 or SsokTheme.ui_scale >= 1.5
	projects_button.text = "" if compact_header else "Robot library"
	mode_button.text = "" if compact_header else "Run"
	stop_button.text = "" if compact_header else "Stop"
	motion_lab_button.text = "" if compact_header else "AI motion lab"
	_workspace_state.visible = not compact_header
	for button: Button in [projects_button, mode_button, stop_button, motion_lab_button]:
		button.custom_minimum_size.x = 36
		button.clip_text = compact_header
	var library: Control = _parts_panel
	var footer: Control = _ui_root.get_node("WorkspaceFooter")
	footer.offset_top = -8.0 - maxf(38.0, footer.get_combined_minimum_size().y)
	# Stage sessions hide the header and footer so panels reach the window edges.
	library.offset_bottom = footer.offset_top - 12.0 if footer.visible else -12.0
	_side_panel.offset_bottom = library.offset_bottom
	library.offset_top = header.get_global_rect().end.y + 12.0 if header.visible else 12.0
	_side_panel.offset_top = library.offset_top
	var tools: Control = _ui_root.get_node("ViewportTools")
	tools.position = Vector2(_left_edge() + 12.0, library.offset_top)
	_empty_panel.visible = _show_empty_card()
	if _empty_panel.visible:
		var available_left: float = _left_edge() + 12.0
		var available_width: float = _side_panel.get_global_rect().position.x - available_left - 12.0
		var card_width: float = minf(400.0, available_width)
		_empty_panel.size = Vector2(card_width, _empty_panel.get_combined_minimum_size().y)
		_empty_panel.position = Vector2(available_left + (available_width - card_width) * 0.5, tools.get_global_rect().end.y + 16.0)
	examples_menu.visible = session.is_empty()
	if stage_hud != null:
		var area_left: float = _left_edge() + 12.0
		var area_right: float = _side_panel.get_global_rect().position.x - 12.0
		stage_hud.layout(Rect2(area_left, library.offset_top, minf(440.0, area_right - area_left), 0))


func _show_empty_card() -> bool:
	if _empty_panel == null or not session.is_empty() or not assembly.graph.parts.is_empty() or mode_button.button_pressed:
		return false
	var width: float = _side_panel.get_global_rect().position.x - 260.0
	return width >= 500.0 and get_viewport().get_visible_rect().size.y >= 800.0


## Left edge of the 3D area: the parts library when shown, otherwise the window edge.
func _left_edge() -> float:
	var library: Control = _parts_panel
	return library.get_global_rect().end.x if work_drawer == null and library.visible else 0.0


func _workshop_bounds() -> AABB:
	return WorkshopFraming.interest_bounds(assembly.graph, _level, session.get("level", {}).get("kind", session.get("level", {}).get("id", "")))


## True when a panel now covers part of what the learner is working on.
func _interest_hidden() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var bounds: AABB = _workshop_bounds() if session.get("mode", "") == "stage" else assembly.get_scene_bounds()
	if camera == null or assembly.graph.parts.is_empty() and session.get("mode", "") != "stage":
		return false
	var area: Rect2 = _camera_framing_rect()
	if not area.has_area():
		return false
	for index: int in 8:
		var point: Vector3 = bounds.get_endpoint(index)
		if camera.is_position_behind(point) or not area.has_point(camera.unproject_position(point)):
			return true
	return false


func _frame_workshop() -> void:
	navigation.frame_bounds(_workshop_bounds())
	_framing_area = _camera_framing_rect()
	_framing_viewport = get_viewport().get_visible_rect().size
	_framing_dirty = false


func _camera_framing_rect() -> Rect2:
	var program: Rect2 = (work_drawer.panel if work_drawer != null else _side_panel).get_global_rect()
	var tools_panel: Control = _ui_root.get_node("ViewportTools") as Control
	var top: float = tools_panel.get_global_rect().end.y if tools_panel.visible else program.position.y - 12.0
	# Hidden overlays must not shrink the framed area.
	if stage_hud != null and stage_hud.goal_card.visible:
		top = maxf(top, stage_hud.goal_card.get_global_rect().end.y)
	var top_left: Vector2 = Vector2(_left_edge() + 12.0, top + 12.0)
	var bottom_right: Vector2 = Vector2(program.position.x - 12.0 if (work_drawer.visible if work_drawer != null else _side_panel.visible) else get_viewport().get_visible_rect().size.x - 12.0, get_viewport().get_visible_rect().size.y - 24.0)
	return Rect2(top_left, (bottom_right - top_left).max(Vector2.ZERO))


func _part_category(definition: PartDef) -> int:
	return PartTray.category_for(definition.id)


func _filter_parts() -> void:
	if part_search == null:
		return
	if _part_segments != null and _part_segments.current_tab != part_category.selected:
		_part_segments.current_tab = part_category.selected
	var query: String = part_search.text.strip_edges().to_lower()
	var count: int = 0
	for button: Button in part_buttons:
		var definition: PartDef = button.get_meta("part_definition")
		var matches: bool = query.is_empty() or query in definition.display_name.to_lower() or query in tr(definition.display_name).to_lower() or query in definition.resource_path.get_file()
		var category_matches: bool = part_category.selected == 0 or part_category.selected == button.get_meta("category")
		var allowed: Array = session.get("level", {}).get("parts", []) if session.get("mode") == "stage" else []
		var stage_matches: bool = allowed.is_empty() or String(definition.id) in allowed
		button.visible = matches and category_matches and stage_matches
		count += int(button.visible)
	_no_parts.visible = count == 0
	_guide_dirty = true
	# A category with nothing to show hides its heading too.
	for section: Array in _tray_sections.values():
		var any: bool = false
		for tile: Node in (section[1] as Control).get_children():
			any = any or (tile as Control).visible
		(section[0] as Control).visible = any and work_drawer == null
		(section[1] as Control).visible = any


func _refresh_workspace() -> void:
	if _workspace_state == null:
		return
	SsokLocale.bind(_workspace_state, "%d parts / %d connections", [assembly.graph.parts.size(), assembly.graph.links.size()])
	if blocks != null and runtime != null:
		var graph_profile: BoardProfile = BoardProfile.new()
		for entry: Dictionary in assembly.graph.parts:
			if not entry.part_def.board_profile_id.is_empty():
				graph_profile = BoardProfile.for_id(entry.part_def.board_profile_id)
				break
		if graph_profile.id != blocks.profile.id:
			blocks.set_profile(graph_profile)
		runtime.sleep_scale = graph_profile.sleep_unit_seconds
	if _empty_panel != null:
		_empty_panel.visible = _show_empty_card()
	var can_edit: bool = not mode_button.button_pressed and not assembly.transform_active and not assembly.placement_active and assembly.selected_part != null
	if delete_button != null:
		delete_button.disabled = not can_edit
	for button: Button in _transform_buttons:
		button.disabled = not can_edit


func _begin_toolbar_transform(kind: StringName) -> void:
	if not mode_button.button_pressed and not assembly.placement_active and assembly.selected_part != null:
		get_viewport().gui_release_focus()
		assembly.begin_transform(kind)


func _load_part_defs() -> Array[PartDef]:
	var definitions: Array[PartDef] = []
	for directory: String in [PARTS_DIR, HumanoidPreset.CATALOG, "res://assets/modular_humanoid/parts/", "res://assets/construction_kit/parts/", "res://assets/power/parts/", YawBipedPreset.CATALOG]:
		var names: PackedStringArray = ResourceLoader.list_directory(directory)
		names.sort()
		for file_name: String in names:
			if not file_name.ends_with(".tres") or file_name.contains("/"):
				continue
			var definition: PartDef = load(directory.path_join(file_name)) as PartDef
			if definition != null:
				definitions.append(definition)
	return definitions


func _on_palette_pressed(definition: PartDef) -> void:
	_ensure_assembly_mode()
	if assembly.begin_place(definition):
		_update_placement_ray()
		get_viewport().gui_release_focus()


func _begin_palette_drag(definition: PartDef) -> void:
	_on_palette_pressed(definition)
	_palette_drag = assembly.placement_active
	_palette_dragged = false
	_palette_press_position = get_viewport().get_mouse_position()


func _update_placement_ray() -> void:
	var pointer: Vector2 = get_viewport().get_mouse_position()
	for widget: Control in [_placement_toolbar, _camera_pad, _selection_tools]:
		# The placement buttons act on the last hole, not the board behind the HUD.
		if is_instance_valid(widget) and widget.is_visible_in_tree() and widget.get_global_rect().has_point(pointer):
			return
	assembly.update_place_cursor(pointer)


func _viewport_hud_area() -> Rect2:
	return Rect2() if _cinema else _camera_framing_rect()


func _attachment_hud_area() -> Rect2:
	var area: Rect2 = _viewport_hud_area()
	if is_instance_valid(coach) and coach.is_visible_in_tree():
		var guide_top: float = coach.get_global_rect().position.y
		area.size.y = maxf(0.0, minf(area.end.y, guide_top - SsokTokens.S2) - area.position.y)
	return area


func _finish_palette_drag(position: Vector2) -> void:
	_palette_drag = false
	if not assembly.placement_active:
		return
	# A short tray click picks up the part for the next viewport click.
	if not _palette_dragged and position.distance_to(_palette_press_position) <= BlenderCamera.DRAG_THRESHOLD:
		return
	var library: Control = _parts_panel
	if library.visible and library.get_global_rect().has_point(position):
		assembly.cancel_place()
	elif get_viewport().gui_get_hovered_control() == null:
		assembly.update_place_cursor(position)
		assembly.commit_place()


func _refresh_port_indicators() -> void:
	if _port_indicators == null:
		return
	var selected: int = assembly.selected_part.graph_index if is_instance_valid(assembly.selected_part) else -1
	_port_indicators.refresh(assembly.graph, selected, assembly.placement_state(), run_mode != null and run_mode.is_built())
	_refresh_wire_visuals()


func wiring_view_open() -> bool:
	return wiring_panel != null and wiring_panel.is_visible_in_tree() and program_tabs.get_current_tab_control() == wiring_panel


## Cables always show; the frame turns see-through and problem ports light up while
## the learner works on wiring, and power problems also light up once Run reports them.
func _refresh_wire_visuals() -> void:
	if wire_visuals == null or wiring_panel == null or not wiring_panel.is_node_ready():
		return
	var running: bool = run_mode != null and run_mode.is_built()
	var wiring: bool = wiring_view_open()
	assembly.set_structure_xray(wiring and not running and wiring_panel.xray_toggle.button_pressed)
	wire_visuals.focus = wiring_panel.focus if wiring and not running else ([] as Array[Dictionary])
	var problems: Array[Dictionary] = []
	if (wiring or running or _power_notice) and _power_tier() >= 1:
		for problem: Dictionary in PowerNet.evaluate(assembly.graph, _power_on).problems:
			if problem.part >= 0:
				problems.append({"part": problem.part, "port": PowerNet.POWER_IN})
	wire_visuals.problems = problems
	wire_visuals.refresh(assembly.graph)


func _on_delete_pressed() -> void:
	if mode_button.button_pressed or assembly.transform_active or assembly.placement_active:
		_set_status("Return to edit mode and finish the current transform before deleting")
		return
	if assembly.remove_selected():
		_set_status("part removed")
	else:
		_set_status("click a part first, then delete it")


func _on_biped_pressed() -> void:
	_load_preset(BipedPreset.build(), BipedPreset.ANSWER_CODE, "Biped loaded - Run mode for WASD / stick movement, or “Run” for the stepping example")


func _on_learned_biped_pressed() -> void:
	_load_preset(YawBipedPreset.build(), "# This example uses a frozen learned policy in manual control.\n# Switch to learner code to program the graph-wired motors yourself.\n", "Learned biped loaded. Choose Run mode, then hold W to walk forward.")
	control_source.select(CONTROL_MANUAL)
	program_tabs.current_tab = 1
	if _scene_ui:
		_reveal_tab("Controls")
	_refresh_control_ui()


func _on_humanoid_pressed() -> void:
	_load_preset(HumanoidPreset.build(), "# Humanoid joints use the virtual controller's wired pins.\n", "Humanoid loaded. W/S walk, Shift sprint trial, E pick up or release. A/D turning is not supported yet.")
	control_source.select(CONTROL_MANUAL)
	program_tabs.current_tab = 1


func _on_modular_pressed() -> void:
	var graph: ConnectionGraph = ConstructionKitHumanoidPreset.build()
	_load_preset(graph, ConstructionKitHumanoidPreset.answer_code(graph), "Construction-kit humanoid loaded. Select a part to inspect its holes.")
	part_category.select(1)
	_filter_parts()
	control_source.select(CONTROL_MANUAL)
	program_tabs.current_tab = 1


func _on_kit_bridge_pressed() -> void:
	_load_preset(ConstructionKitHumanoidPreset.build_bridge(), "", "Kit bridge loaded: the same beams, plates and fasteners, assembled into a different structure.")
	part_category.select(1)
	_filter_parts()


func _load_preset(graph: ConnectionGraph, code: String, message: String) -> void:
	_ensure_assembly_mode()
	if session.get("mode") == "stage" and _level != null and not _level.wall_bounds().is_empty():
		for index: int in range(graph.parts.size() - 1, -1, -1):
			if graph.parts[index].part_def.id == &"stage_wall":
				graph.parts.remove_at(index)
				graph.links = graph.links.filter(func(link: Dictionary) -> bool: return link.a_part != index and link.b_part != index)
				for link: Dictionary in graph.links:
					if link.a_part > index:
						link.a_part -= 1
					if link.b_part > index:
						link.b_part -= 1
	assembly.load_graph(graph)
	_library_parent = {}
	_power_free_preset = not graph.parts.is_empty() and not _has_power_source(graph)
	_colorize(assembly)
	_refresh_port_indicators()
	code_edit.text = code
	var profile: BoardProfile = BoardProfile.new()
	for part: Dictionary in graph.parts:
		if not part.part_def.board_profile_id.is_empty():
			profile = BoardProfile.for_id(part.part_def.board_profile_id)
			break
	blocks.set_profile(profile)
	runtime.sleep_scale = profile.sleep_unit_seconds
	blocks.reset_source(code)
	stages.clear_goal()
	if _scene_ui and session.get("mode", "") == "stage":
		stages.load_goal(StageLevels.stage_definition(session.level), _level.mission_field if is_instance_valid(_level) else {})
	_clean_workspace = _workspace_key()
	if session.get("mode", "") in ["stage", "lab"]:
		_auto_frame = true
		_framing_dirty = true
	else:
		navigation.frame_bounds(assembly.get_scene_bounds())
	_set_status(message)
	get_viewport().gui_release_focus()


func _ensure_assembly_mode() -> void:
	if mode_button.button_pressed:
		mode_button.button_pressed = false


func _input(event: InputEvent) -> void:
	if _palette_drag and event is InputEventMouseMotion and event.position.distance_to(_palette_press_position) > BlenderCamera.DRAG_THRESHOLD:
		_palette_dragged = true
	if _palette_drag and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_finish_palette_drag(event.position)
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB \
			and not event.is_command_or_control_pressed() and not event.alt_pressed \
			and get_viewport().gui_get_focus_owner() == null and not assembly.placement_active \
			and not (projects.visible or tutorial.visible or motion_lab.visible or pickup_lab.visible or _replace_dialog.visible or _delete_dialog.visible):
		var initial: Control = stage_hud.find_child("ExitButton", true, false) if coach != null else projects_button
		if initial.is_visible_in_tree():
			initial.grab_focus()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_cancel") and stage_hud != null and stage_hud.close_hint(true):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and get_viewport().gui_get_focus_owner() == code_edit:
		program_tabs.get_tab_bar().grab_focus()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if mode_button.button_pressed and event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and get_viewport().gui_get_hovered_control() == null:
			get_viewport().gui_release_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if key_event.is_command_or_control_pressed() and key_event.keycode == KEY_S:
		_open_projects(ProjectPanel.TAB_MINE)
		get_viewport().set_input_as_handled()
		return
	if focus != null:
		if key_event.keycode == KEY_ESCAPE:
			get_viewport().gui_release_focus()
			get_viewport().set_input_as_handled()
		return
	var plain: bool = not key_event.is_command_or_control_pressed() and not key_event.alt_pressed and not key_event.shift_pressed
	if _scene_ui and plain and (key_event.keycode == KEY_H or (_cinema and key_event.keycode == KEY_ESCAPE)):
		_set_cinema(not _cinema)
		get_viewport().set_input_as_handled()
		return
	if mode_button.button_pressed:
		if key_event.keycode == KEY_ESCAPE:
			_on_stop_pressed()
			get_viewport().set_input_as_handled()
		return
	if assembly.transform_active or assembly.placement_active:
		return
	if _scene_ui and plain and not _cinema and key_event.keycode in [KEY_T, KEY_N]:
		_toggle_overlay(_parts_panel if key_event.keycode == KEY_T else _side_panel)
		get_viewport().set_input_as_handled()
		return
	if key_event.keycode == KEY_DELETE:
		_on_delete_pressed()
		get_viewport().set_input_as_handled()
	elif key_event.keycode == KEY_X and not key_event.ctrl_pressed and not key_event.alt_pressed:
		if assembly.selected_part != null:
			_delete_dialog.ask()
			get_viewport().set_input_as_handled()


func _on_mode_toggled(run: bool) -> void:
	_cancel_agent("mode_changed")
	if not run:
		_end_run_record()
	runtime.stop()
	manual_controller.set_enabled(false)
	motion_program.set_enabled(false)
	assembly.cancel_place()
	_palette_drag = false
	assembly.cancel_transform()
	if run:
		_begin_run_record()
		run_mode.power_tier = _power_tier()
		run_mode.power_on = _power_on
		run_mode.build(assembly.graph, CampaignField.sample_payloads(_level, true))
		if is_instance_valid(_level) and _level.mission_field.has("final_id"):
			FinalMissionField.set_running(_level.mission_field, true)
		_port_indicators.set_run_mode(run_mode)
		wire_visuals.set_run_mode(run_mode)
		_colorize(run_mode)
		assembly.visible = false
		assembly.process_mode = Node.PROCESS_MODE_DISABLED
		manual_controller.configure(run_mode)
		motion_program.configure(run_mode, assembly.graph)
		_apply_control_source()
	else:
		stages.on_stop()
		navigation.track_displacement(-_follow_offset)
		_follow_offset = Vector3.ZERO
		_follow_body = null
		manual_controller.configure(null)
		motion_program.configure(null, null)
		_port_indicators.set_run_mode(null)
		wire_visuals.set_run_mode(null)
		run_mode.teardown()
		CampaignField.sample_payloads(_level, false)
		if is_instance_valid(_level) and _level.mission_field.has("final_id"):
			FinalMissionField.set_running(_level.mission_field, false)
		assembly.visible = true
		assembly.process_mode = Node.PROCESS_MODE_INHERIT
		_set_status("Drag a part onto a hole to attach it")
	_refresh_control_ui()
	_refresh_port_indicators()
	_guide_dirty = true
	if _scene_ui:
		_panels_for_run(run)
	get_viewport().gui_release_focus()


func _on_run_pressed() -> void:
	if runtime.is_running() or motion_lab.visible or tutorial.visible or pickup_lab.visible:
		return
	if blocks.has_draft() and not blocks._apply():
		return
	if _mission_trial > 0 and not _mission_trials.is_empty() and _mission_trials[0].get("workspace_key", "") != _workspace_key():
		_reset_attempt()
		stage_hud.show_problem("Use the same build and program in both layouts. Start the trial pair again.")
		return
	var validation: Dictionary = runtime.validate(code_edit.text, false)
	if not validation.is_empty():
		_show_code_failure(validation.line, runtime._translated_error(validation), int(validation.get("column", 1)))
		return
	# Execution keeps the learner's selected programming view.
	control_source.select(CONTROL_CODE)
	manual_controller.set_enabled(false)
	if not mode_button.button_pressed:
		mode_button.button_pressed = true
	_apply_control_source()
	validation = runtime.validate(code_edit.text)
	if not validation.is_empty():
		_show_code_failure(validation.line, runtime._translated_error(validation), int(validation.get("column", 1)))
		return
	if _report_power():
		runtime.stop()
		_refresh_control_ui()
		return
	if not stages.on_run():
		runtime.stop()
		_refresh_control_ui()
		return
	if is_instance_valid(_level) and _level.mission_field.has("final_id"):
		# The next trial replaces ray targets. Let Godot synchronize them before a
		# program reads the new starting mark, even on an immediate retry.
		var execution: int = stages.evaluator.execution_id
		await get_tree().physics_frame
		await get_tree().physics_frame
		if not mode_button.button_pressed or stages.evaluator.execution_id != execution or stages.evaluator.status != "running":
			return
	# Each program start is its own run, also when re-running without leaving physics mode.
	_begin_run_record()
	if coach != null:
		var waiting: int = StageTutorials.current(_coach_steps, _coach_context(), _coach_skipped)
		if waiting < _coach_steps.size() and _coach_steps[waiting].done.kind == "run_started":
			_coach_runs += 1
		var retry_arg: Dictionary = _coach_steps.back().get("arg", {})
		if not retry_arg.is_empty():
			var parsed: Dictionary = ServoProgram.parse(code_edit.text, blocks.profile)
			_coach_attempt_arg = StageTutorials.arg_value(retry_arg, parsed.get("instructions", []))
	runtime.run(code_edit.text)
	_guide_dirty = true
	_refresh_control_ui()


static func _has_power_source(graph: ConnectionGraph) -> bool:
	for part: Dictionary in graph.parts:
		if part.part_def.power_source_voltage > 0.0:
			return true
	return false


## Stages declare their electrical tier. Free building requires power, except for a
## loaded example or saved build that has no battery at all.
func _power_tier() -> int:
	var mode: String = session.get("mode", "")
	if mode == "stage":
		return int(session.get("level", {}).get("power_tier", 0))
	if mode != "lab":
		return 0
	return 0 if _power_free_preset and not _has_power_source(assembly.graph) else 1


## Shows the first power problem. Returns true when the program cannot start at all.
func _report_power() -> bool:
	var problems: Array[Dictionary] = run_mode.power_problems()
	if problems.is_empty():
		return false
	var problem: Dictionary = problems[0]
	_power_notice = true
	_refresh_wire_visuals()
	var label: String = ""
	if problem.part >= 0:
		label = assembly.graph.parts[problem.part].part_def.display_name
	match problem.code:
		PowerNet.NO_SOURCE:
			_set_status("There is no battery. Add a battery holder and connect it to the board.", true)
		PowerNet.SWITCH_OFF:
			_set_status("The battery switch is off. Turn it on in the Wiring tab.", true)
		PowerNet.NOT_CONNECTED:
			_set_status("%s has no power. Connect its power port to the battery or to a powered part.", true, [label], [0])
		_:
			_set_status("%s gets no power because the part feeding it has none.", true, [label], [0])
	var board: int = PowerNet.board_part(assembly.graph)
	return board >= 0 and not run_mode.part_powered(board)


func _on_power_toggled(on: bool) -> void:
	_power_on = on
	_refresh_wire_visuals()
	if not run_mode.is_built():
		return
	run_mode.power_on = on
	run_mode.refresh_power()
	if not on and run_mode.power_tier >= 1:
		runtime.stop()
		run_mode.stop_motors()
		_report_power()
		_refresh_control_ui()


func _show_code_failure(line: int, message: String, column: int) -> void:
	_set_status("line %d: %s", true, [line, message])
	for index: int in code_edit.get_line_count():
		code_edit.set_line_background_color(index, Color(0.6, 0.15, 0.1, 0.5) if index == line - 1 else Color.TRANSPARENT)
	code_edit.set_caret_line(clampi(line - 1, 0, code_edit.get_line_count() - 1))
	code_edit.set_caret_column(maxi(0, column - 1))
	if _scene_ui and not _cinema:
		if work_drawer != null:
			_show_drawer(2)
		_side_panel.show()
		if program_tabs.get_current_tab_control().name not in ["Blocks", "Code"]:
			program_tabs.current_tab = 2
		if get_viewport().get_visible_rect().size.x < WIDE_LAYOUT:
			(_parts_panel).hide()
		_layout_scene_ui()
	blocks.highlight_line(line)


func _on_control_source_selected(_index: int) -> void:
	program_tabs.current_tab = 1 if control_source.selected == CONTROL_MANUAL else 0
	_apply_control_source()
	get_viewport().gui_release_focus()


func _apply_control_source() -> void:
	_cancel_agent("control_changed")
	runtime.stop()
	var manual: bool = mode_button.button_pressed and control_source.selected == CONTROL_MANUAL and not motion_lab.visible and not tutorial.visible and not pickup_lab.visible
	motion_program.set_enabled(manual and motion_program.is_supported())
	manual_controller.set_enabled(manual and motion_program.is_supported())
	if mode_button.button_pressed:
		if manual:
			if motion_program is HumanoidMotion or motion_program is BundledBipedMotion or not motion_program.is_supported():
				_on_program_status_changed(motion_program.get_status())
			else:
				_set_status("W/S forward/back · A/D turn · left stick · Space stop")
		else:
			_set_status("Code control - press “Run”; movement inputs are disabled")
	_refresh_control_ui()


func _on_stop_pressed() -> void:
	_cancel_agent("local_stop")
	runtime.stop()
	manual_controller.set_enabled(false)
	motion_program.set_enabled(false)
	control_source.select(CONTROL_CODE)
	_set_status("Input stopped - servos hold their last targets; return to edit mode to reset the robot")
	stages.on_stop()
	_refresh_control_ui()


func _open_motion_lab() -> void:
	_cancel_agent("experiment_opened")
	if motion_program is QuadrupedGait:
		return
	if motion_program is BundledBipedMotion:
		_set_status(BundledBipedMotion.HELP)
		return
	if settings.visible or tutorial.visible or _delete_dialog.visible or motion_lab.visible or pickup_lab.visible or projects.visible:
		return
	runtime.stop()
	manual_controller.set_enabled(false)
	motion_program.set_enabled(false)
	assembly.cancel_place()
	_palette_drag = false
	assembly.cancel_transform()
	assembly.process_mode = Node.PROCESS_MODE_DISABLED
	navigation.navigation_enabled = false
	get_viewport().gui_release_focus()
	if motion_program is HumanoidMotion:
		pickup_lab.open_panel()
	else:
		motion_lab.open_panel()


func _close_motion_lab() -> void:
	assembly.process_mode = Node.PROCESS_MODE_DISABLED if mode_button.button_pressed else Node.PROCESS_MODE_INHERIT
	navigation.navigation_enabled = true
	get_viewport().gui_release_focus()
	_set_status("Motion lab closed. Movement remains stopped; select WASD control or toggle Run mode when ready.")
	_refresh_control_ui()


func _open_tutorial() -> void:
	_cancel_agent("tutorial_opened")
	if settings.visible or motion_lab.visible or _delete_dialog.visible or tutorial.visible or pickup_lab.visible or projects.visible:
		return
	runtime.stop()
	manual_controller.set_enabled(false)
	motion_program.set_enabled(false)
	assembly.cancel_place()
	_palette_drag = false
	assembly.cancel_transform()
	assembly.process_mode = Node.PROCESS_MODE_DISABLED
	navigation.navigation_enabled = false
	get_viewport().gui_release_focus()
	tutorial.open_panel()
	_refresh_control_ui()


func _close_tutorial() -> void:
	assembly.process_mode = Node.PROCESS_MODE_DISABLED if mode_button.button_pressed else Node.PROCESS_MODE_INHERIT
	navigation.navigation_enabled = true
	get_viewport().gui_release_focus()
	_set_status("Tutorial closed. Input remains stopped; select WASD control or toggle Run mode when ready.")
	_refresh_control_ui()


func _motion_snapshot() -> Dictionary:
	return MotionSnapshot.encode(assembly.graph)


func _project_document() -> Dictionary:
	return ProjectStore.document(project_title, assembly.graph, code_edit.text)


func _prepare_project_document() -> Dictionary:
	if blocks.has_draft() and not blocks._apply():
		return {"error": "Resolve the block editor error before saving or exporting. Your changes are kept."}
	# A held part can have temporarily released joints. Save only the committed build.
	assembly.cancel_place()
	assembly.cancel_transform()
	return _project_document()


func _apply_blocks(source: String, replace: bool = false) -> bool:
	if not replace and code_edit.text != blocks._source_at_load:
		SsokLocale.bind(blocks.feedback, "Code changed after these blocks were loaded. Read from code before applying.")
		return false
	code_edit.text = source
	_set_status("Code updated. Press “Run” to try your program.")
	return true


func _apply_preferences() -> void:
	if _ui_root == null:
		return
	var dark: bool = Preferences.dark_appearance()
	if dark == SsokTheme.dark and Preferences.values.text_scale == SsokTheme.ui_scale and Preferences.values.code_scale == SsokTheme.code_scale:
		return
	SsokTheme.configure(dark, Preferences.values.text_scale, Preferences.values.code_scale)
	_apply_scene_appearance()
	_port_indicators.apply_theme()
	_refresh_port_indicators()
	_ui_root.theme = SsokTheme.build()
	wiring_panel.refresh()
	_guide_dirty = true
	code_edit.syntax_highlighter = SsokTheme.code_highlighter()
	_adapt_layout.call_deferred()


func _open_settings() -> void:
	_cancel_agent("settings_opened")
	if settings.visible or tutorial.visible or _delete_dialog.visible or motion_lab.visible or pickup_lab.visible or projects.visible:
		return
	_settings_manual_enabled = manual_controller.is_enabled()
	manual_controller.set_enabled(false)
	assembly.cancel_place()
	_palette_drag = false
	assembly.cancel_transform()
	assembly.process_mode = Node.PROCESS_MODE_DISABLED
	navigation.navigation_enabled = false
	settings.open_panel()


func _close_settings() -> void:
	assembly.process_mode = Node.PROCESS_MODE_DISABLED if mode_button.button_pressed else Node.PROCESS_MODE_INHERIT
	navigation.navigation_enabled = true
	manual_controller.set_enabled(_settings_manual_enabled and mode_button.button_pressed)
	if _scene_ui:
		stage_hud.help_action.grab_focus()
	else:
		settings_button.grab_focus()


## `tab` < 0 opens the public library first when it is configured (ADR 0046).
func _open_projects(tab: int = -1, shared_code: String = "") -> void:
	_cancel_agent("projects_opened")
	if settings.visible or tutorial.visible or _delete_dialog.visible or motion_lab.visible or pickup_lab.visible or projects.visible:
		return
	runtime.stop()
	manual_controller.set_enabled(false)
	motion_program.set_enabled(false)
	assembly.cancel_place()
	_palette_drag = false
	assembly.cancel_transform()
	assembly.process_mode = Node.PROCESS_MODE_DISABLED
	navigation.navigation_enabled = false
	if not shared_code.is_empty():
		projects.open_shared_code(shared_code)
	elif tab == -2:
		projects.open_share()
	else:
		projects.open_panel(tab)


func _close_projects() -> void:
	assembly.process_mode = Node.PROCESS_MODE_DISABLED if mode_button.button_pressed else Node.PROCESS_MODE_INHERIT
	navigation.navigation_enabled = true
	if stage_hud != null and stage_hud.library_action.is_visible_in_tree():
		stage_hud.library_action.grab_focus()
	else:
		projects_button.grab_focus()
	_refresh_control_ui()


func _load_project(record: Dictionary) -> void:
	if not ProjectStore.valid(record):
		return
	project_title = record.title
	_load_preset(ProjectStore.graph_from(record), record.source, "Project opened. Code runs only when you press “Run”.")
	control_source.select(CONTROL_CODE)
	_refresh_control_ui()


func _motion_policy() -> Dictionary:
	return MotionPolicy.read(motion_program as BipedMotion)


func _motion_editing() -> bool:
	return not mode_button.button_pressed and not assembly.transform_active


func _apply_pickup_policy(policy: Dictionary, fingerprint: String) -> bool:
	if not _motion_editing() or not motion_program is HumanoidMotion or fingerprint != MotionSnapshot.fingerprint(_motion_snapshot()):
		return false
	if not PickupPolicy.apply(motion_program, policy):
		return false
	_applied_pickup_fingerprint = fingerprint
	control_source.select(CONTROL_MANUAL)
	_refresh_control_ui()
	return true


func _apply_motion_policy(policy: Dictionary, fingerprint: String) -> bool:
	if not _motion_editing() or fingerprint != MotionSnapshot.fingerprint(_motion_snapshot()):
		return false
	if not MotionPolicy.validate(policy).is_empty():
		return false
	runtime.stop()
	manual_controller.set_enabled(false)
	motion_program.set_enabled(false)
	if not MotionPolicy.apply(motion_program as BipedMotion, policy):
		return false
	_applied_motion_fingerprint = fingerprint
	control_source.select(CONTROL_MANUAL)
	_set_status("Evaluated parameters applied to the WASD program; assembly and learner source are unchanged")
	_refresh_control_ui()
	return true


func _on_motion_graph_changed() -> void:
	var humanoid: bool = false
	var learned: bool = false
	var construction: bool = KitHumanoidMotion.recognizes(assembly.graph)
	for entry: Dictionary in assembly.graph.parts:
		humanoid = humanoid or entry.part_def.id in [&"humanoid_torso", &"modular_torso_frame"]
		learned = learned or entry.part_def.id == &"yaw_biped_body"
	var quadruped: bool = not (learned or humanoid or construction) and QuadrupedGait.recognizes(assembly.graph)
	var program_type: GDScript = BipedMotion
	if learned:
		program_type = BundledBipedMotion
	elif construction:
		program_type = KitHumanoidMotion
	elif humanoid:
		program_type = HumanoidMotion
	elif quadruped:
		program_type = QuadrupedGait
	if motion_program.get_script() != program_type:
		motion_program.set_enabled(false)
		remove_child(motion_program)
		motion_program.queue_free()
		motion_program = program_type.new()
		add_child(motion_program)
		motion_program.status_changed.connect(_on_program_status_changed)
	motion_lab_button.disabled = learned or quadruped
	if not _applied_pickup_fingerprint.is_empty() and _applied_pickup_fingerprint != MotionSnapshot.fingerprint(_motion_snapshot()):
		if motion_program is HumanoidMotion:
			PickupPolicy.apply(motion_program, PickupPolicy.defaults())
		_applied_pickup_fingerprint = ""
	if _applied_motion_fingerprint.is_empty() or _applied_motion_fingerprint == MotionSnapshot.fingerprint(_motion_snapshot()):
		return
	MotionPolicy.apply(motion_program as BipedMotion, MotionPolicy.defaults())
	_applied_motion_fingerprint = ""
	_set_status("Assembly changed: evaluated motion parameters reset to the experimental defaults. Search again for this graph.")


func _on_program_status_changed(_message: String) -> void:
	var translated_arguments: Array[int] = []
	for index: int in range(motion_program._status_arguments.size()):
		translated_arguments.append(index)
	_set_status(motion_program._status, false, motion_program._status_arguments, translated_arguments)
	_refresh_manual_status()


func _refresh_control_ui() -> void:
	_refresh_workspace()
	if control_source == null:
		return
	if stage_hud != null:
		var attempt_active: bool = mode_button.button_pressed
		run_button.text = "Reset robot" if attempt_active else "Run"
		run_button.icon = SsokTheme.icon("rotate-ccw" if attempt_active else "play")
	var running: bool = mode_button.button_pressed
	stop_button.disabled = not running
	_refresh_manual_status()
	if wiring_panel != null:
		wiring_panel.refresh_actions()
	if _help_label != null:
		var edit_help: String = "Line up a hole and click to attach. R rotates, Tab picks another hole."
		var run_help: String = "W/S forward/back · A/D turn · left stick · Space/gamepad A brake · Esc stop input"
		if motion_program is HumanoidMotion:
			run_help = "Humanoid loaded. W/S walk, Shift sprint trial, E pick up or release. A/D turning is not supported yet."
		elif motion_program is BundledBipedMotion:
			run_help = BundledBipedMotion.HELP
		if control_source.selected == CONTROL_CODE:
			run_help = "Code control · “Run” to start · Stop input / code to cancel · Esc stops"
		_help_label.text = tr(run_help if running else edit_help)


func _refresh_manual_status() -> void:
	if _manual_status == null:
		return
	if motion_program is BundledBipedMotion:
		_movement_instructions.visible = false
		_manual_status.text = tr(BundledBipedMotion.HELP)
		if control_source.selected == CONTROL_CODE:
			_manual_status.text = tr("Code owns the motors. Keyboard/gamepad control is off.")
		elif mode_button.button_pressed and not motion_program.is_supported():
			_manual_status.text = tr(BundledBipedMotion.MISMATCH)
		return
	if motion_program is HumanoidMotion:
		_movement_instructions.visible = false
		_manual_status.text = tr("Humanoid experiment: W/S walk, Shift running experiment (unstable), E pick/release. The gripper needs contact with both hands. AI lab: parallel pickup search; no GPT weight training.")
		if mode_button.button_pressed:
			_manual_status.text += "\n\n" + motion_program.get_status()
		return
	_movement_instructions.visible = true
	if not mode_button.button_pressed:
		_manual_status.text = "Place it on the floor, or move it over a part to attach."
	elif control_source.selected == CONTROL_CODE:
		_manual_status.text = "Code owns the motors. Keyboard/gamepad control is off."
	elif not motion_program.is_supported():
		_manual_status.text = tr(motion_program.get_status())
		if not motion_program is QuadrupedGait:
			_manual_status.text += "\n" + tr("Load SSOK Pup for the walking example.")
	else:
		var devices: PackedInt32Array = Input.get_connected_joypads()
		var gamepad: String = tr("Keyboard ready · no gamepad detected")
		if not devices.is_empty():
			var active_device: int = manual_controller.get_active_gamepad()
			gamepad = tr("Gamepad: %s") % Input.get_joy_name(active_device if active_device in devices else devices[0])
		var command: Vector2 = manual_controller.get_move_input()
		_manual_status.text = tr("Biped demo: experimental gait (slow / drift)\nForward %+.2f · Turn %+.2f\n%s") % [command.y, command.x, gamepad]


func _set_status(text: String, is_error: bool = false, arguments: Array = [], translated_arguments: Array[int] = []) -> void:
	SsokLocale.bind(status, text, arguments, translated_arguments)
	status.tooltip_text = status.text
	status.modulate = Color(1, 0.4, 0.4) if is_error else Color.WHITE
	# Stage sessions have no footer; only problems the learner must fix reach the goal card.
	if stage_hud != null and is_error:
		stage_hud.show_problem(text, arguments, translated_arguments)


func _on_language_selected(index: int) -> void:
	var error: Error = SsokLocale.select_locale(SsokLocale.LOCALES[index])
	if error != OK:
		_set_status("Language changed, but the preference could not be saved.", true)
	language_picker.grab_focus.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_guide_dirty = true
		language_picker.select(SsokLocale.LOCALES.find(SsokLocale.normalize(TranslationServer.get_locale())))
		language_picker.tooltip_text = tr("Language")
		_refresh_control_ui()
		_filter_parts()
		part_search.placeholder_text = tr("Search parts...")
		program_tabs.set_tab_title(0, tr("Code"))
		program_tabs.set_tab_title(1, tr("Controls"))
		program_tabs.set_tab_title(2, tr("Blocks"))
		program_tabs.set_tab_title(3, tr("Wiring"))
		program_tabs.set_tab_title(4, tr("Stages"))
		_adapt_layout.call_deferred()


func _apply_scene_appearance() -> void:
	var dark: bool = Preferences.dark_appearance()
	WorkbenchSurface.apply_theme(self, dark)
	WorkshopLook.apply(self, _workbench_environment, dark)


func _dress_scene() -> void:
	var env := Environment.new()
	_workbench_environment = env
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	WorkshopLook.install(self)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var floor_mesh := $Floor/MeshInstance3D as MeshInstance3D
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.76, 0.85, 0.81)
	floor_material.roughness = 0.9
	floor_mesh.material_override = floor_material
	WorkbenchSurface.decorate(floor_mesh)
	_apply_scene_appearance()


## Fallback tint for placeholder meshes that ship without materials.
static func _colorize(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh.get_surface_count() > 0 and mesh.mesh.surface_get_material(0) != null:
			continue
		var owner_name := String(mesh.get_parent().name)
		for part_id: StringName in PART_COLORS:
			if owner_name.begins_with(String(part_id)):
				var material := StandardMaterial3D.new()
				material.albedo_color = PART_COLORS[part_id]
				mesh.material_override = material
				break


func _apply_session() -> void:
	var mode: String = session.get("mode", "")
	if mode.is_empty():
		return
	# Menus decide what to do; the workshop only shows tools for that choice.
	exit_button.visible = true
	tutorial_button.visible = false
	for control: Control in _starter_section:
		control.visible = false
	match mode:
		"stage":
			_enter_stage(session.get("level", {}))
		"lab":
			_enter_lab()
			var record: Dictionary = session.get("project_record", {})
			if ProjectStore.valid(record):
				_load_project(record)
				_library_parent = session.get("project_origin", {})
	_adapt_layout.call_deferred()


func _set_tabs(names: Array) -> void:
	for index: int in program_tabs.get_tab_count():
		var tab_name: String = String(program_tabs.get_tab_control(index).name)
		program_tabs.set_tab_hidden(index, tab_name not in names)
		if not names.is_empty() and tab_name == names[0]:
			program_tabs.current_tab = index


func _install_level(path: String) -> void:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return
	_level = packed.instantiate() as StageLevel
	var default_floor: Node = get_node_or_null("Floor")
	if default_floor != null:
		remove_child(default_floor)
		default_floor.queue_free()
	add_child(_level)
	var ground: MeshInstance3D = _level.get_node("Ground/Mesh")
	WorkbenchSurface.decorate(ground)
	_apply_scene_appearance()


func _enter_stage(level: Dictionary) -> void:
	var stage: Dictionary = StageLevels.stage_definition(level)
	if stage.is_empty():
		return
	exit_button.text = "Stages"
	exit_button.tooltip_text = "Back to the stage list"
	for control: Control in [projects_button, motion_lab_button, mode_button, control_source, exit_button]:
		control.visible = false
	# Focus layout: only the goal card, the program panel and the 3D level stay on screen.
	for node_name: String in ["WorkspaceHeader", "ViewportTools", "WorkspaceFooter"]:
		(_ui_root.get_node(node_name) as Control).visible = false
	_help_panel.visible = false
	(_side_panel.find_child("ProgramTitle", true, false) as Control).visible = false
	_install_level(level.scene)
	var library: Control = _parts_panel
	library.visible = true
	_filter_parts()
	var kind: String = level.get("kind", level.id)
	var mission_field: Dictionary = CampaignField.install(level, _level) if level.get("campaign", false) else {}
	if level.get("challenge", "") in ["wheel", "gear"]:
		run_mode.anchored_part_ids.append(&"kit_mount_rover")
		if level.challenge == "gear":
			run_mode.anchored_part_ids.append(&"kit_gear_2")
			run_mode.anchored_part_ids.append(&"kit_gear_3")
	if level.get("challenge", "") == "reflect":
		run_mode.anchored_part_ids.append(&"kit_mount_dash")
	var starter: String = stage.scene.source if level.get("campaign", false) else level.get("starter_code", "")
	if kind == "wall-brake":
		_level.install_wall(0.8)
	stages.evaluator.environment_walls = _level.wall_bounds()
	if kind == "light-on" and _level.has_node("Markers"):
		(_level.get_node("Markers") as Node3D).visible = false
	var saved: Dictionary = StageProgress.load_workspace(level.id)
	_used_solution = saved.get("used_solution", false)
	if not saved.is_empty():
		_load_preset(ProjectStore.graph_from(saved.project), saved.project.source, "Look at the environment, choose parts and build a robot to solve the challenge.")
	elif level.get("start", "empty") == "partial":
		var instruction: String = "Look at the environment, choose parts and build a robot to solve the challenge." if level.has("assemble") else "The robot is almost ready. Connect the power in the Wiring tab."
		_load_preset(StageLevels.practice_graph(level, stage), starter, level.hint if level.get("campaign", false) else instruction)
	else:
		_load_preset(ConnectionGraph.new(), level.get("starter_code", ""), "Look at the environment, choose parts and build a robot to solve the challenge.")
	stages.load_goal(stage, mission_field)
	var tabs: Array = level.get("tabs", ["Blocks", "Code", "Wiring", "Controls"])
	_set_tabs(tabs)
	if not StageLevels.has_code(level):
		# Wiring-only levels open straight onto the power checklist.
		_reveal_tab("Wiring")
	control_source.select(CONTROL_CODE)
	stage_hud = StageHud.new()
	stage_hud.configure(level, not StageLevels.next_after(level.id).is_empty())
	stage_hud.live_graph = func() -> ConnectionGraph: return assembly.graph
	_ui_root.add_child(stage_hud)
	_coach_steps = CampaignMissions.guide(level) if level.get("campaign", false) else StageTutorials.steps(level.id)
	if not _coach_steps.is_empty():
		_coach_answer = StageLevels.starting_graph(level, stage)
		_coach_required = level.assemble
		coach = StageCoach.new()
		coach.configure(_coach_steps.size(), StageProgress.is_cleared(level.id))
		stage_hud.attach_coach(coach)
	wiring_panel.refresh()
	stage_hud.start_pressed.connect(func() -> void:
		get_viewport().gui_release_focus()
		_set_status("Look at the environment, choose parts and build a robot to solve the challenge."))
	stage_hud.retry_requested.connect(_reset_attempt)
	stage_hud.next_requested.connect(func() -> void:
		var next: Dictionary = StageLevels.next_after(level.id)
		if not next.is_empty() and (not level.get("campaign", false) or CampaignMissions.unlocked(next, StageProgress.load_cleared(), StageProgress.load_opened())) and _save_stage_workspace():
			next_stage_requested.emit(next.id))
	stage_hud.list_requested.connect(_request_exit)
	stage_hud.exit_pressed.connect(_request_exit)
	_build_stage_actions()
	stages.outcome_changed.connect(_on_stage_outcome)
	goal_display = StageGoalDisplay.new()
	_ui_root.add_child(goal_display)
	goal_display.camera = $Camera3D
	goal_display.area_provider = _camera_framing_rect
	goal_display.summary_changed.connect(stage_hud.show_goal_summary)
	goal_display.configure(level, stage)
	goal_display.anchor = WorkshopFraming.goal_anchor(_level, kind)
	if _level != null:
		navigation.set_view_angles(deg_to_rad(_level.view_yaw_degrees), deg_to_rad(_level.view_pitch_degrees))
		_framing_dirty = true
	_refresh_control_ui()


func _enter_lab() -> void:
	motion_lab_button.visible = false
	stages.set_lab_only(true)
	# Building, wiring and programming are the everyday tabs; the rest open from Help.
	_set_tabs(["Blocks", "Code", "Wiring"])
	_set_status("Free building: add parts from the library, wire them, then program your robot.")


func _request_exit() -> void:
	_cancel_agent("exit_requested")
	if projects.visible or settings.visible or tutorial.visible or motion_lab.visible or pickup_lab.visible:
		return
	runtime.stop()
	manual_controller.set_enabled(false)
	motion_program.set_enabled(false)
	if session.get("mode", "") == "stage":
		_ensure_assembly_mode()
		stages.on_stop()
		if _save_stage_workspace():
			exit_requested.emit()
		return
	if _workspace_key() == _clean_workspace:
		exit_requested.emit()
	else:
		_exit_dialog.ask()


func _on_run_button_pressed() -> void:
	if is_instance_valid(_overview):
		_overview.dismiss()
	# In a stage the same button starts an attempt and, while one runs, puts the robot back.
	if stage_hud != null and mode_button.button_pressed:
		_reset_attempt()
		return
	if stage_hud != null:
		stage_hud.close_hint()
		stage_hud.show_problem("")
	_on_run_pressed()


func _reset_attempt(reset_trials: bool = true) -> void:
	_auto_frame = true
	_framing_dirty = true
	runtime.stop()
	stages.on_stop()
	_ensure_assembly_mode()
	if reset_trials and not _mission_trials.is_empty():
		_mission_trials.clear()
		_install_mission_trial(0)
	elif stages.evaluator.mission.field.has("field_id"):
		stages.evaluator.mission.reset()
	elif reset_trials and is_instance_valid(_level) and _level.mission_field.has("final_id"):
		stages.evaluator.reset()
	if is_instance_valid(_level):
		GalleryField.reset_moon(_level)
		_level.show_mission_result(false)
	if stage_hud != null:
		stage_hud.result.close()
		stage_hud.run_action.visible = true
		stage_hud.show_measurement(null)
		stage_hud.show_problem("")
	_set_status("Robot reset. Change your build or code, then press “Run”.")


## A finished program leaves the robot still; waiting for the full time limit would only
## make learners wait. Allow the longest hold time plus settling before calling it unmet.
func _schedule_program_end_check() -> void:
	var execution: int = stages.evaluator.execution_id
	var grace: float = 1.5
	for rule: Dictionary in stages.current.get("rules", []):
		grace = maxf(grace, float(rule.hold_seconds) + 1.5)
	get_tree().create_timer(grace, false, true).timeout.connect(func() -> void:
		if stages.evaluator.execution_id == execution and stages.evaluator.status == "running":
			stages.evaluator.finish("not_met", "program_finished", execution))


func _on_stage_outcome(message: String) -> void:
	if stage_hud == null:
		return
	if stages.evaluator.success and session.level.get("campaign", false):
		var observed: Dictionary = stages.evaluator.result()
		if CampaignMissions.trial_count(session.level) > 1:
			observed.workspace_key = _run_key
		if session.level.id in FieldMissionRecipes.IDS:
			observed.workspace_hash = _run_key
		_mission_trials.append(observed)
		if _mission_trial + 1 < CampaignMissions.trial_count(session.level):
			_advance_mission_trial.call_deferred(stages.evaluator.execution_id)
			return
	if stages.evaluator.success and not _run_failed:
		# The goal was met by a run without errors, which is enough to share it.
		_clean_run_key = _run_key
		_capture_thumbnail()
	stage_hud.share_available = _share_state().eligible
	if stages.evaluator.success:
		_level.show_mission_result(true)
		var level_id: String = session.get("level", {}).get("id", "")
		if StageProgress.mark_cleared(level_id, _used_solution) != OK:
			_set_status("Stage cleared, but progress could not be saved.", true)
		var next: Dictionary = StageLevels.next_after(level_id)
		if next.is_empty():
			stage_hud.show_success("The goal was met in the physics run.")
		else:
			stage_hud.show_success("The goal was met in the physics run.", [], next.get("unlock_text", ""))
	elif stages.evaluator.status in ["not_met", "indeterminate"]:
		var trial_count: int = CampaignMissions.trial_count(session.level)
		stage_hud.show_failure(tr("Trial %d of %d did not pass. %s") % [_mission_trial + 1, trial_count, tr(message)] if trial_count > 1 else message)


func _install_mission_trial(index: int) -> void:
	_mission_trial = index
	var field: Dictionary = CampaignField.install(session.level, _level, index)
	stages.evaluator.environment_walls = _level.wall_bounds()
	stages.load_goal(StageLevels.stage_definition(session.level), field)
	goal_display.anchor = _level.mission_anchor
	goal_display.show_samples([], "idle")
	_framing_dirty = true


func _advance_mission_trial(execution: int) -> void:
	if stages.evaluator.execution_id != execution or not stages.evaluator.success or not mode_button.button_pressed:
		return
	_reset_attempt(false)
	_install_mission_trial(_mission_trial + 1)
	_on_run_pressed()
	stage_hud.show_problem(tr("Trial %d of %d") % [_mission_trial + 1, CampaignMissions.trial_count(session.level)])


func _setup_scene_ui() -> void:
	_scene_ui = true
	_install_drawer()
	_install_selection_tools()
	# Break minimum-height propagation from editor tabs into the viewport overlay.
	for panel: PanelContainer in [_side_panel, _parts_panel]:
		var content: Control = panel.get_child(0)
		var scroll := ScrollContainer.new()
		scroll.name = "OverlayScroll"
		scroll.follow_focus = true
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		panel.remove_child(content)
		panel.add_child(scroll)
		scroll.add_child(content)
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.custom_minimum_size.y = 300

	_filter_parts()
	_empty_panel.visible = false
	_help_panel.visible = false
	for node_name: String in ["WorkspaceHeader", "WorkspaceFooter", "ViewportTools"]:
		(_ui_root.get_node(node_name) as Control).hide()
	if session.get("mode") == "stage":
		(_ui_root.get_node("ViewportTools") as Control).show()
	if stage_hud == null:
		stage_hud = StageHud.new()
		stage_hud.configure({"goal": "Build, wire and program your own robot."}, false)
		_ui_root.add_child(stage_hud)
		stage_hud.exit_pressed.connect(_request_exit)
	stage_hud.goal_card.resized.connect(func() -> void: _position_scene_panels.call_deferred())
	stage_hud.result.visibility_changed.connect(_layout_scene_ui)
	stage_hud.share_requested.connect(func() -> void: _open_projects(-2))
	stage_hud.library_requested.connect(_open_projects)
	stage_hud.run_requested.connect(_on_run_button_pressed)
	stage_hud.phase_requested.connect(_on_phase_chip)
	stage_hud.parts_requested.connect(func() -> void: _toggle_overlay(_parts_panel))
	stage_hud.program_requested.connect(func() -> void: _toggle_overlay(_side_panel))
	_help_menu = MenuButton.new()
	_help_menu.text = "Help"
	_help_menu.name = "HelpMenu"
	var popup: PopupMenu = _help_menu.get_popup()
	if session.get("mode") == "lab":
		# Free building holds saved projects, finished examples and the experiments (ADR 0043).
		popup.add_item("Robot library", HELP_PROJECTS)
		var example_popup := PopupMenu.new()
		example_popup.name = "Examples"
		for index: int in examples_menu.get_popup().item_count:
			example_popup.add_item(examples_menu.get_popup().get_item_text(index))
		example_popup.id_pressed.connect(_load_example_id)
		popup.add_submenu_node_item("Load an example", example_popup)
		popup.add_separator()
		for entry: Array in [["Tutorial", HELP_TUTORIAL], ["Controls", HELP_CONTROLS], ["Stages", HELP_STAGES], ["Settings", HELP_SETTINGS]]:
			popup.add_item(entry[0], entry[1])
		popup.add_separator()
		var experiments := PopupMenu.new()
		experiments.name = "Experiments"
		experiments.add_item("AI camera", HELP_AI_CAMERA)
		experiments.add_item("AI motion lab", HELP_MOTION_LAB)
		experiments.id_pressed.connect(_on_help_selected)
		_add_research_robots(experiments)
		popup.add_submenu_node_item("Experiments", experiments)
	else:
		# A stage keeps to its challenge: no examples and no experiments.
		if coach != null:
			popup.add_item("Stage guide", HELP_STAGE_GUIDE)
		for entry: Array in [["Tutorial", HELP_TUTORIAL], ["Settings", HELP_SETTINGS], ["Robot library", HELP_PROJECTS]]:
			popup.add_item(entry[0], entry[1])
	popup.id_pressed.connect(_on_help_selected)
	stage_hud.help_requested.connect(func() -> void:
		popup.position = Vector2i(stage_hud.goal_card.get_global_rect().end.x - 260, stage_hud.goal_card.get_global_rect().end.y)
		popup.popup())
	_ui_root.add_child(_help_menu)
	_help_menu.hide()
	for control: Control in _starter_section:
		control.hide()
	examples_menu.hide()
	run_button.theme_type_variation = &"Button"
	run_button.hide()
	_side_panel.hide()
	(_parts_panel).hide()
	assembly.graph_changed.connect(func() -> void:
		_guide_dirty = true
		stage_hud.refresh_hint_wires()
		if _power_notice:
			_power_notice = false
			stage_hud.show_problem(""))
	code_edit.text_changed.connect(func() -> void: _guide_dirty = true)
	_cinema_button = SsokTheme.button("Hide panels", "maximize")
	_cinema_button.name = "CinemaButton"
	_cinema_button.tooltip_text = "Hide panels"
	_cinema_button.focus_mode = Control.FOCUS_NONE
	_cinema_button.clip_text = false
	_cinema_button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_cinema_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_cinema_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cinema_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_cinema_button.offset_bottom = -12
	_cinema_button.pressed.connect(func() -> void: _set_cinema(not _cinema))
	_ui_root.add_child(_cinema_button)
	if coach != null:
		_setup_coach(popup)
		if not session.level.get("campaign", false) and StageProgress.record_first_visit(session.level.id):
			_overview = KitStageOverview.create_overview(session.level.title, session.level.goal)
			_ui_root.add_child(_overview)
			stage_hud.run_action.hide()
			coach.hide()
			goal_display.hide()
			_overview.assembly_requested.connect(func() -> void: _show_drawer(0))
			_overview.dismissed.connect(func() -> void:
				_overview = null
				coach.visible = not coach.collapsed
				goal_display.show()
				_guide_dirty = true
				stage_hud.run_action.visible = not stage_hud.result.visible)
	_layout_scene_ui()
	# Start with the scene unobstructed, then open only the relevant tool.
	_refresh_guide.call_deferred()


func _refresh_guide() -> void:
	_guide_dirty = false
	var source: String = code_edit.text
	if blocks.has_draft():
		var generated: Dictionary = ServoProgram.generate(blocks.instructions, blocks.profile)
		source = generated.get("source", "") if not generated.has("error") and code_edit.text == blocks._source_at_load else ""
	var state: Dictionary = WorkshopGuide.snapshot(assembly.graph, source, runtime, mode_button.button_pressed, _power_tier(), _coach_required)
	state.running = mode_button.button_pressed
	if coach != null:
		_refresh_coach()
		var context: Dictionary = _coach_context()
		var observed_step: int = StageTutorials.current(_coach_steps, context, {})
		if observed_step < _coach_steps.size():
			state.current = _coach_steps[observed_step].phase
		for step: Dictionary in _coach_steps:
			if step.phase < 3 and step.done.kind != "outcome":
				state.completed[step.phase] = state.completed[step.phase] and StageTutorials.is_done(step, context)
		state.completed[3] = context.success
	stage_hud.show_workflow(state)
	if coach != null:
		var detail: Vector2i = StageTutorials.progress(_coach_steps[mini(_coach_index, _coach_steps.size() - 1)], _coach_context())
		stage_hud.chip_grid.set_phase_detail(state.current, "%d/%d" % [detail.x, detail.y] if detail.y > 1 else "")
	stage_hud.run_action.text = "Reset robot" if mode_button.button_pressed else "Run"
	stage_hud.run_action.tooltip_text = stage_hud.run_action.text
	_show_guide_progress(state)
	if state.current != _guide_phase:
		_guide_phase = state.current
		if session.get("mode") == "stage" and _guide_phase in [0, 1, 2] and _guide_phase not in _offered_phases:
			_offered_phases.append(_guide_phase)
			if not _drawer_closed_by_learner and not _cinema and not mode_button.button_pressed:
				_show_drawer(_guide_phase, true)


func _show_guide_progress(state: Dictionary) -> void:
	var had_progress: bool = not _guide_results.is_empty()
	var messages: Array[String] = [
		"Assembly done! Let’s connect the wires.",
		"Wiring done! Let’s try the blocks.",
		"Code ready! Press Run to see what happens.",
		"Run complete!"]
	for index: int in state.completed.size():
		if had_progress and state.completed[index] and not _guide_results[index] and index not in _notified_phases and _coach_browse < 0 and coach != null:
			_notified_phases.append(index)
			_phase_toast.show_message(tr(messages[index]), status)
			stage_hud.chip_grid.flash(index)
	_guide_results.assign(state.completed)


func _install_drawer() -> void:
	work_drawer = KitDrawer.create("Workshop tools", PackedStringArray(["Parts", "Wiring", "Code"]), "Pin drawer", "Close")
	_ui_root.add_child(work_drawer)
	work_drawer.close_requested.connect(func() -> void:
		_drawer_closed_by_learner = true
		_guide_dirty = true
		_layout_scene_ui())
	work_drawer.tab_changed.connect(_activate_drawer_tab)
	work_drawer.visibility_changed.connect(func() -> void: _guide_dirty = true)
	_parts_panel.reparent(work_drawer.page(0), false)
	_parts_panel.theme_type_variation = &"DrawerContent"
	_side_panel.reparent(work_drawer.page(2), false)
	_side_panel.theme_type_variation = &"DrawerContent"
	blocks.custom_minimum_size.x = 0
	_install_part_segments()
	for panel: Control in [_parts_panel, _side_panel]:
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_phase_toast = KitToast.create()
	_ui_root.add_child(_phase_toast)
	work_drawer.hide()


func _install_part_segments() -> void:
	_part_segments = KitSegmented.create(PackedStringArray(PartTray.TABS))
	_part_segments.tab_changed.connect(func(index: int) -> void:
		part_category.select(index)
		_filter_parts())
	var box: Control = part_category.get_parent()
	box.add_child(_part_segments)
	box.move_child(_part_segments, part_category.get_index())
	part_category.hide()
	for group: Array in _tray_sections.values():
		(group[0] as Control).hide()
	_part_population.move_child(_no_parts, _part_population.get_child_count() - 1)
	part_card.hide()
	for button: Button in part_buttons:
		button.mouse_entered.disconnect(button.get_meta("show_part_hover"))
		button.focus_entered.disconnect(button.get_meta("show_part_focus"))


func _install_selection_tools() -> void:
	var row := HBoxContainer.new()
	_selection_tools = KitCard.create(row)
	_selection_tools.name = "SelectionToolbar"
	_ui_root.add_child(_selection_tools)
	var move: KitButton = Kit.icon_button("move", "Move selected part")
	move.pressed.connect(func() -> void: assembly.begin_transform(&"translate"))
	row.add_child(move)
	var rotate: KitButton = Kit.icon_button("rotate-cw", "Rotate selected part")
	rotate.pressed.connect(func() -> void: assembly.begin_transform(&"rotate"))
	row.add_child(rotate)
	var remove: KitButton = Kit.icon_button("trash", "Delete selected")
	remove.pressed.connect(_delete_dialog.ask)
	row.add_child(remove)
	_update_selection_tools()


func _update_selection_tools() -> void:
	if _selection_tools == null:
		return
	var selected: PartNode = assembly.selected_part
	var camera: Camera3D = get_viewport().get_camera_3d()
	var wiring_active: bool = work_drawer != null and work_drawer.visible and work_drawer.tabs.current_tab == 1
	_selection_tools.visible = is_instance_valid(selected) and camera != null and not wiring_active and not _cinema and not mode_button.button_pressed and not assembly.placement_active and not assembly.transform_active
	if not _selection_tools.visible:
		return
	var area: Rect2 = _camera_framing_rect()
	var point: Vector2 = camera.unproject_position(selected.global_position)
	_selection_tools.visible = area.has_point(point) and not camera.is_position_behind(selected.global_position)
	var extent: Vector2 = _selection_tools.get_combined_minimum_size()
	var limit: Vector2 = (area.end - extent).max(area.position)
	var candidate: Vector2 = (point + Vector2(18, 18)).clamp(area.position, limit)
	if _camera_pad.visible:
		var pad: Rect2 = _camera_pad.get_global_rect().grow(8.0)
		if pad.intersects(Rect2(candidate, extent)):
			candidate.y = maxf(area.position.y, pad.position.y - extent.y)
			_selection_tools.visible = _selection_tools.visible and not pad.intersects(Rect2(candidate, extent))
	_selection_tools.position = candidate


func _activate_drawer_tab(index: int) -> void:
	_parts_panel.visible = index == 0
	_side_panel.visible = index != 0
	if index != 0:
		if _side_panel.get_parent() != work_drawer.page(index):
			_side_panel.reparent(work_drawer.page(index), false)
		if index == 1:
			program_tabs.set_tab_hidden(3, false)
			program_tabs.tabs_visible = false
			program_tabs.current_tab = 3
		else:
			program_tabs.tabs_visible = true
			if program_tabs.current_tab == 3:
				program_tabs.current_tab = 2
			program_tabs.set_tab_hidden(3, true)
	_guide_dirty = true
	_layout_scene_ui()


func _show_drawer(index: int, automatic: bool = false, toggle: bool = false) -> void:
	if work_drawer == null or _cinema:
		return
	if toggle and work_drawer.visible and work_drawer.tabs.current_tab == index:
		work_drawer.hide()
		_drawer_closed_by_learner = true
		_layout_scene_ui()
		return
	if not work_drawer.select_tab(index, automatic):
		return
	_activate_drawer_tab(index)
	work_drawer.show()
	_layout_scene_ui()


func _setup_coach(help_popup: PopupMenu) -> void:
	highlight = GuideHighlight.new()
	highlight.camera = $Camera3D
	highlight.world_area = _camera_framing_rect
	_ui_root.add_child(highlight)
	coach.step_browsed.connect(func(index: int) -> void:
		_coach_browse = clampi(index, 0, _coach_steps.size() - 1)
		_refresh_coach())
	coach.skip_requested.connect(func(index: int) -> void:
		if index >= 0 and index < _coach_steps.size():
			_coach_skipped[_coach_steps[index].id] = true
		_refresh_coach()
		if _coach_index == _coach_steps.size():
			coach.set_collapsed(true)
			coach.pill.grab_focus())
	coach.collapse_toggled.connect(func(_collapsed: bool) -> void: _refresh_coach())
	coach.current_requested.connect(func() -> void:
		_coach_browse = -1
		_refresh_coach())
	program_tabs.tab_changed.connect(func(_index: int) -> void: _guide_dirty = true)
	program_tabs.get_tab_bar().resized.connect(func() -> void: _guide_dirty = true)
	mode_button.toggled.connect(func(_running: bool) -> void: _guide_dirty = true)
	for panel: Node in [_side_panel, _parts_panel, stage_hud.result, settings, projects, tutorial,
			_delete_dialog, _stage_replace_dialog, _stage_reset_dialog, _replace_dialog, _exit_dialog, blocks._read_confirmation, help_popup]:
		panel.visibility_changed.connect(func() -> void: _guide_dirty = true)
	wiring_panel.power_toggled.connect(func(_on: bool) -> void: _guide_dirty = true)
	wiring_panel.source_choice.allow_reselect = true
	wiring_panel.pin_choice.allow_reselect = true
	wiring_panel.source_choice.item_selected.connect(func(_index: int) -> void:
		_coach_source_confirmed = true
		_coach_pin_confirmed = false
		_guide_dirty = true)
	wiring_panel.pin_choice.item_selected.connect(func(_index: int) -> void:
		_coach_pin_confirmed = true
		_guide_dirty = true)
	assembly.placement_changed.connect(func() -> void: _guide_dirty = true)
	stages.outcome_changed.connect(func(_message: String) -> void: _guide_dirty = true)


func _coach_context() -> Dictionary:
	return {"graph": assembly.graph, "answer": _coach_answer, "required": _coach_required,
		"source": code_edit.text, "profile": blocks.profile, "has_draft": blocks.has_draft(),
		"switch_on": wiring_panel.power_switch.button_pressed, "tabs_seen": _coach_tabs_seen,
		"runs": _coach_runs, "success": stages.evaluator.success, "result_visible": stage_hud.result.visible,
		"status": stages.evaluator.status}


func _refresh_coach() -> void:
	var ctx: Dictionary = _coach_context()
	var total: int = _coach_steps.size()
	var last_index: int = _coach_index
	var last_display: int = coach.index
	_coach_index = StageTutorials.current(_coach_steps, ctx, _coach_skipped)
	if _coach_index < total:
		var waiting: Dictionary = _coach_steps[_coach_index]
		if waiting.done.kind == "tab_seen" and _coach_panel_tab(waiting.tab):
			_coach_tabs_seen[waiting.id] = true
			_coach_index = StageTutorials.current(_coach_steps, ctx, _coach_skipped)
	stage_hud.coach_phase_hints.clear()
	for item: Dictionary in _coach_steps:
		if not stage_hud.coach_phase_hints.has(item.phase):
			stage_hud.coach_phase_hints[item.phase] = _coach_action(item, ctx, _coach_wire(item))
	var browsing: bool = _coach_browse >= 0
	var now: int = Time.get_ticks_msec()
	if not browsing and _coach_index > last_index and last_index >= 0 and last_index < total:
		var previous_step: Dictionary = _coach_steps[last_index]
		if not _coach_skipped.has(previous_step.id) and StageTutorials.is_done(previous_step, ctx):
			_coach_held_index = last_index
			_coach_hold_until = now + 600
			get_tree().create_timer(0.6, true, false, true).timeout.connect(_resume_coach)
	var hold: bool = not browsing and _coach_held_index >= 0 and now < _coach_hold_until
	var index: int = _coach_browse if browsing else (_coach_held_index if hold else mini(_coach_index, total - 1))
	var completed: bool = ctx.success and not browsing
	var step: Dictionary = _coach_steps[index]
	var pair: Dictionary = _coach_wire(step)
	if pair != _coach_wire_pair:
		_coach_wire_pair = pair
		_coach_source_confirmed = false
		_coach_pin_confirmed = false
	var notice: String = StageTutorials.attachment_issue(step, assembly.graph, _coach_required, assembly.placement_state())
	if notice.is_empty() and step.phase != 0 and not ctx.switch_on:
		notice = StageTutorials.SWITCH_OFF
	elif step.id == "light-on/observe" and ctx.status == "not_met":
		notice = StageTutorials.LED_RETRY
	if completed:
		coach.show_step(total, total, tr(StageCoach.COMPLETE), "", "", "", true, false)
	else:
		var display_step: Dictionary = step
		if not browsing and ctx.status == "running" and step.done.kind == "outcome" and step.phase == 2:
			display_step = _coach_steps[index - 1]
		coach.show_step(index, total, _coach_action(display_step, ctx, _coach_wire(display_step)),
			"%s · %s" % [tr("How it works"), tr(display_step.why)], _coach_tip(display_step.get("tip", "")),
			_coach_tip(notice), StageTutorials.is_done(step, ctx), browsing)
	var pictured: Array[PartDef] = []
	for endpoint: Variant in [pair.get("a"), pair.get("b")]:
		if endpoint is Dictionary and endpoint.part >= 0 and endpoint.part < assembly.graph.parts.size():
			pictured.append(assembly.graph.parts[endpoint.part].part_def)
	if pictured.is_empty():
		var wanted: Variant = step.done.get("part", step.get("part"))
		if wanted == null and step.done.kind == "attached" and not _coach_required.is_empty():
			wanted = _coach_required.front().part
		for definition: PartDef in _part_catalog:
			if wanted != null and String(definition.id) == String(wanted):
				pictured.append(definition)
				break
	coach.show_parts(pictured)
	highlight.suspended = coach.collapsed or _cinema or _coach_modal_open() or is_instance_valid(_overview)
	var guide_step: Dictionary = _coach_steps[mini(_coach_index, total - 1)] if hold else step
	var guide_pair: Dictionary = _coach_wire(guide_step) if hold else pair
	highlight.target = null if completed else _coach_target(guide_step, guide_pair, ctx)
	highlight.world_point = null if completed or mode_button.button_pressed else _coach_world_point(guide_step)
	var wire_points: Array[Dictionary] = []
	if not completed and not mode_button.button_pressed:
		wire_points = _coach_wire_points(guide_pair)
	highlight.world_points = wire_points
	highlight.badge_text = "%d/%d" % [index + 1, total]
	highlight.refresh()
	if not highlight.suspended:
		var target: Control = highlight.target as Control if highlight.target is Control else null
		if target != null and target != _coach_target_shown:
			_coach_reveal_target.call_deferred(target)
		_coach_target_shown = target
		if last_index != _coach_index or last_display != coach.index:
			highlight.pulse()
	else:
		_coach_target_shown = null


func _resume_coach() -> void:
	_guide_dirty = true


func _coach_wire(step: Dictionary) -> Dictionary:
	if step.has("wire"):
		return StageTutorials.live_wire(step.wire, assembly.graph, _coach_answer)
	if step.get("power_progress", false):
		return StageTutorials.next_power_wire(assembly.graph, _coach_answer)
	return {}


func _coach_action(step: Dictionary, ctx: Dictionary, pair: Dictionary) -> String:
	var progress: Vector2i = StageTutorials.progress(step, ctx)
	if step.action == StageTutorials.WIRE_ACTION:
		var action: String = tr(StageLevels.HINT_WIRING)
		if not pair.is_empty():
			action = SsokLocale.format_text(step.action, [_coach_port_label(pair.a), _coach_port_label(pair.b)])
		return action + (" (%d/%d)" % [progress.x, progress.y] if progress.y > 0 else "")
	return SsokLocale.format_text(step.action, [progress.x] if progress.y > 1 else [])


func _recommended_wires() -> Array[Dictionary]:
	var pairs: Array[Dictionary] = []
	if _coach_answer != null:
		if String(session.get("level", {}).get("id", "")) in GalleryMissions.IDS:
			return GalleryMissions.wire_suggestions(assembly.graph, _coach_answer)
		for step: Dictionary in _coach_steps:
			var pair: Dictionary = _coach_wire(step)
			if not pair.is_empty() and not StageTutorials.has_wire(assembly.graph, pair.a, pair.b):
				pairs.append(pair)
	return pairs


func _coach_port_label(endpoint: Dictionary) -> String:
	if endpoint.part >= 0:
		return WiringPanel.port_label(endpoint.part, endpoint.label, endpoint.port, assembly.graph)
	return "%s / %s %s" % [tr(endpoint.label), tr(WiringPanel.port_name(endpoint.port)), tr("(attach first)")]


func _coach_tip(message: String) -> String:
	return tr(message)


func _coach_panel_tab(tab: String) -> bool:
	return _side_panel.is_visible_in_tree() and String(program_tabs.get_current_tab_control().name) == tab


func _coach_modal_open() -> bool:
	for panel: Node in [stage_hud.result, settings, projects, tutorial, _delete_dialog, _stage_replace_dialog, _stage_reset_dialog,
			_replace_dialog, _exit_dialog, blocks._read_confirmation, _help_menu.get_popup()]:
		if panel.visible:
			return true
	return false


func _coach_target(step: Dictionary, pair: Dictionary, ctx: Dictionary) -> Variant:
	var library_panel: Control = _parts_panel
	var wired: bool = not pair.is_empty() and StageTutorials.has_wire(assembly.graph, pair.a, pair.b)
	for key: String in step.targets:
		if mode_button.button_pressed and key != "run" and key != "result:retry":
			continue
		match key:
			"panel:tray":
				if not library_panel.is_visible_in_tree():
					return stage_hud.chips[0]
			"panel:wiring":
				if not work_drawer.visible:
					return stage_hud.chips[1]
				if not _coach_panel_tab("Wiring"):
					return _drawer_tab_rect(1)
			"panel:blocks":
				if not work_drawer.visible:
					return stage_hud.chips[2]
				if work_drawer.tabs.current_tab != 2:
					return _drawer_tab_rect(2)
				if not _coach_panel_tab("Blocks"):
					return _coach_tab_rect("Blocks")
			"wiring:source":
				if not wired and not pair.is_empty() and wiring_panel.recommended_button(pair) == null and wiring_panel.source_choice.is_visible_in_tree():
					return wiring_panel.source_choice
			"wiring:pin":
				if not wired and not pair.is_empty() and wiring_panel.recommended_button(pair) == null and wiring_panel.pin_choice.is_visible_in_tree():
					return wiring_panel.pin_choice
			"wiring:connect":
				if not wired and not pair.is_empty():
					var button: Button = wiring_panel.recommended_button(pair)
					if button != null:
						return button
					if wiring_panel.connect_button.is_visible_in_tree():
						return wiring_panel.connect_button
			"wiring:switch":
				if not ctx.switch_on:
					return wiring_panel.power_switch
			"result:retry":
				if ctx.result_visible:
					return stage_hud.retry_button
			"run":
				if not mode_button.button_pressed and not ctx.switch_on:
					return wiring_panel.power_switch if _coach_panel_tab("Wiring") else stage_hud.chips[1]
				return stage_hud.run_action if not mode_button.button_pressed else null
			_:
				if key.begins_with("tray:"):
					var tile: Control = library_panel.find_child("Part_" + key.get_slice(":", 1), true, false)
					if tile != null and tile.is_visible_in_tree() and String(assembly.placement_state().get("definition_id", "")) != key.get_slice(":", 1):
						return tile
					if tile != null and not tile.visible:
						return part_search
				elif key.begins_with("blocks:arg:"):
					var arg: Dictionary = step.arg.duplicate()
					if step.done.kind == "outcome" and _coach_attempt_arg != null:
						arg.from = _coach_attempt_arg
					if not StageTutorials.arg_changed(arg, blocks.instructions):
						for card: Node in blocks.rows.get_children():
							if card.get_meta("op", "") == arg.op:
								return card.find_child("Argument_" + arg.name, true, false)
	return null


func _drawer_tab_rect(index: int) -> Rect2:
	var tab_rect: Rect2 = work_drawer.tabs.get_tab_rect(index)
	tab_rect.position += work_drawer.tabs.global_position
	return tab_rect


func _coach_tab_rect(tab: String) -> Rect2:
	var bar: TabBar = program_tabs.get_tab_bar()
	for index: int in program_tabs.get_tab_count():
		if String(program_tabs.get_tab_control(index).name) == tab:
			var rect: Rect2 = bar.get_tab_rect(index)
			rect.position += bar.global_position
			return rect
	return Rect2()


func _coach_choice(entries: Array[Dictionary], choice: OptionButton, endpoint: Dictionary) -> bool:
	return choice.selected >= 0 and choice.selected < entries.size() and entries[choice.selected].part == endpoint.part and entries[choice.selected].port == endpoint.port


func _coach_world_point(step: Dictionary) -> Variant:
	if not step.has("assemble"):
		return null
	for spec: Dictionary in _coach_required:
		if not StageTutorials.attached(assembly.graph, spec):
			var parent: int = StageTutorials.parent_index(assembly.graph, spec)
			if parent >= 0:
				var part: Dictionary = assembly.graph.parts[parent]
				var port: Port = RunMode._port(part.part_def, StringName(spec.ports[0]))
				return part.transform * port.local_position
	return null


func _coach_wire_points(pair: Dictionary) -> Array[Dictionary]:
	if pair.is_empty() or StageTutorials.has_wire(assembly.graph, pair.a, pair.b):
		return []
	var first: Variant = _port_wire.port_world_position(pair.a)
	var second: Variant = _port_wire.port_world_position(pair.b)
	if first is Vector3 and second is Vector3:
		return [{"point": first, "label": "① Click here"}, {"point": second, "label": "② Connect here"}]
	return []


func _coach_reveal_target(target: Control) -> void:
	if not is_instance_valid(target) or highlight.suspended or highlight.target is not Control or highlight.target != target:
		return
	var ancestor: Node = target.get_parent()
	while ancestor is Control:
		if ancestor is ScrollContainer:
			ancestor.ensure_control_visible(target)
		ancestor = ancestor.get_parent()


## A step chip toggles the panel for that step: parts, wiring, or program.
func _on_phase_chip(index: int) -> void:
	if _cinema:
		return
	if index <= 2:
		_show_drawer(index)
	elif work_drawer != null:
		work_drawer.hide()
		_drawer_closed_by_learner = true
		_layout_scene_ui()


## Tabs kept out of the bar (controls guide, stage authoring, AI) open from the Help menu.
func _reveal_tab(tab_name: String) -> void:
	if work_drawer != null and tab_name == "Wiring":
		_show_drawer(1)
		return
	for index: int in program_tabs.get_tab_count():
		if String(program_tabs.get_tab_control(index).name) == tab_name:
			program_tabs.set_tab_hidden(index, false)
			program_tabs.current_tab = index
	if work_drawer != null:
		_show_drawer(2)
	elif not _side_panel.visible:
		_toggle_overlay(_side_panel)


func _open_guide_phase(index: int) -> void:
	_show_drawer(index, true)


func _toggle_overlay(panel: Control) -> void:
	if work_drawer != null:
		_show_drawer(0 if panel == _parts_panel else 2, false, true)
		return
	panel.visible = not panel.visible
	# A narrow window has room for one panel; a wide one keeps tray and program side by side.
	if panel.visible and get_viewport().get_visible_rect().size.x < WIDE_LAYOUT:
		var other: Control = _side_panel if panel != _side_panel else _parts_panel
		other.hide()
	_layout_scene_ui()


func _panels_for_run(run: bool) -> void:
	if work_drawer != null:
		if run and _panels_before_run.is_empty():
			_panels_before_run = [work_drawer.visible]
			work_drawer.hide()
		elif not run and not _panels_before_run.is_empty():
			work_drawer.visible = _panels_before_run[0]
			_panels_before_run.clear()
		_layout_scene_ui()
		return
	var library: Control = _parts_panel
	if run:
		if _panels_before_run.is_empty():
			_panels_before_run = [library.visible, _side_panel.visible]
		library.hide()
		_side_panel.hide()
	elif _panels_before_run.size() == 2:
		library.visible = _panels_before_run[0]
		_side_panel.visible = _panels_before_run[1]
		_panels_before_run = []
	_layout_scene_ui()


func _set_cinema(on: bool) -> void:
	if on == _cinema or stage_hud == null:
		return
	_cinema = on
	var tools: Control = _ui_root.get_node("ViewportTools")
	if on:
		_panels_before_cinema = [work_drawer.visible, tools.visible]
		work_drawer.hide()
		tools.hide()
	else:
		work_drawer.visible = _panels_before_cinema[0]
		tools.visible = _panels_before_cinema[1]
	stage_hud.visible = not on
	_guide_dirty = true
	_cinema_button.text = "Show panels" if on else "Hide panels"
	_cinema_button.tooltip_text = _cinema_button.text
	_cinema_button.reset_size()
	_layout_scene_ui()


func _layout_scene_ui() -> void:
	if not is_inside_tree() or stage_hud == null:
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	stage_hud.layout(Rect2(12, 12, size.x - 24, size.y - 24))
	if _cinema_button != null:
		_cinema_button.visible = not stage_hud.result.visible
	_position_scene_panels()


func _position_scene_panels() -> void:
	if not is_inside_tree():
		return
	var size: Vector2 = get_viewport().get_visible_rect().size
	var top: float = stage_hud.goal_card.get_global_rect().end.y + 12.0
	for toast: KitToast in [_phase_toast, _wire_toast]:
		if toast != null:
			toast.set_top_inset(top)
	var tools: Control = _ui_root.get_node("ViewportTools")
	if tools.visible:
		tools.position = Vector2(12.0, top)
	if work_drawer == null:
		return
	work_drawer.offset_top = top
	work_drawer.offset_right = -12
	work_drawer.offset_bottom = -12
	var panel_height: float = maxf(200.0, size.y - top - 150.0)
	for panel: Control in [_parts_panel, _side_panel]:
		panel.custom_minimum_size.y = panel_height
	if is_instance_valid(_overview):
		var area: Rect2 = _camera_framing_rect()
		_overview.size = Vector2(minf(488, area.size.x), 0)
		_overview.position = area.get_center() - _overview.size * 0.5


func _on_help_selected(id: int) -> void:
	match id:
		HELP_STAGE_GUIDE:
			_coach_browse = -1
			coach.set_collapsed(false)
			coach.pill.grab_focus()
			_guide_dirty = true
		HELP_TUTORIAL:
			_open_tutorial()
		HELP_SETTINGS:
			_open_settings()
		HELP_PROJECTS:
			_open_projects()
		HELP_CONTROLS:
			_reveal_tab("Controls")
		HELP_STAGES:
			_reveal_tab("Stages")
		HELP_AI_CAMERA:
			_reveal_tab("AI")
		HELP_MOTION_LAB:
			_open_motion_lab()


func _build_stage_actions() -> void:
	_stage_replace_dialog = KitConfirm.create_confirmation("Show solution")
	_stage_replace_dialog.dialog_text = "Replace your assembly and code with the author solution?"
	_stage_replace_dialog.confirmed.connect(_load_stage_solution)
	_ui_root.add_child(_stage_replace_dialog)
	var mission: bool = session.level.get("campaign", false)
	_stage_reset_dialog = KitConfirm.create_confirmation("Reset mission build" if mission else "Build from scratch")
	_stage_reset_dialog.dialog_text = "Restore the mission's supplied build and starter code?" if mission else "Clear this stage's assembly and code and start from an empty workbench?"
	_stage_reset_dialog.confirmed.connect(_clear_stage_build)
	_ui_root.add_child(_stage_reset_dialog)
	stage_hud.solution_requested.connect(func() -> void: _stage_replace_dialog.ask())
	stage_hud.load_hint_answer_requested.connect(func() -> void:
		stage_hud.close_hint()
		_load_stage_solution()
		stage_hud.run_action.grab_focus())
	stage_hud.reset_build_requested.connect(func() -> void: _stage_reset_dialog.ask())


func _load_stage_solution() -> void:
	var stage: Dictionary = StageLevels.stage_definition(session.level)
	var graph: ConnectionGraph = StageLevels.starting_graph(session.level, stage)
	_used_solution = true
	_reset_attempt()
	_load_preset(graph, stage.author_solution.source, "Author solution loaded. Try it, then build your own.")
	_save_stage_workspace()


func _clear_stage_build() -> void:
	_used_solution = false
	_reset_attempt()
	if session.level.get("campaign", false):
		var stage: Dictionary = StageLevels.stage_definition(session.level)
		_load_preset(StageLevels.practice_graph(session.level, stage), stage.scene.source, session.level.hint)
	else:
		_load_preset(ConnectionGraph.new(), "", "Look at the environment, choose parts and build a robot to solve the challenge.")
	_save_stage_workspace()


func _save_stage_workspace() -> bool:
	if session.get("mode", "") != "stage":
		return true
	var record: Dictionary = _prepare_project_document()
	if record.has("error"):
		_set_status(record.error, true)
		return false
	if StageProgress.save_workspace(session.level.id, record, _used_solution) != OK:
		_set_status("Could not save this stage. Your build is kept here. Try again before leaving.", true)
		return false
	return true


# --- Robot library (ADR 0046) -------------------------------------------------

func _begin_run_record() -> void:
	_run_key = _workspace_key()
	_run_failed = false
	_run_entered_msec = Time.get_ticks_msec()
	if library != null and library.enabled():
		var key: String = _run_key
		get_tree().create_timer(1.5, false).timeout.connect(func() -> void:
			if mode_button.button_pressed and _run_key == key and not _run_failed:
				_capture_thumbnail())


## Driving by hand for a second without errors also counts as a clean run.
func _end_run_record() -> void:
	var manual: bool = control_source.selected == CONTROL_MANUAL and motion_program.is_supported()
	if manual and not _run_failed and not _run_key.is_empty() and Time.get_ticks_msec() - _run_entered_msec >= 1000:
		_clean_run_key = _run_key


func _on_clean_run_finished() -> void:
	if _run_failed or not mode_button.button_pressed:
		return
	_clean_run_key = _run_key
	if library == null or not library.enabled():
		return
	await _capture_thumbnail()
	if session.get("mode", "") == "lab" and stage_hud != null and _share_state().eligible and not runtime.is_running():
		stage_hud.show_run_finished()


func _share_state() -> Dictionary:
	var eligible: bool = library != null and library.enabled() and not _clean_run_key.is_empty() and _clean_run_key == _workspace_key()
	return {"eligible": eligible, "image": _run_thumbnail, "parent": _library_parent}


func _capture_thumbnail() -> void:
	if library == null or not library.enabled() or DisplayServer.get_name() == "headless" or _capturing:
		return
	_capturing = true
	var image: Image = await _grab_scene()
	_capturing = false
	if image != null:
		_run_thumbnail = image


## One frame without the interface, read back from the viewport.
func _grab_scene() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var shown: bool = _ui_root.visible
	_ui_root.visible = false
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	_ui_root.visible = shown
	return LibraryThumbnail.from_image(image)


func _recapture_thumbnail() -> void:
	var dialog_open: bool = projects.upload_dialog.visible
	projects.visible = false
	var image: Image = await _grab_scene()
	projects.visible = true
	if dialog_open:
		projects.upload_dialog.visible = true
	if image != null:
		_run_thumbnail = image
	projects.upload_dialog.set_image(_run_thumbnail)
