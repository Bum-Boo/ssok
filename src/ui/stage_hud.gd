class_name StageHud
extends Control

## Scene-wide task strip and a compact result card.
## Success is shown only from the evaluator's observed outcome, never from the program ending.

signal start_pressed
signal retry_requested
signal next_requested
signal list_requested
signal exit_pressed
signal phase_requested(index: int)
signal parts_requested
signal program_requested
signal help_requested
signal solution_requested
signal load_hint_answer_requested
signal reset_build_requested
signal run_requested
signal share_requested
signal library_requested

var level: Dictionary = {}
var goal_card: PanelContainer
var measure_label: Label
var hint_label: Label
var problem_label: Label
var briefing: Control
var result: Control
var next_button: Button
var retry_button: Button
var share_button: Button
## Set by the workshop before a result is shown: a clean run can be shared (ADR 0046).
var share_available: bool = false
var _result_title: Label
var _result_detail: Label
var unlock_label: Label
var _result_icon: TextureRect
var _has_next: bool = false
var _rule: Dictionary = {}
var chips: Array[Button] = []
var chip_grid: GridContainer
var help_action: Button
var library_action: KitButton
var hint_action: Button
var hint_panel: PanelContainer
var hint_answer_action: Button
var _hint_scroll: ScrollContainer
var _hint_wire_labels: Array[Label] = []
var _tool_actions: Array[Button] = []
var _current_phase: int = 0
var _top: HBoxContainer
var _compact_goal: HBoxContainer
var _goal_tag: Label
var _goal_sentence: Label
var _completed: Array = [false, false, false, false]
var _compact_chips: bool = false
var _layout_area: Rect2
var run_action: Button
var _goal_summary: String = ""
var _goal_detail: String = ""
var coach: StageCoach
var coach_phase_hints: Dictionary = {}
var live_graph: Callable
var _hint_answer: ConnectionGraph


func configure(stage_level: Dictionary, has_next: bool) -> void:
	level = stage_level
	_has_next = has_next
	var stage: Dictionary = StageLevels.stage_definition(level) if level.has("stage_id") else {}
	_rule = stage.rules[0] if not stage.is_empty() else {}


func _ready() -> void:
	name = "StageHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_goal_card()
	# Keep the old public handle for integrations, with no opening modal.
	briefing = Control.new()
	briefing.visible = false
	add_child(briefing)
	result = _modal("Result")
	_build_result(result.get_meta("box"))
	result.visible = false



func _build_goal_card() -> void:
	goal_card = PanelContainer.new()
	goal_card.name = "GoalCard"
	var frame: StyleBoxFlat = get_theme_stylebox("panel", "PanelContainer").duplicate()
	frame.set_content_margin_all(10)
	goal_card.add_theme_stylebox_override("panel", frame)
	goal_card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(goal_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	goal_card.add_child(box)
	_compact_goal = HBoxContainer.new()
	_compact_goal.hide()
	box.add_child(_compact_goal)
	var top := HBoxContainer.new()
	_top = top
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	var back: Button = SsokTheme.button("", "arrow-left")
	back.name = "ExitButton"
	back.tooltip_text = "Back to the stage list"
	back.pressed.connect(func() -> void: exit_pressed.emit())
	top.add_child(back)
	var number := Label.new()
	_goal_tag = number
	number.name = "GoalTag"
	number.text = "Now"
	number.add_theme_font_size_override("font_size", SsokTheme.font_size(14))
	number.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	top.add_child(number)
	var goal := Label.new()
	_goal_sentence = goal
	goal.name = "GoalSentence"
	goal.text = level.get("goal", "")
	goal.tooltip_text = level.get("goal", "")
	goal.add_theme_font_size_override("font_size", SsokTheme.font_size(28))
	goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal.max_lines_visible = 1
	goal.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(goal)
	hint_action = SsokTheme.button("Hint", "sparkles")
	hint_action.name = "HintButton"
	hint_action.custom_minimum_size.x = 0
	hint_action.clip_text = false
	hint_action.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	hint_action.toggle_mode = true
	hint_action.visible = level.get("answer_hint", false)
	top.add_child(hint_action)
	library_action = Kit.button("Robot library", "library-big", &"secondary", SsokTokens.SMALL)
	library_action.name = "RobotLibraryButton"
	library_action.set_meta("tool_label", "Robot library")
	library_action.pressed.connect(func() -> void: library_requested.emit())
	_tool_actions.append(library_action)
	top.add_child(library_action)
	# The step chips open the parts tray and the program panel, so the bar keeps only Help.
	for entry: Array in [["Help", "book-open", help_requested]]:
		var action: Button = SsokTheme.button(entry[0], entry[1])
		action.clip_text = false
		action.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		action.tooltip_text = entry[0]
		action.set_meta("tool_label", entry[0])
		action.pressed.connect(func() -> void: entry[2].emit())
		if entry[0] == "Help":
			help_action = action
		_tool_actions.append(action)
		top.add_child(action)
	if level.has("stage_id"):
		var answer := MenuButton.new()
		answer.name = "SolutionMenu"
		answer.text = "Show solution"
		answer.icon = SsokTheme.icon("book-open")
		answer.tooltip_text = "Show solution"
		answer.set_meta("tool_label", "Show solution")
		answer.get_popup().add_item("Show solution", 0)
		answer.get_popup().add_item("Build from scratch", 1)
		answer.get_popup().id_pressed.connect(func(id: int) -> void:
			if id == 0:
				solution_requested.emit()
			else:
				reset_build_requested.emit())
		_tool_actions.append(answer)
		top.add_child(answer)
	run_action = MenuScreen.primary(SsokTheme.button("Run", "play"))
	run_action.clip_text = false
	run_action.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	run_action.pressed.connect(func() -> void: run_requested.emit())
	top.add_child(run_action)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override("separation", 12)
	box.add_child(steps)
	chip_grid = GridContainer.new()
	chip_grid.columns = 4
	chip_grid.add_theme_constant_override("h_separation", 6)
	steps.add_child(chip_grid)
	for index: int in 4:
		var chip: Button = SsokTheme.button(WorkshopGuide.NAMES[index], ["box", "cpu", "code-xml", "play"][index])
		chip.custom_minimum_size = Vector2(0, 28)
		chip.clip_text = false
		chip.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		chip.add_theme_font_size_override("font_size", SsokTheme.font_size(16))
		chip.tooltip_text = _phase_hint(index)
		chip.pressed.connect(func() -> void: phase_requested.emit(index))
		chip_grid.add_child(chip)
		chips.append(chip)
		# Wiring-only levels (no code tab yet) do not show a Code step.
		chip.visible = index != 2 or level.is_empty() or StageLevels.has_code(level)
		for state: String in ["normal", "hover", "pressed", "focus"]:
			var pill: StyleBoxFlat = chip.get_theme_stylebox(state).duplicate()
			pill.content_margin_top = 3
			pill.content_margin_bottom = 3
			pill.set_corner_radius_all(14)
			chip.add_theme_stylebox_override(state, pill)

	hint_label = Label.new()
	hint_label.name = "Hint"
	hint_label.add_theme_font_size_override("font_size", SsokTheme.font_size(14))
	hint_label.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.max_lines_visible = 1
	hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	steps.add_child(hint_label)
	problem_label = Label.new()
	problem_label.name = "Problem"
	problem_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	problem_label.max_lines_visible = 1
	problem_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	problem_label.add_theme_color_override("font_color", SsokTheme.ERROR)
	problem_label.visible = false
	steps.add_child(problem_label)
	if hint_action.visible:
		_build_answer_hint(box)
	# Preserve the integration handle; observations belong beside the world anchor.
	measure_label = Label.new()
	measure_label.visible = false
	add_child(measure_label)


func attach_coach(strip: StageCoach) -> void:
	coach = strip
	var steps: Container = chip_grid.get_parent()
	steps.add_child(coach.pill)
	steps.move_child(coach.pill, chip_grid.get_index() + 1)
	var box: VBoxContainer = goal_card.get_child(0)
	box.add_child(coach)
	if hint_panel != null:
		box.move_child(coach, hint_panel.get_index())


func _build_answer_hint(parent: VBoxContainer) -> void:
	var stage: Dictionary = StageLevels.stage_definition(level)
	_hint_answer = StageLevels.starting_graph(level, stage)
	var practice: ConnectionGraph = StageLevels.practice_graph(level, stage)
	var wires: Dictionary = StageLevels.answer_hint_links(_hint_answer)
	var card: Array = MenuScreen.card(0)
	hint_panel = card[0]
	hint_panel.name = "AnswerHint"
	hint_panel.hide()
	parent.add_child(hint_panel)
	var body: VBoxContainer = card[1]
	_hint_scroll = ScrollContainer.new()
	_hint_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_hint_scroll.focus_mode = Control.FOCUS_ALL
	body.add_child(_hint_scroll)
	var guide := VBoxContainer.new()
	guide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide.add_theme_constant_override("separation", 5)
	_hint_scroll.add_child(guide)
	MenuScreen.text(guide, StageLevels.HINT_WIRING)
	if level.has("assemble"):
		MenuScreen.text(guide, "Parts to attach", 15, false, SsokTheme.ACCENT)
		for spec: Dictionary in level.assemble:
			var part: PartDef = _hint_answer.parts[BeginnerBuilds._first(_hint_answer, StringName(spec.part))].part_def
			var mount: PartDef = _hint_answer.parts[StageTutorials.parent_index(_hint_answer, spec)].part_def
			SsokLocale.bind(MenuScreen.text(guide, ""), "%s → %s", [part.display_name, mount.display_name], [0, 1])
	_add_hint_wires(guide, "Power wires to add", wires.power)
	if level.has("answer_code_hint"):
		MenuScreen.text(guide, level.answer_code_hint)
		var code: Label = MenuScreen.text(guide, stage.author_solution.source.strip_edges(), 15)
		code.name = "AnswerCode"
		code.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		code.add_theme_font_override("font", SsokLocale.code_font)
	var retained: Array[Dictionary] = []
	var missing: Array[Dictionary] = []
	for wire: Dictionary in wires.signals:
		if StageLevels.live_index(_hint_answer, wire.source_part, practice) < 0 or StageLevels.live_index(_hint_answer, wire.target_part, practice) < 0:
			missing.append(wire)
		else:
			retained.append(wire)
	if not missing.is_empty():
		_add_hint_wires(guide, "Signal wires to add", missing)
	if not retained.is_empty():
		_add_hint_wires(guide, "Wires already connected at the start", retained)
	refresh_hint_wires()
	MenuScreen.text(body, StageLevels.HINT_RUN)
	hint_answer_action = SsokTheme.button("Load answer")
	hint_answer_action.name = "LoadHintAnswer"
	hint_answer_action.tooltip_text = "Replace your assembly and code with the author solution?"
	hint_answer_action.clip_text = false
	hint_answer_action.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	hint_answer_action.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(hint_answer_action)
	hint_answer_action.pressed.connect(func() -> void: load_hint_answer_requested.emit())
	hint_action.toggled.connect(func(open: bool) -> void:
		hint_panel.visible = open
		if open:
			_hint_scroll.scroll_vertical = 0
			_hint_scroll.grab_focus()
		layout(_layout_area))


func _add_hint_wires(parent: VBoxContainer, heading: String, wires: Array[Dictionary]) -> void:
	MenuScreen.text(parent, heading, 15, false, SsokTheme.ACCENT)
	for wire: Dictionary in wires:
		var label: Label = MenuScreen.text(parent, "")
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.set_meta("answer_wire", wire)
		_hint_wire_labels.append(label)


func refresh_hint_wires() -> void:
	if _hint_answer == null:
		return
	var graph: ConnectionGraph = live_graph.call() if live_graph.is_valid() else _hint_answer
	for label: Label in _hint_wire_labels:
		var wire: Dictionary = label.get_meta("answer_wire")
		label.text = "%s → %s" % [_hint_endpoint(graph, wire.source_part, wire.source, wire.source_port),
			_hint_endpoint(graph, wire.target_part, wire.target, wire.target_port)]


func _hint_endpoint(graph: ConnectionGraph, index: int, part_name: String, port: StringName) -> String:
	var live: int = StageLevels.live_index(_hint_answer, index, graph)
	if live >= 0:
		return WiringPanel.port_label(live, part_name, port, graph)
	return "%s / %s %s" % [tr(part_name), tr(WiringPanel.port_name(port)), tr("(attach first)")]


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		refresh_hint_wires()


func close_hint(return_focus: bool = false) -> bool:
	if hint_panel == null or not hint_panel.is_visible_in_tree():
		return false
	hint_panel.hide()
	hint_action.set_pressed_no_signal(false)
	if return_focus:
		hint_action.grab_focus()
	layout(_layout_area)
	return true


func _modal(node_name: String) -> Control:
	var layer := Control.new()
	layer.name = node_name
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_left = 16
	center.offset_right = -16
	center.offset_top = 16
	# Clear the bottom-centre "Hide panels" button so the last result action stays clickable.
	center.offset_bottom = -64
	center.alignment = BoxContainer.ALIGNMENT_END
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	var parts: Array = MenuScreen.card(460)
	parts[0].custom_minimum_size.x = 460
	parts[0].size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	center.add_child(parts[0])
	parts[1].add_theme_constant_override("separation", 12)
	layer.set_meta("box", parts[1])
	return layer


func _build_result(box: VBoxContainer) -> void:
	_result_icon = TextureRect.new()
	_result_icon.texture = SsokTheme.icon("trophy")
	_result_icon.custom_minimum_size = Vector2(48, 48)
	_result_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_result_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_result_icon.modulate = SsokTheme.ACCENT
	box.add_child(_result_icon)
	_result_title = MenuScreen.text(box, "", 28)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_detail = MenuScreen.text(box, "", 16)
	_result_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	unlock_label = MenuScreen.text(box, "", 15, false, SsokTheme.ACCENT)
	unlock_label.name = "UnlockLabel"
	unlock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	unlock_label.visible = false
	share_button = SsokTheme.button("Share this robot", "upload")
	share_button.name = "ShareButton"
	share_button.custom_minimum_size.y = 44
	share_button.clip_text = false
	share_button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	share_button.visible = false
	share_button.pressed.connect(func() -> void: share_requested.emit())
	box.add_child(share_button)
	next_button = MenuScreen.primary(SsokTheme.button("Next stage", "chevron-right"))
	next_button.name = "NextButton"
	next_button.custom_minimum_size.y = 44
	next_button.pressed.connect(func() -> void: next_requested.emit())
	box.add_child(next_button)
	retry_button = SsokTheme.button("Try again", "rotate-ccw")
	retry_button.name = "RetryButton"
	retry_button.custom_minimum_size.y = 44
	retry_button.pressed.connect(func() -> void:
		result.visible = false
		run_action.visible = true
		retry_requested.emit())
	box.add_child(retry_button)


## Empty text hides the line. Only errors the learner can fix are shown here.
func show_problem(text: String, arguments: Array = [], translated_arguments: Array[int] = []) -> void:
	problem_label.visible = not text.is_empty()
	hint_label.visible = not problem_label.visible
	if problem_label.visible:
		SsokLocale.bind(problem_label, text, arguments, translated_arguments)
		problem_label.tooltip_text = problem_label.text
	if _layout_area.size.x > 0:
		layout.call_deferred(_layout_area)


func show_briefing() -> void:
	hint_label.visible = true


func show_workflow(state: Dictionary) -> void:
	_current_phase = state.current
	_completed = state.completed
	var instruction: String = "Challenge running. Watching the real robot." if _completed[3] else _phase_hint(_current_phase)
	SsokLocale.bind(hint_label, instruction)
	hint_label.tooltip_text = hint_label.text
	_apply_goal_summary()
	for index: int in chips.size():
		chips[index].auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		chips[index].text = ("" if _compact_chips else tr(WorkshopGuide.NAMES[index]) + " ") + ("✓" if state.completed[index] else "·")
		var chip_hint: String = instruction if index == _current_phase else _phase_hint(index)
		chips[index].tooltip_text = tr(WorkshopGuide.NAMES[index]) + ": " + tr(chip_hint)
		chips[index].add_theme_color_override("font_color", SsokTheme.ACCENT if index == state.current else SsokTheme.TEXT_DIM)
	if _layout_area.size.x > 0:
		layout.call_deferred(_layout_area)


func show_goal_summary(text: String, detail: String) -> void:
	_goal_summary = text
	_goal_detail = detail
	var instruction: String = "Challenge running. Watching the real robot." if _completed[3] else _phase_hint(_current_phase)
	SsokLocale.bind(hint_label, instruction)
	hint_label.tooltip_text = hint_label.text
	_apply_goal_summary()
	if _layout_area.size.x > 0:
		layout.call_deferred(_layout_area)


func _apply_goal_summary() -> void:
	if not _goal_summary.is_empty():
		SsokLocale.bind(hint_label, _goal_summary)
		hint_label.tooltip_text = _goal_detail


## `unlocked` names what the next stage adds; it is shown as one short line.
func show_success(detail: String, arguments: Array = [], unlocked: String = "") -> void:
	close_hint()
	briefing.visible = false
	result.visible = true
	run_action.visible = false
	_result_icon.texture = SsokTheme.icon("trophy")
	_result_icon.modulate = SsokTheme.ACCENT
	SsokLocale.bind(_result_title, "Stage cleared!")
	SsokLocale.bind(_result_detail, detail, arguments)
	unlock_label.visible = not unlocked.is_empty() and _has_next
	if unlock_label.visible:
		SsokLocale.bind(unlock_label, "Next stage unlocks: %s", [unlocked], [0])
	retry_button.theme_type_variation = &"Button" if _has_next else &"PrimaryButton"
	next_button.visible = _has_next
	share_button.visible = share_available
	share_button.theme_type_variation = &"Button"
	share_button.remove_theme_color_override("icon_normal_color")
	retry_button.text = "Try again"
	(next_button if _has_next else retry_button).grab_focus.call_deferred()


func show_failure(message: String) -> void:
	close_hint()
	briefing.visible = false
	result.visible = true
	run_action.visible = false
	_result_icon.texture = SsokTheme.icon("rotate-ccw")
	_result_icon.modulate = SsokTheme.TEXT_DIM
	SsokLocale.bind(_result_title, "Not yet")
	SsokLocale.bind(_result_detail, message)
	unlock_label.visible = false
	retry_button.theme_type_variation = &"PrimaryButton"
	next_button.visible = false
	share_button.visible = share_available
	share_button.theme_type_variation = &"Button"
	share_button.remove_theme_color_override("icon_normal_color")
	retry_button.text = "Try again"
	retry_button.grab_focus.call_deferred()


## Free building has no goal: a clean finished program offers sharing instead of a verdict.
func show_run_finished() -> void:
	close_hint()
	briefing.visible = false
	result.visible = true
	run_action.visible = false
	_result_icon.texture = SsokTheme.icon("play")
	_result_icon.modulate = SsokTheme.ACCENT
	SsokLocale.bind(_result_title, "Run finished")
	SsokLocale.bind(_result_detail, "Your robot ran without errors. Share it so others can load and remix it?")
	unlock_label.visible = false
	next_button.visible = false
	share_button.visible = true
	MenuScreen.primary(share_button)
	retry_button.theme_type_variation = &"Button"
	retry_button.remove_theme_color_override("icon_normal_color")
	retry_button.text = "Keep building"
	share_button.grab_focus.call_deferred()


## `value` is null while nothing is being measured.
func show_measurement(value: Variant) -> void:
	var metric: String = level.get("metric_label", "")
	var rule: Dictionary = _rule
	if value == null or rule.is_empty():
		SsokLocale.bind(measure_label, "Press “Run” to try it.")
		return
	var scale: float = 1.0 if rule.metric == "sonar_distance" else 100.0
	if rule.metric == "led_lit":
		SsokLocale.bind(measure_label, "%s: %d%% (goal: at least %d%%)", [metric, roundi(float(value) * 100.0), roundi(rule.min * 100.0)], [0])
	elif rule.max >= 50.0:
		SsokLocale.bind(measure_label, "%s: %.1f cm (goal: at least %.1f cm)", [metric, float(value) * scale, rule.min * scale], [0])
	else:
		SsokLocale.bind(measure_label, "%s: %.1f cm (goal: %.1f-%.1f cm)", [metric, float(value) * scale, rule.min * scale, rule.max * scale], [0])


func layout(area: Rect2) -> void:
	_layout_area = area
	if _hint_scroll != null:
		_hint_scroll.custom_minimum_size.y = minf(get_viewport_rect().size.y * 0.28, 220.0)
	var frame: StyleBoxFlat = goal_card.get_theme_stylebox("panel")
	frame.bg_color = Color(SsokTheme.BG, 0.94)
	frame.border_color = SsokTheme.BORDER
	# Measure translated text, not the clipped Button minimum or a language breakpoint.
	# A phone-width window gives the goal its own line so Hint keeps its label.
	var compact_goal: bool = area.size.x < 600.0
	if coach != null:
		coach.set_compact(compact_goal)
		coach.set_pill_compact(false)
	if _compact_goal.visible != compact_goal:
		_goal_sentence.reparent(_compact_goal if compact_goal else _top, false)
		if not compact_goal:
			_top.move_child(_goal_sentence, 2)
		_compact_goal.visible = compact_goal
		_goal_tag.visible = not compact_goal
	for action: Button in _tool_actions:
		action.text = action.get_meta("tool_label")
		action.custom_minimum_size.x = 36
	var goal_width: float = 0.0 if compact_goal else _goal_sentence.get_theme_font("font").get_string_size(tr(level.get("goal", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, _goal_sentence.get_theme_font_size("font_size")).x
	var inner_width: float = area.size.x - goal_card.get_theme_stylebox("panel").get_minimum_size().x
	var required: float = _top.get_combined_minimum_size().x + goal_width
	for action: Button in _tool_actions:
		if required <= inner_width:
			break
		var previous: float = action.get_combined_minimum_size().x
		action.text = ""
		required -= previous - action.get_combined_minimum_size().x
	# Omit the hint first. Only then compact the four chips; all details stay in tooltips.
	_compact_chips = false
	for index: int in chips.size():
		chips[index].text = tr(WorkshopGuide.NAMES[index]) + (" ✓" if _completed[index] else " ·")
	var detail: Label = problem_label if problem_label.visible else hint_label
	hint_label.visible = not problem_label.visible
	var hint_width: float = detail.get_theme_font("font").get_string_size(detail.text, HORIZONTAL_ALIGNMENT_LEFT, -1, detail.get_theme_font_size("font_size")).x
	var needs_summary: bool = not _goal_summary.is_empty() and not problem_label.visible
	var guide_width: float = coach.pill.get_combined_minimum_size().x + 12 if coach != null else 0.0
	var chips_width: float = chip_grid.get_combined_minimum_size().x + guide_width
	if not needs_summary and chips_width + hint_width + 12 > inner_width:
		hint_label.hide()
	if chips_width > inner_width or (needs_summary and chips_width + hint_width + 12 > inner_width):
		_compact_chips = true
		for index: int in chips.size():
			chips[index].text = "✓" if _completed[index] else "·"
	if coach != null:
		# Give the full measured target priority over the guide label in the remaining width.
		var remaining: float = inner_width - chip_grid.get_combined_minimum_size().x
		if needs_summary:
			remaining -= hint_width + 12
		coach.set_pill_compact(guide_width > remaining)
	goal_card.position = area.position
	goal_card.size = Vector2(area.size.x, 0)
	goal_card.reset_size()
	goal_card.size.x = area.size.x


func _phase_hint(index: int) -> String:
	if coach_phase_hints.has(index):
		return coach_phase_hints[index]
	var steps: Array = level.get("steps", [])
	return steps[index] if index < steps.size() else WorkshopGuide.HINTS[index]
