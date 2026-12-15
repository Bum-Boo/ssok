class_name StageLevels
extends RefCounted

## Playable stage order. Each entry pairs a level scene (environment, goal markers, camera)
## with a StageCatalog definition (robot scene, rules). The robot stays graph-authored.

const HINT_WIRING: String = "In Wiring, pick the input under “Port to connect” and the output under “Connects to”. Then press “Connect wire”."
const HINT_RUN: String = "Turn on the battery switch, then press “Run”."

## Planned course names (2026-09-30 plan). Shown as "coming soon"; not playable yet.
const PLANNED: Array[String] = ["Gap bridge", "Downhill cart", "Open the gate", "Waving robot",
	"Legged robot 30 cm", "Stop at the line", "Draw a square", "Challenge: S course", "Maze escape",
	"Line tracer", "Color sorting delivery", "Parallel parking", "Two-robot relay", "Budget challenge"]


## Beginner course (design 2026-11-11 section 6): each level unlocks a few parts and one
## tool. Blocks are available from level 1; the Code tab opens at level 3.
const COURSE: Array[Dictionary] = [
	{"unlocks": ["battery_holder_4aa", "microbit", "kit_led", "kit_mount_rover", "shell_rover_deck", "kit_sensor_mast"], "unlock_text": "Battery, board and LED"},
	{"unlocks": ["tt_motor", "kit_wheel_grouser_90", "kit_wheel_bearing", "motor_driver", "kit_beam_140", "kit_beam_100", "ball_caster", "kit_spacer_20", "kit_angle_bracket"], "unlock_text": "Motors and wheels"},
	{"unlocks": ["kit_servo_desk", "kit_servo_link_80", "kit_servo_link_100", "kit_turntable_120", "kit_gripper_base", "kit_gripper_finger", "kit_weight_300", "shell_arm_base", "kit_mount_turntable"], "unlock_text": "Servo arm and the Code tab"},
	{"unlocks": ["hc_sr04", "kit_plate_60_40", "kit_beam_60", "wheel_65"], "unlock_text": "Distance sensor and condition blocks"},
	{"unlocks": ["kit_foot_tip", "shell_pup_body", "shell_pup_head", "shell_dash_nose", "kit_controller_16", "kit_plate_160_60", "kit_line_sensor", "kit_line_sensor_low", "kit_mount_pup", "kit_mount_dash", "kit_controller_compact"], "unlock_text": "Every beginner part, with building, wiring and code together"},
]


static func all() -> Array[Dictionary]:
	var levels: Array[Dictionary] = [
		{"id": "light-on", "stage_id": "light-on", "kind": "light-on", "art": "lab", "number": "1", "course": "Beginner",
			"title": "Light the Rover's eye", "topic": "Closing a circuit",
			"goal": "Connect the battery to light the Rover's LED eye.",
			"story": "Attach the LED eye to the Rover's mast, wire it to the board, then connect the battery.",
			"steps": ["Open the Wiring tab.", "Connect the battery to the board's power input.", "Check that the battery switch is on.", "Press “Run” and keep the LED lit for one second."],
			"hint": "Power flows from the battery to the board. Connect them in the Wiring tab.",
			"scene": "res://stages/raise_flag/level.tscn", "starter_code": BeginnerBuilds.LED_CODE,
			"assemble": [{"part": "kit_led", "parent": "kit_sensor_mast", "ports": ["lamp_front", "lamp_back"]}],
			"tabs": ["Wiring", "Blocks"], "power_tier": 1, "start": "partial", "metric_label": "LED brightness", "answer_hint": true},
		{"id": "finish-line", "stage_id": "finish-line", "kind": "finish-line", "number": "2", "course": "Beginner",
			"title": "Cross the finish line", "topic": "Motors need power",
			"goal": "Move every part of your robot past the checkered finish line.",
			"story": "Put the rear wheels on the motors, power the driver and the board, then tune how long the motors run.",
			"steps": ["Open the Wiring tab.", "Connect the battery to the motor driver, then the driver to the board.", "Check that the battery switch is on.", "Press “Run” and move every part past the checkered line."],
			"hint": "Motors get power through the motor driver. Connect battery → driver → board.",
			"scene": "res://stages/finish_line/level.tscn", "starter_code": RoverPreset.STARTER_CODE,
			"assemble": [{"part": "kit_wheel_grouser_90", "parent": "tt_motor", "parent_ordinal": 1, "ports": ["shaft_right"]},
				{"part": "kit_wheel_grouser_90", "parent": "tt_motor", "ports": ["shaft_left"]}],
			"tabs": ["Wiring", "Blocks"], "power_tier": 1, "start": "partial", "remove": ["hc_sr04"], "metric_label": "Distance driven", "answer_hint": true},
		{"id": "raise-flag", "stage_id": "raise-flag", "kind": "raise-flag", "number": "3", "course": "Beginner",
			"title": "Raise the gripper", "topic": "Servo angle",
			"goal": "Raise the gripper to the green line.",
			"story": "Attach the gripper, power the arm, then raise it with Blocks or Code.",
			"steps": ["Connect the battery to the board and the board to the servo.", "Open Blocks or Code.", "Change the shoulder angle to raise the gripper.", "Press “Run” and hold the gripper at the green line for one second."],
			"hint": "Wire the servo to a board pin, then use that pin in Servo(...). Try changing its angle.",
			"scene": "res://stages/raise_flag/level.tscn", "starter_code": ArmPreset.STARTER_CODE,
			"assemble": [{"part": "kit_gripper_base", "parent": "kit_servo_link_100", "ports": ["tip_b_front", "tip_b_back"]}],
			"tabs": ["Wiring", "Blocks", "Code", "Controls"], "power_tier": 1, "start": "partial", "metric_label": "Gripper height",
			"answer_hint": true, "answer_code_hint": "Open Code and use this program to raise the gripper."},
		{"id": "wall-brake", "stage_id": "wall-brake", "kind": "wall-brake", "number": "4", "course": "Beginner",
			"title": "Brake before the wall", "topic": "Sensor and conditions",
			"goal": "Stop inside the yellow zone without touching the wall.",
			"story": "The Rover reads distance from its mast. Use a condition block to stop 5 to 10 cm from the wall.",
			"steps": ["Power the driver, the board and the distance sensor.", "Read the sensor in Blocks or Code.", "Repeat while the wall is far, then stop.", "Press “Run” and stay still inside the yellow zone."],
			"hint": "Use “Repeat while” with the sensor's distance. The goal measures your nearest part.",
			"scene": "res://stages/wall_brake/level.tscn", "starter_code": RoverPreset.ANSWER_CODE,
			"tabs": ["Blocks", "Code", "Wiring", "Controls"], "power_tier": 1, "start": "partial", "battery_on": "driver", "metric_label": "Distance to wall"},
		{"id": "first-robot", "stage_id": "first-robot", "kind": "finish-line", "art": "finish-line", "number": "5", "course": "Beginner",
			"title": "My first robot", "topic": "Build, wire and code",
			"goal": "Build a robot from scratch and drive it past the finish line.",
			"story": "An empty workbench this time. Use everything you learned: build, wire power and signals, then write the program.",
			"steps": ["Build a wheeled robot from the parts tray.", "Wire power and the motor signals.", "Write code using your wired pins.", "Press “Run” and move every part past the checkered line."],
			"hint": "Start from the Rover you powered in stage 2. Remember the battery.",
			"scene": "res://stages/finish_line/level.tscn", "starter_code": "",
			"tabs": ["Blocks", "Code", "Wiring", "Controls"], "power_tier": 1, "start": "empty", "metric_label": "Distance driven"},
	]
	var allowed: Array = []
	for index: int in levels.size():
		for id: String in COURSE[index].unlocks:
			if id not in allowed:
				allowed.append(id)
		levels[index]["parts"] = allowed.duplicate()
		levels[index]["unlocks"] = COURSE[index].unlocks.duplicate()
		levels[index]["unlock_text"] = COURSE[index].unlock_text
	return levels


## True when the level shows a programming tab (Blocks or Code).
static func has_code(level: Dictionary) -> bool:
	var tabs: Array = level.get("tabs", ["Blocks", "Code"])
	return "Blocks" in tabs or "Code" in tabs


## The same resolved answer graph supplies the guide and the applied build.
static func answer_hint_links(graph: ConnectionGraph) -> Dictionary:
	var power: Array[Dictionary] = []
	var signals: Array[Dictionary] = []
	for link: Dictionary in graph.links:
		var source: PartDef = graph.parts[link.a_part].part_def
		var target: PartDef = graph.parts[link.b_part].part_def
		if RunMode._port(source, link.a_port).kind != Port.Kind.ELEC:
			continue
		var row: Dictionary = {"source": source.display_name, "source_part": link.a_part, "source_port": link.a_port,
			"target": target.display_name, "target_part": link.b_part, "target_port": link.b_port}
		if BeginnerBuilds._is_power(graph, link.a_part, link.a_port) or BeginnerBuilds._is_power(graph, link.b_part, link.b_port):
			power.append(row)
		else:
			signals.append(row)
	return {"power": power, "signals": signals}


static func find(id: String) -> Dictionary:
	var mission: Dictionary = CampaignMissions.find(id)
	if not mission.is_empty():
		return mission
	for level: Dictionary in all():
		if level.id == id:
			return level
	return {}


static func find_playable(id: String) -> Dictionary:
	var level: Dictionary = find(id)
	if level.get("campaign", false) and not CampaignMissions.unlocked(level, StageProgress.load_cleared(), StageProgress.load_opened()):
		return {}
	return level


static func next_after(id: String) -> Dictionary:
	if not CampaignMissions.find(id).is_empty():
		return CampaignMissions.next_after(id)
	var levels: Array[Dictionary] = all()
	for index: int in levels.size() - 1:
		if levels[index].id == id:
			return levels[index + 1]
	return {}


## Answer and starter share a pose. The starter leaves the power circuit open.
static func starting_graph(level: Dictionary, stage: Dictionary, wired: bool = true) -> ConnectionGraph:
	if level.get("campaign", false):
		return ProjectStore.graph_from(stage.author_solution if wired else stage.scene)
	var graph: ConnectionGraph = ProjectStore.graph_from(stage.author_solution)
	var removed: Array[StringName] = []
	for id: String in level.get("remove", []):
		removed.append(StringName(id))
	BeginnerBuilds.without(graph, removed)
	if int(level.get("power_tier", 0)) >= 1:
		BeginnerBuilds.strip_power(graph)
		if BeginnerBuilds._first(graph, &"battery_holder_4aa") < 0:
			BeginnerBuilds.with_battery(graph, level.get("battery_on", "board") == "driver")
		if wired:
			BeginnerBuilds.wire_power(graph)
	return graph


## Practice with the power cables and assembly exercise parts removed.
static func practice_graph(level: Dictionary, stage: Dictionary) -> ConnectionGraph:
	if level.get("campaign", false):
		return ProjectStore.graph_from(stage.scene)
	return BeginnerBuilds.detach(starting_graph(level, stage, false), level.get("assemble", []))


## Match answer parts by id and ordinal so omitted parts do not shift the visible numbers.
static func live_index(answer: ConnectionGraph, answer_index: int, live: ConnectionGraph) -> int:
	if answer_index < 0 or answer_index >= answer.parts.size():
		return -1
	var id: StringName = answer.parts[answer_index].part_def.id
	var ordinal: int = 0
	for index: int in answer_index:
		if answer.parts[index].part_def.id == id:
			ordinal += 1
	return BeginnerBuilds._first(live, id, ordinal)


static func stage_definition(level: Dictionary) -> Dictionary:
	if level.get("campaign", false):
		return CampaignMissions.definition(level)
	for stage: Dictionary in StageCatalog.builtins():
		if stage.id == level.stage_id:
			return stage
	return {}
