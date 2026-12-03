class_name CameraPad
extends PanelContainer

var area_provider: Callable
var _navigation: BlenderCamera
var _buttons: GridContainer


func _init(navigation: BlenderCamera) -> void:
	_navigation = navigation
	name = "CameraPad"
	_buttons = GridContainer.new()
	_buttons.columns = 4
	add_child(_buttons)
	_add_button("⟲", "Orbit left 45°", _navigation.orbit_step.bind(-1), "rotate-ccw")
	_add_button("⟳", "Orbit right 45°", _navigation.orbit_step.bind(1), "rotate-cw")
	_add_button("＋", "Zoom in", _navigation.zoom_by_step.bind(-1))
	_add_button("－", "Zoom out", _navigation.zoom_by_step.bind(1))
	_add_button("⌂", "Frame robot", _navigation.frame_robot, "house")
	_add_button("Front", "Front view (1)", _navigation.show_axis.bind(0.0, 0.0))
	_add_button("Side", "Side view (3)", _navigation.show_axis.bind(PI * 0.5, 0.0))
	_add_button("Top", "Top view (7)", _navigation.show_axis.bind(0.0, PI * 0.5))


func _process(_delta: float) -> void:
	var area: Rect2 = area_provider.call() if area_provider.is_valid() else get_viewport_rect().grow(-12)
	var minimum: Vector2 = get_combined_minimum_size()
	visible = _navigation.navigation_enabled and area.size.x >= minimum.x and area.size.y >= minimum.y
	if visible:
		size = minimum
		position = area.end - size


func _add_button(label: String, hint: String, action: Callable, icon: String = "") -> void:
	var has_glyph: bool = icon.is_empty() or SsokLocale.ui_font.has_char(label.unicode_at(0))
	var button: Button = SsokTheme.button(label if has_glyph else "", "" if has_glyph else icon)
	button.custom_minimum_size = Vector2(40, 40)
	button.clip_text = false
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	button.tooltip_text = hint
	button.pressed.connect(action)
	_buttons.add_child(button)
