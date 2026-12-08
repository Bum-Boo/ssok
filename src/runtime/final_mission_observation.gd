class_name FinalMissionObservation
extends RefCounted

var phase: int = 0
var held: float = 0.0
var farthest_x: float = -INF
var recovery_x: float = 0.0
var dock_front: float = 0.0
var rest_at: Vector3 = Vector3.ZERO
var rest_heading: Vector3 = Vector3.RIGHT
var last_elapsed: float = 0.0
var unseen: float = 0.0
var events: Array[Dictionary] = []
var telemetry: Dictionary = {}


func sample(field: Dictionary, mode: RunMode, judge: StageEvaluator) -> Dictionary:
	var graph: ConnectionGraph = mode._graph
	var chassis: int = BeginnerBuilds._first(graph, StringName(field.chassis))
	if chassis < 0:
		return {"error": "target_missing"}
	var robot: Array[RID] = mode.robot_rids(chassis)
	var position: Vector3 = mode.part_global_transform(chassis).origin
	var bounds := AABB()
	var speed: float = 0.0
	for part: int in graph.parts.size():
		var body: RigidBody3D = mode.bodies[part]
		if body.get_rid() not in robot:
			continue
		var box: AABB = StageEvaluator.part_bounds(mode, part)
		if not box.position.is_finite() or not box.size.is_finite():
			return {"error": "nonfinite_physics"}
		bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
		speed = maxf(speed, body.linear_velocity.length())
	telemetry = {"x": position.x, "z": position.z, "speed": speed, "front": bounds.end.x,
		"chassis_speed": mode.bodies[chassis].linear_velocity.length()}
	var dt: float = judge.elapsed - last_elapsed
	last_elapsed = judge.elapsed
	var failure: String
	match field.final_id:
		"3-9": failure = _recover(field, mode, robot, position, bounds, dt, judge.elapsed)
		"3-11": failure = _relay(field, mode, robot, position, bounds, speed, dt, judge)
		"3-12": failure = _deliver(field, mode, robot, bounds, mode.part_global_transform(chassis), dt, judge.elapsed)
	if not failure.is_empty():
		return {"failure": failure, "value": phase, "state": "valid"}
	return {"value": phase, "state": "valid"}


func _recover(field: Dictionary, mode: RunMode, robot: Array[RID], position: Vector3, bounds: AABB, dt: float, elapsed: float) -> String:
	var l: Dictionary = _read_eye(mode, robot, 1)
	var r: Dictionary = _read_eye(mode, robot, 2)
	telemetry.merge({"left": l, "right": r})
	if l.is_empty() or r.is_empty() or l.index == r.index:
		return "sensor_missing"
	var footprint := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
	if not (field.corridor as Rect2).encloses(footprint) or position.x < farthest_x - 0.025:
		return "recover_boundary"
	farthest_x = maxf(farthest_x, position.x)
	var tip: Rect2 = field.tip
	var lead: Rect2 = field.lead
	var next: Rect2 = field.recovery
	var sensor_x: float = maxf(l.x, r.x)
	if phase == 0 and (_sees(l, tip) or _sees(r, tip)):
		_advance(elapsed)
	elif phase == 1 and l.valid and r.valid and not l.dark and not r.dark and sensor_x > tip.end.x and sensor_x < lead.position.x:
		_advance(elapsed)
	elif phase == 2 and (_sees(l, lead) or _sees(r, lead)):
		recovery_x = position.x
		_advance(elapsed)
	elif phase == 3:
		var has_line: bool = _sees(l, lead) or _sees(r, lead) or _sees(l, next) or _sees(r, next)
		unseen = 0.0 if has_line else unseen + dt
		if unseen > 0.20:
			return "recover_lost_again"
		telemetry.recovered_distance = position.x - recovery_x
		if has_line and telemetry.recovered_distance >= 0.30:
			_advance(elapsed)
	return ""


func _relay(field: Dictionary, mode: RunMode, robot: Array[RID], position: Vector3, bounds: AABB,
		speed: float, dt: float, judge: StageEvaluator) -> String:
	var eye: Dictionary = _read_eye(mode, robot, 2)
	var shoulder: int = int(Wiring.pin_map(mode._graph).get(1, {}).get("part", -1))
	if eye.is_empty() or not mode.servos.has(shoulder) or not mode.part_powered(shoulder) or mode.bodies[shoulder].get_rid() not in robot:
		return "sensor_missing"
	var carrier: int = BeginnerBuilds._first(mode._graph, &"kit_led")
	if carrier < 0 or mode.bodies[carrier].get_rid() not in robot:
		return "target_missing"
	var y: float = StageEvaluator.part_bounds(mode, carrier).end.y
	telemetry.merge({"antenna_height": y, "eye": eye, "rear": bounds.position.x})
	var gate: Rect2 = field.gate
	for part: int in mode.bodies.size():
		var body: RigidBody3D = mode.bodies[part]
		if body.get_rid() not in robot:
			continue
		for contact: Node3D in body.get_colliding_bodies():
			if contact.name.begins_with("stage_wall"):
				judge.had_wall_contact = true
				return "relay_contact"
	# Passing the gate's X coordinate from beside the posts is not a crossing.
	if bounds.end.x >= gate.position.x and bounds.position.x <= gate.end.x:
		if bounds.position.z < gate.position.y or bounds.end.z > gate.end.y:
			return "relay_incomplete"
	if phase == 0 and y >= 0.155 and position.x < (field.first as Rect2).position.x:
		_advance(judge.elapsed)
	elif phase == 1 and _sees(eye, field.first):
		_advance(judge.elapsed)
	elif phase == 2 and bounds.end.x >= gate.position.x and y < float(field.ceiling):
		_advance(judge.elapsed)
	elif phase == 3 and bounds.position.x > gate.end.x:
		_advance(judge.elapsed)
	elif phase == 4:
		var receiver: Rect2 = field.receiver
		if _hold(_sees(eye, field.second) and receiver.has_point(Vector2(position.x, position.z))
				and y >= 0.155 and speed <= 0.015, dt):
			_advance(judge.elapsed)
	return ""


func _deliver(field: Dictionary, mode: RunMode, robot: Array[RID], bounds: AABB, pose: Transform3D, dt: float, elapsed: float) -> String:
	var ball: RigidBody3D = field.ball
	var eye: Dictionary = _read_eye(mode, robot, 1)
	var part: int = mode.single_signal_part(2, "Button")
	if eye.is_empty() or not mode.buttons.has(part) or mode.bodies[part].get_rid() not in robot:
		return "sensor_missing"
	var button: ContactButton = mode.buttons[part]
	var pockets: Array = field.pockets
	var expected: int = field.trial
	var cup: AABB = pockets[expected]
	var r: float = FinalMissionField.SAMPLE_RADIUS
	var volume := AABB(ball.global_position - Vector3.ONE * r, Vector3.ONE * r * 2.0)
	# Match the collision solver's resting-contact tolerance, not a center-only test.
	var inside: bool = cup.grow(0.0015).encloses(volume)
	telemetry.merge({"sample": [ball.position.x, ball.position.y, ball.position.z],
		"sample_speed": ball.linear_velocity.length(), "eye": eye, "button": button.is_pressed(), "inside": inside})
	if (pockets[1 - expected] as AABB).grow(0.0015).encloses(volume):
		return "deliver_wrong_pocket"
	if phase == 0 and eye.valid and eye.dark == (expected == 0) and bounds.end.x < 0.26 and not button.is_pressed():
		_advance(elapsed)
	elif phase == 1 and button.is_pressed():
		if field.plates[1 - expected] in mode.bodies[part].get_colliding_bodies():
			return "deliver_wrong_pocket"
		if field.plates[expected] in mode.bodies[part].get_colliding_bodies():
			dock_front = bounds.end.x
			_advance(elapsed)
	elif phase == 2:
		# The plunger can momentarily lose contact after an impact. Judge a
		# retreat from the physical envelope, not switch chatter.
		if bounds.end.x < dock_front - 0.025:
			return "deliver_early_retreat"
		if _hold(inside and ball.linear_velocity.length() <= 0.035, dt):
			_advance(elapsed)
	elif phase == 3 and not button.is_pressed() and bounds.end.x < dock_front - 0.025:
		_advance(elapsed)
	elif phase == 4:
		telemetry.clearance = cup.position.x - bounds.end.x
		# Assess the parked pose across the hold, not momentary caster solver jitter.
		if held == 0.0:
			rest_at = pose.origin
			rest_heading = pose.basis.x
		if _hold(inside and telemetry.clearance >= 0.12 and pose.origin.distance_to(rest_at) <= 0.003
				and pose.basis.x.dot(rest_heading) >= cos(deg_to_rad(2.0)), dt):
			_advance(elapsed)
	if phase >= 3 and not inside:
		return "deliver_sample_lost"
	return ""


func hint_reason(id: String) -> String:
	match id:
		"3-9": return "recover_incomplete"
		"3-11": return "relay_incomplete"
		"3-12":
			if phase < 2:
				return "deliver_no_contact"
			return "deliver_sample_lost" if phase == 2 else "deliver_short_retreat"
	return ""


func _hold(condition: bool, dt: float) -> bool:
	held = held + dt if condition else 0.0
	return held >= 0.5 - 0.000001


func _advance(elapsed: float) -> void:
	phase += 1
	held = 0.0
	events.append({"step": phase, "elapsed": elapsed, "observed": telemetry.duplicate(true)})


static func _read_eye(mode: RunMode, robot: Array[RID], pin: int) -> Dictionary:
	var eye: LineSensor = mode.line_on_pin(pin)
	if eye == null or mode.bodies[eye.part_index].get_rid() not in robot or not mode.part_powered(eye.part_index) or not mode.part_powered(PowerNet.board_part(mode._graph)):
		return {}
	var dark: bool = eye.is_dark()
	var point: Vector3 = mode.part_global_transform(eye.part_index).origin
	return {"index": eye.part_index, "x": point.x, "z": point.z, "valid": eye.last_valid, "dark": dark}


static func _sees(eye: Dictionary, area: Rect2) -> bool:
	return eye.valid and eye.dark and area.has_point(Vector2(eye.x, eye.z))
