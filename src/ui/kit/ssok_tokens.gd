class_name SsokTokens
extends RefCounted

const S1: int = 4
const S2: int = 8
const S3: int = 12
const S4: int = 16
const S5: int = 24
const S6: int = 32
const S7: int = 48
const RADIUS: int = 4
const LINE: int = 1
const FOCUS_LINE: int = 2
const FOCUS_OUTSET: int = 2
const SMALL: int = 32
const MEDIUM: int = 40
const LARGE: int = 48
const TOUCH: int = 44
const TOUCH_WIDTH: int = 900
const SCROLLBAR: int = 6
const MOTION_SECONDS: float = 0.15
const TOAST_SECONDS: float = 2.5
const DRAWER_FRACTION: float = 0.34
const DIM: Color = Color(15.0 / 255, 20.0 / 255, 25.0 / 255, 0.32)

const LIGHT: Dictionary = {
	&"surface": Color("#FFFFFF"),
	&"surface.tint": Color("#F4F4F6"),
	&"line": Color("#D6D6D6"),
	&"line.soft": Color("#E6E6E8"),
	&"ink": Color("#1F2328"),
	&"ink.muted": Color("#666666"),
	&"ink.faint": Color("#8A8F98"),
	&"accent": Color("#166E59"),
	&"accent.hover": Color("#105645"),
	&"accent.tint": Color("#E8F3EF"),
	&"danger": Color("#9F1D1D"),
	&"warning": Color("#8A5A00"),
	&"wire.power": Color("#B85400"),
	&"wire.signal": Color("#1D63C4"),
}

const DARK: Dictionary = {
	&"surface": Color("#1B1D21"),
	&"surface.tint": Color("#24272C"),
	&"line": Color("#3A3E45"),
	&"line.soft": Color("#2C3036"),
	&"ink": Color("#ECEDEF"),
	&"ink.muted": Color("#A2A7AF"),
	&"ink.faint": Color("#6F757E"),
	&"accent": Color("#72D9BB"),
	&"accent.hover": Color("#8FE3CB"),
	&"accent.tint": Color("#1F3A33"),
	&"danger": Color("#FF9292"),
	&"warning": Color("#F0B45A"),
	&"wire.power": Color("#FF9F43"),
	&"wire.signal": Color("#6CB8FF"),
}


static func palette(dark: bool) -> Dictionary:
	return DARK if dark else LIGHT


static func hit_height(control: Control, nominal: int) -> int:
	var viewport: Viewport = control.get_viewport()
	var narrow: bool = viewport != null and viewport.get_visible_rect().size.x < TOUCH_WIDTH
	return maxi(nominal, TOUCH) if narrow or DisplayServer.is_touchscreen_available() else nominal
