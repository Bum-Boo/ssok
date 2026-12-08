class_name KitSelect
extends OptionButton


static func create(captions: PackedStringArray = []) -> KitSelect:
	var control := KitSelect.new()
	control.theme_type_variation = &"Select"
	control.fit_to_longest_item = false
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for caption: String in captions:
		control.add_item(caption)
	return control


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_update_size)
	_update_size()


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_update_size)


func _update_size() -> void:
	custom_minimum_size.y = SsokTokens.hit_height(self, SsokTokens.MEDIUM)
