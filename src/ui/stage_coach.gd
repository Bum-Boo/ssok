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
var why_toggle: Button
var pictures: HBoxContainer
var _notice_line: String = ""
var _action_scroll: ScrollContainer


func configure(total: int, start_collapsed: bool) -> void:
	_total = total
	collapsed = start_collapsed
	pill = Kit.button(OPEN, "", &"ghost", SsokTokens.SMALL)
	pill.name = "CoachToggle"
	pill.clip_text = false
	pill.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	pill.pressed.connect(func() -> void: set_collapsed(not collapsed))


func _ready() -> void:
	name = "StageCoach"
	theme_type_variation = &"CoachCard"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var rows := VBoxContainer.new()
	Kit.spacing(rows, SsokTokens.S1)
	add_child(rows)
	var top := HBoxContainer.new()
	rows.add_child(top)
	badge = _label(top, "CoachBadge", SsokType.CAPTION)
	badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	collapse = _button(top, "CoachCollapse", "Collapse guide")
	collapse.pressed.connect(func() -> void:
		set_collapsed(true)
		pill.grab_focus())
	_action_scroll = ScrollContainer.new()
	_action_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_action_scroll.follow_focus = true
	rows.add_child(_action_scroll)
	action = _label(_action_scroll, "CoachAction", SsokType.SECTION)
	action.minimum_size_changed.connect(_fit_action)
	pictures = HBoxContainer.new()
	rows.add_child(pictures)
	why_toggle = _button(rows, "CoachReason", "Why does this work?")
	why_toggle.toggle_mode = true
	why_toggle.toggled.connect(func(_on: bool) -> void: _refresh_view())
	why = _label(rows, "CoachWhy", SsokType.BODY)
	tip = _label(rows, "CoachTip", SsokType.CAPTION)
	notice = _label(rows, "CoachNotice", SsokType.CAPTION)
	notice.theme_type_variation = &"WarningLabel"
	tip.max_lines_visible = 1
	notice.max_lines_visible = 1
	var actions := HFlowContainer.new()
	rows.add_child(actions)
	previous = _button(actions, "CoachPrevious", "Previous")
	previous.pressed.connect(func() -> void: step_browsed.emit(index - 1))
	next = _button(actions, "CoachNext", "Skip")
	next.theme_type_variation = &"TextButtonLink"
	next.pressed.connect(func() -> void:
		if current.visible:
			step_browsed.emit(index + 1)
		else:
			skip_requested.emit(index))
	current = _button(actions, "CoachCurrent", "Back to the current step")
	current.pressed.connect(func() -> void: current_requested.emit())
	visible = not collapsed
	_refresh_view()
	_fit_action.call_deferred()


func _fit_action() -> void:
	var font_pixels: int = action.get_theme_font_size("font_size")
	var line: float = action.get_theme_font("font").get_height(font_pixels)
	var spacing: int = action.get_theme_constant("line_spacing")
	var lines: int = maxi(1, action.get_line_count())
	var visible_lines: int = mini(3, lines)
	_action_scroll.custom_minimum_size.y = ceilf(line * visible_lines + spacing * (visible_lines - 1))
	_action_scroll.focus_mode = Control.FOCUS_ALL if lines > 3 else Control.FOCUS_NONE


func show_parts(parts: Array[PartDef]) -> void:
	for child: Node in pictures.get_children():
		pictures.remove_child(child)
		child.queue_free()
	for part: PartDef in parts:
		var texture: Texture2D = PartCard.thumbnail(part.id)
		if texture == null:
			continue
		if pictures.get_child_count() > 0:
			pictures.add_child(Kit.status_icon("chevron-right"))
		var picture := TextureRect.new()
		picture.texture = texture
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(48, 34)
		picture.tooltip_text = part.display_name
		pictures.add_child(picture)
	pictures.visible = not _compact and pictures.get_child_count() > 0


func show_step(step_index: int, total: int, action_text: String, why_text: String, tip_text: String, notice_text: String, done: bool, browsing: bool) -> void:
	if index != step_index:
		why_toggle.set_pressed_no_signal(false)
	index = step_index
	_total = total
	_full_action = action_text
	_full_why = why_text
	_full_tip = tip_text
	badge.text = "✓" if done else "%d / %d" % [mini(index + 1, total), total]
	action.text = _full_action
	_action_scroll.scroll_vertical = 0
	why.text = _full_why
	tip.text = _full_tip
	_notice_line = notice_text
	notice.text = notice_text
	notice.tooltip_text = notice_text
	notice.visible = not notice_text.is_empty()
	previous.disabled = index == 0
	next.disabled = index >= total or (browsing and index == total - 1)
	next.text = "Next step" if browsing else "Skip"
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
	why_toggle.visible = not _full_why.is_empty()
	why.visible = why_toggle.visible and why_toggle.button_pressed
	tip.visible = not _compact and _notice_line.is_empty() and not _full_tip.is_empty()
	notice.visible = not _notice_line.is_empty()
	pictures.visible = not _compact and pictures.get_child_count() > 0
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
	pill.text = toggle if _compact_pill else progress


func _label(parent: Control, node_name: String, role: StringName) -> Label:
	var label: Label = Kit.label("", role)
	label.name = node_name
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	parent.add_child(label)
	return label


func _button(parent: Control, node_name: String, text: String) -> Button:
	var button: Button = Kit.button(text, "", &"ghost", SsokTokens.SMALL)
	button.name = node_name
	parent.add_child(button)
	return button
