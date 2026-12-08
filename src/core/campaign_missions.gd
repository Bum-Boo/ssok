class_name CampaignMissions
extends RefCounted

## New IDs are separate from the classic course and retain their own saved workspaces.
const WORLDS: Array[String] = ["Elementary", "Middle school", "High school"]
const SCENE: String = "res://stages/raise_flag/level.tscn"
const RUN_ACTION: String = "Press “Run” and watch the mission."
const GRIPPER: Array[Dictionary] = [{"part": "kit_gripper_base", "parent": "kit_servo_link_100", "ports": ["tip_b_front", "tip_b_back"]}]
const DRIVER_POWER: Dictionary = {"a": ["motor_driver", "power_in"], "b": ["battery_holder_4aa", "power_out"]}
const LEFT_WHEEL: Array[Dictionary] = [{"part": "kit_wheel_grouser_90", "parent": "tt_motor", "ports": ["shaft_left"]}]
const LEFT_CONTROL: Dictionary = {"a": ["motor_driver", "input_8"], "b": ["microbit", "pin_8"]}
const ARM_SIGNAL: Dictionary = {"a": ["kit_servo_desk", "signal"], "b": ["microbit", "pin_0"]}
const BOARD_LED: Dictionary = {"a": ["kit_led", "signal_pin"], "b": ["microbit", "pin_13"]}
const DASH_RIG: Array[Dictionary] = [{"part": "tt_motor", "parent": "kit_mount_dash", "ports": ["motor_right_back"]}]
const READY: Array[String] = ["wheel", "barrier", "park", "flashes", "brake", "mat", "beacon_stop", "ticket", "turn", "reach", "reflect", "ramp", "strips", "doorbell", "expose", "correct", "gear", "sample", "filter", "dock", "reverse"]
const CALIBRATION: Array[String] = []
static var _definitions: Dictionary = {}


static func all() -> Array[Dictionary]:
	var levels: Array[Dictionary] = [
		_mission("1-1", "Observatory after dark", "Light the rooftop beacon.",
			"Run the prepared blocks to light the rooftop beacon.", "lab", "beacon"),
		_mission("1-2", "Puppet theatre", "Lift the puppet above the stage line.",
			"Attach the puppet carrier to the end of the arm.", "raise-flag", "lift"),
		_mission("1-3", "Mail depot", "Drive the whole mail cart beyond the shutter.",
			"Connect the battery to the motor driver.", "finish-line", "drive"),
		_mission("1-4", "Lighthouse signal room", "Show one long light, then turn it off.",
			"Add a block to turn the LED off after the wait.", "lab", "signal"),
	]
	for row: Array in CampaignCourse.ROWS:
		var art: String = "lab" if row[4] in ["flashes", "reflect", "expose", "gear", "pointer"] else "raise-flag" if row[4] in ["barrier", "reach", "sample", "hysteresis"] else "wall-brake" if row[4] in ["brake", "dock", "correct", "beacon_stop", "doorbell"] else "finish-line"
		var level: Dictionary = _mission(row[0], row[1], row[2], row[3], art, row[4])
		level.available = (row[4] in READY and row[4] not in CALIBRATION) or row[0] in FieldMissionRecipes.IDS
		level.parts = FieldMissionRecipes.parts(row[0])
		level.assemble = FieldMissionRecipes.assembly(row[0])
		level.answer_hint = level.available
		if String(level.id) in GalleryMissions.IDS:
			level.available = true
			level.answer_hint = true
			level.parts = GalleryMissions.tray(level.id)
			var assembly_hint: String = GalleryMissions.hint(level.id)
			level.hint = assembly_hint
			level.steps = [assembly_hint, assembly_hint, GalleryMissions.code_hint(level.id), RUN_ACTION]
		if level.id in FinalMissionBuilds.IDS:
			FinalMissionBuilds.configure(level)
		levels.append(level)
	return levels


static func _mission(id: String, title: String, goal: String, action: String, art: String, challenge: String) -> Dictionary:
	var world: int = int(id.get_slice("-", 0)) - 1
	var steps: Array[String] = [action]
	if id != "1-1":
		steps.append(RUN_ACTION)
	return {"id": id, "stage_id": id, "number": id, "world": world, "campaign": true,
		"title": title, "course": WORLDS[world], "goal": goal, "story": goal, "topic": "", "steps": steps, "hint": action,
		"art": art, "kind": "campaign", "scene": SCENE, "challenge": challenge, "start": "partial",
		"tabs": ["Blocks", "Wiring"] if id in ["1-1", "1-2", "1-3", "1-4"] else ["Blocks", "Code", "Wiring"],
		"power_tier": 1, "assemble": GRIPPER.duplicate(true) if id == "1-2" else [],
		"available": true, "answer_hint": false, "parts": ["battery_holder_4aa", "microbit", "kit_led"] if id in ["1-1", "1-4"] else
			["kit_gripper_base", "kit_gripper_finger", "kit_servo_link_100", "kit_servo_link_80"] if id == "1-2" else
			["kit_wheel_grouser_90", "motor_driver", "tt_motor", "battery_holder_4aa", "microbit"]}


static func find(id: String) -> Dictionary:
	for level: Dictionary in all():
		if level.id == id:
			return level
	return {}


static func next_after(id: String) -> Dictionary:
	var levels: Array[Dictionary] = all()
	for index: int in levels.size() - 1:
		if levels[index].id == id and levels[index + 1].available:
			return levels[index + 1]
	return {}


## First mission of each world is an independent entry point. Classic clears do not
## claim success in a physically different challenge.
static func unlocked(level: Dictionary, cleared: Dictionary, opened: Dictionary = {}) -> bool:
	if not level.get("available", false):
		return false
	# These were already independent entry points before the gallery gaps opened.
	if level.id in ["2-7", "2-11"]:
		return true
	var order: int = int(level.id.get_slice("-", 1))
	var previous: Dictionary = find("%d-%d" % [int(level.world) + 1, order - 1])
	return order == 1 or cleared.has(level.id) or opened.has(level.id) or not previous.get("available", false) or cleared.has(previous.id)


static func trial_count(level: Dictionary) -> int:
	if level.get("id", "") in FinalMissionBuilds.IDS:
		return 2
	return 2 if level.get("id", "") == "2-12" or level.get("challenge", "") in ["reflect", "correct", "filter", "dock", "pointer"] else 1


static func definition(level: Dictionary) -> Dictionary:
	if not _definitions.has(level.id):
		_definitions[level.id] = _make_definition(level)
	return _definitions[level.id].duplicate(true)


static func _make_definition(level: Dictionary) -> Dictionary:
	if String(level.id) in GalleryMissions.IDS:
		return GalleryMissions.definition(level)
	if level.id in FieldMissionRecipes.IDS:
		return FieldMissionRecipes.definition(level)
	if level.id in FinalMissionBuilds.IDS:
		return FinalMissionBuilds.definition(level)
	var answer: ConnectionGraph
	var starter: ConnectionGraph
	var code: String
	var starter_code: String
	var rules: Array[Dictionary] = []
	match level.challenge:
		"beacon", "signal":
			answer = RoverPreset.light_board()
			code = BeginnerBuilds.LED_CODE
			starter_code = code
			if level.challenge == "signal":
				starter_code = "led = LED(pin0)\nled.on()\nsleep(1000)\nsleep(500)\n"
				code = "led = LED(pin0)\nled.on()\nsleep(1000)\nled.off()\nsleep(500)\n"
				rules.append(StageDefinition.rule("light_signal", "*", 1, 1))
			else:
				rules.append(StageDefinition.rule("led_lit", "*", 0.5, 1.0, 1.0))
			starter = answer
		"lift":
			answer = ArmPreset.beginner()
			starter = BeginnerBuilds.detach(_copy_graph(answer), level.assemble)
			code = ArmPreset.BEGINNER_CODE
			starter_code = code
			rules.append(StageDefinition.rule("max_height", "kit_gripper_base", 0.155, 100.0, 1.0))
		"drive":
			answer = BeginnerBuilds.without(RoverPreset.build(), [&"hc_sr04"])
			starter = _copy_graph(answer)
			StageTutorials.remove_wire(starter, DRIVER_POWER)
			code = RoverPreset.ANSWER_CODE
			starter_code = code
			rules.append(StageDefinition.rule("min_x", "*", 0.5, 100.0))
		_:
			if level.challenge not in READY:
				return {}
			return CampaignRecipes.definition(level)
	var stage: Dictionary = StageDefinition.create(level.id, level.title, answer, code, rules)
	if not stage.is_empty():
		stage.scene = ProjectStore.document(level.title, starter, starter_code)
		stage.constraints.time_limit = 15.0
	return stage


static func _copy_graph(graph: ConnectionGraph) -> ConnectionGraph:
	var copy := ConnectionGraph.new()
	copy.parts = graph.parts.duplicate(true)
	copy.links = graph.links.duplicate(true)
	return copy


static func guide(level: Dictionary) -> Array[Dictionary]:
	var steps: Array[Dictionary] = []
	if String(level.id) in GalleryMissions.IDS:
		steps = GalleryMissions.guide(level)
	if level.id in FieldMissionRecipes.IDS:
		var build_part: String = level.assemble[0].part
		var starter_parts: Array = definition(level).scene.graph.parts
		var preinstalled: int = starter_parts.filter(func(part: Dictionary) -> bool: return part.id == build_part).size()
		steps.append({"id": level.id + "/attach", "phase": 0, "done": {"kind": "attached"},
			"action": level.hint, "why": level.goal,
			"targets": ["panel:tray", "tray:" + build_part, "world:0"], "assemble": 0, "starter_part_count": preinstalled})
		for wire: Dictionary in FieldMissionRecipes.wires(level.id):
			steps.append({"id": level.id + "/" + wire.a[1], "phase": 1, "done": {"kind": "wired"},
				"action": StageTutorials.WIRE_ACTION, "why": level.goal,
				"targets": ["panel:wiring", "wiring:source", "wiring:pin", "wiring:connect"], "wire": wire})
		steps.append({"id": level.id + "/code", "phase": 2, "done": {"kind": "tab_seen"},
			"action": level.hint, "why": level.goal, "tab": "Code", "targets": ["panel:code"]})
	match level.id:
		"1-2":
			steps.append({"id": "1-2/attach", "phase": 0, "done": {"kind": "attached"},
				"action": level.hint, "why": level.goal, "targets": ["panel:tray", "tray:kit_gripper_base", "world:0"], "assemble": 0})
		"1-3":
			steps.append({"id": "1-3/wire", "phase": 1, "done": {"kind": "wired"},
				"action": level.hint, "why": level.goal, "targets": ["panel:wiring", "wiring:source", "wiring:pin", "wiring:connect"], "wire": DRIVER_POWER})
		"1-4":
			steps.append({"id": "1-4/program", "phase": 2, "done": {"kind": "code_has_op", "op": "led_off"},
				"action": level.hint, "why": level.goal, "targets": ["panel:blocks"]})
	steps.append({"id": level.id + "/run", "phase": 3, "done": {"kind": "outcome"},
		"action": level.hint if level.id == "1-1" else RUN_ACTION, "why": level.goal, "targets": ["run"]})
	return steps
