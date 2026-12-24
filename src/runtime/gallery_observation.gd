class_name GalleryObservation
extends RefCounted

## One attempt's history, sourced only from the live graph, its hardware and this stage's props.
var _steps: int = 0
var _hold: float = 0.0
var _elapsed: float = 0.0
var _peak_x: float = -INF
var _folded_tip: float = INF
var _sensed_dark: Array[bool] = [false, false]
var _sensed_light: Array[bool] = [false, false]
var _ticket_value: int = -1
var _moon_released: bool = false
var _max_deviation: float = 0.0


static func start_valid(id: String, graph: ConnectionGraph) -> bool:
	var chassis: int = BeginnerBuilds._first(graph, _chassis_id(id))
	if chassis < 0:
		return false
	var pose: Transform3D = graph.parts[chassis].transform
	# No start in the first ring, at the cup or behind the tunnel. Both tickets
	# share the starting pad and heading; only that pad's reflectance varies.
	return Vector2(pose.origin.x, pose.origin.z).length() <= 0.05 and pose.basis.x.dot(Vector3.RIGHT) >= 0.94


func observe(field: Dictionary, mode: RunMode, judge: StageEvaluator) -> Dictionary:
	var id: String = field.gallery_id
	var index: int = BeginnerBuilds._first(mode._graph, _chassis_id(id))
	if index < 0:
		return {"error": "target_missing"}
	var origin: Vector3 = mode.part_global_transform(index).origin
	if not origin.is_finite():
		return {"error": "nonfinite_physics"}
	var point := Vector2(origin.x, origin.z)
	var delta: float = judge.elapsed - _elapsed
	_elapsed = judge.elapsed
	_peak_x = maxf(_peak_x, point.x)
	var robot: Array[RID] = mode.robot_rids(index)
	match id:
		"2-5": return _ribbon(mode, robot, point)
		"2-6": return _moon(field, mode, robot, point, delta)
		"2-10":
			var sample: Dictionary = _tunnel(mode, robot, point, delta)
			judge.had_wall_contact = bool(sample.get("details", {}).get("contact", false))
			return sample
		"2-12": return _ticket(field, mode, robot, point, delta)
	return {"error": "mission_environment_missing"}


func _ribbon(mode: RunMode, robot: Array[RID], point: Vector2) -> Dictionary:
	var deviation: float = INF
	for i: int in GalleryField.RIBBON_PATH.size() - 1:
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(point, GalleryField.RIBBON_PATH[i], GalleryField.RIBBON_PATH[i + 1])
		deviation = minf(deviation, point.distance_to(nearest))
	_max_deviation = maxf(_max_deviation, deviation)
	for pin: int in [1, 2]:
		var eye: LineSensor = _eye(mode, robot, pin)
		if eye == null:
			return _result({"max_deviation_m": _max_deviation}, "gallery_eyes")
		var dark: bool = eye.is_dark()
		if eye.last_valid:
			_sensed_dark[pin - 1] = _sensed_dark[pin - 1] or dark
			_sensed_light[pin - 1] = _sensed_light[pin - 1] or not dark
	var both_working: bool = _sensed_light[0] and _sensed_light[1] and (_sensed_dark[0] or _sensed_dark[1])
	if _steps < 3 and point.distance_to(GalleryField.RIBBON_ZONES[_steps]) <= 0.09 and (_steps < 2 or both_working):
		_steps += 1
	return _result({"position_m": [point.x, point.y], "max_deviation_m": _max_deviation,
		"dark_readings_seen": _sensed_dark.duplicate(), "light_readings_seen": _sensed_light.duplicate()},
		"gallery_off_ribbon" if deviation > 0.12 else "")


func _moon(field: Dictionary, mode: RunMode, robot: Array[RID], point: Vector2, delta: float) -> Dictionary:
	var hardware: RunMode = mode.get_node_or_null(NodePath(field.moon_hardware)) as RunMode
	if hardware == null or not hardware.is_built():
		return {"error": "mission_environment_missing"}
	var ball: RigidBody3D = hardware.bodies[0]
	if not _moon_released:
		ball.freeze = false
		ball.sleeping = false
		_moon_released = true
	var position: Vector3 = hardware.part_global_transform(0).origin
	var contained: int = hardware.cup_object_count()
	if contained == 1 and position.x > GalleryField.BALL_START.x + 0.10:
		_steps = maxi(_steps, 1)
		# Keep the entire ball in the cup for 0.6 s after beginning to withdraw.
		_hold = _hold + delta if _peak_x - point.x >= 0.036 and _speed(mode, robot) <= 0.025 else 0.0
	else:
		_hold = 0.0
	if _hold + 0.000001 >= 0.60:
		_steps = 2
	var escaped: bool = position.y < GalleryField.FLOOR or absf(position.z - GalleryField.BALL_START.z) > 0.15
	return _result({"ball_m": [position.x, position.y, position.z], "cup_count": contained,
		"withdrawal_m": _peak_x - point.x, "contained_seconds": _hold}, "gallery_moon_lost" if escaped else "")


func _tunnel(mode: RunMode, robot: Array[RID], point: Vector2, delta: float) -> Dictionary:
	var arm: Dictionary = _antenna(mode, robot)
	if arm.is_empty():
		return _result({}, "gallery_antenna")
	var tip: Vector3 = arm.tip
	var bounds: AABB = _bounds(mode, robot)
	var collisions: bool = _touches_tunnel(mode, robot)
	var safe_height: bool = tip.y < GalleryField.TUNNEL_ROOF - 0.003
	var in_lane: bool = bounds.position.z > -GalleryField.TUNNEL_HALF_WIDTH and bounds.end.z < GalleryField.TUNNEL_HALF_WIDTH
	var error: String = "gallery_tunnel_contact" if collisions else ""
	match _steps:
		0:
			if safe_height and bounds.end.x < GalleryField.TUNNEL_IN and in_lane:
				_folded_tip = tip.y
				_steps = 1
			elif bounds.end.x >= GalleryField.TUNNEL_IN and error.is_empty():
				error = "gallery_fold_first"
		1:
			if point.x >= GalleryField.TUNNEL_IN and safe_height and in_lane:
				_steps = 2
		2:
			if bounds.position.x > GalleryField.TUNNEL_OUT and safe_height and in_lane:
				_steps = 3
		3:
			var raised: bool = tip.y >= _folded_tip + 0.045 and tip.y > GalleryField.TUNNEL_ROOF
			var outside: bool = bounds.position.x > GalleryField.TUNNEL_OUT and in_lane
			_hold = _hold + delta if raised and outside and _speed(mode, robot) <= 0.025 else 0.0
			if _hold + 0.000001 >= 0.40:
				_steps = 4
	if _steps in [1, 2] and bounds.end.x >= GalleryField.TUNNEL_IN and not in_lane and error.is_empty():
		error = "gallery_missed_tunnel"
	return _result({"tip_height_m": tip.y, "folded_tip_height_m": _folded_tip if is_finite(_folded_tip) else null,
		"front_m": bounds.end.x, "rear_m": bounds.position.x, "contact": collisions, "raised_seconds": _hold}, error)


func _ticket(field: Dictionary, mode: RunMode, robot: Array[RID], point: Vector2, delta: float) -> Dictionary:
	var eye: LineSensor = _eye(mode, robot, 1)
	var lamp: int = mode.single_signal_part(13, "LED")
	if eye == null or lamp < 0 or mode.bodies[lamp].get_rid() not in robot:
		return _result({}, "gallery_ticket_devices")
	var reading: int = eye.value()
	var expected_dark: bool = field.trial == 0
	var brightness: float = (mode.leds[lamp] as LEDDevice).brightness if mode.part_powered(lamp) else 0.0
	if _steps == 0 and eye.last_valid and (reading < 512) == expected_dark and point.length() < 0.055 and brightness < 0.05:
		_steps = 1
		_ticket_value = reading
	var target: Vector2 = GalleryField.TICKET_LEFT if expected_dark else GalleryField.TICKET_RIGHT
	var other: Vector2 = GalleryField.TICKET_RIGHT if expected_dark else GalleryField.TICKET_LEFT
	var wrong_lane: bool = point.x > 0.15 and signf(other.y) * point.y > 0.11
	var distance: float = target.distance_to(point)
	var speed: float = _speed(mode, robot)
	_hold = _hold + delta if _steps == 1 and distance <= 0.10 and speed <= 0.015 and brightness >= 0.5 else 0.0
	if _hold + 0.000001 >= 0.50:
		_steps = 2
	return _result({"ticket": "dark" if expected_dark else "light", "start_reflectance": _ticket_value,
		"position_m": [point.x, point.y], "target_error_m": distance,
		"speed_m_per_s": speed, "brightness": brightness, "stopped_lit_seconds": _hold},
		"gallery_wrong_lane" if wrong_lane else "")


func _result(details: Dictionary, failure: String = "") -> Dictionary:
	return {"value": float(_steps), "state": "valid", "details": details, "failure": failure}


static func _chassis_id(id: String) -> StringName:
	return &"kit_mount_dash" if id in ["2-5", "2-12"] else &"kit_mount_rover"


static func _eye(mode: RunMode, robot: Array[RID], pin: int) -> LineSensor:
	var eye: LineSensor = mode.line_on_pin(pin)
	if eye != null and mode.bodies[eye.part_index].get_rid() in robot and mode.part_powered(eye.part_index) and mode.part_powered(PowerNet.board_part(mode._graph)):
		return eye
	return null


static func _speed(mode: RunMode, robot: Array[RID]) -> float:
	var speed: float = 0.0
	for body: RigidBody3D in mode.bodies:
		if body.get_rid() in robot:
			speed = maxf(speed, body.linear_velocity.length())
	return speed


static func _bounds(mode: RunMode, robot: Array[RID]) -> AABB:
	var bounds := AABB()
	for index: int in mode.bodies.size():
		if mode.bodies[index].get_rid() in robot:
			var box: AABB = StageEvaluator.part_bounds(mode, index)
			bounds = bounds.merge(box) if bounds.has_volume() else box
	return bounds


static func _touches_tunnel(mode: RunMode, robot: Array[RID]) -> bool:
	for body: RigidBody3D in mode.bodies:
		if body.get_rid() not in robot:
			continue
		for contact: Node3D in body.get_colliding_bodies():
			if contact.get_parent() is Node3D and contact.name.begins_with("stage_wall_"):
				return true
	return false


static func _antenna(mode: RunMode, robot: Array[RID]) -> Dictionary:
	var wired: Dictionary = Wiring.pin_map(mode._graph)
	var servo: int = int(wired.get(1, {}).get("part", -1))
	if not mode.servos.has(servo) or mode.bodies[servo].get_rid() not in robot or not mode.part_powered(servo):
		return {}
	for link: Dictionary in mode._graph.links:
		var child: int = -1
		if link.a_part == servo and link.a_port == &"output":
			child = link.b_part
		elif link.b_part == servo and link.b_port == &"output":
			child = link.a_part
		if child >= 0 and mode._graph.parts[child].part_def.id == &"kit_servo_link_100":
			var port: Port = RunMode._port(mode._graph.parts[child].part_def, &"tip_b_front")
			return {"tip": mode.part_global_transform(child) * port.local_position}
	return {}
