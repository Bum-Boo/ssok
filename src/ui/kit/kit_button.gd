class_name KitButton
extends Button

const VARIANTS: Dictionary = {
	&"primary": &"PrimaryButton", &"secondary": &"SecondaryButton",
	&"ghost": &"QuietButton", &"danger": &"DangerButton", &"icon": &"IconButton",
}

var _height: int = SsokTokens.MEDIUM


static func create(caption: String, icon_name: String = "", variant: StringName = &"secondary", height: int = SsokTokens.MEDIUM) -> KitButton:
	var button := KitButton.new()
	button.text = caption
	button.theme_type_variation = VARIANTS[variant]
	button._height = height
	button.custom_minimum_size.y = height
	button.tooltip_text = caption
	if not icon_name.is_empty():
		button.icon = SsokTheme.icon(icon_name)
	return button


static func icon_button(icon_name: String, description: String, height: int = SsokTokens.SMALL) -> KitButton:
	var button: KitButton = create("", icon_name, &"icon", height)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = description
	button.accessibility_name = description
	button.custom_minimum_size.x = height
	return button


func _enter_tree() -> void:
	get_viewport().size_changed.connect(_update_size)
	_update_size()


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_update_size)


func _update_size() -> void:
	var height: int = SsokTokens.hit_height(self, _height)
	custom_minimum_size.y = height
	if theme_type_variation == &"IconButton":
		custom_minimum_size.x = height
