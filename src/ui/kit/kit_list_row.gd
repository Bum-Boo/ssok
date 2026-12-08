class_name KitListRow
extends PanelContainer


static func create(title: String, caption: String = "", thumbnail: Texture2D = null, dot: Color = Color.TRANSPARENT, action: KitButton = null, destination_thumbnail: Texture2D = null) -> KitListRow:
	var entry := KitListRow.new()
	entry.theme_type_variation = &"ListRow"
	var row := HBoxContainer.new()
	entry.add_child(row)
	if dot.a > 0.0:
		var mark := Panel.new()
		mark.add_theme_stylebox_override(&"panel", SsokThemeBuilder.box(dot))
		mark.custom_minimum_size = Vector2(SsokTokens.S2, SsokTokens.S2)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(mark)
	if thumbnail != null:
		row.add_child(_thumbnail(thumbnail))
	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(labels)
	var heading: Label = Kit.label(title)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	labels.add_child(heading)
	if not caption.is_empty():
		var detail: Label = Kit.label(caption, SsokType.CAPTION)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		labels.add_child(detail)
	if destination_thumbnail != null:
		row.add_child(_thumbnail(destination_thumbnail))
	if action != null:
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(action)
	return entry


static func _thumbnail(texture: Texture2D) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(40, 32)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture
