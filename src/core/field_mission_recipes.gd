class_name FieldMissionRecipes
extends RefCounted

const IDS: Array[String] = ["3-4", "3-5", "3-6", "3-7"]
const TRAY: StringName = &"kit_plate_120_80"
const POINTER: StringName = &"kit_beam_140"
const TIP := Vector3(0, 0.069, 0.003)
const DRIVE: String = "left = Motor(pin0, pin8)\nright = Motor(pin12, pin16)\n"
const PIER_CODE: String = """sonar = Sonar(pin1, pin2)
led = LED(pin13)
led.off()
misses = 0
left.forward(24)
right.forward(24)
while misses < 4:
    if sonar.distance_cm() > 400:
        misses = misses + 1
    else:
        misses = 0
    sleep(25)
stop()
led.on()
sleep(800)
"""
const VENT_CODE: String = """vent = Servo(pin0)
sonar = Sonar(pin1, pin2)
vent.write_relative(0)
for reading in range(220):
    d = sonar.distance_cm()
    if d < 18:
        vent.write_relative(90)
    elif d > 24:
        vent.write_relative(0)
    sleep(30)
"""
const CARRY_CODE: String = """for k in range(1, 6):
    left.forward(k * 5)
    right.forward(k * 5)
    sleep(150)
sleep(1900)
for k in range(1, 6):
    left.forward(25 - k * 5)
    right.forward(25 - k * 5)
    sleep(150)
stop()
sleep(900)
"""
const POINTER_CODE: String = """needle = Servo(2)
eye = LineSensor(3)
needle.write_relative(0)
sleep(0.25)
if eye.is_dark():
    needle.write_relative(35)
else:
    needle.write_relative(-35)
sleep(0.8)
needle.write_relative(0)
sleep(1.0)
"""
const PIER_ATTACH: Array[Dictionary] = [{"part": "hc_sr04", "parent": "kit_field_sonar_mount", "ports": ["mount_front"]}]
const CARRY_ATTACH: Array[Dictionary] = [{"part": "kit_beam_60", "parent": "kit_plate_120_80", "ports": ["h11_front"]}]
const POINTER_ATTACH: Array[Dictionary] = [{"part": "kit_beam_140", "parent": "kit_turntable_120", "ports": ["mount_1_front"]}]


static func definition(level: Dictionary) -> Dictionary:
	var answer: ConnectionGraph = build(level.id)
	var starter := ConnectionGraph.new()
	starter.parts = answer.parts.duplicate(true)
	starter.links = answer.links.duplicate(true)
	var code: String
	var initial: String
	match level.id:
		"3-4":
			code = DRIVE + PIER_CODE
			initial = DRIVE + "sonar = Sonar(pin1, pin2)\nled = LED(pin13)\n"
			BeginnerBuilds.detach(starter, PIER_ATTACH)
			StageTutorials.remove_wire(starter, {"a": ["microbit", "pin_13"], "b": ["kit_led", "signal_pin"]})
		"3-5":
			code = VENT_CODE
			initial = "vent = Servo(pin0)\nsonar = Sonar(pin1, pin2)\nvent.write_relative(0)\n"
			BeginnerBuilds.detach(starter, PIER_ATTACH)
		"3-6":
			code = DRIVE + CARRY_CODE
			initial = DRIVE + "left.forward(25)\nright.forward(25)\nsleep(1000)\nstop()\n"
			BeginnerBuilds.detach(starter, CARRY_ATTACH)
			for pin: int in [8, 16]:
				StageTutorials.remove_wire(starter, {"a": ["microbit", "pin_%d" % pin], "b": ["motor_driver", "input_%d" % pin]})
		"3-7":
			code = POINTER_CODE
			initial = "needle = Servo(2)\neye = LineSensor(3)\nneedle.write_relative(0)\n"
			BeginnerBuilds.detach(starter, POINTER_ATTACH)
			for wire: Array in [[2, "kit_servo_desk", "signal"], [3, "kit_line_sensor_low", "signal_pin"]]:
				StageTutorials.remove_wire(starter, {"a": ["kit_controller_compact", "pin_%d" % wire[0]], "b": [wire[1], wire[2]]})
	var rules: Array[Dictionary] = [StageDefinition.rule("field_progress", "*", 1, 1)]
	var stage: Dictionary = StageDefinition.create(level.id, level.title, answer, code, rules)
	if not stage.is_empty():
		stage.scene = ProjectStore.document(level.title, starter, initial)
		stage.constraints.time_limit = 12.0 if level.id == "3-4" else 8.0
	return stage


static func build(id: String) -> ConnectionGraph:
	match id:
		"3-4":
			var graph: ConnectionGraph = RoverPreset.build()
			BeginnerBuilds.without(graph, [&"kit_sensor_mast", &"hc_sr04", &"kit_led"])
			var side: Basis = Basis(Vector3.UP, -PI / 2.0) * RoverPreset.FORWARD_MOUNT
			var mast: int = PresetBuild.attach(graph, 0, "mast_front", "kit_sensor_mast", "base_0_back", side)
			_add_sonar(graph, mast, side)
			var light: int = PresetBuild.attach(graph, mast, "lamp_front", "kit_led", "mount_0_back", side)
			PresetBuild.link(graph, PowerNet.board_part(graph), "pin_13", light, "signal_pin")
			return BeginnerBuilds.wire_power(BeginnerBuilds.strip_power(graph))
		"3-5":
			var graph: ConnectionGraph = ArmPreset.beginner()
			BeginnerBuilds.without(graph, [&"kit_gripper_base", &"kit_gripper_finger"])
			var mast: int = PresetBuild.attach(graph, 0, "controller_front", "kit_sensor_mast", "base_0_back", RoverPreset.FORWARD_MOUNT)
			_add_sonar(graph, mast, RoverPreset.FORWARD_MOUNT)
			return BeginnerBuilds.wire_power(BeginnerBuilds.strip_power(graph))
		"3-6":
			var graph: ConnectionGraph = DashPreset.build(false)
			BeginnerBuilds.without(graph, [&"kit_line_sensor_low", &"shell_dash_nose"])
			var tray: int = PresetBuild.attach(graph, 0, "caster_front", String(TRAY), "h9_back", PresetBuild.FLAT)
			var lengthwise := Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
			for port: String in ["h11_front", "h8_front"]:
				PresetBuild.attach(graph, tray, port, "kit_beam_60", "h1_back", lengthwise)
			for port: String in ["h1_front", "h21_front"]:
				var lip: int = PresetBuild.attach(graph, tray, port, "kit_beam_60", "h0_back", PresetBuild.FLAT)
				PresetBuild.attach(graph, lip, "h1_front", "kit_beam_60", "h1_back", PresetBuild.FLAT)
			return graph
		"3-7":
			var graph := ConnectionGraph.new()
			var base: Dictionary = ArmPreset.base(graph)
			var board: int = ArmPreset.rear_electronics(graph, base.plate)
			var lengthwise := Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
			PresetBuild.attach(graph, base.turntable, "mount_1_front", String(POINTER), "h0_back", lengthwise)
			var stand: int = PresetBuild.attach(graph, base.plate, "shoulder_front", "kit_beam_140", "h6_back", PresetBuild.FLAT)
			var bracket: int = PresetBuild.attach(graph, stand, "h0_front", "kit_angle_bracket", "base_2_back", RoverPreset.FORWARD_MOUNT)
			var eye: int = PresetBuild.attach(graph, bracket, "upright_3_front", "kit_line_sensor_low", "mount_1_back", RoverPreset.FORWARD_MOUNT)
			PresetBuild.link(graph, board, "pin_2", base.yaw, "signal")
			PresetBuild.link(graph, board, "pin_3", eye, "signal_pin")
			return BeginnerBuilds.wire_power(graph)
	return null


static func parts(id: String) -> Array[String]:
	match id:
		"3-4", "3-5":
			return ["hc_sr04", "kit_sensor_mast", "kit_field_sonar_mount", "kit_led", "kit_servo_link_100"]
		"3-6":
			return [String(TRAY), "kit_beam_100", "kit_beam_60", "tt_motor", "wheel_65"]
		"3-7":
			return [String(POINTER), "kit_line_sensor_low", "kit_angle_bracket", "kit_turntable_120"]
	return []


static func assembly(id: String) -> Array[Dictionary]:
	match id:
		"3-4", "3-5": return PIER_ATTACH.duplicate(true)
		"3-6": return CARRY_ATTACH.duplicate(true)
		"3-7": return POINTER_ATTACH.duplicate(true)
	return []


static func wires(id: String) -> Array[Dictionary]:
	match id:
		"3-4", "3-5":
			var results: Array[Dictionary] = [
				{"a": ["microbit", "pin_1"], "b": ["hc_sr04", "trig_pin"]},
				{"a": ["microbit", "pin_2"], "b": ["hc_sr04", "echo_pin"]},
				{"a": ["microbit", "power_out_1" if id == "3-4" else "power_out_2"], "b": ["hc_sr04", "power_in"]},
			]
			if id == "3-4":
				results.append({"a": ["microbit", "pin_13"], "b": ["kit_led", "signal_pin"]})
			return results
		"3-6":
			return [
				{"a": ["microbit", "pin_8"], "b": ["motor_driver", "input_8"]},
				{"a": ["microbit", "pin_16"], "b": ["motor_driver", "input_16"]},
			]
		"3-7":
			return [
				{"a": ["kit_controller_compact", "pin_2"], "b": ["kit_servo_desk", "signal"]},
				{"a": ["kit_controller_compact", "pin_3"], "b": ["kit_line_sensor_low", "signal_pin"]},
			]
	return []


static func _add_sonar(graph: ConnectionGraph, mast: int, direction: Basis) -> void:
	# Leave room behind the board for its solder joints and cable header.
	var standoff: int = PresetBuild.attach(graph, mast, "head_0_front", "kit_field_sonar_mount", "mount_back", direction)
	var sonar: int = PresetBuild.attach(graph, standoff, "mount_front", "hc_sr04", "kit_h0_back", direction)
	var board: int = PowerNet.board_part(graph)
	PresetBuild.link(graph, board, "pin_1", sonar, "trig_pin")
	PresetBuild.link(graph, board, "pin_2", sonar, "echo_pin")
