class_name RoverPreset
extends RefCounted

const ANSWER_CODE: String = """left = Motor(pin0)
right = Motor(pin12)
lights = LED(pin13)
lights.on()
left.motor_on("forward", 55)
right.motor_on("forward", 55)
sleep(3000)
stop()
"""
const SHORT_DRIVE: String = "left = Motor(pin0)\nright = Motor(pin12)\nleft.forward(55)\nright.forward(55)\nsleep(500)\nstop()\n"
const BRAKE_CODE: String = """left = Motor(pin0)
right = Motor(pin12)
sonar = Sonar(pin1, pin2)
lights = LED(pin13)
lights.on()
while sonar.distance_cm() > 15:
    left.motor_on("forward", 25)
    right.motor_on("forward", 25)
    sleep(20)
stop()
"""

const FORWARD_MOUNT: Basis = Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)


static func build(wall_x: float = 0.0) -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var deck: int = PresetBuild.add(graph, "kit_plate_220_120", Vector3(0, 0.098, 0), PresetBuild.FLAT)
	_attach_cover(graph, deck)
	var left_rail: int = PresetBuild.attach(graph, deck, "h5_front", "kit_beam_140", "h0_back", PresetBuild.SIDE)
	var right_rail: int = PresetBuild.attach(graph, deck, "h0_front", "kit_beam_140", "h0_back", PresetBuild.SIDE)
	var left: int = PresetBuild.attach(graph, left_rail, "h3_front", "tt_motor", "kit_h0_back")
	var right: int = PresetBuild.attach(graph, right_rail, "h3_front", "tt_motor", "kit_h0_back")
	PresetBuild.link(graph, left_rail, "h4_front", left, "kit_h1_back")
	PresetBuild.link(graph, right_rail, "h4_front", right, "kit_h1_back")
	PresetBuild.attach(graph, left, "shaft_left", "kit_wheel_grouser_90", "hub", Basis(Vector3.UP, PI))
	PresetBuild.attach(graph, right, "shaft_right", "kit_wheel_grouser_90", "hub")
	var board_rail: int = PresetBuild.attach(graph, left_rail, "h2_front", "kit_beam_100", "h4_back", PresetBuild.FLAT)
	var driver_rail: int = PresetBuild.attach(graph, right_rail, "h6_front", "kit_beam_100", "h0_back", PresetBuild.FLAT)
	var board: int = PresetBuild.attach(graph, board_rail, "h2_front", "microbit", "kit_h0_back")
	var driver: int = PresetBuild.attach(graph, driver_rail, "h2_front", "motor_driver", "kit_h0_back")
	var spacer: int = PresetBuild.attach(graph, deck, "h27_back", "kit_spacer_20", "bore_front", PresetBuild.FLAT)
	PresetBuild.attach(graph, spacer, "bore_back", "ball_caster", "kit_h1_front")
	var mast: int = _attach_mast(graph, deck)
	var sonar: int = PresetBuild.attach(graph, mast, "head_0_front", "hc_sr04", "kit_h1_back", FORWARD_MOUNT)
	var led: int = PresetBuild.attach(graph, mast, "head_2_front", "kit_led", "mount_0_back", FORWARD_MOUNT)
	PresetBuild.drive_wiring(graph, board, driver, left, right)
	PresetBuild.link(graph, board, "pin_1", sonar, "trig_pin")
	PresetBuild.link(graph, board, "pin_2", sonar, "echo_pin")
	PresetBuild.link(graph, board, "pin_13", led, "signal_pin")
	BeginnerBuilds.with_battery(graph, true)
	BeginnerBuilds.wire_power(graph)
	if wall_x > 0.0:
		PresetBuild.add(graph, "stage_wall", Vector3(wall_x, 0.15, 0))
	return graph


static func light_board() -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var deck: int = PresetBuild.add(graph, "kit_plate_220_120", Vector3(0, 0.053, 0), PresetBuild.FLAT)
	_attach_cover(graph, deck)
	var board: int = PresetBuild.attach(graph, deck, "h4_front", "microbit", "kit_h0_back")
	var mast: int = _attach_mast(graph, deck)
	var led: int = PresetBuild.attach(graph, mast, "head_0_front", "kit_led", "mount_0_back", FORWARD_MOUNT)
	PresetBuild.link(graph, board, "pin_0", led, "signal_pin")
	return BeginnerBuilds.wire_power(BeginnerBuilds.with_battery(graph))


static func _attach_cover(graph: ConnectionGraph, deck: int) -> void:
	PresetBuild.attach(graph, deck, "h11_front", "shell_rover_deck", "mount_0_back")


static func _attach_mast(graph: ConnectionGraph, deck: int) -> int:
	return PresetBuild.attach(graph, deck, "h25_front", "kit_sensor_mast", "base_0_back", FORWARD_MOUNT)
