class_name KitToast
extends Control

signal announced(message: String)

var _card: PanelContainer
var _center: CenterContainer
var _label: Label
var _timer: Timer
var _fade: Tween


static func create() -> KitToast:
	var toast := KitToast.new()
	toast.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	center.offset_top = SsokTokens.S4
	toast.add_child(center)
	toast._center = center
	toast._card = PanelContainer.new()
	toast._card.theme_type_variation = &"ToastPanel"
	toast._card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast._card.hide()
	center.add_child(toast._card)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast._card.add_child(row)
	row.add_child(Kit.status_icon("check"))
	toast._label = Kit.label("")
	toast._label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	toast._label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(toast._label)
	toast._timer = Timer.new()
	toast._timer.one_shot = true
	toast._timer.wait_time = SsokTokens.TOAST_SECONDS
	toast._timer.ignore_time_scale = true
	toast._timer.timeout.connect(toast._card.hide)
	toast.add_child(toast._timer)
	return toast


func set_top_inset(pixels: float) -> void:
	_center.offset_top = pixels


func show_message(message: String, status_line: Label = null) -> void:
	_label.text = message
	if status_line != null:
		status_line.text = message
	announced.emit(message)
	_card.modulate.a = 0.95
	_card.show()
	if _fade != null and _fade.is_running():
		_fade.kill()
	_fade = create_tween()
	_fade.set_ignore_time_scale()
	_fade.tween_property(_card, "modulate:a", 1.0, SsokTokens.MOTION_SECONDS)
	_timer.start()


func is_showing() -> bool:
	return _card.visible
