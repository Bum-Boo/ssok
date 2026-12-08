class_name SsokType
extends RefCounted

const DISPLAY: StringName = &"Display"
const TITLE: StringName = &"Title"
const SECTION: StringName = &"Section"
const BODY: StringName = &"Body"
const CAPTION: StringName = &"Caption"
const CODE: StringName = &"Code"

const SIZES: Dictionary = {DISPLAY: 28, TITLE: 20, SECTION: 17, BODY: 15, CAPTION: 14, CODE: 14}
const LEADING: Dictionary = {DISPLAY: 1.25, TITLE: 1.3, SECTION: 1.35, BODY: 1.6, CAPTION: 1.5, CODE: 1.5}


static func size(role: StringName, scale: float = 1.0) -> int:
	return roundi(int(SIZES[role]) * scale)


static func resolved_size(control: Control) -> int:
	return control.get_theme_font_size(&"font_size")


static func font(role: StringName, medium: bool = false) -> Font:
	SsokLocale.update_fonts()
	match role:
		DISPLAY:
			return SsokLocale.ui_display_font
		TITLE, SECTION:
			return SsokLocale.ui_bold_font
		CODE:
			return SsokLocale.code_font
	return SsokLocale.ui_medium_font if medium else SsokLocale.ui_font


static func line_spacing(role: StringName, scale: float = 1.0, medium: bool = false) -> int:
	var pixels: int = size(role, scale)
	return roundi(float(LEADING[role]) * pixels - font(role, medium).get_height(pixels))


static func measurements_font() -> Font:
	SsokLocale.update_fonts()
	return SsokLocale.ui_measurements_font
