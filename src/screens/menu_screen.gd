class_name MenuScreen
extends Control

## Shared frame for full-screen 2D menus: themed background, centered column and cards.
## Menus only choose what to do next; building and running happen in the workshop scene.

signal back_requested

var content: VBoxContainer
var _preferences: InterfacePreferences


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh_theme()
	var background := ColorRect.new()
	background.name = "Background"
	background.color = SsokTheme.BG_SUNKEN
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	Kit.spacing(margin, SsokTokens.S6)
	scroll.add_child(margin)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)
	content = VBoxContainer.new()
	content.custom_minimum_size.x = minf(980.0, maxf(320.0, get_viewport_rect().size.x - 64.0))
	Kit.spacing(content, SsokTokens.S4)
	center.add_child(content)
	_preferences = get_node_or_null("/root/Preferences") as InterfacePreferences
	build()
	get_viewport().size_changed.connect(_resize)


func refresh_theme() -> void:
	theme = SsokTheme.build()
	var background: ColorRect = get_node_or_null("Background") as ColorRect
	if background != null:
		background.color = SsokTheme.BG_SUNKEN


## Subclasses add their widgets to `content` here.
func build() -> void:
	pass


func _resize() -> void:
	if content != null:
		content.custom_minimum_size.x = minf(980.0, maxf(320.0, get_viewport_rect().size.x - 64.0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not back_requested.get_connections().is_empty():
		back_requested.emit()
		get_viewport().set_input_as_handled()


func header(title: String, subtitle: String = "", with_back: bool = true) -> void:
	var row := HBoxContainer.new()
	Kit.spacing(row, SsokTokens.S4)
	content.add_child(row)
	if with_back:
		var back: Button = SsokTheme.button("Back", "arrow-left")
		back.name = "BackButton"
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		back.clip_text = false
		back.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		back.pressed.connect(func() -> void: back_requested.emit())
		row.add_child(back)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(titles)
	var heading := Label.new()
	heading.text = title
	heading.theme_type_variation = &"BrandDisplay"
	titles.add_child(heading)
	if not subtitle.is_empty():
		var detail := Label.new()
		detail.text = subtitle
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.theme_type_variation = &"TypeCaption"
		titles.add_child(detail)


static func card(minimum_width: float = 280.0) -> Array:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = minimum_width
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.theme_type_variation = &"Card"
	var box := VBoxContainer.new()
	Kit.spacing(box, SsokTokens.S2)
	panel.add_child(box)
	return [panel, box]


static func text(parent: Control, value: String, size: int = 15, dim: bool = false, color: Color = Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.theme_type_variation = &"TypeCaption" if dim else (&"AccentCaption" if color.a > 0.0 else (&"TypeTitle" if size >= 20 else &"TypeBody"))
	parent.add_child(label)
	return label


static func primary(button: Button) -> Button:
	button.theme_type_variation = &"PrimaryButton"
	return button
