class_name GuideHighlight
extends Control

## Input-transparent projection of a UI target and optional world annotations.
var target: Variant
var world_point: Variant
## A wiring pair overrides the legacy single assembly point while present.
var world_points: Array[Dictionary] = []
var camera: Camera3D
var badge_text: String = ""
var suspended: bool = false
var world_area: Callable
var _target_rect: Rect2
var _clip_top: float
var _world_labels: Array[Dictionary] = []
var _world_rect: Rect2
var _accent: Color
var _background: Color
var _last_badge: String = ""
var _text_scale: float = 0.0
var _pulse: Tween
var _border := SsokThemeBuilder.box(Color.TRANSPARENT)
var _badge := SsokThemeBuilder.box(Color.TRANSPARENT)


func _ready() -> void:
	name = "GuideHighlight"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_border.bg_color = Color.TRANSPARENT
	_border.set_corner_radius_all(SsokTokens.RADIUS)
	_border.set_expand_margin_all(3)
	_badge.set_corner_radius_all(SsokTokens.RADIUS)
	hide()
	set_process(false)


func refresh() -> void:
	var active: bool = not suspended and (target != null or world_point != null or not world_points.is_empty())
	set_process(active)
	if active:
		_process(0.0)
	else:
		if _pulse != null:
			_pulse.kill()
		modulate.a = 1.0
		_world_labels.clear()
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
	var area: Rect2 = world_area.call() if world_area.is_valid() else get_viewport_rect()
	var labels: Array[Dictionary] = []
	if is_instance_valid(camera):
		var points: Array[Dictionary] = world_points
		if points.is_empty() and world_point is Vector3:
			points = [{"point": world_point, "label": "Here"}]
		for item: Dictionary in points:
			if item.point is Vector3 and not camera.is_position_behind(item.point):
				var projected: Vector2 = camera.unproject_position(item.point)
				if area.has_point(projected):
					labels.append({"position": projected, "text": tr(item.label)})
	visible = rect.has_area() or not labels.is_empty()
	if rect == _target_rect and clip_top == _clip_top and labels == _world_labels and area == _world_rect \
			and _last_badge == badge_text and _accent == SsokTheme.ACCENT and _text_scale == SsokTheme.ui_scale:
		return
	_target_rect = rect
	_clip_top = clip_top
	_world_labels = labels
	_world_rect = area
	_last_badge = badge_text
	_accent = SsokTheme.ACCENT
	_background = SsokTheme.BG_SUNKEN
	_text_scale = SsokTheme.ui_scale
	_border.border_color = _accent
	_border.set_border_width_all(4 if SsokTheme.ui_scale >= 1.5 else 3)
	_badge.bg_color = _accent
	queue_redraw()


func projected_world_labels() -> Array[Dictionary]:
	return _world_labels.duplicate(true)


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var font_px: int = SsokType.size(SsokType.CAPTION, SsokTheme.ui_scale)
	if _target_rect.has_area():
		draw_style_box(_border, _target_rect)
		var width: float = font.get_string_size(_last_badge, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x + 12
		var badge_rect := Rect2(_target_rect.end.x - width, maxf(_clip_top, _target_rect.position.y - font_px - 2), width, font_px + 8)
		draw_style_box(_badge, badge_rect)
		draw_string(font, badge_rect.position + Vector2(6, font_px), _last_badge, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, _background)
	var previous: Rect2
	for item: Dictionary in _world_labels:
		var point: Vector2 = item.position
		draw_arc(point, 14, 0, TAU, 36, _accent, 3, true)
		draw_arc(point, 22, 0, TAU, 36, Color(_accent, 0.65), 2, true)
		var label_text: String = item.text
		var circle_number: String = ""
		if label_text.begins_with("① ") or label_text.begins_with("② "):
			if not font.has_char(label_text.unicode_at(0)):
				circle_number = "1" if label_text.begins_with("①") else "2"
				label_text = label_text.substr(2)
		var prefix_width: float = font_px + 4.0 if not circle_number.is_empty() else 0.0
		var width: float = font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x + prefix_width
		var left: float = point.x + 25.0 if point.x + 29.0 + width < _world_rect.end.x else point.x - width - 25.0
		left = maxf(left, _world_rect.position.x + 4.0)
		var baseline: float = clampf(point.y + font_px * 0.35, _world_rect.position.y + font_px, _world_rect.end.y - 4.0)
		var label_rect := Rect2(left, baseline - font_px, width, font_px + 4.0)
		if label_rect.intersects(previous):
			var below: float = previous.end.y + font_px + 4.0
			baseline = below if below < _world_rect.end.y - 4.0 else previous.position.y - 4.0
			label_rect.position.y = baseline - font_px
		previous = label_rect
		var label_at := Vector2(left, baseline)
		if prefix_width > 0.0:
			var center := Vector2(left + font_px * 0.5, baseline - font_px * 0.36)
			draw_circle(center, font_px * 0.48, _background, true, -1.0, true)
			draw_arc(center, font_px * 0.48, 0, TAU, 24, _accent, 1.5, true)
			var digit_px: int = maxi(1, int(font_px * 0.68))
			var digit_width: float = font.get_string_size(circle_number, HORIZONTAL_ALIGNMENT_LEFT, -1, digit_px).x
			draw_string(font, center + Vector2(-digit_width * 0.5, digit_px * 0.36), circle_number,
				HORIZONTAL_ALIGNMENT_LEFT, -1, digit_px, _accent)
			label_at.x += prefix_width
		draw_string_outline(font, label_at, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, 6, _background)
		draw_string(font, label_at, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, _accent)
