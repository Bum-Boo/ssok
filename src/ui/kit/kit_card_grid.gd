class_name KitCardGrid
extends GridContainer

signal item_selected(index: int)
signal item_activated(index: int)

var _selected: int = -1
var _group := ButtonGroup.new()
var item_count: int:
	get:
		return get_item_count()


func _ready() -> void:
	resized.connect(_fit_columns)
	_fit_columns()


func clear() -> void:
	_selected = -1
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


func add_item(title: String, caption: String = "") -> void:
	var index: int = get_child_count()
	var card: KitCard = KitCard.create()
	card.custom_minimum_size.x = 220
	add_child(card)
	var content := VBoxContainer.new()
	card.add_child(content)
	var button: KitButton = Kit.button(title, "", &"ghost")
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.clip_text = true
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.toggle_mode = true
	button.button_group = _group
	button.pressed.connect(func() -> void:
		if _selected == index:
			item_activated.emit(index)
		else:
			_selected = index
			item_selected.emit(index))
	content.add_child(button)
	if not caption.is_empty():
		var label: Label = Kit.label(caption, SsokType.CAPTION)
		label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(label)
	_fit_columns.call_deferred()


func select(index: int) -> void:
	if index < 0 or index >= get_child_count():
		return
	_selected = index
	var button: BaseButton = get_child(index).get_child(0).get_child(0)
	button.set_pressed_no_signal(true)


func get_selected_items() -> PackedInt32Array:
	return [_selected] if _selected >= 0 else []


func get_item_count() -> int:
	return get_child_count()


func get_item_text(index: int) -> String:
	var button: Button = get_child(index).get_child(0).get_child(0)
	return button.text


func _fit_columns() -> void:
	columns = maxi(1, floori(size.x / (220 + SsokTokens.S2)))
