class_name FinalMissionBuilds
extends RefCounted

const IDS: Array[String] = ["3-9", "3-11", "3-12"]
const DRIVE: String = "left = Motor(pin0, pin8)\nright = Motor(pin12, pin16)\n"
const RELAY_SETUP: String = "antenna = Servo(pin1)\neye = LineSensor(pin2)\n"
const RECOVER_SETUP: String = "left_eye = LineSensor(pin1)\nright_eye = LineSensor(pin2)\n"
const DELIVER_SETUP: String = "eye = LineSensor(pin1)\nswitch = Button(pin2)\n"
const RECOVER: String = """error = 0
lost = 0
for step in range(290):
    l = left_eye.is_dark()
    r = right_eye.is_dark()
    if l and not r:
        error = -1
        lost = 0
        left.forward(14)
        right.forward(21)
    elif r and not l:
        error = 1
        lost = 0
        left.forward(21)
        right.forward(14)
    elif l and r:
        lost = 0
        left.forward(20)
        right.forward(20)
    else:
        lost = lost + 1
        if lost > 32:
            break
        if error < 0:
            left.forward(10)
            right.forward(21)
        elif error > 0:
            left.forward(21)
            right.forward(10)
        else:
            left.forward(15)
            right.forward(15)
    sleep(25)
stop()
"""
const RELAY: String = """antenna.write_relative(90)
phase = 0
was_dark = False
for step in range(400):
    dark = eye.is_dark()
    if phase == 0 and dark and not was_dark:
        antenna.write_relative(0)
        phase = 1
    elif phase == 1 and not dark:
        phase = 2
    elif phase == 2 and dark and not was_dark:
        break
    was_dark = dark
    left.forward(20)
    right.forward(20)
    sleep(25)
stop()
if phase == 2 and eye.is_dark():
    antenna.write_relative(90)
    sleep(1550)
"""
const DELIVER: String = """sleep(150)
dark = eye.is_dark()
if dark:
    left.backward(32)
    right.forward(32)
else:
    left.forward(32)
    right.backward(32)
sleep(225)
docked = False
for step in range(250):
    if switch.is_pressed():
        docked = True
        break
    left.forward(43)
    right.forward(43)
    sleep(25)
if docked:
    left.forward(14)
    right.forward(14)
    sleep(2200)
    left.backward(36)
    right.backward(36)
    for step in range(100):
        if not switch.is_pressed():
            break
        sleep(25)
    sleep(160)
    left.backward(20)
    right.backward(20)
    sleep(1850)
stop()
sleep(1300)
"""


static func configure(level: Dictionary) -> void:
	level.available = true
	level.answer_hint = true
	match level.id:
		"3-9":
			level.parts = ["kit_line_sensor_low"]
		"3-11":
			level.parts = ["kit_servo_desk", "kit_servo_link_80", "kit_servo_link_100", "kit_led", "kit_line_sensor_low", "kit_angle_bracket", "kit_spacer_20"]
		"3-12":
			level.parts = ["tt_motor", "wheel_65", "motor_driver", "kit_spacer_20", "ball_caster", "kit_u_bracket_small", "kit_beam_100", "kit_contact_button", "kit_line_sensor_low"]


static func definition(level: Dictionary) -> Dictionary:
	var graph: ConnectionGraph
	var remove: Array[StringName]
	var source: String
	var setup: String
	var steps: int
	match level.id:
		"3-9":
			graph = DashPreset.build(false)
			remove = [&"kit_line_sensor_low"]
			setup = RECOVER_SETUP
			source = RECOVER
			steps = 4
		"3-11":
			graph = _relay()
			remove = [&"kit_servo_desk", &"kit_servo_link_100", &"kit_led", &"kit_line_sensor_low", &"kit_angle_bracket", &"kit_spacer_20"]
			setup = RELAY_SETUP
			source = RELAY
			steps = 5
		"3-12":
			graph = _deliver()
			remove = [&"tt_motor", &"wheel_65", &"motor_driver", &"kit_spacer_20", &"ball_caster", &"kit_u_bracket_small", &"kit_beam_100", &"kit_contact_button", &"kit_line_sensor_low"]
			setup = DELIVER_SETUP
			source = DELIVER
			steps = 5
	var stage: Dictionary = StageDefinition.create(level.id, level.title, graph, DRIVE + setup + source,
		[StageDefinition.rule("sequence", "*", steps, steps)])
	if not stage.is_empty():
		stage.scene = ProjectStore.document(level.title, BeginnerBuilds.without(graph, remove), "# " + DRIVE.strip_edges().replace("\n", "\n# ") + "\n")
		stage.constraints.time_limit = 14.0
	return stage


static func _relay() -> ConnectionGraph:
	var graph: ConnectionGraph = BeginnerBuilds.without(RoverPreset.build(), [&"hc_sr04", &"kit_led", &"kit_sensor_mast"])
	var board: int = PowerNet.board_part(graph)
	var shoulder: int = PresetBuild.attach(graph, 0, "mast_front", "kit_servo_desk", "base_0_back")
	var arm: int = PresetBuild.attach(graph, shoulder, "output", "kit_servo_link_100", "horn_a", ArmPreset.LINK_FORWARD)
	var carrier_mount: int = PresetBuild.attach(graph, arm, "tip_b_front", "kit_spacer_20", "bore_back", ArmPreset.LINK_FORWARD)
	PresetBuild.attach(graph, carrier_mount, "bore_front", "kit_led", "mount_0_back", ArmPreset.LINK_FORWARD)
	var bracket: int = PresetBuild.attach(graph, 0, "mast_back", "kit_angle_bracket", "base_2_back", Basis(Vector3.BACK, PI))
	var eye_mount: int = PresetBuild.attach(graph, bracket, "upright_3_front", "kit_spacer_20", "bore_back")
	var eye: int = PresetBuild.attach(graph, eye_mount, "bore_front", "kit_line_sensor_low", "mount_1_back")
	PresetBuild.link(graph, board, "pin_1", shoulder, "signal")
	PresetBuild.link(graph, board, "pin_2", eye, "signal_pin")
	BeginnerBuilds.strip_power(graph)
	return BeginnerBuilds.wire_power(graph)


static func _deliver() -> ConnectionGraph:
	var graph: ConnectionGraph = DashPreset.build(false)
	var board: int = PowerNet.board_part(graph)
	BeginnerBuilds.without(graph, [&"kit_line_sensor_low"])
	var eye: int = PresetBuild.attach(graph, 0, "right_sensor_front", "kit_line_sensor_low", "mount_1_back", RoverPreset.FORWARD_MOUNT)
	var reach: int = PresetBuild.attach(graph, 0, "left_sensor_front", "kit_spacer_20", "bore_back", RoverPreset.FORWARD_MOUNT)
	reach = PresetBuild.attach(graph, reach, "bore_front", "kit_spacer_20", "bore_back", RoverPreset.FORWARD_MOUNT)
	var riser: int = PresetBuild.attach(graph, reach, "bore_front", "kit_beam_100", "h0_back", RoverPreset.FORWARD_MOUNT)
	PresetBuild.attach(graph, riser, "h1_front", "kit_u_bracket_small", "base_4_back",
		Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN))
	var beam: int = PresetBuild.attach(graph, riser, "h3_front", "kit_beam_100", "h0_back", Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT))
	var lead: int = PresetBuild.attach(graph, beam, "h4_front", "kit_spacer_20", "bore_back", RoverPreset.FORWARD_MOUNT)
	var button: int = PresetBuild.attach(graph, lead, "bore_front", "kit_contact_button", "mount_1_back", RoverPreset.FORWARD_MOUNT)
	# Leave the fork and ball at the workshop start while the longer mount clears the fairing.
	for part: Dictionary in graph.parts:
		part.transform.origin.x -= 0.038
	PresetBuild.link(graph, board, "pin_1", eye, "signal_pin")
	PresetBuild.link(graph, board, "pin_2", button, "signal_pin")
	BeginnerBuilds.strip_power(graph)
	return BeginnerBuilds.wire_power(graph)
