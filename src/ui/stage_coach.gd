class_name StageCoach
extends PanelContainer

signal step_browsed(index: int)
signal skip_requested(index: int)
signal collapse_toggled(collapsed: bool)
signal current_requested

const OPEN: String = "Open guide"
const COLLAPSE: String = "Collapse guide"
const COMPLETE: String = "Every step is done!"

var pill: Button
var previous: Button
var next: Button
var current: Button
var collapse: Button
var badge: Label
var action: Label
var why: Label
var tip: Label
var notice: Label
var collapsed: bool = false
var index: int = 0
var _total: int = 0
var _compact: bool = false
var _compact_pill: bool = false
var _full_action: String = ""
var _full_why: String = ""
var _full_tip: String = ""
var _frame: StyleBoxFlat


func configure(total: int, start_collapsed: bool) -> void:
	_total = total
	collapsed = start_collapsed
	pill = SsokTheme.button("", "chevron-right")
	pill.name = "CoachToggle"
	pill.clip_text = false
	pill.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	pill.pressed.connect(func() -> void: set_collapsed(not collapsed))


func _ready() -> void:
	name = "StageCoach"
	_compact_button(pill)
	_frame = get_theme_stylebox("panel", "PanelContainer").duplicate()
	_frame.bg_color = SsokTheme.BG_RAISED
	_frame.border_color = SsokTheme.ACCENT
	_frame.set_border_width_all(0)
	_frame.border_width_left = 4
	_frame.set_corner_radius_all(8)
	_frame.set_content_margin_all(8)
	add_theme_stylebox_override("panel", _frame)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 3)
	add_child(rows)
	var line := HBoxContainer.new()
	rows.add_child(line)
	badge = _label(line, "CoachBadge", 14, SsokTheme.ACCENT, 1)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	badge.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	action = _label(line, "CoachAction", 16, SsokTheme.TEXT, 2)
	var support := HBoxContainer.new()
	rows.add_child(support)
	var notes := VBoxContainer.new()
	notes.add_theme_constant_override("separation", 1)
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	support.add_child(notes)
	why = _label(notes, "CoachWhy", 14, SsokTheme.TEXT_DIM, 2)
	tip = _label(notes, "CoachTip", 14, SsokTheme.TEXT_DIM, 1)
	notice = _label(notes, "CoachNotice", 14, SsokTheme.SHAFT, 2)
	previous = _button(support, "CoachPrevious", "arrow-left", "Previous step")
	previous.pressed.connect(func() -> void: step_browsed.emit(index - 1))
	next = _button(support, "CoachNext", "chevron-right", "Next step")
	next.pressed.connect(func() -> void:
		if current.visible:
			step_browsed.emit(index + 1)
		else:
			skip_requested.emit(index))
	current = _button(support, "CoachCurrent", "rotate-ccw", "Back to the current step")
	current.pressed.connect(func() -> void: current_requested.emit())
	collapse = _button(support, "CoachCollapse", "chevron-right", COLLAPSE)
	collapse.pressed.connect(func() -> void:
		set_collapsed(true)
		pill.grab_focus())
	visible = not collapsed
	_refresh_view()
	SsokTheme.remember(self)


func show_step(step_index: int, total: int, action_text: String, why_text: String, tip_text: String, notice_text: String, done: bool, browsing: bool) -> void:
	index = step_index
	_total = total
	_full_action = action_text
	_full_why = why_text
	_full_tip = tip_text
	badge.text = "✓" if done else "%d/%d" % [mini(index + 1, total), total]
	action.text = _full_action
	why.text = _full_why
	tip.text = _full_tip
	notice.text = notice_text
	notice.tooltip_text = notice_text
	notice.visible = not notice_text.is_empty()
	previous.disabled = index == 0
	next.disabled = index >= total or (browsing and index == total - 1)
	next.tooltip_text = "Next step" if browsing else "Skip this step"
	current.visible = browsing
	_refresh_view()


func set_compact(compact: bool) -> void:
	_compact = compact
	_refresh_view()


func set_pill_compact(compact: bool) -> void:
	if _compact_pill == compact:
		return
	_compact_pill = compact
	_refresh_pill()


func set_collapsed(on: bool) -> void:
	if collapsed == on:
		return
	collapsed = on
	visible = not on
	_refresh_view()
	collapse_toggled.emit(on)


static func navigation_glyphs_available(font: Font) -> bool:
	for glyph: String in "‹›▾▸":
		if not font.has_char(glyph.unicode_at(0)):
			return false
	return true


func _refresh_view() -> void:
	why.visible = not _compact and not _full_why.is_empty()
	tip.visible = not _compact and not _full_tip.is_empty()
	var detail := PackedStringArray([_full_action])
	for line: String in [_full_why, _full_tip]:
		if not line.is_empty():
			detail.append(line)
	action.tooltip_text = "\n".join(detail)
	_refresh_pill()


func _refresh_pill() -> void:
	var progress: String = tr("Guide %d/%d") % [mini(index + 1, _total), _total]
	var toggle: String = tr(OPEN if collapsed else COLLAPSE)
	pill.tooltip_text = "%s · %s" % [toggle, progress] if _compact_pill else toggle
	pill.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pill.text = "" if _compact_pill else progress
	pill.icon = SsokTheme.icon("chevron-right") if collapsed else SsokTheme.icon("arrow-left")


func _label(parent: Control, node_name: String, size_px: int, color: Color, lines: int) -> Label:
	var label := Label.new()
	label.name = node_name
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.add_theme_font_size_override("font_size", SsokTheme.font_size(size_px))
	label.add_theme_color_override("font_color", color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.max_lines_visible = lines
	parent.add_child(label)
	return label


func _button(parent: Control, node_name: String, icon_name: String, tool_text: String) -> Button:
	var button: Button = SsokTheme.button("", icon_name)
	button.name = node_name
	button.tooltip_text = tool_text
	button.size_flags_vertical = Control.SIZE_SHRINK_END
	parent.add_child(button)
	_compact_button(button)
	return button


func _compact_button(button: Button) -> void:
	button.custom_minimum_size.y = 28.0
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style: StyleBoxFlat = button.get_theme_stylebox(state).duplicate()
		style.content_margin_top = 3.0
		style.content_margin_bottom = 3.0
		style.set_corner_radius_all(14)
		button.add_theme_stylebox_override(state, style)
