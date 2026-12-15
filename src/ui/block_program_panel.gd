class_name BlockProgramPanel
extends VBoxContainer

signal source_requested
var apply_source: Callable
var read_editor: Callable
var auto_apply_allowed: Callable
var stage_mode: bool
var dialog_host: Control

var profile: BoardProfile = BoardProfile.new()
var instructions: Array = []
var rows: VBoxContainer
var palette: VBoxContainer
var _conflict: VBoxContainer
var _selected: int = -1
var _debounce: Timer
var feedback: Label
var _source_at_load: String = ""
var _instructions_at_load: Array = []
var _read_confirmation: KitConfirm
var scroll: ScrollContainer
var read_button: Button


func _ready() -> void:
	custom_minimum_size.x = 360
	_debounce = Timer.new()
	_debounce.wait_time = 0.3
	_debounce.one_shot = true
	_debounce.timeout.connect(_try_auto_apply)
	add_child(_debounce)
	scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	var caption: Label = Kit.label("Build a program with blocks", SsokType.SECTION)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(caption)
	var actions := HBoxContainer.new()
	content.add_child(actions)
	read_button = Kit.button("Read from code", "code-xml")
	read_button.name = "ReadFromCode"
	read_button.pressed.connect(_request_read)
	actions.add_child(read_button)
	if not stage_mode:
		var menu := MenuButton.new()
		menu.icon = SsokTheme.icon("ellipsis")
		menu.tooltip_text = "Block options"
		menu.accessibility_name = menu.tooltip_text
		menu.custom_minimum_size = Vector2(SsokTokens.MEDIUM, SsokTokens.MEDIUM)
		menu.get_popup().add_item("Apply blocks to code")
		menu.get_popup().id_pressed.connect(func(_id: int) -> void: _apply())
		actions.add_child(menu)
	_conflict = VBoxContainer.new()
	_conflict.hide()
	content.add_child(_conflict)
	var warning: Label = Kit.label("You edited the code directly.", SsokType.CAPTION)
	warning.theme_type_variation = &"WarningLabel"
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_conflict.add_child(warning)
	var choices := HFlowContainer.new()
	_conflict.add_child(choices)
	var replace: Button = Kit.button("Replace code with blocks")
	var keep: Button = Kit.button("Keep code", "", &"ghost")
	replace.pressed.connect(func() -> void: _apply(true))
	keep.pressed.connect(_keep_code)
	choices.add_child(replace)
	choices.add_child(keep)
	palette = VBoxContainer.new()
	content.add_child(palette)
	_build_palette()
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(rows)
	feedback = Kit.label("", SsokType.CAPTION)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(feedback)
	_read_confirmation = KitConfirm.create_confirmation("Keep your changes?", "Replace unapplied blocks with the current code?")
	_read_confirmation.confirmed.connect(func() -> void: source_requested.emit())
	(dialog_host if dialog_host != null else self).add_child(_read_confirmation)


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
		_read_confirmation.ask()
	else:
		source_requested.emit()


func read_source(source: String) -> bool:
	var result: Dictionary = ServoProgram.parse(source, profile)
	if result.has("error"):
		SsokLocale.bind(feedback, result.error)
		return false
	_debounce.stop()
	_selected = -1
	_conflict.hide()
	_source_at_load = source
	instructions = result.instructions
	_instructions_at_load = instructions.duplicate(true)
	_rebuild()
	SsokLocale.bind(feedback, "Blocks update the code as you edit. Press “Run” to start the robot.")
	return true


func reset_source(source: String) -> void:
	instructions.clear()
	_instructions_at_load.clear()
	_source_at_load = ""
	_rebuild()
	read_source(source)


func _build_palette() -> void:
	for child: Node in palette.get_children():
		palette.remove_child(child)
		child.queue_free()
	var groups: Dictionary = {}
	for key: String in ["Motion", "Sensors", "Flow", "Wait"]:
		palette.add_child(Kit.label(key, SsokType.CAPTION))
		var group := HFlowContainer.new()
		palette.add_child(group)
		groups[key] = group
	for descriptor: Dictionary in profile.api:
		var op: String = descriptor.id
		var key: String = "Motion"
		if op == "sleep":
			key = "Wait"
		elif op in ["if", "elif", "else", "while", "for", "break", "variable"]:
			key = "Flow"
		elif op in ["button", "button_pressed", "line_sensor", "line_value", "line_dark", "sonar", "distance", "sensor_value"]:
			key = "Sensors"
		var chip: KitButton = Kit.button(descriptor.label, "", &"ghost", SsokTokens.SMALL)
		chip.theme_type_variation = &"PaletteChip"
		chip.name = "BlockChip_" + op
		chip.icon = _color_chip(kind_color_of(op))
		chip.pressed.connect(_add_block.bind(op))
		groups[key].add_child(chip)


func _color_chip(color: Color) -> Texture2D:
	var image: Image = Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


func _add_block(op: String) -> void:
	var item: Dictionary = profile.defaults(op)
	var index: int = instructions.size()
	if _selected >= 0 and _selected < instructions.size():
		var selected: Dictionary = instructions[_selected]
		if selected.op in ["if", "elif", "else", "while", "for"]:
			index = _selected + 1
			item.indent = int(selected.get("indent", 0)) + 4
			if index < instructions.size() and instructions[index].get("raw", "").strip_edges() == "pass":
				instructions.remove_at(index)
		else:
			index = _block_end(_selected)
			item.indent = int(selected.get("indent", 0))
	instructions.insert(index, item)
	if item.op in ["if", "elif", "else", "while", "for"]:
		_add_pass(index)
	_selected = index
	_rebuild()
	_changed()


func _block_end(index: int) -> int:
	var indent: int = int(instructions[index].get("indent", 0))
	var end: int = index + 1
	while end < instructions.size() and int(instructions[end].get("indent", 0)) > indent:
		end += 1
	return end


func _add_pass(index: int) -> void:
	var indent: int = int(instructions[index].get("indent", 0)) + 4
	instructions.insert(index + 1, {"op": "raw", "raw": " ".repeat(indent) + "pass", "indent": indent})


func _drag_block(_point: Vector2, index: int, control: Control) -> Variant:
	control.set_drag_preview(Kit.label(profile.operation(instructions[index].op).label))
	return {"panel": get_instance_id(), "index": index}


func _can_drop_block(_point: Vector2, data: Variant, index: int) -> bool:
	return data is Dictionary and data.get("panel", 0) == get_instance_id() and (index < data.index or index >= _block_end(data.index))


func _drop_block(point: Vector2, data: Variant, index: int, control: Control) -> void:
	var item: Dictionary = instructions[index]
	var inside: bool = point.x > 36 and item.op in ["if", "elif", "else", "while", "for"]
	move_block(data.index, index, inside, point.y > control.size.y * 0.5)


func move_block(source: int, destination: int, inside: bool = false, after: bool = false) -> bool:
	if source < 0 or destination < 0 or source >= instructions.size() or destination >= instructions.size():
		return false
	var end: int = _block_end(source)
	if destination >= source and destination < end:
		return false
	var old_indent: int = int(instructions[source].get("indent", 0))
	var target: Dictionary = instructions[destination]
	var nest: bool = inside and target.op in ["if", "elif", "else", "while", "for"]
	var indent: int = int(target.get("indent", 0)) + (4 if nest else 0)
	var moving: Array = instructions.slice(source, end)
	var insert_at: int = destination + 1 if nest else (_block_end(destination) if after else destination)
	for _index: int in moving.size():
		instructions.remove_at(source)
	if source < insert_at:
		insert_at -= moving.size()
	for item: Dictionary in moving:
		item.indent = int(item.get("indent", 0)) - old_indent + indent
		if item.has("raw"):
			item.raw = " ".repeat(item.indent) + String(item.raw).lstrip(" ")
		instructions.insert(insert_at, item)
		insert_at += 1
	_repair_bodies()
	_selected = instructions.find(moving[0])
	_rebuild()
	_changed()
	return true


func _repair_bodies() -> void:
	for index: int in range(instructions.size() - 1, -1, -1):
		if instructions[index].op in ["if", "elif", "else", "while", "for"] and _block_end(index) == index + 1:
			_add_pass(index)


func _changed() -> void:
	update_conflict()
	if auto_apply_allowed.is_valid() and auto_apply_allowed.call():
		_debounce.start()


func update_conflict() -> void:
	if _conflict != null:
		_conflict.visible = has_draft() and read_editor.is_valid() and read_editor.call() != _source_at_load


func _keep_code() -> void:
	if not read_editor.is_valid():
		return
	if not read_source(read_editor.call()):
		_debounce.stop()
		instructions.clear()
		_instructions_at_load.clear()
		_selected = -1
		_conflict.hide()
		_rebuild()


func _try_auto_apply() -> void:
	if has_draft() and is_visible_in_tree() and auto_apply_allowed.is_valid() and auto_apply_allowed.call():
		update_conflict()
		if not _conflict.visible:
			_apply()


func _rebuild() -> void:
	for child: Node in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for index: int in instructions.size():
		var item: Dictionary = instructions[index]
		if item.op == "raw":
			if not item.raw.strip_edges().is_empty() and not item.raw.strip_edges().begins_with("#") and not item.raw.begins_with("from "):
				var code: Label = Kit.label("", SsokType.CODE)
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
		var label: KitButton = Kit.button("", "", &"ghost", SsokTokens.SMALL)
		var indent := Control.new()
		indent.custom_minimum_size.x = int(item.get("indent", 0)) * 4 + 12
		heading.add_child(indent)
		label.text = {"sonar": "Link sensor", "motor_on": "Drive motor"}.get(item.op, profile.operation(item.op).label)
		label.toggle_mode = true
		label.button_pressed = index == _selected
		label.pressed.connect(func() -> void:
			_selected = index
			for sibling: Control in rows.get_children():
				var selector: Variant = sibling.get_meta("selector", null) if sibling.has_meta("selector") else null
				if selector is Button:
					selector.set_pressed_no_signal(selector == label))
		card.set_meta("selector", label)
		label.set_drag_forwarding(_drag_block.bind(index, label), _can_drop_block.bind(index), _drop_block.bind(index, label))
		card.set_drag_forwarding(Callable(), _can_drop_block.bind(index), _drop_block.bind(index, card))
		heading.add_child(label)
		var remove_button: Button = Kit.icon_button("trash", "Remove block")
		remove_button.pressed.connect(func() -> void:
			var end: int = _block_end(index)
			for _removed: int in range(index, end):
				instructions.remove_at(index)
			_repair_bodies()
			_selected = -1
			_rebuild()
			_changed())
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
				name_label.text = "Trigger pin" if parameter.name == "trigger" else "Echo pin"
			elif parameter.name == "angle":
				name_label.text = "Angle (°)"
			elif parameter.name == "seconds":
				name_label.text = "Wait (ms)" if profile.sleep_unit_seconds == 0.001 else "Wait (s)"
			name_label.visible = not name_label.text.is_empty()
			row.add_child(name_label)
			if parameter.type == "choice":
				var picker := KitSelect.create()
				for option: String in parameter.choices:
					picker.add_item(option)
				picker.select(parameter.choices.find(item.args[parameter.name]))
				picker.item_selected.connect(func(selected: int) -> void:
					item.args[parameter.name] = parameter.choices[selected]
					item.erase("raw")
					_changed())
				picker.tooltip_text = parameter.name
				row.add_child(picker)
			elif parameter.type in ["identifier", "expression"]:
				var edit := LineEdit.new()
				edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
				edit.text = item.args[parameter.name]
				edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				edit.text_changed.connect(func(value: String) -> void:
					item.args[parameter.name] = value
					item.erase("raw")
					_changed())
				edit.name = "Argument_" + parameter.name
				edit.tooltip_text = parameter.name
				edit.custom_minimum_size.x = 64 if parameter.type != "expression" else 150
				row.add_child(edit)
			else:
				var step: float = 0.001 if parameter.type == "number" else 1.0
				var number: KitNumber = Kit.number(parameter.min, parameter.max, step, float(item.args[parameter.name]), "Decrease value", "Increase value")
				number.field.name = "Argument_" + parameter.name
				number.field.accessibility_name = name_label.text
				number.field.custom_minimum_size.x = 64
				var sync_value: Callable = func(value: float) -> void:
					var previous: Variant = item.args[parameter.name]
					if not (previous is float or previous is int) or float(previous) != value:
						item.args[parameter.name] = value
						item.erase("raw")
						_changed()
				number.value_changed.connect(sync_value)
				number.committed.connect(sync_value)
				number.field.text_changed.connect(func(value: String) -> void:
					item.args[parameter.name] = value.to_float() if value.is_valid_float() else value
					item.erase("raw")
					_changed())
				row.add_child(number)

		heading.move_child(remove_button, heading.get_child_count() - 1)


func _apply(replace: bool = false) -> bool:
	_debounce.stop()
	var result: Dictionary = ServoProgram.generate(instructions, profile)
	if result.has("error"):
		SsokLocale.bind(feedback, result.error)
		return false
	var parse_error: Dictionary = LearnerProgram.new().parse(result.source)
	if not parse_error.is_empty():
		SsokLocale.bind(feedback, parse_error.error)
		return false
	if apply_source.is_valid():
		var applied: bool = apply_source.call(result.source, true) if replace else apply_source.call(result.source)
		if not applied:
			update_conflict()
			return false
	_source_at_load = result.source
	_instructions_at_load = instructions.duplicate(true)
	_conflict.hide()
	SsokLocale.bind(feedback, "Code updated. Press “Run” to try your program.")
	return true


func set_profile(value: BoardProfile) -> void:
	profile = value
	_build_palette()
	_rebuild()


func highlight_line(line: int) -> void:
	for row: Control in rows.get_children():
		row.set_meta("executing", row.get_meta("source_line", -1) == line)
		row.queue_redraw()
