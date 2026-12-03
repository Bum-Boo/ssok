class_name RoverPreset
extends RefCounted

const DRIVE_PREFIX: String = """left = Motor(pin0)
right = Motor(pin12)
lights = LED(pin13)
lights.on()
left.motor_on("forward", 55)
right.motor_on("forward", 55)
"""
const STARTER_WAIT_MS: int = 1000
const STARTER_CODE: String = DRIVE_PREFIX + "sleep(%d)\nstop()\n" % STARTER_WAIT_MS
const ANSWER_CODE: String = DRIVE_PREFIX + "sleep(3000)\nstop()\n"
const SHORT_DRIVE: String = "left = Motor(pin0)\nright = Motor(pin12)\nleft.forward(55)\nright.forward(55)\nsleep(500)\nstop()\n"
const BRAKE_CODE: String = """left = Motor(pin0)
right = Motor(pin12)
sonar = Sonar(pin1, pin2)
lights = LED(pin13)
lights.on()
while sonar.distance_cm() > 14.8:
    left.motor_on("forward", 25)
    right.motor_on("forward", 25)
    sleep(20)
stop()
"""

const FORWARD_MOUNT: Basis = Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)


static func build(wall_x: float = 0.0) -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var deck: int = _deck(graph, 0.108)
	var left: int = _wheel(graph, deck, "rear_left", true)
	var right: int = _wheel(graph, deck, "rear_right", false)
	# The front pair runs on passive bearings. Only the rear axle connects to the driver.
	_wheel(graph, deck, "front_left", true, "kit_wheel_bearing")
	_wheel(graph, deck, "front_right", false, "kit_wheel_bearing")
	var board: int = PresetBuild.attach(graph, deck, "microbit_back", "microbit", "kit_h0_front")
	var driver: int = PresetBuild.attach(graph, deck, "driver_back", "motor_driver", "kit_h0_front")
	var mast: int = _attach_mast(graph, deck)
	var sonar: int = PresetBuild.attach(graph, mast, "head_0_front", "hc_sr04", "kit_h0_back", FORWARD_MOUNT)
	var led: int = _attach_light(graph, mast)
	PresetBuild.drive_wiring(graph, board, driver, left, right)
	PresetBuild.link(graph, board, "pin_1", sonar, "trig_pin")
	PresetBuild.link(graph, board, "pin_2", sonar, "echo_pin")
	PresetBuild.link(graph, board, "pin_13", led, "signal_pin")
	BeginnerBuilds.wire_power(graph)
	if wall_x > 0.0:
		PresetBuild.add(graph, "stage_wall", Vector3(wall_x, 0.15, 0))
	return graph


static func light_board() -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var deck: int = _deck(graph, 0.060)
	var board: int = PresetBuild.attach(graph, deck, "microbit_back", "microbit", "kit_h0_front")
	var led: int = _attach_light(graph, _attach_mast(graph, deck))
	PresetBuild.link(graph, board, "pin_0", led, "signal_pin")
	return BeginnerBuilds.wire_power(graph)


static func _deck(graph: ConnectionGraph, height: float) -> int:
	var deck: int = PresetBuild.add(graph, "kit_mount_rover", Vector3(0, height, 0), PresetBuild.FLAT)
	var cover: int = PresetBuild.attach(graph, deck, "cover_front", "shell_rover_deck", "mount_2_back", Basis(Vector3.UP, -PI / 2.0))
	PresetBuild.link(graph, deck, "cover_other_front", cover, "mount_1_back")
	PresetBuild.attach(graph, deck, "battery_front", "battery_holder_4aa", "kit_h0_back")
	return deck


static func _wheel(graph: ConnectionGraph, deck: int, mount: String, left: bool, carrier: String = "tt_motor") -> int:
	var support: int = PresetBuild.attach(graph, deck, mount + "_back", carrier, "kit_h0_front")
	PresetBuild.attach(graph, support, "shaft_left" if left else "shaft_right", "kit_wheel_grouser_90", "hub",
		Basis(Vector3.UP, PI) if left else Basis.IDENTITY)
	return support


static func _attach_mast(graph: ConnectionGraph, deck: int) -> int:
	return PresetBuild.attach(graph, deck, "mast_front", "kit_sensor_mast", "base_0_back", FORWARD_MOUNT)


static func _attach_light(graph: ConnectionGraph, mast: int) -> int:
	return PresetBuild.attach(graph, mast, "lamp_front", "kit_led", "mount_0_back", FORWARD_MOUNT)
