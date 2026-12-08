class_name CampaignObservation
extends RefCounted

## Accumulates ordered evidence for one attempt. Reset never changes the learner's build.
var field: Dictionary = {}
var _gallery := GalleryObservation.new()
var _field_observation := FieldMissionObservation.new()
var final_mission := FinalMissionObservation.new()
var _phase: int = 0
var _lit: float = 0.0
var _dark: float = 0.0
var _signals: int = 0
var _checked: int = 0
var _last_elapsed: float = 0.0
var _duration: float = 0.0
var _step: int = 0
var _step_hold: float = 0.0
var _wheel_degrees: float = 0.0
var _safe: bool = true
var _dark_total: float = 0.0
var _last_position: Vector3
var _max_spawn_radius: float = 0.0
var _early_light_hold: float = 0.0
var _false_light: bool = false
var _entered_approach: bool = false
var _peak_approach: float = 0.0
var _milestones: Array[Dictionary] = []


func reset() -> void:
	_gallery = GalleryObservation.new()
	_field_observation.reset(field)
	if field.has("final_id"):
		final_mission = FinalMissionObservation.new()
	_phase = 0
	_lit = 0.0
	_dark = 0.0
	_signals = 0
	_checked = 0
	_last_elapsed = 0.0
	_duration = 0.0
	_step = 0
	_step_hold = 0.0
	_wheel_degrees = 0.0
	_safe = true
	_dark_total = 0.0
	_last_position = Vector3.ZERO
	_max_spawn_radius = 0.0
	_early_light_hold = 0.0
	_false_light = false
	_entered_approach = false
	_peak_approach = 0.0
	_milestones.clear()


func start_valid(graph: ConnectionGraph) -> bool:
	if field.has("gallery_id"):
		return GalleryObservation.start_valid(field.gallery_id, graph)
	if field.has("field_id"):
		return FieldMissionObservation.start_valid(graph, field)
	if field.has("final_id"):
		var chassis: int = BeginnerBuilds._first(graph, StringName(field.chassis))
		if chassis < 0:
			return false
		var spawn: Transform3D = graph.parts[chassis].transform
		if absf(spawn.origin.x) > 0.04 or absf(spawn.origin.z) > 0.035 or spawn.basis.x.dot(Vector3.RIGHT) < 0.95:
			return false
	if field.has("spawn_limit"):
		var front: float = -INF
		for part: Dictionary in graph.parts:
			var box: AABB = part.transform * part.part_def.mesh.get_aabb()
			front = maxf(front, box.end.x)
		if front > field.spawn_limit:
			return false
	if field.has("lift_limit"):
		for part: Dictionary in graph.parts:
			var box: AABB = part.transform * part.part_def.mesh.get_aabb()
			if part.part_def.id == &"kit_gripper_base" and box.end.y >= field.lift_limit:
				return false
	if field.has("reverse_entry"):
		var chassis: int = _chassis(graph)
		if chassis < 0 or graph.parts[chassis].transform.origin.x < float(field.reverse_entry):
			return false
	return true


func observe(metric: String, mode: RunMode, judge: StageEvaluator) -> Dictionary:
	if field.is_empty():
		return {"error": "mission_environment_missing"}
	match metric:
		GalleryMissions.METRIC:
			if not field.has("gallery_id"):
				return {"error": "mission_environment_missing"}
			return _gallery.observe(field, mode, judge)
		"field_progress":
			return _field_observation.observe(mode, judge, field)
		"light_signal":
			var sample: Dictionary = judge.measurement("led_lit", -1, mode)
			if sample.has("error"):
				return sample
			var now: bool = sample.value >= 0.5
			var delta: float = judge.elapsed - _last_elapsed
			_last_elapsed = judge.elapsed
			if now:
				_lit = _lit + delta if _phase == 1 else delta
				_phase = 1
				_dark = 0.0
				_dark_total = 0.0
			elif _phase == 1 and _lit >= float(field.get("light_seconds", 0.8)) and _lit <= float(field.get("light_max", 1.4)):
				_phase = 2
				_dark = delta
				_dark_total = delta
			elif _phase == 2:
				_dark += delta
				_dark_total += delta
				if _dark >= float(field.get("dark_seconds", 0.3)):
					_phase = 0
					_signals += 1
			else:
				_phase = 0
				_dark_total += delta
			return {"value": float(_signals), "state": "valid"}
		"light_dark":
			return _value(_dark_total)
		"sequence":
			if field.has("final_id"):
				return final_mission.sample(field, mode, judge)
			var steps: Array = field.get("sequence", [])
			if steps.is_empty():
				return {"error": "mission_environment_missing"}
			var delta: float = judge.elapsed - _duration
			_duration = judge.elapsed
			if field.get("button_light_only", false):
				var button: Dictionary = observe("button_contact", mode, judge)
				var light: Dictionary = observe("wired_light", mode, judge)
				if button.has("error"):
					return button
				if light.has("error"):
					return light
				# Keep a small window for the polling program and contact debounce.
				_early_light_hold = _early_light_hold + delta if light.value > 0.05 and button.value == 0.0 else 0.0
				_false_light = _false_light or _early_light_hold > 0.10
				if _false_light:
					return {"value": float(_step), "state": "valid", "failure": "light_before_contact", "details": {"phases": _milestones.duplicate(true)}}
			if _step < steps.size():
				var step: Dictionary = steps[_step]
				var met: bool = true
				var values: Dictionary = {}
				for condition: Array in step.checks:
					var sample: Dictionary = _condition(condition, mode, judge)
					if sample.has("error"):
						return sample
					var value: Variant = sample.get("value")
					values[condition[0]] = value
					met = met and value != null and value >= condition[1] and value <= condition[2]
				_step_hold = _step_hold + delta if met else 0.0
				if met and _step_hold + 0.000001 >= step.seconds:
					_milestones.append({"phase": _step + 1, "seconds": judge.elapsed, "observed": values})
					_step += 1
					_step_hold = 0.0
			return {"value": float(_step), "state": "valid", "details": {"phases": _milestones.duplicate(true)}}
		"wheel_turn", "wheel_speed":
			var wheel: int = _attached_to(mode._graph, "tt_motor", "shaft_left")
			if wheel < 0:
				return {"error": "target_missing"}
			var angular: float = rad_to_deg(mode.bodies[wheel].angular_velocity.length())
			if metric == "wheel_speed":
				return _value(angular)
			_wheel_degrees += angular * (judge.elapsed - _last_elapsed)
			_last_elapsed = judge.elapsed
			return _value(_wheel_degrees)
		"eye_zone", "eye_strips", "matching_light":
			var reading: Dictionary = _read_eye(mode)
			if reading.has("error"):
				return reading
			if metric == "matching_light":
				var brightness: Dictionary = observe("wired_light", mode, judge)
				if brightness.has("error"):
					return brightness
				if not reading.valid:
					return _value(0.0)
				var expects_dark: bool = field.get("reference_dark", false)
				var matches: bool = reading.dark == expects_dark and (brightness.value >= 0.5 if expects_dark else brightness.value <= 0.05)
				return _value(float(int(matches)))
			var position: Vector3 = reading.position
			var point := Vector2(position.x, position.z)
			if metric == "eye_zone":
				return _value(float(int(reading.valid and reading.dark and (field.eye_zone as Rect2).has_point(point))))
			var strips: Array = field.get("strips", [])
			if _checked < strips.size() and reading.valid and reading.dark and (strips[_checked] as Rect2).has_point(point):
				_checked += 1
			return _value(float(_checked))
		"turn_yaw", "spawn_radius", "spawn_distance", "chassis_height", "bay_yaw", "rear_distance":
			var index: int = _chassis(mode._graph)
			if index < 0:
				return {"error": "target_missing"}
			var initial: Transform3D = mode._graph.parts[index].transform
			var current: Transform3D = mode.part_global_transform(index)
			if metric == "rear_distance":
				for sensor_index: int in mode._graph.parts.size():
					if mode._graph.parts[sensor_index].part_def.id != &"hc_sr04":
						continue
					var sensor_pose: Transform3D = mode.part_global_transform(sensor_index)
					if sensor_pose.basis.z.dot(-current.basis.x) < 0.85 or not mode.part_powered(sensor_index):
						continue
					var sensor: SonarSensor = mode.sonar_for_part(sensor_index)
					if sensor != null:
						var distance: float = sensor.measure_cm()
						if sensor.last_valid:
							return _value(distance)
				return {"value": null, "state": "out_of_range"}
			if metric == "chassis_height":
				return _value(current.origin.y)
			if metric in ["spawn_radius", "spawn_distance"]:
				var distance: float = Vector2(initial.origin.x, initial.origin.z).distance_to(Vector2(current.origin.x, current.origin.z))
				_max_spawn_radius = maxf(_max_spawn_radius, distance)
				if metric == "spawn_distance":
					return _value(distance)
				return _value(_max_spawn_radius)
			var start := Vector2(initial.basis.x.x, initial.basis.x.z).normalized()
			var direction := Vector2(current.basis.x.x, current.basis.x.z).normalized()
			if metric == "bay_yaw":
				return _value(absf(rad_to_deg(Vector2.RIGHT.angle_to(direction))))
			return _value(absf(rad_to_deg(start.angle_to(direction))))
		"tool_zone":
			var index: int = BeginnerBuilds._first(mode._graph, &"kit_gripper_base")
			if index < 0:
				return {"error": "target_missing"}
			var position: Vector3 = StageEvaluator.part_bounds(mode, index).get_center()
			return _value(float(int(position.distance_to(field.tool_zone) <= 0.025)))
		"object_lift", "sample_in_cup":
			if field.has("sample_rig"):
				var rig: RunMode = mode.get_node_or_null(NodePath(field.sample_rig)) as RunMode
				if rig == null or not rig.is_built():
					return {"error": "mission_environment_missing"}
				var ball: RigidBody3D = rig.bodies[0]
				if metric == "sample_in_cup":
					for gripper: ContactGripper in mode._grippers:
						if gripper.is_holding():
							return _value(0.0)
					return _value(float(rig.cup_object_count()))
				return _value(ball.global_position.y - (field.sample_origin as Vector3).y)
			var object: int = BeginnerBuilds._first(mode._graph, &"kit_env_ball")
			if object < 0:
				return {"error": "target_missing"}
			return _value(mode.part_global_transform(object).origin.y - mode._graph.parts[object].transform.origin.y)
		"safe_approach":
			var gap: Dictionary = judge.measurement("wall_distance", -1, mode)
			if gap.has("error"):
				return gap
			var index: int = _chassis(mode._graph)
			if index < 0:
				return {"error": "target_missing"}
			_entered_approach = _entered_approach or gap.value <= 0.15
			if _entered_approach:
				_peak_approach = maxf(_peak_approach, mode.bodies[index].linear_velocity.length())
				_safe = _safe and _peak_approach <= 0.12
			return {"value": float(int(_safe and _entered_approach)), "state": "valid",
				"details": {"gap_m": gap.value, "max_chassis_speed_m_s": _peak_approach}}
		"button_contact":
			for pin: int in Wiring.pin_map(mode._graph):
				var part: int = mode.single_signal_part(pin, "Button")
				if mode.buttons.has(part):
					var button: ContactButton = mode.buttons[part]
					var pressed: bool = button.pressed_against(field.button_target) if field.has("button_target") else button.is_pressed()
					if pressed:
						return _value(1.0)
			return _value(0.0)
		"wired_light":
			var board: int = PowerNet.board_part(mode._graph)
			if board < 0 or not mode.part_powered(board):
				return {"error": "target_missing"}
			var brightest: float = -1.0
			for pin: int in Wiring.pin_map(mode._graph):
				var part: int = mode.single_signal_part(pin, "LED")
				if mode.leds.has(part) and mode.part_powered(part):
					brightest = maxf(brightest, (mode.leds[part] as LEDDevice).brightness)
			return _value(brightest) if brightest >= 0.0 else {"error": "target_missing"}
		"platform_wheels":
			var chassis: int = _chassis(mode._graph)
			if chassis < 0:
				return {"error": "target_missing"}
			var zone: Rect2 = field.parking
			var center: Vector3 = mode.part_global_transform(chassis).origin
			if center.y < 0.165 or not zone.has_point(Vector2(center.x, center.z)):
				return _value(0.0)
			var drivetrain: Array[RID] = mode.robot_rids(chassis)
			var wheels: int = 0
			for index: int in mode._graph.parts.size():
				if mode._graph.parts[index].part_def.wheel_radius <= 0.0 or mode.bodies[index].get_rid() not in drivetrain:
					continue
				var wheel: Vector3 = mode.part_global_transform(index).origin
				if wheel.y >= 0.155 and zone.has_point(Vector2(wheel.x, wheel.z)):
					wheels += 1
			return _value(float(int(wheels >= 4)))
		"gear_ratio":
			for index: int in mode.gears:
				var gear: GearConstraint = mode.gears[index]
				if not is_instance_valid(gear.input) or not is_instance_valid(gear.output):
					continue
				var shaft_driven: bool = false
				for motor: DriveMotor in mode.motors.values():
					if motor.wheel == gear.input and motor.supply_ok and not is_zero_approx(motor.duty):
						shaft_driven = true
						break
				if not shaft_driven:
					continue
				var axis: Vector3 = mode.part_global_transform(index).basis.z
				var input_speed: float = (gear.input.angular_velocity - gear.housing.angular_velocity).dot(axis)
				var output_speed: float = (gear.output.angular_velocity - gear.housing.angular_velocity).dot(axis)
				if absf(input_speed) >= 1.0 and input_speed * output_speed < 0.0:
					return {"value": -input_speed / output_speed, "state": "valid",
						"details": {"input_rad_s": input_speed, "output_rad_s": output_speed}}
			return _value(0.0)
		"checkpoints", "parked":
			var bounds := AABB()
			var found: bool = false
			for index: int in StageEvaluator._robot_indices(mode._graph):
				var box: AABB = StageEvaluator.part_bounds(mode, index)
				if not box.position.is_finite() or not box.size.is_finite():
					return {"error": "nonfinite_physics"}
				bounds = bounds.merge(box) if found else box
				found = true
			if not found:
				return {"error": "target_missing"}
			var footprint := Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
			if metric == "parked":
				if not field.has("parking"):
					return {"error": "mission_environment_missing"}
				return {"value": float(int((field.parking as Rect2).encloses(footprint))), "state": "valid"}
			var checkpoints: Array = field.get("checkpoints", [])
			if checkpoints.is_empty():
				return {"error": "mission_environment_missing"}
			if _checked < checkpoints.size() and (checkpoints[_checked] as Rect2).encloses(footprint):
				_checked += 1
			return {"value": float(_checked), "state": "valid"}
	return {"error": "unknown_metric"}


func _condition(condition: Array, mode: RunMode, judge: StageEvaluator) -> Dictionary:
	var metric: String = condition[0]
	if metric in StageDefinition.CAMPAIGN_METRICS:
		return observe(metric, mode, judge)
	return judge.measurement(metric, -1, mode, condition[3] if condition.size() > 3 else "*")


static func _value(value: float) -> Dictionary:
	return {"value": value, "state": "valid"} if is_finite(value) else {"error": "nonfinite_physics"}


static func _chassis(graph: ConnectionGraph) -> int:
	for id: StringName in [&"kit_mount_dash", &"kit_mount_rover", &"kit_mount_turntable"]:
		var part: int = BeginnerBuilds._first(graph, id)
		if part >= 0:
			return part
	return -1


static func _attached_to(graph: ConnectionGraph, id: String, port: String) -> int:
	var part: int = BeginnerBuilds._first(graph, StringName(id))
	for link: Dictionary in graph.links:
		if link.a_part == part and link.a_port == port:
			return link.b_part
		if link.b_part == part and link.b_port == port:
			return link.a_part
	return -1


static func _read_eye(mode: RunMode) -> Dictionary:
	for pin: int in Wiring.pin_map(mode._graph):
		var eye: LineSensor = mode.line_on_pin(pin)
		if eye == null or not mode.part_powered(eye.part_index) or not mode.part_powered(PowerNet.board_part(mode._graph)):
			continue
		var dark: bool = eye.is_dark()
		return {"valid": eye.last_valid, "dark": dark, "position": mode.part_global_transform(eye.part_index).origin}
	return {"error": "sensor_missing"}
