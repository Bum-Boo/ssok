class_name KitStepper
extends HBoxContainer

const NUMBERS: PackedStringArray = ["①", "②", "③", "④"]

signal phase_requested(index: int)

var buttons: Array[Button] = []
var _numbers: Array[Label] = []
var _captions: Array[Label] = []
var _checks: Array[TextureRect] = []


static func create(captions: PackedStringArray) -> KitStepper:
	assert(captions.size() == NUMBERS.size())
	var stepper := KitStepper.new()
	for index: int in NUMBERS.size():
		if index > 0:
			var connector := HSeparator.new()
			connector.custom_minimum_size.x = SsokTokens.S2
			connector.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			stepper.add_child(connector)
		var button: KitButton = Kit.button("", "", &"ghost", SsokTokens.SMALL)
		button.theme_type_variation = &"PhaseButton"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void: stepper.phase_requested.emit(index))
		stepper.add_child(button)
		stepper.buttons.append(button)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.add_child(row)
		var number := Kit.badge(NUMBERS[index])
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(number)
		stepper._numbers.append(number)
		var caption: Label = Kit.label(captions[index], SsokType.CAPTION)
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.clip_text = true
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.tooltip_text = captions[index]
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(caption)
		stepper._captions.append(caption)
		var check: TextureRect = Kit.status_icon("check")
		check.hide()
		row.add_child(check)
		stepper._checks.append(check)
	return stepper


func set_progress(current: int, completed: PackedByteArray) -> void:
	for index: int in _numbers.size():
		var done: bool = index < completed.size() and completed[index] != 0
		buttons[index].theme_type_variation = &"PhaseCurrentButton" if index == current else &"PhaseButton"
		_numbers[index].theme_type_variation = &"StepperCurrent" if index == current else &"Badge"
		_captions[index].theme_type_variation = &"StepperCurrentLabel" if index == current else &"TypeCaption"
		_checks[index].visible = done



func show_captions(show_text: bool) -> void:
	for caption: Label in _captions:
		caption.visible = show_text


func flash(index: int) -> void:
	var label: Label = _numbers[index]
	label.modulate.a = 0.5
	create_tween().tween_property(label, "modulate:a", 1.0, SsokTokens.MOTION_SECONDS)


func set_phase_detail(index: int, progress: String) -> void:
	for step: int in _captions.size():
		_captions[step].text = tr(WorkshopGuide.NAMES[step]) + (" " + progress if step == index else "")
