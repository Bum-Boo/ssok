class_name DashPreset
extends RefCounted

const ANSWER_CODE: String = """left = Motor(pin0, pin8)
right = Motor(pin12, pin16)
left_eye = LineSensor(pin1)
right_eye = LineSensor(pin2)
for step in range(160):
    if left_eye.is_dark() and not right_eye.is_dark():
        left.forward(13)
        right.forward(24)
    elif right_eye.is_dark() and not left_eye.is_dark():
        left.forward(24)
        right.forward(13)
    else:
        left.forward(18)
        right.forward(18)
    sleep(25)
stop()
"""


static func build(with_course: bool = true) -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var deck: int = PresetBuild.add(graph, "kit_mount_dash", Vector3(0, 0.0975, 0), PresetBuild.FLAT)
	var motors: Array[int] = []
	for side: int in 2:
		var motor: int = PresetBuild.attach(graph, deck, "motor_left_back" if side == 0 else "motor_right_back", "tt_motor", "kit_h0_front")
		motors.append(motor)
		PresetBuild.attach(graph, motor, "shaft_left" if side == 0 else "shaft_right", "wheel_65", "hub", Basis(Vector3.UP, PI) if side == 0 else Basis.IDENTITY)
	var nose: int = PresetBuild.attach(graph, deck, "nose_front", "shell_dash_nose", "mount_0_back", Basis(Vector3.UP, -PI / 2.0))
	PresetBuild.link(graph, deck, "nose_other_front", nose, "mount_3_back")
	var caster: int = PresetBuild.attach(graph, deck, "caster_back", "kit_spacer_20", "bore_front", PresetBuild.FLAT)
	PresetBuild.attach(graph, caster, "bore_back", "ball_caster", "kit_h1_front")
	var board: int = PresetBuild.attach(graph, deck, "microbit_back", "microbit", "kit_h0_front")
	var driver: int = PresetBuild.attach(graph, deck, "driver_back", "motor_driver", "kit_h0_front")
	PresetBuild.drive_wiring(graph, board, driver, motors[0], motors[1])
	var forward := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
	for side: int in 2:
		var sensor: int = PresetBuild.attach(graph, deck, "left_sensor_front" if side == 0 else "right_sensor_front",
			"kit_line_sensor_low", "mount_1_back", forward)
		PresetBuild.link(graph, board, "pin_%d" % (side + 1), sensor, "signal_pin")
	PresetBuild.attach(graph, deck, "battery_front", "battery_holder_4aa", "kit_h0_back")
	BeginnerBuilds.wire_power(graph)
	if with_course:
		for segment: int in 7:
			PresetBuild.add(graph, "kit_env_line_straight", Vector3(0.168 + segment * 0.193, 0.051, -0.01),
				Basis(Vector3.UP, PI / 2.0))
	return graph
