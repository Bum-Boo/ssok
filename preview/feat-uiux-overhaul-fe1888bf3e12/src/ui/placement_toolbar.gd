class_name PlacementToolbar
extends PanelContainer

var area_provider: Callable
var _assembly: AssemblyMode
var _camera_pad: Control
var _buttons: GridContainer


func _init(assembly: AssemblyMode, camera_pad: Control) -> void:
	_assembly = assembly
	_camera_pad = camera_pad
	name = "PlacementToolbar"
	theme_type_variation = &"Card"
	_buttons = GridContainer.new()
	_buttons.columns = 2
	add_child(_buttons)
	_add_button("Rotate R", _assembly.rotate_place.bind(1), "rotate-cw")
	_add_button("Flip F", _assembly.flip_place, "arrow-left-right")
	_add_button("Change hole Tab", _assembly.cycle_anchor)
	_add_button("Cancel Esc", _assembly.cancel_place)
	hide()


func _process(_delta: float) -> void:
	if not _assembly.placement_active:
		hide()
		return
	var area: Rect2 = area_provider.call() if area_provider.is_valid() else get_viewport_rect().grow(-12)
	var anchor: Vector2 = area.end
	if _camera_pad.visible:
		anchor.y = _camera_pad.position.y - 8.0
	var minimum: Vector2 = get_combined_minimum_size()
	visible = area.size.x >= minimum.x and anchor.y - area.position.y >= minimum.y
	if visible:
		size = minimum
		position = anchor - size


func _add_button(label: String, action: Callable, icon: String = "") -> void:
	var button: KitButton = Kit.button(label, icon, &"ghost", SsokTokens.SMALL)
	button.clip_text = false
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	button.pressed.connect(action)
	_buttons.add_child(button)
