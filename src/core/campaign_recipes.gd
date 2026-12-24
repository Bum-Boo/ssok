class_name CampaignRecipes
extends RefCounted

const DRIVE: String = "left = Motor(pin0, pin8)\nright = Motor(pin12, pin16)\n"
const SONAR: String = "sonar = Sonar(pin1, pin2)\n"
const SENSOR: String = "eye = LineSensor(pin1)\n"
const LED: String = "led = LED(pin13)\n"
const STOPPED: String = "robot_speed"
const ARM_LINK: Array[Dictionary] = [{"part": "kit_servo_link_100", "parent": "kit_servo_desk", "ports": ["output"]}]
const DASH_SENSOR: Array[Dictionary] = [{"part": "kit_line_sensor_low", "parent": "kit_mount_dash", "ports": ["left_sensor_front"]}]
const ROVER_SENSOR: Array[Dictionary] = [{"part": "hc_sr04", "parent": "kit_sensor_mast", "ports": ["head_0_front"]}]
const MAST_LED: Array[Dictionary] = [{"part": "kit_led", "parent": "kit_sensor_mast", "ports": ["lamp_front"]}]


static func definition(level: Dictionary) -> Dictionary:
	var answer: ConnectionGraph
	var starter: ConnectionGraph
	var code: String
	var starter_code: String
	var rules: Array[Dictionary] = []
	match level.challenge:
		"wheel":
			answer = RoverPreset.build()
			BeginnerBuilds.without(answer, [&"hc_sr04"])
			PresetBuild.move_up(answer, 0.035)
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer), CampaignMissions.LEFT_WHEEL)
			StageTutorials.remove_wire(starter, {"a": ["motor_driver", "motor_1"], "b": ["tt_motor", "power"]})
			code = DRIVE + "left.forward(25)\nsleep(1000)\nstop()\nsleep(700)\n"
			starter_code = code
			rules.assign([_rule("wheel_turn", 180, 100000), _rule("wheel_speed", 0, 10, 0.3)])
		"barrier":
			answer = ArmPreset.beginner()
			starter = CampaignMissions._copy_graph(answer)
			StageTutorials.remove_wire(starter, CampaignMissions.ARM_SIGNAL)
			code = "arm = Servo(pin0)\narm.write_relative(90)\nsleep(850)\narm.write_relative(0)\nsleep(1500)\narm.write_relative(90)\nsleep(1500)\n"
			starter_code = code
			rules.assign([_rule("sequence", 3, 3)])
		"park":
			answer = RoverPreset.build()
			BeginnerBuilds.without(answer, [&"hc_sr04"])
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer), CampaignMissions.LEFT_WHEEL)
			StageTutorials.remove_wire(starter, CampaignMissions.LEFT_CONTROL)
			code = _timed_drive(25, 1650)
			starter_code = _timed_drive(25, 400)
			rules.assign([StageDefinition.rule("x", "kit_mount_rover", 0.35, 0.50, 0.5), _rule(STOPPED, 0, 0.015, 0.5)])
		"flashes":
			answer = RoverPreset.light_board()
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer), MAST_LED)
			code = "led = LED(pin0)\nfor pulse in range(3):\n    led.on()\n    sleep(400)\n    led.off()\n    sleep(400)\nsleep(900)\n"
			starter_code = "led = LED(pin0)\n"
			rules.assign([_rule("light_signal", 3, 3), _rule("light_dark", 0.80, 15)])
		"brake", "beacon_stop", "correct", "dock":
			answer = RoverPreset.build()
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer), ROVER_SENSOR)
			if level.challenge == "beacon_stop":
				StageTutorials.remove_wire(starter, CampaignMissions.BOARD_LED)
			code = DRIVE + SONAR
			match level.challenge:
				"correct":
					code += "for scan in range(280):\n    d = sonar.distance_cm()\n    if d > 24:\n        left.forward(15)\n        right.forward(15)\n    elif d < 20:\n        left.backward(15)\n        right.backward(15)\n    else:\n        stop()\n    sleep(25)\nstop()\n"
					rules.assign([StageDefinition.rule("sonar_distance", "hc_sr04", 20, 24, 0.5), _rule(STOPPED, 0, 0.015, 0.5), _rule("wall_contact", 0, 0)])
				"dock":
					code += "while sonar.distance_cm() > 12:\n    d = sonar.distance_cm()\n    if d > 43:\n        left.forward(55)\n        right.forward(55)\n    elif d > 34:\n        left.forward(20)\n        right.forward(20)\n    else:\n        left.forward(6)\n        right.forward(6)\n    sleep(20)\nstop()\nsleep(1200)\n"
				_:
					code += "while sonar.distance_cm() > 14.8:\n    left.forward(25)\n    right.forward(25)\n    sleep(20)\nstop()\n"
			if level.challenge == "beacon_stop":
				code = LED + "led.off()\n" + code + "led.on()\nsleep(800)\n"
				rules.assign([_rule("sequence", 2, 2), _rule("wall_contact", 0, 0)])
			elif level.challenge != "correct":
				rules.assign([_rule("wall_distance", 0.05, 0.10, 0.3), _rule(STOPPED, 0, 0.015, 0.3), _rule("wall_contact", 0, 0)])
				if level.challenge == "dock":
					rules.append(_rule("safe_approach", 1, 1))
			starter_code = DRIVE + SONAR
		"mat", "strips", "filter":
			answer = DashPreset.build(false)
			_remove_dash_right_eye(answer)
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer), DASH_SENSOR)
			if level.challenge == "strips":
				_add_dash_led(answer)
				_add_dash_led(starter, false)
				code = DRIVE + SENSOR + LED + "n = 0\nwas_dark = False\nleft.forward(18)\nright.forward(18)\nwhile n < 3:\n    dark = eye.is_dark()\n    if dark and not was_dark:\n        n = n + 1\n    was_dark = dark\n    sleep(20)\nstop()\nled.on()\nsleep(800)\n"
				rules.append(_rule("led_lit", 0.5, 1, 0.5))
				rules.append(_rule("eye_strips", 3, 3))
			elif level.challenge == "filter":
				code = DRIVE + SENSOR + "n = 0\nleft.forward(18)\nright.forward(18)\nwhile n < 3:\n    if eye.is_dark():\n        n = n + 1\n    else:\n        n = 0\n    sleep(60)\nstop()\nsleep(800)\n"
			else:
				code = DRIVE + SENSOR + "while not eye.is_dark():\n    left.forward(18)\n    right.forward(18)\n    sleep(25)\nstop()\nsleep(800)\n"
			starter_code = DRIVE + SENSOR
			rules.append_array([_rule("eye_zone", 1, 1, 0.5), _rule(STOPPED, 0, 0.015, 0.5)])
		"turn":
			answer = DashPreset.build(false)
			BeginnerBuilds.without(answer, [&"kit_line_sensor_low"])
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer), CampaignMissions.DASH_RIG)
			for pin: int in [12, 16]:
				StageTutorials.remove_wire(starter, {"a": ["motor_driver", "input_%d" % pin], "b": ["microbit", "pin_%d" % pin]})
			code = DRIVE + "left.forward(20)\nright.backward(20)\nsleep(1440)\nstop()\nsleep(900)\n"
			starter_code = DRIVE
			rules.assign([_rule("turn_yaw", 75, 105, 0.4), _rule("spawn_radius", 0, 0.10, 0.4), _rule(STOPPED, 0, 0.015, 0.4)])
		"reach":
			answer = ArmPreset.beginner()
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer), ARM_LINK)
			code = ArmPreset.BEGINNER_CODE
			starter_code = ArmPreset.STARTER_CODE
			rules.assign([_rule("tool_zone", 1, 1, 0.6), _rule("wall_contact", 0, 0)])
		"ramp":
			answer = RoverPreset.build()
			BeginnerBuilds.without(answer, [&"hc_sr04"])
			starter = BeginnerBuilds.without(CampaignMissions._copy_graph(answer), [&"kit_wheel_grouser_90"])
			StageTutorials.remove_wire(starter, CampaignMissions.DRIVER_POWER)
			code = DRIVE + "left.forward(48)\nright.forward(48)\nsleep(3000)\nleft.forward(18)\nright.forward(18)\nsleep(380)\nstop()\nsleep(1500)\n"
			starter_code = DRIVE
			rules.assign([_rule("sequence", 2, 2)])
		"ticket", "doorbell":
			var button: int
			if level.challenge == "ticket":
				answer = DashPreset.build(false)
				BeginnerBuilds.without(answer, [&"kit_line_sensor_low"])
				var beam: int = PresetBuild.attach(answer, 0, "left_sensor_front", "kit_beam_100", "h0_back", PresetBuild.SIDE)
				button = PresetBuild.attach(answer, beam, "h4_front", "kit_contact_button", "mount_0_back", RoverPreset.FORWARD_MOUNT)
				var led: int = PresetBuild.attach(answer, 0, "right_sensor_front", "kit_led", "mount_0_back")
				PresetBuild.link(answer, PowerNet.board_part(answer), "pin_13", led, "signal_pin")
			else:
				answer = RoverPreset.build()
				BeginnerBuilds.without(answer, [&"hc_sr04"])
				var mast: int = BeginnerBuilds._first(answer, &"kit_sensor_mast")
				button = PresetBuild.attach(answer, mast, "head_0_front", "kit_contact_button", "mount_0_back", RoverPreset.FORWARD_MOUNT)
			PresetBuild.link(answer, PowerNet.board_part(answer), "pin_1", button, "signal_pin")
			starter = BeginnerBuilds.without(CampaignMissions._copy_graph(answer), [&"kit_contact_button", &"kit_led", &"kit_beam_100"])
			if level.challenge == "ticket":
				BeginnerBuilds.without(starter, [&"tt_motor", &"wheel_65", &"motor_driver", &"ball_caster"])
			code = DRIVE + LED + "switch = Button(pin1)\nled.off()\nwhile not switch.is_pressed():\n    left.forward(18)\n    right.forward(18)\n    sleep(20)\nled.on()\nsleep(600)\nleft.backward(18)\nright.backward(18)\nwhile switch.is_pressed():\n    sleep(20)\nled.off()\nsleep(%d)\nstop()\nsleep(1000)\n" % (1500 if level.challenge == "ticket" else 450)
			starter_code = ""
			rules.assign([_rule("sequence", 3, 3)])
		"reflect":
			answer = DashPreset.build(false)
			_remove_dash_right_eye(answer)
			BeginnerBuilds.without(answer, [&"tt_motor", &"wheel_65", &"motor_driver"])
			BeginnerBuilds.strip_power(answer)
			_add_dash_led(answer)
			BeginnerBuilds.wire_power(answer)
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer), DASH_SENSOR)
			StageTutorials.remove_wire(starter, CampaignMissions.BOARD_LED)
			code = SENSOR + LED + "for check in range(120):\n    if eye.is_dark():\n        led.on()\n    else:\n        led.off()\n    sleep(25)\n"
			starter_code = SENSOR + LED
			rules.assign([_rule("matching_light", 1, 1, 1.0)])
		"expose":
			answer = ArmPreset.beginner()
			_add_arm_led(answer)
			starter = CampaignMissions._copy_graph(answer)
			StageTutorials.remove_wire(starter, CampaignMissions.BOARD_LED)
			code = LED + "arm = Servo(pin0)\narm.write_relative(0)\nled.on()\nsleep(650)\nled.off()\narm.write_relative(90)\nsleep(650)\nled.on()\nsleep(1000)\n"
			starter_code = LED + ArmPreset.STARTER_CODE
			rules.assign([_rule("sequence", 3, 3)])
		"gear":
			answer = _gear_build()
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer), [{"part": "kit_axle_40", "parent": "tt_motor", "ports": ["shaft_left"]}])
			code = "left = Motor(pin0, pin8)\nleft.forward(30)\nsleep(2000)\nstop()\n"
			starter_code = code
			rules.assign([_rule("gear_ratio", 2.8, 3.2, 0.5)])
		"sample":
			answer = ClawCranePreset.build()
			BeginnerBuilds.without(answer, [&"kit_env_ball", &"kit_env_cup"])
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer),
				[{"part": "kit_servo_link_100", "parent": "kit_servo_desk", "parent_ordinal": 1, "ports": ["output"]}])
			code = "turntable = Servo(2)\nboom = Servo(3)\njaw = Servo(4)\nturntable.write_relative(0)\nboom.write_relative(0)\njaw.write_relative(0)\nsleep(0.6)\njaw.write_relative(48)\nsleep(0.8)\nboom.write_relative(60)\nsleep(1.2)\nturntable.write_relative(94)\nsleep(1.4)\nboom.write_relative(53)\nsleep(0.75)\njaw.write_relative(0)\nsleep(1.8)\n"
			starter_code = ""
			rules.assign([_rule("sequence", 2, 2)])
		"reverse":
			answer = DashPreset.build(false)
			BeginnerBuilds.without(answer, [&"kit_line_sensor_low"])
			var rear_arm: int = PresetBuild.attach(answer, 0, "motor_right_front", "kit_beam_100", "h4_back", PresetBuild.SIDE)
			var rear_facing := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
			var sonar: int = PresetBuild.attach(answer, rear_arm, "h0_front", "hc_sr04", "kit_h0_back", rear_facing)
			PresetBuild.attach(answer, rear_arm, "h1_front", "kit_beam_60", "h1_back", Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP))
			var board: int = PowerNet.board_part(answer)
			PresetBuild.link(answer, board, "pin_1", sonar, "trig_pin")
			PresetBuild.link(answer, board, "pin_2", sonar, "echo_pin")
			BeginnerBuilds.strip_power(answer)
			BeginnerBuilds.wire_power(answer)
			starter = BeginnerBuilds.detach(CampaignMissions._copy_graph(answer), CampaignMissions.DASH_RIG)
			BeginnerBuilds.without(starter, [&"hc_sr04", &"kit_beam_60"])
			code = DRIVE + SONAR + "left.forward(19)\nright.backward(19)\nsleep(210)\nstop()\nsleep(260)\nwhile sonar.distance_cm() > 8:\n    if sonar.distance_cm() > 26:\n        left.backward(26)\n        right.backward(26)\n    else:\n        left.backward(12)\n        right.backward(12)\n    sleep(25)\nstop()\nsleep(380)\nleft.backward(19)\nright.forward(19)\nsleep(220)\nstop()\nsleep(1000)\n"
			starter_code = DRIVE
			rules.assign([_rule("parked", 1, 1, 0.5), _rule("bay_yaw", 0, 12, 0.5), _rule("rear_distance", 3, 14, 0.5),
				_rule(STOPPED, 0, 0.015, 0.5), _rule("wall_contact", 0, 0)])
		_:
			return {}
	var stage: Dictionary = StageDefinition.create(level.id, level.title, answer, code, rules)
	if not stage.is_empty():
		stage.scene = ProjectStore.document(level.title, starter, starter_code)
		stage.constraints.time_limit = 10.0 if level.challenge == "dock" else 15.0
	return stage


static func _rule(metric: String, low: float, high: float, hold: float = 0.0) -> Dictionary:
	return StageDefinition.rule(metric, "*", low, high, hold)


static func _timed_drive(power: int, duration: int) -> String:
	return DRIVE + "left.forward(%d)\nright.forward(%d)\nsleep(%d)\nstop()\nsleep(900)\n" % [power, power, duration]


static func _remove_dash_right_eye(graph: ConnectionGraph) -> void:
	BeginnerBuilds.detach(graph, [{"part": "kit_line_sensor_low", "parent": "kit_mount_dash", "ports": ["right_sensor_front"]}])


static func _add_dash_led(graph: ConnectionGraph, wire: bool = true) -> void:
	var led: int = PresetBuild.attach(graph, 0, "left_sensor_front" if BeginnerBuilds._first(graph, &"kit_line_sensor_low") < 0 else "right_sensor_front", "kit_led", "mount_0_back")
	if wire:
		PresetBuild.link(graph, PowerNet.board_part(graph), "pin_13", led, "signal_pin")


static func _add_arm_led(graph: ConnectionGraph) -> void:
	var led: int = PresetBuild.attach(graph, 0, "axis_front", "kit_led", "mount_0_back")
	PresetBuild.link(graph, PowerNet.board_part(graph), "pin_13", led, "signal_pin")


static func _gear_build() -> ConnectionGraph:
	var graph: ConnectionGraph = RoverPreset.build()
	BeginnerBuilds.without(graph, [&"hc_sr04", &"kit_wheel_grouser_90"])
	PresetBuild.move_up(graph, 0.075)
	var motor: int = BeginnerBuilds._first(graph, &"tt_motor")
	var outward := Basis(Vector3.UP, PI)
	var axle: int = PresetBuild.attach(graph, motor, "shaft_left", "kit_axle_40", "motor_hub", outward)
	var gear: int = PresetBuild.attach(graph, axle, "front", "kit_gear_3", "input")
	var output: int = PresetBuild.attach(graph, gear, "output", "kit_axle_40", "back", outward)
	PresetBuild.attach(graph, output, "front", "kit_wheel_90", "kit_hub", outward)
	return graph
