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
	var control: KitButton = Kit.button(text, icon_name, &"ghost")
	control.custom_minimum_size.x = 36 if text.length() <= 2 else 80
	control.focus_mode = Control.FOCUS_ALL
	control.clip_text = true
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	control.tooltip_text = text
	return control
