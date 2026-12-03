class_name ArmPreset
extends RefCounted

const ANSWER_CODE: String = """base = Servo(2)
shoulder = Servo(3)
elbow = Servo(4)
jaw = Servo(5)
shoulder.write_relative(45)
elbow.write_relative(40)
sleep(1)
base.write_relative(30)
jaw.write_relative(45)
sleep(1)
jaw.write_relative(0)
"""
const BEGINNER_CODE: String = "arm = Servo(pin0)\narm.write_relative(90)\nsleep(2000)\n"
const STARTER_CODE: String = "arm = Servo(pin0)\narm.write_relative(0)\nsleep(2000)\n"

const LINK_FORWARD: Basis = Basis(Vector3.DOWN, Vector3.RIGHT, Vector3.BACK)


static func build() -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var setup: Dictionary = base(graph)
	var plate: int = setup.plate
	var turntable: int = setup.turntable
	var shoulder: int = PresetBuild.attach(graph, turntable, "mount_4_front", "kit_servo_desk", "base_0_back")
	var upper: int = PresetBuild.attach(graph, shoulder, "output", "kit_servo_link_100", "horn_a", Basis(Vector3.BACK, deg_to_rad(-24)))
	var elbow: int = PresetBuild.attach(graph, upper, "tip_b_front", "kit_servo_desk", "mount_1_back")
	var forearm: int = PresetBuild.attach(graph, elbow, "output", "kit_servo_link_80", "horn_a", Basis(Vector3.BACK, deg_to_rad(-114)))
	var grip: int = PresetBuild.attach(graph, forearm, "tip_b_front", "kit_gripper_base", "mount_0_back",
		Basis(Vector3.BACK, deg_to_rad(-145)))
	var jaw: int = gripper(graph, grip)
	var board: int = rear_electronics(graph, plate)
	PresetBuild.servo_wiring(graph, board, [setup.yaw, shoulder, elbow, jaw])
	return BeginnerBuilds.wire_power(graph)


static func beginner() -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var plate: int = _bench(graph)
	var shoulder: int = PresetBuild.attach(graph, plate, "shoulder_front", "kit_servo_desk", "base_0_back")
	var tip: int = PresetBuild.attach(graph, shoulder, "output", "kit_servo_link_100", "horn_a", LINK_FORWARD)
	var grip: int = PresetBuild.attach(graph, tip, "tip_b_front", "kit_gripper_base", "mount_0_back", LINK_FORWARD)
	fixed_jaws(graph, grip)
	var board: int = PresetBuild.attach(graph, plate, "microbit_front", "microbit", "kit_h0_back")
	PresetBuild.attach(graph, plate, "battery_front", "battery_holder_4aa", "kit_h0_back")
	PresetBuild.link(graph, board, "pin_0", shoulder, "signal")
	return BeginnerBuilds.wire_power(graph)


static func base(graph: ConnectionGraph) -> Dictionary:
	var plate: int = _bench(graph)
	var yaw: int = PresetBuild.attach(graph, plate, "axis_front", "kit_servo_desk", "mount_0_back", PresetBuild.FLAT)
	var turntable: int = PresetBuild.attach(graph, yaw, "output", "kit_turntable_120", "hub")
	return {"plate": plate, "yaw": yaw, "turntable": turntable}


static func _bench(graph: ConnectionGraph) -> int:
	var plate: int = PresetBuild.add(graph, "kit_mount_turntable", Vector3(0, 0.053, 0), PresetBuild.FLAT)
	var cover: int = PresetBuild.attach(graph, plate, "ring_front", "shell_arm_base", "mount_1_back")
	PresetBuild.link(graph, plate, "ring_rear_front", cover, "mount_2_back")
	for side: String in ["left", "right"]:
		PresetBuild.attach(graph, plate, "weight_" + side + "_front", "kit_weight_300", "mount_0_back", PresetBuild.FLAT)
	return plate


static func rear_electronics(graph: ConnectionGraph, plate: int) -> int:
	PresetBuild.attach(graph, plate, "battery_front", "battery_holder_4aa", "kit_h0_back")
	var face_up := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	return PresetBuild.attach(graph, plate, "controller_front", "kit_controller_compact", "mount_0_front", face_up)


static func fixed_jaws(graph: ConnectionGraph, grip: int) -> void:
	var basis: Basis = graph.parts[grip].transform.basis
	PresetBuild.attach(graph, grip, "pivot_left", "kit_gripper_finger", "fixed_pivot", basis)
	PresetBuild.attach(graph, grip, "pivot_right", "kit_gripper_finger", "fixed_pivot_reverse", basis * Basis(Vector3.UP, PI))


static func gripper(graph: ConnectionGraph, grip: int) -> int:
	var basis: Basis = graph.parts[grip].transform.basis
	PresetBuild.attach(graph, grip, "pivot_left", "kit_gripper_finger", "fixed_pivot", basis)
	var servo: int = PresetBuild.attach(graph, grip, "servo_mount_left", "kit_servo_desk", "mount_0_front", basis)
	PresetBuild.link(graph, grip, "servo_mount_right", servo, "mount_1_front")
	var open: Basis = basis * Basis(Vector3.BACK, deg_to_rad(-48)) * Basis(Vector3.UP, PI)
	PresetBuild.attach(graph, servo, "output", "kit_gripper_finger", "fixed_pivot_reverse", open)
	return servo
