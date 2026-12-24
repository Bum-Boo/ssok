class_name KitSegmented
extends TabBar


static func create(captions: PackedStringArray) -> KitSegmented:
	var tabs := KitSegmented.new()
	tabs.theme_type_variation = &"Segmented"
	tabs.focus_mode = Control.FOCUS_ALL
	tabs.max_tab_width = 0
	tabs.clip_tabs = true
	for caption: String in captions:
		tabs.add_tab(caption)
	return tabs


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_update_size)
	_update_size()


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_update_size)


func _update_size() -> void:
	custom_minimum_size.y = SsokTokens.hit_height(self, SsokTokens.MEDIUM)
