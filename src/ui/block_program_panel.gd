class_name BlockProgramPanel
extends VBoxContainer

signal source_requested
var apply_source: Callable

var profile: BoardProfile = BoardProfile.new()
var instructions: Array = []
var rows: VBoxContainer
var operation_picker: OptionButton
var feedback: Label
var _source_at_load: String = ""
var _instructions_at_load: Array = []
var _read_confirmation: ConfirmationDialog
var scroll: ScrollContainer
var read_button: Button
var apply_button: Button


func _ready() -> void:
	scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	var caption := Label.new()
	caption.text = "Build a program with blocks"
	caption.label_settings = SsokTheme.title_settings()
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(caption)
	read_button = SsokTheme.button("Read from code", "code-xml")
	read_button.name = "ReadFromCode"
	read_button.pressed.connect(_request_read)
	content.add_child(read_button)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	content.add_child(rows)
	var add_row := HBoxContainer.new()
	content.add_child(add_row)
	operation_picker = OptionButton.new()
	operation_picker.fit_to_longest_item = false
	operation_picker.clip_text = true
	operation_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for descriptor: Dictionary in profile.api:
		operation_picker.add_item(descriptor.label)
	add_row.add_child(operation_picker)
	var add_button: Button = SsokTheme.button("Add block", "")
	add_button.tooltip_text = "Add block"
	add_button.pressed.connect(_add_block)
	add_row.add_child(add_button)
	apply_button = SsokTheme.button("Apply blocks to code", "code-xml")
	apply_button.name = "ApplyBlocks"
	apply_button.pressed.connect(_apply)
	content.add_child(apply_button)
	feedback = Label.new()
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_size_override("font_size", SsokTheme.font_size(12))
	feedback.max_lines_visible = 2
	feedback.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	content.add_child(feedback)
	_read_confirmation = ConfirmationDialog.new()
	_read_confirmation.title = "Keep your changes?"
	_read_confirmation.dialog_text = "Replace unapplied blocks with the current code?"
	_read_confirmation.confirmed.connect(func() -> void: source_requested.emit())
	add_child(_read_confirmation)


## Colour bar of a block: what kind of thing it does.
static func kind_color_of(op: String) -> Color:
	if op in ["while", "if", "elif", "else", "for", "break", "sleep"]:
		return SsokTheme.SHAFT
	if op in ["button_pressed", "line_value", "line_dark", "distance", "sensor_value", "variable"]:
		return Color("3d7dd8")
	if op in ["servo", "led", "button", "line_sensor", "motor", "motor_pair", "sonar"]:
		return SsokTheme.TEXT_DIM
	return SsokTheme.ACCENT


func has_draft() -> bool:
	return instructions != _instructions_at_load


func _request_read() -> void:
	if has_draft():
		_read_confirmation.popup_centered()
	else:
		source_requested.emit()


func read_source(source: String) -> bool:
	var result: Dictionary = ServoProgram.parse(source, profile)
	if result.has("error"):
		SsokLocale.bind(feedback, result.error)
		return false
	_source_at_load = source
	instructions = result.instructions
	_instructions_at_load = instructions.duplicate(true)
	_rebuild()
	SsokLocale.bind(feedback, "Blocks are ready. Apply them to update the code; “Run” starts the robot.")
	return true


func reset_source(source: String) -> void:
	instructions.clear()
	_instructions_at_load.clear()
	_source_at_load = ""
	_rebuild()
	read_source(source)


func _add_block() -> void:
	var item: Dictionary = profile.defaults(profile.api[operation_picker.selected].id)
	instructions.append(item)
	if item.op in ["if", "while"]:
		instructions.append({"op": "raw", "raw": "    pass", "indent": 4})
	_rebuild()


func _rebuild() -> void:
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for index: int in instructions.size():
		var item: Dictionary = instructions[index]
		if item.op == "raw":
			if not item.raw.strip_edges().is_empty() and not item.raw.strip_edges().begins_with("#") and not item.raw.begins_with("from "):
				var code := Label.new()
				code.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				SsokLocale.bind(code, "Code block\n%s", [item.raw])
				code.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				rows.add_child(code)
			continue
		var card := VBoxContainer.new()
		card.set_meta("op", item.op)
		rows.add_child(card)
		card.set_meta("source_line", index + 1)
		# Each block is a filled card with a colour bar for its kind. Execution feedback is an
		# outline, so it never tints the learner's inputs or resembles a primary action.
		var kind_color: Color = kind_color_of(item.op)
		card.draw.connect(func() -> void:
			var area := Rect2(Vector2(float(int(item.get("indent", 0)) * 4), -3.0), Vector2(card.size.x - float(int(item.get("indent", 0)) * 4), card.size.y + 6.0))
			card.draw_rect(area, SsokTheme.BG_RAISED)
			card.draw_rect(Rect2(area.position, Vector2(5.0, area.size.y)), kind_color)
			if card.get_meta("executing", false):
				card.draw_rect(area, SsokTheme.ACCENT, false, 2.0))
		var heading := HFlowContainer.new()
		card.add_child(heading)
		var label := Label.new()
		var indent := Control.new()
		indent.custom_minimum_size.x = int(item.get("indent", 0)) * 4 + 12
		heading.add_child(indent)
		label.text = {"sonar": "Link sensor", "motor_on": "Drive motor"}.get(item.op, profile.operation(item.op).label)
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		heading.add_child(label)
		var remove_button: Button = SsokTheme.button("", "trash")
		remove_button.theme_type_variation = &"QuietButton"
		remove_button.tooltip_text = "Remove block"
		remove_button.pressed.connect(func() -> void:
			instructions.remove_at(index)
			_rebuild())
		heading.add_child(remove_button)
		for parameter: Dictionary in profile.operation(item.op).arguments:
			var row := HBoxContainer.new()
			heading.add_child(row)
			var name_label := Label.new()
			name_label.text = parameter.name
			if parameter.name in ["name", "expression", "direction", "mode"]:
				name_label.text = ""
			elif parameter.name == "speed":
				name_label.text = "%"
			elif parameter.name in ["trigger", "echo"]:
				name_label.text = "T" if parameter.name == "trigger" else "E"
				name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			elif parameter.name == "angle":
				name_label.text = "°"
			elif parameter.name == "seconds":
				name_label.text = "ms" if profile.sleep_unit_seconds == 0.001 else "s"
			name_label.visible = not name_label.text.is_empty()
			row.add_child(name_label)
			if parameter.type == "choice":
				var picker := OptionButton.new()
				for option: String in parameter.choices:
					picker.add_item(option)
				picker.select(parameter.choices.find(item.args[parameter.name]))
				picker.item_selected.connect(func(selected: int) -> void:
					item.args[parameter.name] = parameter.choices[selected]
					item.erase("raw"))
				picker.tooltip_text = parameter.name
				row.add_child(picker)
			elif parameter.type in ["identifier", "expression"]:
				var edit := LineEdit.new()
				edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				edit.text = item.args[parameter.name]
				edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				edit.text_changed.connect(func(value: String) -> void:
					item.args[parameter.name] = value
					item.erase("raw"))
				edit.name = "Argument_" + parameter.name
				edit.tooltip_text = parameter.name
				edit.custom_minimum_size.x = 64 if parameter.type != "expression" else 150
				row.add_child(edit)
			elif parameter.type == "number":
				var edit := LineEdit.new()
				edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				edit.text = str(item.args[parameter.name])
				edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
				edit.text_changed.connect(func(value: String) -> void:
					item.args[parameter.name] = float(value) if value.is_valid_float() else value
					item.erase("raw"))
				edit.name = "Argument_" + parameter.name
				edit.tooltip_text = parameter.name
				edit.custom_minimum_size.x = 64 if parameter.type != "expression" else 150
				row.add_child(edit)
			else:
				var edit := SpinBox.new()
				edit.min_value = parameter.min
				edit.max_value = parameter.max
				edit.step = 1
				edit.value = item.args[parameter.name]
				edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				edit.value_changed.connect(func(value: float) -> void:
					item.args[parameter.name] = value
					item.erase("raw"))
				edit.name = "Argument_" + parameter.name
				edit.tooltip_text = parameter.name
				edit.custom_minimum_size.x = 64 if parameter.type != "expression" else 150
				row.add_child(edit)
			if parameter.name in ["angle", "seconds", "speed"]:
				row.move_child(name_label, row.get_child_count() - 1)

		heading.move_child(remove_button, heading.get_child_count() - 1)


func _apply() -> bool:
	var result: Dictionary = ServoProgram.generate(instructions, profile)
	if result.has("error"):
		SsokLocale.bind(feedback, result.error)
		return false
	if apply_source.is_valid() and not apply_source.call(result.source):
		return false
	_source_at_load = result.source
	_instructions_at_load = instructions.duplicate(true)
	SsokLocale.bind(feedback, "Code updated. Press “Run” to try your program.")
	return true


func set_profile(value: BoardProfile) -> void:
	profile = value
	operation_picker.clear()
	for descriptor: Dictionary in profile.api:
		operation_picker.add_item(descriptor.label)
	_rebuild()


func highlight_line(line: int) -> void:
	for row: Control in rows.get_children():
		row.set_meta("executing", row.get_meta("source_line", -1) == line)
		row.queue_redraw()
