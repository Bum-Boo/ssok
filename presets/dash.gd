class_name DashPreset
extends RefCounted

const ANSWER_CODE: String = """left = Motor(pin0, pin8)
right = Motor(pin12, pin16)
left_eye = LineSensor(pin1)
right_eye = LineSensor(pin2)
for step in range(160):
    if left_eye.is_dark() and not right_eye.is_dark():
        left.forward(23)
        right.forward(12)
    elif right_eye.is_dark() and not left_eye.is_dark():
        left.forward(12)
        right.forward(23)
    else:
        left.forward(18)
        right.forward(18)
    sleep(25)
stop()
"""


static func build(with_course: bool = true) -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var deck: int = PresetBuild.add(graph, "kit_plate_160_60", Vector3(0, 0.115, 0), PresetBuild.FLAT)
	var axle: int = PresetBuild.attach(graph, deck, "h3_back", "kit_beam_140", "h3_front", PresetBuild.FLAT)
	var motors: Array[int] = []
	for side: int in 2:
		var motor: int = PresetBuild.attach(graph, axle, "h6_back" if side == 0 else "h0_back", "tt_motor", "kit_h0_front")
		motors.append(motor)
		PresetBuild.attach(graph, motor, "shaft_left" if side == 0 else "shaft_right", "wheel_65", "hub", Basis(Vector3.UP, PI) if side == 0 else Basis.IDENTITY)
	PresetBuild.attach(graph, deck, "h12_front", "shell_dash_nose", "mount_0_back")
	var caster: int = PresetBuild.attach(graph, deck, "h22_back", "kit_spacer_20", "bore_front", PresetBuild.FLAT)
	PresetBuild.attach(graph, caster, "bore_back", "ball_caster", "kit_h1_front")
	var board: int = PresetBuild.attach(graph, deck, "h2_front", "microbit", "kit_h0_back")
	var driver: int = PresetBuild.attach(graph, deck, "h7_front", "motor_driver", "kit_h0_back")
	PresetBuild.drive_wiring(graph, board, driver, motors[0], motors[1])
	var forward := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
	var underside := forward * Basis(Vector3.BACK, PI)
	for side: int in 2:
		var bracket: int = PresetBuild.attach(graph, deck, "h21_back" if side == 0 else "h23_back",
			"kit_angle_bracket", "base_2_back", underside)
		var sensor: int = PresetBuild.attach(graph, bracket, "upright_3_front", "kit_line_sensor", "mount_1_back", forward)
		PresetBuild.link(graph, board, "pin_%d" % (side + 1), sensor, "signal_pin")
	BeginnerBuilds.with_battery(graph, true)
	BeginnerBuilds.wire_power(graph)
	if with_course:
		for segment: int in 7:
			PresetBuild.add(graph, "kit_env_line_straight", Vector3(0.168 + segment * 0.193, 0.051, -0.01),
				Basis(Vector3.UP, PI / 2.0))
	return graph
