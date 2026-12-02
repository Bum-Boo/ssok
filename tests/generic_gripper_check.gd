extends SceneTree

const CLOSE_SOURCE: String = "jaw = Servo(3)\njaw.write_relative(55)"
const OPEN_SOURCE: String = "jaw = Servo(3)\njaw.write_relative(0)"
const PRESENT: Vector3 = Vector3(0.0, 0.65, 0.0)
const DISTANT: Vector3 = Vector3(0.0, 0.65, 0.35)

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var run := RunMode.new()
	var vm := MiniRuntime.new()
	root.add_child(run)
	root.add_child(vm)
	vm.hardware = run
	var graph: ConnectionGraph = _fixture()
	run.anchored_part_ids.append(&"test_gripper_base")
	run.build(graph)
	_check(run._grippers.size() == 1, "two tagged jaws and one wired servo discover one gripper")
	if run._grippers.size() == 1:
		var gripper: ContactGripper = run._grippers[0]
		var target: RigidBody3D = run.bodies[4]
		run.bodies[5].freeze = true
		target.gravity_scale = 0.0
		vm.run(OPEN_SOURCE)
		await _wait(10)
		_check(not gripper.is_holding(), "an open command cannot grasp an object touching one jaw")
		vm.run(CLOSE_SOURCE)
		await _wait(45)
		_check(vm.state == "finished" and gripper.is_holding(), "a learner servo command grips after real bilateral contact")
		_check(_joint_count(run) == 2, "holding creates two transient pin joints")
		target.gravity_scale = 1.0
		var height: float = target.position.y
		await _wait(15)
		_check(target.position.y > height - 0.04, "the constraint supports payload weight")
		vm.run(OPEN_SOURCE)
		_check(not gripper.is_holding() and _joint_count(run) == 0, "opening clears both joints synchronously")
		await _wait(32)
		_check(target.position.y < height - 0.08, "released payload falls under gravity")

		run.build(graph)
		gripper = run._grippers[0]
		target = run.bodies[4]
		run.bodies[5].freeze = true
		target.gravity_scale = 0.0
		target.position = DISTANT
		vm.run(CLOSE_SOURCE)
		await _wait(30)
		_check(not gripper.is_holding(), "a target outside jaw reach cannot attach")
		target.position = Vector3(-0.085, 0.65, 0.0)
		var one_sided: bool = false
		for tick: int in 8:
			await physics_frame
			one_sided = one_sided or (gripper._jaw_contacts(run.bodies[1], 1).has(target)
				and not gripper._jaw_contacts(run.bodies[3], 3).has(target))
		_check(one_sided and not gripper.is_holding(), "one-sided contact does not create a grip")

		run.build(graph)
		gripper = run._grippers[0]
		run.bodies[4].gravity_scale = 0.0
		run.bodies[5].freeze = true
		vm.run(CLOSE_SOURCE)
		await _wait(45)
		_check(gripper.is_holding(), "a new run can grip again")
		vm.stop()
		_check(not gripper.is_holding() and _joint_count(run) == 0, "Stop releases the grasp")
		await _wait(15)
		_check(not gripper.is_holding(), "the stale closed servo target cannot re-grasp after Stop")
		run.teardown()
		_check(_joint_count(run) == 0, "teardown leaves no grip constraints")

	var humanoid := HumanoidMotion.new()
	root.add_child(humanoid)
	var legacy: ConnectionGraph = ModularHumanoidPreset.build()
	run.build(legacy)
	_check(humanoid.configure(run, legacy) and run._grippers.is_empty(), "legacy two-hand pickup retains exclusive ownership")
	humanoid.free()
	vm.free()
	run.free()
	await process_frame
	print("generic_gripper_check: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)


func _wait(ticks: int) -> void:
	for tick: int in ticks:
		await physics_frame


func _joint_count(run: RunMode) -> int:
	var count: int = 0
	for child: Node in run.get_children():
		count += int(child is PinJoint3D)
	return count


func _fixture() -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var base: PartDef = _part(&"test_gripper_base", Vector3(0.20, 0.025, 0.03))
	base.set_meta(&"gripper_base", true)
	_port(base, &"fixed_jaw", Vector3(-0.04, 0, 0.085))
	_port(base, &"servo_mount", Vector3(0.06, 0, 0.035))
	var fixed_jaw: PartDef = _part(&"test_fixed_jaw", Vector3(0.035, 0.025, 0.065))
	fixed_jaw.set_meta(&"grip_surface", true)
	_port(fixed_jaw, &"mount", Vector3.ZERO)
	var servo: PartDef = _part(&"test_jaw_servo", Vector3.ONE * 0.01)
	servo.actuator_torque_nm = 0.4
	servo.actuator_drives_connected_body = true
	servo.set_meta(&"grip_closed_angle_deg", 40.0)
	_port(servo, &"mount", Vector3.ZERO)
	var shaft: Port = _port(servo, &"shaft", Vector3.ZERO)
	shaft.local_normal = Vector3.DOWN
	shaft.rotates = true
	_port(servo, &"signal", Vector3.ZERO).kind = Port.Kind.ELEC
	var moving_jaw: PartDef = _part(&"kit_gripper_finger_test", Vector3(0.035, 0.025, 0.065))
	_port(moving_jaw, &"mount", Vector3(0, 0, -0.05))
	var payload: PartDef = _part(&"test_payload", Vector3(0.06, 0.03, 0.035))
	payload.set_meta(&"graspable", true)
	var board: PartDef = _part(&"test_grip_board", Vector3.ONE * 0.01)
	_port(board, &"pin_3", Vector3.ZERO).kind = Port.Kind.ELEC
	for entry: Array in [[base, PRESENT + Vector3.BACK * -0.085],
		[fixed_jaw, PRESENT + Vector3.LEFT * 0.04], [servo, PRESENT + Vector3(0.06, 0, -0.05)],
		[moving_jaw, PRESENT + Vector3.RIGHT * 0.06], [payload, PRESENT], [board, PRESENT + Vector3.UP]]:
		graph.parts.append({"part_def": entry[0], "transform": Transform3D(Basis.IDENTITY, entry[1])})
	graph.links.assign([
		{"a_part": 0, "a_port": &"fixed_jaw", "b_part": 1, "b_port": &"mount"},
		{"a_part": 0, "a_port": &"servo_mount", "b_part": 2, "b_port": &"mount"},
		{"a_part": 2, "a_port": &"shaft", "b_part": 3, "b_port": &"mount"},
		{"a_part": 5, "a_port": &"pin_3", "b_part": 2, "b_port": &"signal"},
	])
	return graph


func _part(id: StringName, size: Vector3) -> PartDef:
	var definition := PartDef.new()
	definition.id = id
	definition.display_name = id
	definition.merge_fixed_connections = true
	var mesh := BoxMesh.new()
	mesh.size = size
	definition.mesh = mesh
	return definition


func _port(definition: PartDef, id: StringName, position: Vector3) -> Port:
	var port := Port.new()
	port.id = id
	port.local_position = position
	definition.ports.append(port)
	return port


func _check(value: bool, label: String) -> void:
	_checks += 1
	if not value:
		_failures += 1
		push_error(label)
