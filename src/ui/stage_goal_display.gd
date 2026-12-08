class_name StageGoalDisplay
extends Control

## Screen-space annotation only; scored values come from the existing evaluator.
signal summary_changed(text: String, detail: String)

var label: Label
var card: PanelContainer
var anchor: Vector3
var projected_anchor: Vector2
var leader_end: Vector2
var level: Dictionary = {}
var rules: Array = []
var samples: Array[Dictionary] = []
var outcome: String = "idle"
var camera: Camera3D
var area_provider: Callable
var _summary: String = ""
var _published_summary: String = ""
var _published_detail: String = ""


func configure(stage_level: Dictionary, stage: Dictionary) -> void:
	level = stage_level
	rules = stage.get("rules", [])
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = KitCard.create()
	card.theme_type_variation = &"GoalReadout"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	label = Kit.label("", SsokType.BODY)
	label.name = "ObservedGoal"
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	card.add_child(label)
	_refresh()


func _process(_delta: float) -> void:
	update_projection()


func update_projection() -> void:
	if camera == null or card == null:
		return
	var area: Rect2 = area_provider.call() if area_provider.is_valid() else get_viewport_rect()
	area = area.grow(-8.0)
	# Never trade legibility for space: use the natural text width or the scaled floor.
	card.custom_minimum_size.x = 260.0 * SsokTheme.ui_scale
	card.size = card.get_combined_minimum_size()
	card.visible = area.size.x >= card.size.x and area.size.y >= card.size.y
	var summary: String = "" if card.visible else _summary
	var detail: String = "" if card.visible else label.text
	if summary != _published_summary or detail != _published_detail:
		_published_summary = summary
		_published_detail = detail
		summary_changed.emit(summary, detail)
	if not card.visible:
		queue_redraw()
		return
	var local_anchor: Vector3 = camera.global_transform.affine_inverse() * anchor
	# Godot returns zero with an error for perspective points at camera depth zero.
	# Preserve that edge-clamping input without asking the camera to divide by zero.
	var singular: bool = camera.projection != Camera3D.PROJECTION_ORTHOGONAL and is_zero_approx(local_anchor.z)
	projected_anchor = Vector2.ZERO if singular else camera.unproject_position(anchor)
	var offscreen: bool = camera.is_position_behind(anchor) or not area.has_point(projected_anchor)
	if camera.is_position_behind(anchor):
		var direction: Vector2 = area.get_center() - projected_anchor
		if direction.is_zero_approx():
			direction = Vector2.UP
		var half: Vector2 = area.size * 0.5
		var scale: float = minf(half.x / maxf(absf(direction.x), 0.001), half.y / maxf(absf(direction.y), 0.001))
		projected_anchor = area.get_center() + direction * scale
	projected_anchor = projected_anchor.clamp(area.position, area.end)
	var desired: Vector2 = projected_anchor + Vector2(24, -card.size.y - 24)
	# Place toward the freer side rather than across the world marker.
	if desired.x + card.size.x > area.end.x:
		desired.x = projected_anchor.x - card.size.x - 24
	if offscreen:
		desired = projected_anchor - card.size * 0.5
	card.position = desired.clamp(area.position, (area.end - card.size).max(area.position))
	leader_end = projected_anchor.clamp(card.position, card.position + card.size)
	queue_redraw()


func _draw() -> void:
	if card != null and card.visible:
		draw_line(projected_anchor, leader_end, SsokTheme.ACCENT, 1.5, true)


func show_samples(values: Array[Dictionary], status: String) -> void:
	if values == samples and status == outcome:
		return
	samples = values.duplicate(true)
	outcome = status
	_refresh()


func _refresh() -> void:
	if label == null:
		return
	var lines: PackedStringArray = []
	for index: int in rules.size():
		var rule: Dictionary = rules[index]
		var sample: Dictionary = samples[index] if index < samples.size() else {}
		if rule.metric == "field_progress":
			var field_line: String = _field_line(sample.get("evidence", {}))
			_summary = field_line
			lines.append(field_line)
			continue
		var value: Variant = sample.get("value", null)
		var scale: float = 0.01 if rule.metric == "sonar_distance" else (100.0 if rule.metric == "led_lit" else 1.0)
		var unit: String = "%" if rule.metric == "led_lit" else "m" if rule.metric in ["height", "x", "sonar_distance", "min_x", "max_height", "wall_distance"] else ("m/s" if rule.metric in ["speed", "robot_speed"] else "")
		var metric: String = tr({"min_x": "Distance driven", "max_height": "Flag height" if rule.part_id == "flag" else "Height (m)", "robot_speed": "Speed", "wall_distance": "Distance to wall", "height": "Flag height", "x": "Distance driven", "sonar_distance": "Distance to wall", "speed": "Speed", "upright": "Upright", "wall_contact": "Wall contact", "led_lit": "LED brightness"}.get(rule.metric, rule.metric))
		var current: String = "%.3f %s" % [float(value) * scale, unit] if value != null else tr("Measurement unavailable")
		if rule.metric in StageDefinition.CAMPAIGN_METRICS:
			metric = tr({"light_signal": "Completed light signals", "light_dark": "Seconds dark", "checkpoints": "Checkpoints passed",
				"parked": "Inside parking zone", "wheel_turn": "Wheel rotation", "wheel_speed": "Wheel speed", "sequence": "Steps observed", GalleryMissions.METRIC: "Steps observed",
				"eye_zone": "Sensor inside marked zone", "eye_strips": "Distinct strips crossed", "turn_yaw": "Turn angle", "spawn_radius": "Distance from start",
				"tool_zone": "Tool inside target", "matching_light": "Light matches the surface", "object_lift": "Object rise", "safe_approach": "Safe final approach",
				"gear_ratio": "Measured gear ratio", "chassis_height": "Height (m)", "spawn_distance": "Distance from start", "button_contact": "Button contact",
				"bay_yaw": "Bay alignment", "rear_distance": "Rear distance", "platform_wheels": "All wheels on platform", "wired_light": "LED brightness",
				"sample_in_cup": "Sample in cup"}.get(rule.metric, rule.metric))
			if rule.metric in ["turn_yaw", "bay_yaw", "wheel_turn", "wheel_speed"]:
				unit = "°/s" if rule.metric == "wheel_speed" else "°"
			elif rule.metric in ["spawn_radius", "object_lift"]:
				unit = "m"
			elif rule.metric == "rear_distance":
				unit = "cm"
			current = "%.3f %s" % [float(value), unit] if value != null else tr("Measurement unavailable")
		var lower_only: bool = rule.max >= 50.0 and rule.metric != "turn_yaw"
		var target: String = "≥ %.3f %s" % [float(rule.min) * scale, unit] if lower_only else "%.3f–%.3f %s" % [float(rule.min) * scale, float(rule.max) * scale, unit]
		if rule.metric == GalleryMissions.METRIC:
			target = str(int(rule.min))
			current = str(int(value)) if value != null else tr("Measurement unavailable")
		var observed: String = tr("%s: %s / Target: %s") % [metric, current, target]
		if index == 0:
			_summary = tr("%s / Target: %s") % [current, target]
		if sample.is_empty():
			lines.append(tr("Target: %s (%s)") % [target, metric])
		else:
			lines.append(observed)
			if rule.metric != GalleryMissions.METRIC:
				lines.append(tr("Hold: %.1f / %.1f s") % [float(sample.get("held_seconds", 0.0)), float(rule.hold_seconds)])
	label.text = "\n".join(lines)


func _field_line(observed: Dictionary) -> String:
	if observed.has("brief_gap_s"):
		var echo: String = "%.0f cm" % observed.echo_cm if observed.echo_valid else tr("No echo")
		return tr("Echo %s · End gap %.2f s") % [echo, observed.end_gap_s]
	if observed.has("target_cm"):
		return tr("Echo %.0f cm · Vent %.1f cm") % [observed.echo_cm, observed.tip_height_m * 100.0]
	if observed.has("rack_x"):
		return tr("Drying rack %.1f cm away") % (absf(observed.rack_x - observed.tray_x) * 100.0)
	if observed.has("shelf_error_m"):
		return tr("Shelf %.1f cm · Centre %.1f cm") % [observed.shelf_error_m * 100.0, observed.home_error_m * 100.0]
	return tr("Press “Run” to try it.")


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_refresh()
