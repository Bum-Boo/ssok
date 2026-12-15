extends SceneTree

var _checks: int = 0
var _failures: int = 0
var _hardware: RunMode
var _runtime: MiniRuntime
const ENCLOSED: Array[String] = ["battery_holder_4aa", "microbit", "kit_controller_compact", "motor_driver"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var floor := StaticBody3D.new()
	var plane := BoxShape3D.new()
	plane.size = Vector3(8, 0.1, 8)
	var collision := CollisionShape3D.new()
	collision.shape = plane
	floor.add_child(collision)
	root.add_child(floor)
	_hardware = RunMode.new()
	_hardware.power_tier = 1
	root.add_child(_hardware)
	_runtime = MiniRuntime.new()
	_runtime.hardware = _hardware
	root.add_child(_runtime)
	for robot: Dictionary in RobotLineup.ROBOTS:
		var preset: Dictionary = RobotLineup.build(robot.id)
		var graph: ConnectionGraph = preset.graph
		_check_graph(robot, graph, preset.code)
		_check_visual_clearance(robot.title, graph)
		match robot.id:
			"arm": await _arm(graph, preset.code)
			"rover": await _rover(graph, preset.code)
			"pup": await _pup(graph, preset.code)
			"claw-crane": await _crane(graph, preset.code)
			"dash": await _dash(graph, preset.code)
		_runtime.stop()
		_hardware.teardown()
		await process_frame
	_check_visual_clearance("Stage 1 Rover", RoverPreset.light_board())
	_check_visual_clearance("Stage 3 Arm", ArmPreset.beginner())
	for id: String in ["arm", "car"]:
		var record: Dictionary = LegacyProjectFixture.record(id)
		var restored: Dictionary = ProjectStore.parse(ProjectStore.serialize(record))
		_check(not record.is_empty() and restored == record, "legacy %s project and learner source round trip" % id)
	_check(MotionSnapshot._catalog().has("flag"), "archived flag part remains readable")
	_runtime.free()
	_hardware.free()
	floor.free()
	await process_frame
	print("robot_lineup_presets_check: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)


func _check_graph(robot: Dictionary, graph: ConnectionGraph, code: String) -> void:
	var title: String = robot.title
	var record: Dictionary = RobotLineup.project(robot)
	_check(not record.is_empty() and ProjectStore.graph_from(record) != null, title + " can load a separate project copy")
	_check(MotionSnapshot.encode(graph) == record.get("graph", {}) and code == record.get("source", ""), title + " featured and example use the same build")
	_check(PowerNet.evaluate(graph).problems.is_empty(), title + " has a complete power circuit")
	_check(RobotLineup.thumbnail(robot) != null, title + " has a bundled thumbnail")
	var occupied: Dictionary = {}
	for link: Dictionary in graph.links:
		var a: Dictionary = graph.parts[link.a_part]
		var b: Dictionary = graph.parts[link.b_part]
		var pa: Port = RunMode._port(a.part_def, link.a_port)
		var pb: Port = RunMode._port(b.part_def, link.b_port)
		var label: String = "%s %s.%s → %s.%s" % [title, a.part_def.id, pa.id, b.part_def.id, pb.id]
		for endpoint: String in ["a", "b"]:
			var key: String = "%d.%s" % [link[endpoint + "_part"], link[endpoint + "_port"]]
			_check(not occupied.has(key), label + " uses a free port")
			occupied[key] = true
		_check(pa.kind == pb.kind and (pa.accepts.is_empty() or pb.tag in pa.accepts)
			and (pb.accepts.is_empty() or pa.tag in pb.accepts), label + " accepts both ways")
		if pa.kind == Port.Kind.MECH:
			_check((a.transform * pa.local_position).distance_to(b.transform * pb.local_position) < 0.00001, label + " aligns anchors")
			_check((a.transform.basis * pa.local_normal).dot(b.transform.basis * pb.local_normal) < -0.999, label + " mates faces")
	print("LINEUP %s parts=%d links=%d" % [title, graph.parts.size(), graph.links.size()])


func _start(graph: ConnectionGraph, code: String) -> void:
	var board: int = PowerNet.board_part(graph)
	_runtime.sleep_scale = BoardProfile.for_id(graph.parts[board].part_def.board_profile_id).sleep_unit_seconds
	_hardware.build(graph)
	_runtime.run(code)


func _check_visual_clearance(title: String, graph: ConnectionGraph) -> void:
	var shells: Array[int] = []
	var equipment: Array[int] = []
	var enclosed: Array[int] = []
	var wheels: Array[Vector3] = []
	var bounds: Array[AABB] = []
	for index: int in graph.parts.size():
		var part: Dictionary = graph.parts[index]
		var definition: PartDef = part.part_def
		var id: String = definition.id
		bounds.append(part.transform * definition.mesh.get_aabb())
		if id.begins_with("shell_"):
			shells.append(index)
		elif definition.wheel_radius > 0 or id in ENCLOSED or id in ["tt_motor", "kit_wheel_bearing", "ball_caster"]:
			equipment.append(index)
			if id in ENCLOSED:
				enclosed.append(index)
		if id == "kit_wheel_grouser_90":
			wheels.append(part.transform.origin)
	for cover: int in shells:
		for item: int in equipment:
			_check_clearance(title, graph, bounds, cover, item)
	for item: int in enclosed:
		for other: int in equipment:
			if other > item or (other < item and other not in enclosed):
				_check_clearance(title, graph, bounds, item, other)
	var ring: int = BeginnerBuilds._first(graph, &"shell_arm_base")
	var turntable: int = BeginnerBuilds._first(graph, &"kit_turntable_120")
	if ring >= 0 and turntable >= 0:
		var offset: Vector3 = graph.parts[ring].transform.origin - graph.parts[turntable].transform.origin
		_check(Vector2(offset.x, offset.z).length() < 0.00001, title + " has concentric ring and turntable axes")
		for index: int in enclosed:
			_check(bounds[index].end.x < bounds[ring].position.x and
				absf(graph.parts[index].transform.origin.z) < 0.00001, title + " electronics fit behind the ring")
	if title == "SSOK Rover":
		_check(wheels.size() == 4 and BeginnerBuilds._first(graph, &"ball_caster") < 0,
			title + " has four grouser wheels and no caster")
		var bearings: Array[Dictionary] = graph.parts.filter(func(part: Dictionary) -> bool:
			return part.part_def.id == &"kit_wheel_bearing")
		_check(bearings.size() == 2 and bearings.all(func(part: Dictionary) -> bool:
			var bearing: PartDef = part.part_def
			return bearing.passive_hinge and bearing.actuator_max_deg - bearing.actuator_min_deg >= 360.0),
			title + " front wheels use two unrestricted passive bearings")
		if wheels.size() == 4:
			for pair: int in [0, 2]:
				_check(absf(wheels[pair].x - wheels[pair + 1].x) < 0.00001 and
					absf(wheels[pair].z + wheels[pair + 1].z) < 0.00001, title + " has symmetric wheel pairs")
	var deck: int = BeginnerBuilds._first(graph, &"kit_mount_pup")
	if deck >= 0:
		var head: int = BeginnerBuilds._first(graph, &"shell_pup_head")
		_check(bounds[head].end.z - bounds[deck].end.z > 0.015, title + " face leads the body plate")
		for index: int in equipment:
			_check(bounds[index].end.y < bounds[deck].position.y + 0.0001 and
				absf(graph.parts[index].transform.origin.x) < 0.00001, title + " carries electronics under the centreline")


func _check_clearance(title: String, graph: ConnectionGraph, bounds: Array[AABB], a: int, b: int) -> void:
	var overlap: Vector3 = bounds[a].intersection(bounds[b]).size
	_check(minf(minf(overlap.x, overlap.y), overlap.z) <= 0.0001, "%s: %s clears %s" %
		[title, graph.parts[a].part_def.id, graph.parts[b].part_def.id])


func _arm(graph: ConnectionGraph, code: String) -> void:
	var gripper: int = BeginnerBuilds._first(graph, &"kit_gripper_base")
	_start(graph, code)
	var initial: float = _hardware.part_global_transform(gripper).origin.y
	var peak: float = initial
	for tick: int in 150:
		await physics_frame
		peak = maxf(peak, _hardware.part_global_transform(gripper).origin.y)
	print("ARM initial_m=%.5f peak_m=%.5f" % [initial, peak])
	_check(_runtime.state == "finished" and peak > initial + 0.02, "arm sample actually raises the gripper")
	_check(_hardware._grippers.size() == 1, "arm jaws and powered servo form a contact gripper")
	_runtime.stop()
	_hardware.teardown()
	var beginner: ConnectionGraph = ArmPreset.beginner()
	gripper = BeginnerBuilds._first(beginner, &"kit_gripper_base")
	_start(beginner, ArmPreset.BEGINNER_CODE)
	await _ticks(125)
	var height: float = StageEvaluator.part_bounds(_hardware, gripper).end.y
	print("ARM beginner_top_m=%.5f" % height)
	_check(_hardware.wired_servo_channels().size() == 1 and height >= 0.155, "the single-shoulder arm reaches the green line")


func _rover(graph: ConnectionGraph, code: String) -> void:
	_check(not AgentCameraLoop.robot_configuration(graph).is_empty(), "Rover qualifies for the graph-derived AI camera")
	_start(graph, code)
	await _ticks(195)
	var position: float = _hardware.part_global_transform(0).origin.x
	var distance: Dictionary = StageEvaluator.new().measurement("min_x", -1, _hardware)
	print("ROVER chassis_x_m=%.5f trailing_x_m=%.5f" % [position, float(distance.get("value", -1.0))])
	_check(_runtime.state == "finished" and float(distance.get("value", -1.0)) >= 0.5, "entire Rover crosses the 0.50 m gate")
	_runtime.stop()
	_hardware.teardown()
	var wall_graph: ConnectionGraph = RoverPreset.build(0.8)
	_start(wall_graph, RoverPreset.BRAKE_CODE)
	var rule: Dictionary = StageLevels.stage_definition(StageLevels.find("wall-brake"))
	var evaluator := StageEvaluator.new()
	evaluator.configure(rule, wall_graph)
	evaluator.start(wall_graph)
	for tick: int in 300:
		await physics_frame
		evaluator.observe(_hardware, wall_graph, 1.0 / 60.0)
		if evaluator.success:
			break
	print("ROVER brake=%s" % JSON.stringify(evaluator.result()))
	_check(evaluator.success and not evaluator.result().wall_contact, "Rover meets the three wall-brake rules with actual sonar")


func _pup(graph: ConnectionGraph, code: String) -> void:
	_hardware.build(graph)
	var gait := QuadrupedGait.new()
	root.add_child(gait)
	_check(gait.configure(_hardware, graph), "Pup discovers four powered hip-knee chains")
	_check(_hardware.wired_servo_channels().size() == 8, "Pup has eight independent servo channels")
	var minimum_height: float = INF
	var maximum_height: float = -INF
	for part: Dictionary in graph.parts:
		if part.part_def.id == &"kit_foot_tip":
			var sole: float = part.transform.origin.y - part.part_def.sphere_radius
			minimum_height = minf(minimum_height, sole)
			maximum_height = maxf(maximum_height, sole)
	_check(maximum_height - minimum_height < 0.0001 and absf(minimum_height - PresetBuild.FLOOR_TOP) <= 0.0021,
		"Pup's four neutral feet share the workbench plane")
	var bounds: Dictionary = _leg_bounds(graph)
	for side: String in ["left", "right"]:
		var front: AABB = bounds["front_" + side]
		var rear: AABB = bounds["rear_" + side]
		_check(front.position.z > rear.end.z, "Pup's front and rear " + side + " legs have neutral clearance")
	for pair: String in ["front", "rear"]:
		var left: AABB = bounds[pair + "_left"]
		var right: AABB = bounds[pair + "_right"]
		_check(right.position.x > left.end.x, "Pup's " + pair + " legs have left-to-right neutral clearance")
	var start: Vector3 = _hardware.part_global_transform(gait.body_part).origin
	var upright: float = 1.0
	gait.set_enabled(true)
	gait.set_move_input(Vector2(0, 1))
	for tick: int in 600:
		await physics_frame
		upright = minf(upright, _hardware.part_global_transform(gait.body_part).basis.y.dot(Vector3.UP))
	var travel: Vector3 = _hardware.part_global_transform(gait.body_part).origin - start
	print("PUP 10s forward_m=%.5f lateral_m=%.5f min_upright=%.5f" % [travel.z, travel.x, upright])
	_check(travel.z >= 0.20 and upright > 0.65, "Pup crawls at least 20 cm in ten seconds and never overturns")
	gait.free()
	_hardware.teardown()
	await process_frame
	_start(graph, code)
	await _ticks(565)
	_check(_runtime.state == "finished", "Pup's graph-derived learner program completes")


func _leg_bounds(graph: ConnectionGraph) -> Dictionary:
	var result: Dictionary = {}
	var topology := RobotTopology.new(graph)
	var leg_map: Dictionary = QuadrupedGait.discover(graph).legs
	for name: StringName in leg_map:
		var leg: Dictionary = leg_map[name]
		var groups: Array[int] = []
		for hinge: Dictionary in topology.hinges:
			if hinge.owner in [leg.hip, leg.knee]:
				groups.append(topology.groups[hinge.output])
		var bounds: AABB = StageEvaluator.part_bounds(_hardware, leg.hip)
		for part: int in graph.parts.size():
			if topology.groups[part] in groups:
				bounds = bounds.merge(StageEvaluator.part_bounds(_hardware, part))
		result[String(name)] = bounds
	return result


func _crane(graph: ConnectionGraph, code: String) -> void:
	var ball: int = BeginnerBuilds._first(graph, &"kit_env_ball")
	_start(graph, code)
	var initial: float = _hardware.part_global_transform(ball).origin.y
	var held_height: float = initial
	var held: bool = false
	for tick: int in 280:
		await physics_frame
		if not _hardware._grippers.is_empty() and _hardware._grippers[0].is_holding():
			held = true
			held_height = maxf(held_height, _hardware.part_global_transform(ball).origin.y)
	var count: int = _hardware.cup_object_count()
	print("CRANE ball_start_m=%.5f held_peak_m=%.5f cup_count=%d" % [initial, held_height, count])
	_check(held and held_height > initial + 0.12, "real jaw contacts hold and lift the ball")
	_check(_runtime.state == "finished" and count >= 1 and held and not _hardware._grippers[0].is_holding(), "empty jaws release a ball that settles in the cup")


func _dash(graph: ConnectionGraph, code: String) -> void:
	_start(graph, code)
	var left: LineSensor = _hardware.line_on_pin(1)
	var right: LineSensor = _hardware.line_on_pin(2)
	var left_turns: int = 0
	var right_turns: int = 0
	for tick: int in 500:
		await physics_frame
		if left == null or right == null:
			break
		if left.is_dark() and not right.is_dark():
			left_turns += 1
		if right.is_dark() and not left.is_dark():
			right_turns += 1
		if _runtime.state == "finished":
			break
	var end: Vector3 = _hardware.part_global_transform(0).origin
	print("DASH x_m=%.5f z_m=%.5f left_only=%d right_only=%d" % [end.x, end.z, left_turns, right_turns])
	_check(_runtime.state == "finished" and end.x >= 0.5 and absf(end.z + 0.02) <= 0.04
		and mini(left_turns, right_turns) > 6, "Dash uses both reflectance sensors to follow the physical line")


func _ticks(count: int) -> void:
	for tick: int in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(description)
