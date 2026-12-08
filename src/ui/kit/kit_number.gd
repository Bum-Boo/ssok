class_name KitNumber
extends HBoxContainer

signal value_changed(value: float)
signal committed(value: float)

var field: LineEdit
var decrease: KitButton
var increase: KitButton
var minimum: float
var maximum: float
var step: float
var value: float:
	get:
		return _value
	set(next):
		_set_value(next)
var _value: float


static func create(low: float, high: float, increment: float, initial: float, decrease_hint: String, increase_hint: String) -> KitNumber:
	assert(is_finite(low) and is_finite(high) and high >= low and is_finite(increment) and increment > 0.0)
	var number := KitNumber.new()
	number.minimum = low
	number.maximum = high
	number.step = increment
	number.decrease = KitButton.icon_button("minus", decrease_hint, SsokTokens.MEDIUM)
	number.increase = KitButton.icon_button("plus", increase_hint, SsokTokens.MEDIUM)
	number.field = LineEdit.new()
	number.field.theme_type_variation = &"NumberField"
	number.field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	number.field.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	number.add_child(number.decrease)
	number.add_child(number.field)
	number.add_child(number.increase)
	number.decrease.pressed.connect(func() -> void: number._move_by_step(-1))
	number.increase.pressed.connect(func() -> void: number._move_by_step(1))
	number.field.text_submitted.connect(func(_text: String) -> void: number.commit())
	number.field.focus_exited.connect(number.commit)
	number._set_value(initial if is_finite(initial) else low)
	return number


func commit() -> void:
	var entered: String = field.text.strip_edges()
	if entered.is_valid_float() and is_finite(entered.to_float()):
		value = entered.to_float()
	else:
		_update_field()
	committed.emit(_value)


func _set_value(next: float) -> void:
	if not is_finite(next):
		return
	var bounded: float = clampf(next, minimum, maximum)
	if bounded < maximum:
		bounded = clampf(snappedf(bounded - minimum, step) + minimum, minimum, maximum)
	var changed: bool = not is_equal_approx(bounded, _value)
	_value = bounded
	_update_field()
	if changed:
		value_changed.emit(_value)


func _move_by_step(direction: int) -> void:
	var index: float = (_value - minimum) / step
	var next_index: float = floorf(index + 0.00001) + 1 if direction > 0 else ceilf(index - 0.00001) - 1
	value = minimum + next_index * step


func _update_field() -> void:
	field.text = String.num(_value)
	decrease.disabled = is_equal_approx(_value, minimum)
	increase.disabled = is_equal_approx(_value, maximum)
