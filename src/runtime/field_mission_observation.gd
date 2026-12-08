class_name FieldMissionObservation
extends RefCounted

## All ordered observations belong to a single StageEvaluator execution.
var _step: int = 0
var _hold: float = 0.0
var _last_elapsed: float = 0.0
var _gap_seconds: float = 0.0
var _end_seconds: float = 0.0
var _station: int = 0
var _boundary_seconds: float = 0.0
var _peak_tray_offset: float = 0.0


func reset(field: Dictionary) -> void:
	_step = 0
	_hold = 0.0
	_last_elapsed = 0.0
	_gap_seconds = 0.0
	_end_seconds = 0.0
	_station = 0
	_boundary_seconds = 0.0
	_peak_tray_offset = 0.0
	if field.get("field_id") == "3-5" and is_instance_valid(field.sledge):
		FieldMissionScenery.set_vent_station(field, 0)
	if field.get("field_id") == "3-6" and is_instance_valid(field.ball):
		var ball: RigidBody3D = field.ball
		ball.freeze = true
		ball.collision_mask = 0
		ball.linear_velocity = Vector3.ZERO
		ball.angular_velocity = Vector3.ZERO
		# Reset the solver's pose as well, before the next run builds its chassis.
		var spawn := Transform3D(Basis.IDENTITY, ball.get_parent().to_global(field.ball_start))
		ball.global_transform = spawn
		PhysicsServer3D.body_set_state(ball.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, spawn)


static func start_valid(graph: ConnectionGraph, field: Dictionary) -> bool:
	var chassis: StringName = _chassis_id(field.field_id)
	var index: int = BeginnerBuilds._first(graph, chassis)
	if index < 0:
		return true # The missing part is reported by the live judge, not as a pose error.
	var pose: Transform3D = graph.parts[index].transform
	var front := Vector2(pose.basis.x.x, pose.basis.x.z)
	return Vector2(pose.origin.x, pose.origin.z).length() <= 0.045 and front.x >= 0.95


func observe(mode: RunMode, judge: StageEvaluator, field: Dictionary) -> Dictionary:
	if not field.has("field_id"):
		return {"error": "mission_environment_missing"}
	var chassis: int = BeginnerBuilds._first(mode._graph, _chassis_id(field.field_id))
	if chassis < 0:
		return {"error": "target_missing"}
	var delta: float = judge.elapsed - _last_elapsed
	_last_elapsed = judge.elapsed
	match field.field_id:
		"3-4": return _pier(mode, chassis, delta)
		"3-5": return _vent(mode, chassis, field, judge.elapsed, delta)
		"3-6": return _carry(mode, chassis, field, delta)
		"3-7": return _pointer(mode, chassis, field, delta)
	return {"error": "mission_environment_missing"}


func _pier(mode: RunMode, chassis: int, delta: float) -> Dictionary:
	var ping: Dictionary = _echo(mode, chassis)
	if ping.has("error"):
		return ping
	var led_part: int = mode.single_signal_part(13, "LED")
	if not mode.leds.has(led_part) or not _connected_powered(mode, chassis, led_part):
		return {"error": "target_missing"}
	var brightness: float = mode.leds[led_part].brightness
	var location: Vector3 = ping.origin
	var shape: Dictionary = _robot(mode, chassis)
	var front: float = shape.bounds.end.x
	var data: Dictionary = {"x": location.x, "front_x": front, "echo_cm": ping.cm, "echo_valid": ping.valid,
		"brief_gap_s": _gap_seconds, "end_gap_s": _end_seconds, "speed_mps": shape.speed, "led_brightness": brightness}
	if front > FieldMissionScenery.PIER_SAFETY_LINE or absf(location.z) > 0.17:
		return _result(false, data, "field_pier_line")
	if _step < 3 and brightness >= 0.5:
		return _result(false, data, "field_pier_gap")
	if _step == 0 and ping.valid and location.x < FieldMissionScenery.PIER_GAP_START:
		_step = 1
	elif _step == 1:
		if not ping.valid and location.x >= FieldMissionScenery.PIER_GAP_START and location.x <= FieldMissionScenery.PIER_GAP_END:
			_gap_seconds += delta
		if ping.valid and _gap_seconds > 0.0 and location.x >= FieldMissionScenery.PIER_GAP_END and location.x < FieldMissionScenery.PIER_RAIL_END - 0.08:
			_step = 2
		elif _gap_seconds > 0.0 and not ping.valid and _hold_for(shape.speed < 0.014, delta, 0.23):
			return _result(false, data, "field_pier_gap")
	elif _step >= 2:
		if not ping.valid and location.x >= FieldMissionScenery.PIER_RAIL_END:
			_end_seconds += delta
		else:
			_end_seconds = 0.0
		if _end_seconds + 0.000001 >= 0.10:
			_step = 3
		var within: bool = front >= FieldMissionScenery.PIER_SAFETY_LINE - 0.12
		if _hold_for(_step == 3 and within and not ping.valid and shape.speed <= 0.016 and brightness >= 0.5, delta, 0.4):
			return _result(true, data)
	return _result(false, data)


func _vent(mode: RunMode, chassis: int, field: Dictionary, elapsed: float, delta: float) -> Dictionary:
	var station: int = 0
	var within_station: float = elapsed
	for seconds: float in FieldMissionScenery.VENT_TIMES:
		if within_station < seconds:
			break
		station += 1
		within_station -= seconds
	if station != _station:
		_station = station
		_hold = 0.0
		FieldMissionScenery.set_vent_station(field, station)
	var ping: Dictionary = _echo(mode, chassis)
	if ping.has("error"):
		return ping
	var link: int = BeginnerBuilds._first(mode._graph, &"kit_servo_link_100")
	if link < 0 or not _connected_powered(mode, chassis, link, false):
		return {"error": "target_missing"}
	var height: float = (mode.part_global_transform(link) * Vector3(0, 0.061, 0.004)).y
	var low: bool = height <= 0.129
	var high: bool = height >= 0.153
	var expected: float = FieldMissionScenery.VENT_DISTANCES[station]
	var reached_echo: bool = ping.valid and absf(ping.cm - expected) <= 1.5
	var data: Dictionary = {"station": station + 1, "target_cm": expected, "echo_cm": ping.cm,
		"tip_height_m": height, "boundary_high_s": _boundary_seconds}
	match station:
		0:
			if _step == 0 and _hold_for(reached_echo and low, delta, 0.25):
				_step = 1
		1:
			if _step == 1 and _hold_for(reached_echo and high, delta, 0.25):
				_step = 2
		2, 3, 4:
			if _step < 2:
				return _result(false, data, "field_vent_open")
			if not high:
				return _result(false, data, "field_vent_boundary")
			if within_station > 0.05:
				if not reached_echo:
					return _result(false, data, "field_vent_echo")
				_boundary_seconds += delta
		5:
			if _boundary_seconds < 1.0:
				return _result(false, data, "field_vent_boundary")
			_step = 3
			if _hold_for(reached_echo and low, delta, 0.30):
				return _result(true, data)
	return _result(false, data)


func _carry(mode: RunMode, chassis: int, field: Dictionary, delta: float) -> Dictionary:
	var tray: int = BeginnerBuilds._first(mode._graph, FieldMissionRecipes.TRAY)
	if tray < 0 or not _connected_powered(mode, chassis, tray, false):
		return {"error": "target_missing"}
	if not is_instance_valid(field.ball):
		return {"error": "mission_environment_missing"}
	var ball: RigidBody3D = field.ball
	var pose: Transform3D = mode.part_global_transform(tray)
	var local: Vector3 = pose.affine_inverse() * ball.global_position
	var cabinet: Rect2 = field.rack
	var data: Dictionary = {"tray_x": pose.origin.x, "ball_x": ball.global_position.x,
		"ball_y": ball.global_position.y, "tray_ball_offset_m": [local.x, local.y, local.z],
		"rack_x": cabinet.get_center().x}
	var radius: float = FieldMissionScenery.BALL_RADIUS
	var retained: bool = absf(local.x) <= 0.060 - radius + 0.003 and absf(local.y) <= 0.040 - radius + 0.003
	retained = retained and local.z >= radius - 0.003 and local.z <= radius + 0.025
	_peak_tray_offset = maxf(_peak_tray_offset, Vector2(local.x, local.y).length())
	data.peak_tray_offset_m = _peak_tray_offset
	if not retained:
		return _result(false, data, "field_carry_drop")
	if _step == 0:
		_step = 1
		ball.set_deferred("collision_mask", 1)
		ball.set_deferred("freeze", false)
	var bounds: AABB = StageEvaluator.part_bounds(mode, tray)
	var footprint := Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
	var speed: float = _robot(mode, chassis).speed
	data.speed_mps = speed
	if pose.origin.x > cabinet.end.x:
		return _result(false, data, "field_carry_long")
	var seated: bool = local.z <= radius + 0.006 and ball.linear_velocity.length() <= 0.025
	if _hold_for(cabinet.encloses(footprint) and speed <= 0.016 and seated, delta, 0.5):
		_step = 2
		return _result(true, data)
	return _result(false, data)


func _pointer(mode: RunMode, chassis: int, field: Dictionary, delta: float) -> Dictionary:
	var needle: int = CampaignObservation._attached_to(mode._graph, "kit_turntable_120", "mount_1_front")
	if needle < 0 or not String(mode._graph.parts[needle].part_def.id).begins_with("kit_beam_") or not _connected_powered(mode, chassis, needle, false):
		return {"error": "target_missing"}
	var eye: LineSensor = mode.line_on_pin(3)
	if eye == null or not _connected_powered(mode, chassis, eye.part_index):
		return {"error": "sensor_missing"}
	var dark: bool = eye.is_dark()
	var beam: PartDef = mode._graph.parts[needle].part_def
	var tip: Vector3 = mode.part_global_transform(needle) * Vector3(0, beam.mesh.get_aabb().end.y, FieldMissionRecipes.TIP.z)
	var desired: float = tip.distance_to(field.shelf)
	var wrong: float = tip.distance_to(field.wrong_shelf)
	var home: float = tip.distance_to(field.home)
	var data: Dictionary = {"card_dark": field.card_dark, "eye_dark": dark, "eye_valid": eye.last_valid,
		"shelf_error_m": desired, "other_shelf_error_m": wrong, "home_error_m": home}
	if wrong <= 0.025:
		return _result(false, data, "field_pointer_wrong")
	match _step:
		0:
			if _hold_for(eye.last_valid and dark == field.card_dark and home <= 0.018, delta, 0.10):
				_step = 1
		1:
			if _hold_for(desired <= 0.025, delta, 0.4):
				_step = 2
		2:
			if _hold_for(home <= 0.018, delta, 0.4):
				_step = 3
				return _result(true, data)
	return _result(false, data)


func _hold_for(condition: bool, delta: float, seconds: float) -> bool:
	_hold = _hold + delta if condition else 0.0
	if _hold + 0.000001 < seconds:
		return false
	_hold = 0.0
	return true


func _result(clear: bool, evidence: Dictionary, failure: String = "") -> Dictionary:
	evidence.step = _step
	var result: Dictionary = {"value": 1.0 if clear else 0.0, "state": "valid", "evidence": evidence}
	if not failure.is_empty():
		result.failure = failure
	return result


static func _chassis_id(id: String) -> StringName:
	return &"kit_mount_rover" if id == "3-4" else &"kit_mount_dash" if id == "3-6" else &"kit_mount_turntable"


static func _echo(mode: RunMode, chassis: int) -> Dictionary:
	var sonar: SonarSensor = mode.sonar_on_pins(1, 2)
	if sonar == null or not _connected_powered(mode, chassis, sonar.part_index):
		return {"error": "sensor_missing"}
	var cm: float = sonar.measure_cm()
	return {"cm": cm, "valid": sonar.last_valid, "origin": mode.part_global_transform(sonar.part_index) * Vector3(0, 0, 0.012)}


static func _connected_powered(mode: RunMode, chassis: int, index: int, powered: bool = true) -> bool:
	return index >= 0 and mode.bodies[index].get_rid() in mode.robot_rids(chassis) and (not powered or mode.part_powered(index))


static func _robot(mode: RunMode, chassis: int) -> Dictionary:
	var robot_rids: Array[RID] = mode.robot_rids(chassis)
	var bounds: AABB = StageEvaluator.part_bounds(mode, chassis)
	var speed: float = 0.0
	for index: int in mode.bodies.size():
		var body: RigidBody3D = mode.bodies[index]
		if body.get_rid() in robot_rids:
			bounds = bounds.merge(StageEvaluator.part_bounds(mode, index))
			speed = maxf(speed, body.linear_velocity.length())
	return {"bounds": bounds, "speed": speed}


static func failure_text(reason: String) -> String:
	return {
		"field_pier_gap": "The rover signalled before a sustained loss of echo. Count consecutive misses and reset the count on a valid echo.",
		"field_pier_line": "The rover crossed the pier boundary. Brake before the safety line.",
		"field_vent_open": "The vent did not open at the near stop. Check the sonar and open threshold.",
		"field_vent_boundary": "The vent dropped while the target was between thresholds. Keep the previous position in this range.",
		"field_vent_echo": "The sonar lost the test target. Check the sensor direction.",
		"field_carry_drop": "The sample left the tray. Check the side supports and ease into acceleration or braking.",
		"field_carry_long": "The carrier overshot the drying rack. Begin braking earlier.",
		"field_pointer_wrong": "The needle reached the opposite shelf. Check the card reading and the rotation sign.",
	}.get(reason, "")
