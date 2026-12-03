class_name KitPartTile
extends KitButton

var part: PartDef
var caption: Label


static func for_part(definition: PartDef, fallback_icon: String) -> KitPartTile:
	var tile := KitPartTile.new()
	tile.part = definition
	tile.theme_type_variation = &"PartTile"
	tile.name = "Part_" + String(definition.id)
	tile.tooltip_text = definition.display_name
	tile.accessibility_name = definition.display_name
	tile.focus_mode = Control.FOCUS_ALL
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.icon = PartCard.thumbnail(definition.id)
	if tile.icon == null:
		tile.icon = SsokTheme.icon(fallback_icon)
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	tile.caption = Kit.label(definition.display_name, SsokType.CAPTION)
	tile.caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile.caption.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	tile.caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(tile.caption)
	tile.caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tile.caption.offset_top = SsokTokens.S7 + SsokTokens.S2
	tile.caption.offset_left = SsokTokens.S1
	tile.caption.offset_right = -SsokTokens.S1
	tile.resized.connect(tile._fit_caption)
	tile.caption.minimum_size_changed.connect(tile._fit_caption)
	tile._fit_caption()
	return tile


func _fit_caption() -> void:
	custom_minimum_size = Vector2(SsokTokens.S7, SsokTokens.S7 + SsokTokens.S3 + maxf(40, caption.get_minimum_size().y))


func _update_size() -> void:
	_fit_caption()


func _make_custom_tooltip(_content: String) -> Object:
	var card := PartCard.new()
	card.definition = part
	card.custom_minimum_size.x = 280
	return card
