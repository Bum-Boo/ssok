class_name GuideHighlight
extends Control

## Input-transparent projection of one UI target and an optional assembly port.
var target: Variant
var world_point: Variant
var camera: Camera3D
var badge_text: String = ""
var suspended: bool = false
var world_area: Callable
var _target_rect: Rect2
var _clip_top: float
var _ring_at: Variant
var _accent: Color
var _background: Color
var _last_badge: String = ""
var _here: String = ""
var _text_scale: float = 0.0
var _pulse: Tween
var _border := StyleBoxFlat.new()
var _badge := StyleBoxFlat.new()


func _ready() -> void:
	name = "GuideHighlight"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_border.bg_color = Color.TRANSPARENT
	_border.set_corner_radius_all(8)
	_border.set_expand_margin_all(3)
	_badge.set_corner_radius_all(7)
	hide()
	set_process(false)


func refresh() -> void:
	var active: bool = not suspended and (target != null or world_point != null)
	set_process(active)
	if active:
		_process(0.0)
	else:
		if _pulse != null:
			_pulse.kill()
		modulate.a = 1.0
		hide()


func pulse() -> void:
	if _pulse != null:
		_pulse.kill()
	modulate.a = 1.0
	if not visible:
		return
	_pulse = create_tween().set_loops(3)
	_pulse.tween_property(self, "modulate:a", 0.55, 0.24)
	_pulse.tween_property(self, "modulate:a", 1.0, 0.24)


func _process(_delta: float) -> void:
	var rect: Rect2
	var clip_top: float = 0.0
	if target is Rect2:
		rect = target
	elif is_instance_valid(target) and target is Control and target.is_visible_in_tree():
		rect = target.get_global_rect()
		var ancestor: Node = target.get_parent()
		while ancestor is Control:
			if ancestor is ScrollContainer:
				var clip: Rect2 = ancestor.get_global_rect()
				rect = rect.intersection(clip.grow(-3)) if clip.size.x > 6.0 and clip.size.y > 6.0 else Rect2()
				clip_top = maxf(clip_top, clip.position.y)
			ancestor = ancestor.get_parent()
	var ring: Variant
	if world_point is Vector3 and is_instance_valid(camera) and not camera.is_position_behind(world_point):
		var position_on_screen: Vector2 = camera.unproject_position(world_point)
		if not world_area.is_valid() or world_area.call().has_point(position_on_screen):
			ring = position_on_screen
	visible = rect.has_area() or ring != null
	var here: String = tr("Here")
	if rect == _target_rect and clip_top == _clip_top and ring == _ring_at and _last_badge == badge_text and _here == here and _accent == SsokTheme.ACCENT and _text_scale == SsokTheme.ui_scale:
		return
	_target_rect = rect
	_clip_top = clip_top
	_ring_at = ring
	_last_badge = badge_text
	_here = here
	_accent = SsokTheme.ACCENT
	_background = SsokTheme.BG_SUNKEN
	_text_scale = SsokTheme.ui_scale
	_border.border_color = _accent
	_border.set_border_width_all(4 if SsokTheme.ui_scale >= 1.5 else 3)
	_badge.bg_color = _accent
	queue_redraw()


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var font_px: int = SsokTheme.font_size(14)
	if _target_rect.has_area():
		draw_style_box(_border, _target_rect)
		var width: float = font.get_string_size(_last_badge, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x + 12
		var badge_rect := Rect2(_target_rect.end.x - width, maxf(_clip_top, _target_rect.position.y - font_px - 2), width, font_px + 8)
		draw_style_box(_badge, badge_rect)
		draw_string(font, badge_rect.position + Vector2(6, font_px), _last_badge, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, _background)
	if _ring_at is Vector2:
		draw_arc(_ring_at, 14, 0, TAU, 36, _accent, 3, true)
		draw_arc(_ring_at, 22, 0, TAU, 36, Color(_accent, 0.65), 2, true)
		var label_at: Vector2 = _ring_at + Vector2(25, font_px * 0.35)
		draw_string_outline(font, label_at, _here, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, 6, _background)
		draw_string(font, label_at, _here, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, _accent)
