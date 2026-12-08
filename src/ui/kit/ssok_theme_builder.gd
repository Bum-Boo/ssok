class_name SsokThemeBuilder
extends RefCounted

var _theme: Theme
var _colors: Dictionary
var _scale: float
var _code_scale: float
var _focus: StyleBoxFlat


static func build(dark: bool, text_scale: float = 1.0, code_scale: float = 1.0) -> Theme:
	var builder := SsokThemeBuilder.new()
	builder._theme = Theme.new()
	builder._colors = SsokTokens.palette(dark)
	builder._scale = text_scale
	builder._code_scale = code_scale
	builder._populate()
	return builder._theme


static func apply(root: Control, dark: bool, text_scale: float = 1.0, code_scale: float = 1.0) -> Theme:
	root.theme = build(dark, text_scale, code_scale)
	return root.theme


static func box(fill: Color, padding: int = 0, border: Color = Color.TRANSPARENT, radius: int = SsokTokens.RADIUS) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	style.border_color = border
	style.set_border_width_all(SsokTokens.LINE if border.a > 0.0 else 0)
	return style


func _populate() -> void:
	_theme.default_font = SsokType.font(SsokType.BODY)
	_theme.default_font_size = SsokType.size(SsokType.BODY, _scale)
	_focus = box(Color.TRANSPARENT, 0, _colors[&"accent"])
	_focus.set_border_width_all(SsokTokens.FOCUS_LINE)
	_focus.set_expand_margin_all(SsokTokens.FOCUS_OUTSET)
	_buttons()
	_panels()
	_fields()
	_menus()
	_range_controls()
	_labels()
	_layout_variations()
	_theme.set_constant(&"separation", &"VBoxContainer", SsokTokens.S2)
	_theme.set_constant(&"separation", &"HBoxContainer", SsokTokens.S2)
	_theme.set_constant(&"separation", &"HSeparator", SsokTokens.S2)
	_theme.set_stylebox(&"separator", &"HSeparator", box(_colors[&"line.soft"], 0, Color.TRANSPARENT, 0))


static func spacing_name(type: String, horizontal: int, vertical: int = -1) -> StringName:
	return StringName("%s_%d_%d" % [type, horizontal, maxi(0, vertical)])


func _layout_variations() -> void:
	var gaps: Array[int] = [0, SsokTokens.S1, SsokTokens.S2, SsokTokens.S3, SsokTokens.S4, SsokTokens.S5, SsokTokens.S6]
	for gap: int in gaps:
		for type: String in ["HBoxContainer", "VBoxContainer", "MarginContainer"]:
			var role: StringName = spacing_name(type, gap)
			_theme.set_type_variation(role, type)
			if type == "MarginContainer":
				for side: String in ["left", "right", "top", "bottom"]:
					_theme.set_constant("margin_" + side, role, gap)
			else:
				_theme.set_constant(&"separation", role, gap)
		for vertical: int in gaps:
			for type: String in ["HFlowContainer", "GridContainer"]:
				var role: StringName = spacing_name(type, gap, vertical)
				_theme.set_type_variation(role, type)
				_theme.set_constant(&"h_separation", role, gap)
				_theme.set_constant(&"v_separation", role, vertical)


func _buttons() -> void:
	var ink: Color = _colors[&"ink"]
	var faint: Color = _colors[&"ink.faint"]
	var surface: Color = _colors[&"surface"]
	var tint: Color = _colors[&"surface.tint"]
	var accent: Color = _colors[&"accent"]
	_button_states(&"Button", Color.TRANSPARENT, tint, _colors[&"accent.tint"], ink)
	_theme.set_constant(&"h_separation", &"Button", SsokTokens.S2)
	_theme.set_constant(&"icon_max_width", &"Button", 18)
	_theme.set_font(&"font", &"Button", SsokType.font(SsokType.BODY, true))
	_theme.set_stylebox(&"focus", &"Button", _focus)
	for variation: StringName in [&"PrimaryButton", &"SecondaryButton", &"QuietButton", &"IconButton", &"DangerButton"]:
		_theme.set_type_variation(variation, &"Button")
	_button_states(&"PrimaryButton", accent, _colors[&"accent.hover"], _colors[&"accent.hover"], surface)
	_button_states(&"SecondaryButton", surface, tint, _colors[&"accent.tint"], ink, _colors[&"line"])
	_button_states(&"DangerButton", Color.TRANSPARENT, tint, _colors[&"accent.tint"], _colors[&"danger"])
	for role: StringName in [&"PartTile", &"PaletteChip", &"CaptionButton", &"MenuButtonLabel", &"PhaseButton", &"PhaseCurrentButton"]:
		_theme.set_type_variation(role, &"Button")
	_theme.set_stylebox(&"normal", &"PhaseCurrentButton", box(_colors[&"accent.tint"], SsokTokens.S1))
	_theme.set_constant(&"icon_max_width", &"PartTile", SsokTokens.LARGE)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		_theme.set_color("icon_%s_color" % state, &"PartTile", Color.WHITE)
		_theme.set_color("icon_%s_color" % state, &"PaletteChip", Color.WHITE)
	_theme.set_font_size(&"font_size", &"PartTile", SsokType.size(SsokType.CAPTION, _scale))
	_theme.set_font_size(&"font_size", &"CaptionButton", SsokType.size(SsokType.CAPTION, _scale))
	_theme.set_font_size(&"font_size", &"MenuButtonLabel", SsokType.size(SsokType.SECTION, _scale))
	_theme.set_type_variation(&"TextButtonLink", &"Button")
	_button_states(&"TextButtonLink", Color.TRANSPARENT, tint, _colors[&"accent.tint"], accent)
	for type: StringName in [&"CheckBox", &"CheckButton", &"OptionButton"]:
		_button_states(type, Color.TRANSPARENT, tint, _colors[&"accent.tint"], ink)
		_theme.set_stylebox(&"focus", type, _focus)
	_theme.set_constant(&"icon_max_width", &"CheckButton", 24)
	for state: StringName in [&"checked", &"unchecked", &"checked_disabled", &"unchecked_disabled"]:
		var checked: bool = String(state).begins_with("checked")
		var disabled: bool = String(state).ends_with("disabled")
		var stroke: Color = faint if disabled else (accent if checked else _colors[&"ink.muted"])
		var mark: String = "<path d='M5 10l3 3 7-7' fill='none' stroke='#%s' stroke-width='2'/>" % surface.to_html(false) if checked else ""
		var fill: String = "#" + stroke.to_html(false) if checked else "none"
		var checkbox: String = "<rect x='2' y='2' width='16' height='16' rx='4' fill='%s' stroke='#%s' stroke-width='1.5'/>%s" % [fill, stroke.to_html(false), mark]
		_theme.set_icon(state, &"CheckBox", _texture(20, 20, checkbox))
		var knob_fill: Color = surface if checked else stroke
		for mirrored: bool in [false, true]:
			var knob_x: int = 16 if checked != mirrored else 8
			var toggle: String = "<rect x='1' y='4' width='22' height='12' rx='4' fill='%s' stroke='#%s'/><circle cx='%d' cy='10' r='4' fill='#%s'/>" % [fill, stroke.to_html(false), knob_x, knob_fill.to_html(false)]
			var toggle_state: StringName = String(state).trim_suffix("_disabled") + ("_mirrored" if mirrored else "") + ("_disabled" if disabled else "")
			_theme.set_icon(toggle_state, &"CheckButton", _texture(24, 20, toggle))
	_theme.set_stylebox(&"focus", &"LinkButton", _focus)
	for state: StringName in [&"font_color", &"font_focus_color", &"font_hover_color", &"font_pressed_color"]:
		_theme.set_color(state, &"LinkButton", accent if state == &"font_color" else _colors[&"accent.hover"])


func _button_states(type: StringName, normal: Color, hover: Color, pressed: Color, ink: Color, border: Color = Color.TRANSPARENT) -> void:
	_theme.set_stylebox(&"normal", type, box(normal, SsokTokens.S2, border))
	_theme.set_stylebox(&"hover", type, box(hover, SsokTokens.S2, border))
	_theme.set_stylebox(&"pressed", type, box(pressed, SsokTokens.S2, border))
	_theme.set_stylebox(&"hover_pressed", type, _theme.get_stylebox(&"pressed", type))
	_theme.set_stylebox(&"disabled", type, box(_colors[&"surface.tint"], SsokTokens.S2, border))
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
		var color: Color = _colors[&"ink.faint"] if state == &"disabled" else ink
		_theme.set_color(&"font_color" if state == &"normal" else StringName("font_%s_color" % state), type, color)
		_theme.set_color(StringName("icon_%s_color" % state), type, color)


func _panels() -> void:
	var surface: Color = _colors[&"surface"]
	var line: Color = _colors[&"line"]
	var panel: StyleBoxFlat = box(Color(surface, 0.94), SsokTokens.S3, line)
	_theme.set_stylebox(&"panel", &"PanelContainer", panel)
	_theme.set_stylebox(&"panel", &"Panel", panel)
	var card: StyleBoxFlat = box(surface, SsokTokens.S4, line)
	var floating: StyleBoxFlat = card.duplicate()
	floating.shadow_color = Color(0, 0, 0, 0.08)
	floating.shadow_size = 2
	floating.shadow_offset = Vector2(0, 1)
	for variation: StringName in [&"Card", &"DrawerPanel", &"ModalPanel", &"ToastPanel", &"ListRow"]:
		_theme.set_type_variation(variation, &"PanelContainer")
	_theme.set_stylebox(&"panel", &"Card", card)
	for variation: StringName in [&"PictureCard", &"GoalReadout", &"CoachCard", &"GoalStrip", &"AttachmentMarker"]:
		_theme.set_type_variation(variation, &"Card")
	_theme.set_stylebox(&"panel", &"PictureCard", box(surface, 0, line))
	_theme.set_stylebox(&"panel", &"GoalReadout", box(Color(surface, 0.9), SsokTokens.S2, line))
	_theme.set_stylebox(&"panel", &"CoachCard", box(surface, SsokTokens.S2, line))
	_theme.set_stylebox(&"panel", &"GoalStrip", box(Color(surface, 0.94), SsokTokens.S2, line))
	_theme.set_stylebox(&"panel", &"AttachmentMarker", box(surface, SsokTokens.S1, line, 14))
	_theme.set_type_variation(&"FocusedCard", &"Card")
	_theme.set_stylebox(&"panel", &"FocusedCard", box(surface, SsokTokens.S4, _colors[&"accent"]))
	_theme.set_stylebox(&"panel", &"DrawerPanel", card)
	_theme.set_type_variation(&"DrawerContent", &"PanelContainer")
	_theme.set_stylebox(&"panel", &"DrawerContent", box(Color.TRANSPARENT))
	_theme.set_stylebox(&"panel", &"ModalPanel", floating)
	_theme.set_stylebox(&"panel", &"ToastPanel", floating)
	_theme.set_stylebox(&"panel", &"ListRow", box(surface, SsokTokens.S2, Color.TRANSPARENT, 0))
	_theme.set_stylebox(&"panel", &"AcceptDialog", floating)

	var title_height: int = maxi(SsokTokens.MEDIUM, SsokType.size(SsokType.TITLE, _scale) + SsokTokens.S4)
	var window: StyleBoxFlat = box(surface, 0, line)
	window.expand_margin_top = title_height
	_theme.set_stylebox(&"embedded_border", &"Window", window)
	_theme.set_stylebox(&"embedded_unfocused_border", &"Window", window)
	_theme.set_color(&"title_color", &"Window", _colors[&"ink"])
	_theme.set_color(&"title_unfocused_color", &"Window", _colors[&"ink.muted"])
	_theme.set_font(&"title_font", &"Window", SsokType.font(SsokType.TITLE))
	_theme.set_font_size(&"title_font_size", &"Window", SsokType.size(SsokType.TITLE, _scale))
	_theme.set_constant(&"title_height", &"Window", title_height)
	var close: Texture2D = _path_icon("M6 6l12 12M18 6L6 18", _colors[&"ink"], 20)
	_theme.set_icon(&"close", &"Window", close)
	_theme.set_icon(&"close_pressed", &"Window", close)
	_theme.set_constant(&"close_h_offset", &"Window", close.get_width() + SsokTokens.S2)
	_theme.set_constant(&"close_v_offset", &"Window", roundi((title_height + close.get_height()) * 0.5))

	_theme.set_stylebox(&"panel", &"TooltipPanel", box(_colors[&"ink"], SsokTokens.S2))
	_theme.set_color(&"font_color", &"TooltipLabel", surface)
	_theme.set_font_size(&"font_size", &"TooltipLabel", SsokType.size(SsokType.CAPTION, _scale))


func _fields() -> void:
	var ink: Color = _colors[&"ink"]
	var surface: Color = _colors[&"surface"]
	var tint: Color = _colors[&"surface.tint"]
	for type: StringName in [&"LineEdit", &"TextEdit", &"CodeEdit"]:
		_theme.set_stylebox(&"normal", type, box(surface, SsokTokens.S2, _colors[&"line"]))
		_theme.set_stylebox(&"read_only", type, box(tint, SsokTokens.S2, _colors[&"line"]))
		_theme.set_stylebox(&"focus", type, _focus)
		_theme.set_color(&"font_color", type, ink)
		_theme.set_color(&"font_placeholder_color", type, _colors[&"ink.muted"])
		_theme.set_color(&"font_readonly_color", type, _colors[&"ink.muted"])
		_theme.set_color(&"caret_color", type, _colors[&"accent"])
		_theme.set_color(&"selection_color", type, _colors[&"accent.tint"])
		_theme.set_color(&"font_selected_color", type, ink)
	_theme.set_font(&"font", &"CodeEdit", SsokType.font(SsokType.CODE))
	_theme.set_font_size(&"font_size", &"CodeEdit", SsokType.size(SsokType.CODE, _code_scale))
	_theme.set_constant(&"line_spacing", &"CodeEdit", SsokType.line_spacing(SsokType.CODE, _code_scale))
	_theme.set_color(&"background_color", &"CodeEdit", surface)
	_theme.set_color(&"current_line_color", &"CodeEdit", tint)
	_theme.set_color(&"line_number_color", &"CodeEdit", _colors[&"ink.muted"])
	_theme.set_type_variation(&"NumberField", &"LineEdit")
	_theme.set_font(&"font", &"NumberField", SsokType.measurements_font())
	for direction: String in ["up", "down"]:
		var glyph: Texture2D = _path_icon("m6 15 6-6 6 6" if direction == "up" else "m6 9 6 6 6-6", Color.WHITE, 14)
		for state: String in ["", "_hover", "_pressed", "_disabled"]:
			_theme.set_icon(StringName(direction + state), &"SpinBox", glyph)
			var shade: Color = _colors[&"ink.faint"] if state == "_disabled" else ink
			_theme.set_color(StringName(direction + state + "_icon_modulate"), &"SpinBox", shade)
		for state: String in ["", "_hovered", "_pressed", "_disabled"]:
			var fill: Color = tint if state == "_hovered" else Color.TRANSPARENT
			_theme.set_stylebox(StringName(direction + "_background" + state), &"SpinBox", box(fill))
	_theme.set_constant(&"buttons_width", &"SpinBox", 20)


func _menus() -> void:
	var surface: Color = _colors[&"surface"]
	var tint: Color = _colors[&"surface.tint"]
	var line: Color = _colors[&"line"]
	var ink: Color = _colors[&"ink"]
	var muted: Color = _colors[&"ink.muted"]
	_theme.set_type_variation(&"Select", &"OptionButton")
	_theme.set_stylebox(&"normal", &"OptionButton", box(tint, SsokTokens.S2, line))
	_theme.set_icon(&"arrow", &"OptionButton", _path_icon("m6 9 6 6 6-6", Color.WHITE, 16))
	_theme.set_constant(&"modulate_arrow", &"OptionButton", 1)
	_theme.set_constant(&"arrow_margin", &"OptionButton", SsokTokens.S2)
	var menu: StyleBoxFlat = _theme.get_stylebox(&"panel", &"AcceptDialog").duplicate()
	menu.set_content_margin_all(SsokTokens.S2)
	_theme.set_stylebox(&"panel", &"PopupMenu", menu)
	_theme.set_stylebox(&"hover", &"PopupMenu", box(tint, SsokTokens.S1))
	_theme.set_color(&"font_color", &"PopupMenu", ink)
	_theme.set_color(&"font_hover_color", &"PopupMenu", ink)
	_theme.set_color(&"font_disabled_color", &"PopupMenu", _colors[&"ink.faint"])
	_theme.set_constant(&"v_separation", &"PopupMenu", SsokTokens.S3)
	_theme.set_stylebox(&"panel", &"TabContainer", box(surface))
	for type: StringName in [&"TabContainer", &"TabBar"]:
		_theme.set_stylebox(&"tab_selected", type, box(tint, SsokTokens.S2))
		_theme.set_stylebox(&"tab_unselected", type, box(Color.TRANSPARENT, SsokTokens.S2))
		_theme.set_stylebox(&"tab_hovered", type, box(tint, SsokTokens.S2))
		_theme.set_stylebox(&"tab_focus", type, _focus)
		_theme.set_font(&"font", type, SsokType.font(SsokType.BODY, true))
		_theme.set_color(&"font_selected_color", type, ink)
		_theme.set_color(&"font_unselected_color", type, muted)
		_theme.set_color(&"font_hovered_color", type, ink)
	_theme.set_type_variation(&"Segmented", &"TabBar")
	_theme.set_stylebox(&"tabbar_background", &"Segmented", box(tint))
	_theme.set_stylebox(&"tab_selected", &"Segmented", box(surface, SsokTokens.S2))
	_theme.set_stylebox(&"panel", &"ItemList", box(surface, SsokTokens.S1))
	_theme.set_stylebox(&"focus", &"ItemList", _focus)
	for state: StringName in [&"hovered", &"hovered_selected", &"hovered_selected_focus", &"selected", &"selected_focus"]:
		_theme.set_stylebox(state, &"ItemList", box(tint if state == &"hovered" else _colors[&"accent.tint"], 0, Color.TRANSPARENT, 0))
		_theme.set_color(StringName("font_%s_color" % state), &"ItemList", ink)
	_theme.set_stylebox(&"cursor", &"ItemList", _focus)
	_theme.set_stylebox(&"cursor_unfocused", &"ItemList", box(Color.TRANSPARENT))
	_theme.set_color(&"font_color", &"ItemList", ink)
	_theme.set_color(&"guide_color", &"ItemList", _colors[&"line.soft"])


func _range_controls() -> void:
	var line: Color = _colors[&"line"]
	var accent: Color = _colors[&"accent"]
	for type: StringName in [&"HScrollBar", &"VScrollBar"]:
		var track: StyleBoxFlat = box(Color.TRANSPARENT)
		var first: Side = SIDE_TOP if type == &"HScrollBar" else SIDE_LEFT
		var last: Side = SIDE_BOTTOM if type == &"HScrollBar" else SIDE_RIGHT
		track.set_content_margin(first, SsokTokens.SCROLLBAR * 0.5)
		track.set_content_margin(last, SsokTokens.SCROLLBAR * 0.5)
		_theme.set_stylebox(&"scroll", type, track)
		_theme.set_stylebox(&"scroll_focus", type, _focus)
		_theme.set_stylebox(&"grabber", type, box(line))
		_theme.set_stylebox(&"grabber_highlight", type, box(_colors[&"ink.faint"]))
		_theme.set_stylebox(&"grabber_pressed", type, box(_colors[&"ink.muted"]))
	var track: StyleBoxFlat = box(line, 2)
	_theme.set_stylebox(&"slider", &"HSlider", track)
	_theme.set_stylebox(&"grabber_area", &"HSlider", box(accent, 2))
	_theme.set_stylebox(&"grabber_area_highlight", &"HSlider", box(accent, 2))
	for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_disabled"]:
		var fill: Color = _colors[&"ink.faint"] if state == &"grabber_disabled" else accent
		var diameter: int = 15 if state == &"grabber_highlight" else 13
		_theme.set_icon(state, &"HSlider", _texture(16, 16, "<rect x='1' y='1' width='%d' height='%d' rx='4' fill='#%s'/>" % [diameter, diameter, fill.to_html(false)]))
	_theme.set_icon(&"tick", &"HSlider", _texture(2, 4, "<path d='M1 0v4' stroke='#%s'/>" % line.to_html(false)))
	_theme.set_stylebox(&"background", &"ProgressBar", box(_colors[&"surface.tint"], SsokTokens.S1))
	_theme.set_stylebox(&"fill", &"ProgressBar", box(_colors[&"accent.tint"], SsokTokens.S1))
	_theme.set_color(&"font_color", &"ProgressBar", _colors[&"ink"])
	_theme.set_font(&"font", &"ProgressBar", SsokType.measurements_font())


func _labels() -> void:
	var ink: Color = _colors[&"ink"]
	var muted: Color = _colors[&"ink.muted"]
	_theme.set_color(&"font_color", &"Label", ink)
	_theme.set_constant(&"line_spacing", &"Label", SsokType.line_spacing(SsokType.BODY, _scale))
	for role: StringName in SsokType.SIZES:
		var variation := StringName("Type%s" % role)
		_theme.set_type_variation(variation, &"Label")
		_theme.set_font(&"font", variation, SsokType.font(role))
		_theme.set_font_size(&"font_size", variation, SsokType.size(role, _scale))
		_theme.set_constant(&"line_spacing", variation, SsokType.line_spacing(role, _scale))
		_theme.set_color(&"font_color", variation, muted if role == SsokType.CAPTION else ink)
	_theme.set_type_variation(&"Badge", &"TypeCaption")
	_theme.set_font(&"font", &"Badge", SsokType.font(SsokType.CAPTION, true))
	_theme.set_stylebox(&"normal", &"Badge", box(_colors[&"surface.tint"], SsokTokens.S1))
	_theme.set_type_variation(&"MeasurementLabel", &"TypeBody")
	_theme.set_font(&"font", &"MeasurementLabel", SsokType.measurements_font())
	_theme.set_type_variation(&"StepperCurrent", &"Badge")
	_theme.set_font(&"font", &"StepperCurrent", SsokType.font(SsokType.SECTION))
	_theme.set_stylebox(&"normal", &"StepperCurrent", box(_colors[&"accent.tint"], SsokTokens.S1))
	_theme.set_type_variation(&"StepperCurrentLabel", &"TypeCaption")
	_theme.set_font(&"font", &"StepperCurrentLabel", SsokType.font(SsokType.SECTION))
	_theme.set_color(&"font_color", &"StepperCurrentLabel", ink)
	_theme.set_type_variation(&"WarningLabel", &"TypeBody")
	_theme.set_color(&"font_color", &"WarningLabel", _colors[&"warning"])
	_theme.set_type_variation(&"ErrorLabel", &"TypeCaption")
	_theme.set_color(&"font_color", &"ErrorLabel", _colors[&"danger"])
	_theme.set_type_variation(&"AccentCaption", &"TypeCaption")
	_theme.set_color(&"font_color", &"AccentCaption", _colors[&"accent"])
	_theme.set_type_variation(&"BrandDisplay", &"TypeDisplay")
	_theme.set_color(&"font_color", &"BrandDisplay", _colors[&"accent"])
	_theme.set_type_variation(&"StatusIcon", &"TextureRect")
	_theme.set_color(&"modulate", &"StatusIcon", _colors[&"accent"])


static func _path_icon(path: String, color: Color, pixels: int) -> Texture2D:
	return _texture(pixels, pixels, "<path d='%s' fill='none' stroke='#%s' stroke-width='1.5' stroke-linecap='round' stroke-linejoin='round'/>" % [path, color.to_html(false)], "0 0 24 24")


static func _texture(width: int, height: int, contents: String, view_box: String = "") -> Texture2D:
	var image := Image.new()
	var svg: String = "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='%s'>%s</svg>" % [width, height, view_box if not view_box.is_empty() else "0 0 %d %d" % [width, height], contents]
	image.load_svg_from_string(svg)
	return ImageTexture.create_from_image(image)
