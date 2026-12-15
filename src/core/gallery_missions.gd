class_name GalleryMissions
extends RefCounted

## Middle-school gallery recipes. The supplied builds omit real mechanical parts and wires.
const IDS: Array[String] = ["2-5", "2-6", "2-10", "2-12"]
const METRIC: String = "gallery_steps"
const DRIVE: String = "left = Motor(pin0, pin8)\nright = Motor(pin12, pin16)\n"
const FOLD: String = DRIVE + "antenna = Servo(pin1)\nantenna.write_relative(-90)\nsleep(650)\n"
const TICKET: String = DRIVE + "ticket = LineSensor(pin1)\nlight = LED(pin13)\nlight.off()\nsleep(120)\n"
const TICKET_BRANCH: String = """dark = ticket.is_dark()
if dark:
    left.backward(20)
    right.forward(20)
else:
    left.forward(20)
    right.backward(20)
sleep(665)
left.forward(19)
right.forward(19)
sleep(1650)
stop()
light.on()
sleep(1000)
"""
const MOON_FORWARD: String = DRIVE + "left.forward(20)\nright.forward(20)\n"
const MOON_REVERSE: String = "left.backward(18)\nright.backward(18)\nsleep(430)\nstop()\nsleep(1000)\n"
const START_SOURCE: String = "sleep(1000)\n"


static func tray(id: String) -> Array:
	match id:
		"2-5": return ["kit_line_sensor_low"]
		"2-6": return ["kit_spacer_20", "kit_beam_60"]
		"2-10": return ["kit_servo_desk", "kit_servo_link_100"]
		"2-12": return ["tt_motor", "wheel_65", "motor_driver", "kit_spacer_20", "ball_caster", "kit_line_sensor_low", "kit_led"]
	return []


static func hint(id: String) -> String:
	match id:
		"2-5": return "Mount two downward sensors. Wire left to P1, right to P2, and power both."
		"2-6": return "Build the low fork from two spacers and three beams. Connect the driver's power and both motor outputs."
		"2-10": return "Mount the servo and antenna on the rover. Connect the servo to P1 and board power."
		"2-12": return "Build and wire the drive and caster. Wire the downward sensor to P1 and power, and the lamp to P13."
	return ""


static func code_hint(id: String) -> String:
	match id:
		"2-5": return "If only one eye sees black, slow its wheel and check again after 25 ms."
		"2-6": return "Drive the moon into the cup, back the fork away, then stop."
		"2-10": return "Fold at the height gauge. Drive past the far stripe, stop, then raise the antenna."
		"2-12": return "Save the first reading. Turn left for black or right for white, then stop and light the lamp."
	return ""


static func guide(level: Dictionary) -> Array[Dictionary]:
	var id: String = level.id
	var part: String = tray(id)[0]
	return [
		{"id": id + "/assemble", "phase": 0, "done": {"kind": "gallery_assembly", "part": part},
			"action": hint(id), "why": level.goal, "targets": ["panel:tray", "tray:" + part],
			"tip": "Use the back face of the sensor mount. Flip it before attaching." if id == "2-5" else ""},
		{"id": id + "/wire", "phase": 1, "done": {"kind": "gallery_wiring"},
			"action": hint(id), "why": level.goal, "targets": ["panel:wiring"]},
		{"id": id + "/code", "phase": 2, "done": {"kind": "gallery_code"},
			"action": code_hint(id), "why": level.goal, "targets": ["panel:blocks"]},
	]


static func build_ready(graph: ConnectionGraph, answer: ConnectionGraph) -> bool:
	var chassis: int = BeginnerBuilds._first(graph, answer.parts[0].part_def.id)
	if chassis < 0:
		return false
	var neighbors: Array[Array] = []
	for index: int in graph.parts.size():
		neighbors.append([])
	for link: Dictionary in graph.links:
		if RunMode._port(graph.parts[link.a_part].part_def, link.a_port).kind == Port.Kind.MECH:
			neighbors[link.a_part].append(link.b_part)
			neighbors[link.b_part].append(link.a_part)
	var counts: Dictionary = {}
	for index: int in BeginnerBuilds._reachable(neighbors, chassis, -1):
		var id: StringName = graph.parts[index].part_def.id
		counts[id] = int(counts.get(id, 0)) + 1
	for part: Dictionary in answer.parts:
		var id: StringName = part.part_def.id
		if int(counts.get(id, 0)) <= 0:
			return false
		counts[id] -= 1
	return true


static func wire_suggestions(graph: ConnectionGraph, answer: ConnectionGraph) -> Array[Dictionary]:
	var suggestions: Array[Dictionary] = []
	for link: Dictionary in answer.links:
		if RunMode._port(answer.parts[link.a_part].part_def, link.a_port).kind != Port.Kind.ELEC:
			continue
		var a: Dictionary = {"part": _mounted_index(graph, answer, link.a_part), "port": link.a_port}
		var b: Dictionary = {"part": _mounted_index(graph, answer, link.b_part), "port": link.b_port}
		if a.part >= 0 and b.part >= 0 and not StageTutorials.has_wire(graph, a, b):
			suggestions.append({"a": a, "b": b})
	return suggestions


static func _mounted_index(graph: ConnectionGraph, answer: ConnectionGraph, index: int) -> int:
	var id: StringName = answer.parts[index].part_def.id
	if id in [&"tt_motor", &"kit_line_sensor_low"]:
		# Left/right are identified by the chassis hole, not order of tray placement.
		var chassis: int = BeginnerBuilds._first(graph, answer.parts[0].part_def.id)
		if chassis < 0:
			return -1
		for link: Dictionary in answer.links:
			if link.a_part == 0 and link.b_part == index:
				for live: Dictionary in graph.links:
					var other: int = -1
					if live.a_part == chassis and live.a_port == link.a_port:
						other = live.b_part
					elif live.b_part == chassis and live.b_port == link.a_port:
						other = live.a_part
					if other >= 0 and graph.parts[other].part_def.id == id:
						return other
		return -1
	return StageLevels.live_index(answer, index, graph)


static func failure_message(reason: String) -> String:
	match reason:
		"gallery_eyes": return "Attach and power both downward sensors, then check P1 and P2."
		"gallery_off_ribbon": return "The Dash left the ribbon corridor. Check which wheel slows when an eye sees black."
		"gallery_moon_lost": return "The moon rolled out of the exhibit. Centre the fork on the ball."
		"gallery_antenna": return "Attach a working antenna to the servo output. Check its P1 and power wires."
		"gallery_tunnel_contact": return "The rover hit the tunnel. Fold the antenna before entry and wait until the whole rover is outside to raise it."
		"gallery_fold_first": return "Fold the antenna below the height gauge before entering."
		"gallery_missed_tunnel": return "The rover missed the tunnel lane. Keep it between the side walls."
		"gallery_ticket_devices": return "Attach the downward sensor and lamp, then check the P1 and P13 wires."
		"gallery_wrong_lane": return "The Dash took the other lane. Save the ticket reading before leaving the pad."
	return ""


static func moon_retry_message(steps: int) -> String:
	if steps == 1:
		return "The moon entered the cup. Back the fork away and stop while the moon stays inside."
	return "The moon did not fit completely inside the cup. Check the fork alignment and push a little farther."


static func definition(level: Dictionary) -> Dictionary:
	var answer: ConnectionGraph
	var start: ConnectionGraph
	var source: String
	var steps: int
	match level.id:
		"2-5":
			answer = DashPreset.build(false)
			start = BeginnerBuilds.without(_copy(answer), [&"kit_line_sensor_low"])
			source = DashPreset.ANSWER_CODE.replace("range(160)", "range(260)")
			steps = 3
		"2-6":
			answer = _rover()
			_fork(answer)
			start = BeginnerBuilds.without(_copy(answer), [&"kit_spacer_20", &"kit_beam_60"])
			start.links = start.links.filter(func(link: Dictionary) -> bool:
				return link.a_port not in [&"motor_1", &"motor_2"] and link.b_port not in [&"motor_1", &"motor_2"])
			StageTutorials.remove_wire(start, CampaignMissions.DRIVER_POWER)
			source = MOON_FORWARD + "sleep(2150)\n" + MOON_REVERSE
			steps = 2
		"2-10":
			answer = _rover()
			_antenna(answer)
			start = BeginnerBuilds.without(_copy(answer), [&"kit_servo_desk", &"kit_servo_link_100"])
			source = FOLD + "left.forward(25)\nright.forward(25)\nsleep(2680)\nstop()\nsleep(350)\nantenna.write_relative(0)\nsleep(1500)\n"
			steps = 4
		"2-12":
			answer = DashPreset.build(false)
			BeginnerBuilds.detach(answer, [{"part": "kit_line_sensor_low", "parent": "kit_mount_dash", "ports": ["right_sensor_front"]}])
			var lamp: int = PresetBuild.attach(answer, 0, "right_sensor_front", "kit_led", "mount_0_back", RoverPreset.FORWARD_MOUNT)
			PresetBuild.link(answer, PowerNet.board_part(answer), "pin_13", lamp, "signal_pin")
			start = BeginnerBuilds.without(_copy(answer), [&"tt_motor", &"wheel_65", &"motor_driver", &"ball_caster", &"kit_spacer_20", &"kit_line_sensor_low", &"kit_led"])
			source = TICKET + TICKET_BRANCH
			steps = 2
		_:
			return {}
	var stage: Dictionary = StageDefinition.create(level.id, level.title, answer, source,
		[StageDefinition.rule(METRIC, "*", steps, steps)])
	if not stage.is_empty():
		stage.scene = ProjectStore.document(level.title, start, START_SOURCE)
		stage.constraints.time_limit = 12.0
	return stage


static func _rover() -> ConnectionGraph:
	return BeginnerBuilds.without(RoverPreset.build(), [&"kit_sensor_mast", &"hc_sr04", &"kit_led"])


static func _fork(graph: ConnectionGraph) -> void:
	var flat: Basis = PresetBuild.FLAT
	var spacer: int = PresetBuild.attach(graph, 0, "mast_back", "kit_spacer_20", "bore_front", flat)
	spacer = PresetBuild.attach(graph, spacer, "bore_back", "kit_spacer_20", "bore_front", flat)
	var crossbar: int = PresetBuild.attach(graph, spacer, "bore_back", "kit_beam_60", "h1_front",
		Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP))
	for side: int in [-1, 1]:
		var tine: Basis = Basis(Vector3.UP, -side * 0.28) * Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN)
		PresetBuild.attach(graph, crossbar, "h%d_back" % (side + 1), "kit_beam_60", "h0_back", tine)


static func _antenna(graph: ConnectionGraph) -> void:
	var servo: int = PresetBuild.attach(graph, 0, "mast_front", "kit_servo_desk", "base_0_back")
	var raised: Basis = Basis(Vector3.BACK, PI / 2.0) * ArmPreset.LINK_FORWARD
	PresetBuild.attach(graph, servo, "output", "kit_servo_link_100", "horn_a", raised)
	var board: int = PowerNet.board_part(graph)
	PresetBuild.link(graph, board, "pin_1", servo, "signal")
	PresetBuild.link(graph, board, "power_out_1", servo, "power_in")


static func _copy(graph: ConnectionGraph) -> ConnectionGraph:
	var result := ConnectionGraph.new()
	result.parts = graph.parts.duplicate(true)
	result.links = graph.links.duplicate(true)
	return result
