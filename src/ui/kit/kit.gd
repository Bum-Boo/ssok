class_name Kit
extends RefCounted


static func button(text: String, icon: String = "", variant: StringName = &"secondary", height: int = SsokTokens.MEDIUM) -> KitButton:
	return KitButton.create(text, icon, variant, height)


static func icon_button(icon: String, tooltip: String, height: int = SsokTokens.SMALL) -> KitButton:
	return KitButton.icon_button(icon, tooltip, height)


static func label(text: String, role: StringName = SsokType.BODY) -> Label:
	var control := Label.new()
	control.text = text
	control.theme_type_variation = StringName("Type%s" % role)
	return control


static func spacing(container: Container, horizontal: int, vertical: int = -1) -> void:
	# A named Theme variation keeps spacing independent of preference changes.
	container.theme_type_variation = SsokThemeBuilder.spacing_name(container.get_class(), horizontal, vertical)


static func badge(text: String) -> Label:
	var control: Label = label(text, SsokType.CAPTION)
	control.theme_type_variation = &"Badge"
	return control


static func field(caption: String, input: LineEdit) -> VBoxContainer:
	var field_box := VBoxContainer.new()
	var label_control: Label = label(caption, SsokType.CAPTION)
	field_box.add_child(label_control)
	field_box.add_child(input)
	input.accessibility_labeled_by_nodes = [input.get_path_to(label_control)]
	input.custom_minimum_size.y = SsokTokens.MEDIUM
	return field_box


static func number(low: float, high: float, step: float, initial: float = NAN, decrease_hint: String = "−", increase_hint: String = "+") -> KitNumber:
	return KitNumber.create(low, high, step, initial, decrease_hint, increase_hint)


static func status_icon(icon: String) -> TextureRect:
	var control := TextureRect.new()
	control.theme_type_variation = &"StatusIcon"
	control.texture = SsokTheme.icon(icon)
	control.custom_minimum_size = Vector2(16, 16)
	control.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	control.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.theme_changed.connect(func() -> void: control.self_modulate = control.get_theme_color(&"modulate"))
	return control
