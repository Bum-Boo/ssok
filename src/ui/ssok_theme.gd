class_name SsokTheme
extends RefCounted

## Shared palette, typography and visible focus states for the workshop UI.

static var BG: Color = SsokTokens.DARK[&"surface"]
static var BG_RAISED: Color = SsokTokens.DARK[&"surface.tint"]
static var BG_SUNKEN: Color = SsokTokens.DARK[&"surface"]
static var ACCENT: Color = SsokTokens.DARK[&"accent"]
static var ACCENT_DOWN: Color = SsokTokens.DARK[&"accent.tint"]
static var TEXT: Color = SsokTokens.DARK[&"ink"]
static var TEXT_DIM: Color = SsokTokens.DARK[&"ink.muted"]
static var BORDER: Color = SsokTokens.DARK[&"line"]
static var ERROR: Color = SsokTokens.DARK[&"danger"]
static var SHAFT: Color = SsokTokens.DARK[&"warning"]
static var POWER_WIRE: Color = SsokTokens.DARK[&"wire.power"]
static var SIGNAL_WIRE: Color = SsokTokens.DARK[&"wire.signal"]
static var ui_scale: float = 1.0
static var code_scale: float = 1.0
static var dark: bool = true


static func palette() -> Dictionary:
	return {"BG": BG, "BG_RAISED": BG_RAISED, "BG_SUNKEN": BG_SUNKEN, "ACCENT": ACCENT, "ACCENT_DOWN": ACCENT_DOWN, "TEXT": TEXT, "TEXT_DIM": TEXT_DIM, "BORDER": BORDER, "ERROR": ERROR, "SHAFT": SHAFT}


static func configure(use_dark: bool, text_scale: float, source_scale: float) -> void:
	dark = use_dark
	ui_scale = text_scale
	code_scale = source_scale
	var tokens: Dictionary = SsokTokens.palette(dark)
	BG = tokens[&"surface"]
	BG_RAISED = tokens[&"surface.tint"]
	BG_SUNKEN = BG
	ACCENT = tokens[&"accent"]
	ACCENT_DOWN = tokens[&"accent.tint"]
	TEXT = tokens[&"ink"]
	TEXT_DIM = tokens[&"ink.muted"]
	BORDER = tokens[&"line"]
	ERROR = tokens[&"danger"]
	SHAFT = tokens[&"warning"]
	POWER_WIRE = tokens[&"wire.power"]
	SIGNAL_WIRE = tokens[&"wire.signal"]


static func font_size(base: int) -> int:
	# Preserve existing screen layouts until their roles are migrated to SsokType.
	var tier: int = 14 if base <= 14 else (16 if base <= 22 else 28)
	return roundi(tier * ui_scale)


static func remember(node: Node) -> void:
	# Overrides retain their semantic role and unscaled size across preference changes.
	if node is Control or node is Window:
		var colors: Dictionary = node.get_meta("ssok_colors", {})
		var sizes: Dictionary = node.get_meta("ssok_sizes", {})
		var styles: Dictionary = node.get_meta("ssok_styles", {})
		for property: Dictionary in node.get_property_list():
			var name: String = property.name
			if name.begins_with("theme_override_colors/") and not colors.has(name):
				var role: String = _color_role(node.get(name))
				if not role.is_empty():
					colors[name] = role
			elif name.begins_with("theme_override_font_sizes/") and not sizes.has(name) and node.has_theme_font_size_override(name.get_slice("/", 1)):
				sizes[name] = float(node.get(name)) / ui_scale
			elif name.begins_with("theme_override_styles/") and not styles.has(name):
				var style: Variant = node.get(name)
				if style is StyleBoxFlat:
					var fields: Dictionary = {}
					for field: String in ["bg_color", "border_color"]:
						var role: String = _color_role(style.get(field))
						if not role.is_empty():
							fields[field] = role
					styles[name] = fields
		node.set_meta("ssok_colors", colors)
		node.set_meta("ssok_sizes", sizes)
		node.set_meta("ssok_styles", styles)
		if node is Control and node.modulate != Color.WHITE and not node.has_meta("ssok_modulate"):
			var role: String = _color_role(node.modulate)
			if not role.is_empty():
				node.set_meta("ssok_modulate", role)
	if node is Label and node.label_settings != null and not node.has_meta("ssok_label_size"):
		node.set_meta("ssok_label_size", float(node.label_settings.font_size) / ui_scale)
		node.set_meta("ssok_label_color", _color_role(node.label_settings.font_color))
	for child: Node in node.get_children():
		remember(child)


static func adapt(node: Node) -> void:
	if node is Control or node is Window:
		var colors: Dictionary = node.get_meta("ssok_colors", {})
		for name: String in colors:
			node.set(name, palette()[colors[name]])
		var sizes: Dictionary = node.get_meta("ssok_sizes", {})
		for name: String in sizes:
			node.set(name, roundi(float(sizes[name]) * ui_scale))
		var styles: Dictionary = node.get_meta("ssok_styles", {})
		for name: String in styles:
			var style: StyleBoxFlat = node.get(name) as StyleBoxFlat
			if style != null:
				for field: String in styles[name]:
					style.set(field, palette()[styles[name][field]])
		if node is Control and node.has_meta("ssok_modulate"):
			node.modulate = palette()[node.get_meta("ssok_modulate")]
	if node is Label and node.label_settings != null and node.has_meta("ssok_label_size"):
		node.label_settings.font_size = roundi(float(node.get_meta("ssok_label_size")) * ui_scale)
		var role: String = node.get_meta("ssok_label_color", "")
		if not role.is_empty():
			node.label_settings.font_color = palette()[role]
	for child: Node in node.get_children():
		adapt(child)


static func _color_role(value: Variant) -> String:
	if value is Color:
		for role: String in palette():
			if value == palette()[role]:
				return role
	return ""


static func code_highlighter() -> CodeHighlighter:
	var syntax := CodeHighlighter.new()
	syntax.number_color = Color("e6bb84" if dark else "895214")
	syntax.function_color = Color("86b9ef" if dark else "1a558c")
	syntax.symbol_color = TEXT_DIM
	syntax.add_keyword_color("from", Color("c9a1ee" if dark else "70449b"))
	syntax.add_keyword_color("import", Color("c9a1ee" if dark else "70449b"))
	syntax.add_keyword_color("Servo", ACCENT)
	syntax.add_color_region("#", "", Color("8193a7" if dark else "526273"), true)
	return syntax


static func build() -> Theme:
	var theme: Theme = SsokThemeBuilder.build(dark, ui_scale, code_scale)
	# Existing screens use this variation for captions. Kit Section labels use the new role.
	theme.set_type_variation(&"SectionLabel", &"TypeCaption")
	return theme


static func icon(name: String) -> Texture2D:
	if name == "sparkles":
		name = "lightbulb"
	return load("res://assets/icons/lucide/" + name + ".svg") as Texture2D


static func button(text: String, icon_name: String = "") -> Button:
	var control := Button.new()
	control.text = text
	control.custom_minimum_size.y = 36
	control.custom_minimum_size.x = 36 if text.length() <= 2 else 80
	control.focus_mode = Control.FOCUS_ALL
	control.clip_text = true
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	control.tooltip_text = text
	if not icon_name.is_empty():
		control.icon = icon(icon_name)
	return control


static func title_settings() -> LabelSettings:
	var settings := LabelSettings.new()
	settings.font = SsokType.font(SsokType.SECTION)
	settings.font_size = SsokType.size(SsokType.SECTION, ui_scale)
	settings.line_spacing = SsokType.line_spacing(SsokType.SECTION, ui_scale)
	settings.font_color = TEXT
	return settings


static func dim_settings() -> LabelSettings:
	var settings := LabelSettings.new()
	settings.font = SsokType.font(SsokType.CAPTION)
	settings.font_size = SsokType.size(SsokType.CAPTION, ui_scale)
	settings.line_spacing = SsokType.line_spacing(SsokType.CAPTION, ui_scale)
	settings.font_color = TEXT_DIM
	return settings
