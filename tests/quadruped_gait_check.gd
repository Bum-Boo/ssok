extends SceneTree

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var graph: ConnectionGraph = _fixture()
	var discovered: Dictionary = QuadrupedGait.discover(graph)
	_check(not discovered.is_empty(), "root and four legs are discovered from eight rotating links")
	if not discovered.is_empty():
		_check(discovered.body_part == 0 and discovered.legs.size() == 4, "discovery reports the graph body and four corners")
		_check(discovered.legs.front_left.hip == 1 and discovered.legs.rear_right.knee == 11, "corner roles come from transformed geometry")
		_check(discovered.legs.front_left.hip_sign == 1.0 and discovered.legs.front_right.hip_sign == -1.0, "mirrored shaft directions yield opposite command signs")
	for link: Dictionary in graph.links:
		var a: int = link.a_part
		var port: StringName = link.a_port
		link.a_part = link.b_part
		link.a_port = link.b_port
		link.b_part = a
		link.b_port = port
	graph.links.reverse()
	_check(QuadrupedGait.discover(graph) == discovered, "torque-servo discovery is independent of link order")
	_check(not QuadrupedGait.recognizes(RobotCarPreset.build()) and not QuadrupedGait.recognizes(BipedPreset.build())
		and not QuadrupedGait.recognizes(KitFlagArmPreset.build()), "vehicle, biped and arm remain outside quadruped ownership")
	_phase_checks()

	var run := RunMode.new()
	var gait := QuadrupedGait.new()
	var manual := ManualController.new()
	var runtime := MiniRuntime.new()
	for node: Node in [run, gait, manual, runtime]:
		root.add_child(node)
	run.build(graph)
	_check(gait.configure(run, graph), "all eight servo addresses resolve through graph wiring")
	if gait.is_supported():
		manual.configure(run)
		manual.movement_changed.connect(func(throttle: float, turn: float) -> void: gait.set_move_input(Vector2(turn, throttle)))
		manual.set_enabled(true)
		gait.set_enabled(true)
		var key := InputEventKey.new()
		key.physical_keycode = KEY_UP
		key.pressed = true
		_check(manual.handle_event(key), "manual controller accepts arrow input")
		for tick: int in 12:
			await physics_frame
		_check(gait.phase > 0.0 and run.servo_on_pin(2).powered, "manual input advances phase and writes live servo drives")
		gait.set_enabled(false)
		var targets: Dictionary = gait.servo_targets(0.18, Vector2.UP * -1.0)
		var source: String = "hip = Servo(2)\nhip.write_relative(%f)\nsleep(0.05)\nhip.write_relative(0)" % targets[2]
		runtime.hardware = run
		runtime.run(source)
		_check(is_equal_approx(run.servo_on_pin(2).target_deg, targets[2]), "learner Servo.write_relative accepts the same signed angle")
		for tick: int in 8:
			await physics_frame
		_check(runtime.state == "finished" and is_zero_approx(run.servo_on_pin(2).target_deg), "learner sleep and subsequent servo command finish")
	manual.set_enabled(false)
	graph.links.pop_front()
	run.build(graph)
	_check(not gait.configure(run, graph), "a missing servo wire disables the entire gait")
	gait.set_enabled(true)
	_check(not gait._enabled and gait.servo_targets(0.0, Vector2.ONE).is_empty(), "unsupported graph cannot retain target mappings")
	for node: Node in [runtime, manual, gait, run]:
		node.free()
	var app: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.assembly.load_graph(_fixture())
	_check(app.motion_program is QuadrupedGait, "the normal workshop entry selects the gait from the assembled graph")
	app.mode_button.button_pressed = true
	_check(app.motion_program.is_supported(), "Run binds the selected gait to the workshop hardware")
	app.mode_button.button_pressed = false
	app.free()
	await process_frame
	print("quadruped_gait_check: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)


func _phase_checks() -> void:
	var forward: Dictionary = QuadrupedGait.phase_targets(0.12, Vector2(0, 1), QuadrupedGait.Gait.TROT)
	var backward: Dictionary = QuadrupedGait.phase_targets(0.12, Vector2(0, -1), QuadrupedGait.Gait.TROT)
	var right: Dictionary = QuadrupedGait.phase_targets(0.12, Vector2.RIGHT, QuadrupedGait.Gait.TROT)
	var left: Dictionary = QuadrupedGait.phase_targets(0.12, Vector2.LEFT, QuadrupedGait.Gait.TROT)
	_check(forward.front_left == forward.rear_right and forward.front_right == forward.rear_left, "trot synchronizes diagonal legs")
	_check(is_equal_approx(forward.front_left.hip, -backward.front_left.hip), "forward and reverse stance sweep are symmetric")
	_check(is_equal_approx(right.front_left.hip, -right.rear_right.hip) and is_equal_approx(right.front_left.hip, -left.front_left.hip), "right and left turns use opposite side sweeps")
	var crawl_supported: bool = true
	var trot_diagonal: bool = false
	for sample: int in 100:
		var crawl: Dictionary = QuadrupedGait.phase_targets(sample / 100.0, Vector2(0, 1))
		var trot: Dictionary = QuadrupedGait.phase_targets(sample / 100.0, Vector2(0, 1), QuadrupedGait.Gait.TROT)
		var swing_count: int = 0
		for leg: Dictionary in crawl.values():
			swing_count += int(leg.swing)
		crawl_supported = crawl_supported and swing_count <= 1
		trot_diagonal = trot_diagonal or (trot.front_left.swing and trot.rear_right.swing and not trot.front_right.swing)
	_check(crawl_supported, "crawl schedules at least three stance legs throughout the cycle")
	_check(trot_diagonal, "trot has a simultaneous diagonal swing interval")


func _fixture() -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var trunk: PartDef = _part(&"test_quad_frame", Vector3(0.12, 0.025, 0.22))
	trunk.set_meta(&"quadruped_body", true)
	var rotation := Basis(Vector3.UP, 0.5)
	var center := Vector3(0, 0.35, 0)
	_add(graph, trunk, Transform3D(rotation, center))
	for corner: int in 4:
		var side: float = -1.0 if corner % 2 == 0 else 1.0
		var offset := Vector3(side * 0.08, 0.0, 0.08 if corner < 2 else -0.08)
		var hip: PartDef = _part(&"test_servo", Vector3.ONE * 0.025)
		var knee: PartDef = _part(&"test_servo", Vector3(0.025, 0.10, 0.025))
		for motor: PartDef in [hip, knee]:
			motor.actuator_torque_nm = 2.5
			motor.actuator_drives_connected_body = true
			var shaft: Port = _port(motor, &"shaft", Vector3.ZERO, Vector3.LEFT * side)
			shaft.rotates = true
			_port(motor, &"signal", Vector3.ZERO).kind = Port.Kind.ELEC
		var foot: PartDef = _part(&"test_quad_foot", Vector3(0.025, 0.09, 0.025))
		var hip_part: int = _add(graph, hip, Transform3D(rotation, center + rotation * offset))
		var knee_part: int = _add(graph, knee, Transform3D(rotation, center + rotation * (offset + Vector3.DOWN * 0.10)))
		var foot_part: int = _add(graph, foot, Transform3D(rotation, center + rotation * (offset + Vector3.DOWN * 0.17)))
		var mount := StringName("mount_%d" % corner)
		_port(trunk, mount, offset)
		_port(knee, &"input", Vector3.UP * 0.10)
		_port(foot, &"input", Vector3.UP * 0.07)
		_link(graph, 0, mount, hip_part, &"mount")
		_link(graph, hip_part, &"shaft", knee_part, &"input")
		_link(graph, knee_part, &"shaft", foot_part, &"input")
	var board: PartDef = _part(&"test_quad_board", Vector3.ONE * 0.02)
	var board_part: int = _add(graph, board, Transform3D(rotation, center + Vector3.UP * 0.1))
	for corner: int in 4:
		for joint: int in 2:
			var pin := StringName("pin_%d" % (2 + corner * 2 + joint))
			_port(board, pin, Vector3.ZERO).kind = Port.Kind.ELEC
			_link(graph, board_part, pin, 1 + corner * 3 + joint, &"signal")
	return graph


func _part(id: StringName, size: Vector3) -> PartDef:
	var definition := PartDef.new()
	definition.id = id
	definition.display_name = id
	var mesh := BoxMesh.new()
	mesh.size = size
	definition.mesh = mesh
	definition.merge_fixed_connections = true
	_port(definition, &"mount", Vector3.ZERO)
	return definition


func _port(definition: PartDef, id: StringName, position: Vector3, normal: Vector3 = Vector3.UP) -> Port:
	var port := Port.new()
	port.id = id
	port.local_position = position
	port.local_normal = normal
	definition.ports.append(port)
	return port


func _add(graph: ConnectionGraph, definition: PartDef, pose: Transform3D) -> int:
	graph.parts.append({"part_def": definition, "transform": pose})
	return graph.parts.size() - 1


func _link(graph: ConnectionGraph, a: int, a_port: StringName, b: int, b_port: StringName) -> void:
	graph.links.append({"a_part": a, "a_port": a_port, "b_part": b, "b_port": b_port})


func _check(value: bool, label: String) -> void:
	_checks += 1
	if not value:
		_failures += 1
		push_error(label)
