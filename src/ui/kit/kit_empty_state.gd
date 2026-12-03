class_name KitEmptyState
extends VBoxContainer


static func create(icon: String, heading: String, description: String, action: KitButton = null) -> KitEmptyState:
	var state := KitEmptyState.new()
	var picture: TextureRect = Kit.status_icon(icon)
	picture.custom_minimum_size = Vector2(SsokTokens.S6, SsokTokens.S6)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	state.add_child(picture)
	var title: Label = Kit.label(heading, SsokType.SECTION)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	state.add_child(title)
	var body: Label = Kit.label(description)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	state.add_child(body)
	if action != null:
		action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		state.add_child(action)
	return state
