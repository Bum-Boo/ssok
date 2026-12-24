class_name StageTutorials
extends RefCounted

## Read-only beginner coach data and predicates over the current workshop.
const WIRE_ACTION: String = "Connect “%s” to “%s” using the Wiring checklist."
const WRONG_HOLE: String = "It is attached to another hole. Press Ctrl+Z, then use the green hole."
const WRONG_PIN: String = "The code uses pin 0. Disconnect this wire and use Pin 0."
const BLOCKED_POSE: String = "This spot is blocked. Press F to flip or R to rotate, then try the green hole again."
const ORBIT_ROVER: String = "Drag with the right mouse button or press Orbit right at the bottom right to turn the view."
const SWITCH_OFF: String = "The battery switch is off. Turn it on in the Wiring tab."
const LED_RETRY: String = "Not yet? Press “Try again” and check the red ports in Wiring."

const LIGHT: Array[Dictionary] = [
	{"id": "light-on/attach-led", "phase": 0, "done": {"kind": "attached"},
		"action": "Drag the “Signal LED” card from the parts library onto the green hole at the front of the mast.",
		"why": "An LED on the mast becomes the Rover's eye.",
		"targets": ["panel:tray", "tray:kit_led", "world:0"],
		"assemble": 0, "tip": ORBIT_ROVER},
	{"id": "light-on/wire-led", "phase": 1, "done": {"kind": "wired"},
		"action": WIRE_ACTION,
		"why": "The board sends an “on” signal through Pin 0. The code also uses pin0.",
		"targets": ["panel:wiring", "wiring:source", "wiring:pin", "wiring:connect"],
		"wire": {"a": ["kit_led", "signal_pin"], "b": ["microbit", "pin_0"]}},
	{"id": "light-on/power-board", "phase": 1, "done": {"kind": "powered"},
		"action": WIRE_ACTION,
		"why": "Electricity flows from the battery into the board. Thick orange wires carry power.",
		"targets": ["panel:wiring", "wiring:source", "wiring:pin", "wiring:connect", "wiring:switch"],
		"wire": {"a": ["microbit", "power_in"], "b": ["battery_holder_4aa", "power_out"]}},
	{"id": "light-on/read-blocks", "phase": 2, "done": {"kind": "tab_seen"},
		"action": "Open the “Blocks” tab and find “Connect LED” and “Turn LED on”.",
		"why": "The program turns pin 0 on, then waits 3000 ms so the LED stays lit.",
		"targets": ["panel:blocks"],
		"tab": "Blocks"},
	{"id": "light-on/start", "phase": 3, "done": {"kind": "run_started"},
		"action": "Press “Run” at the top right.",
		"why": "Run starts the physics, and the code runs line by line.",
		"targets": ["run"]},
	{"id": "light-on/observe", "phase": 3, "done": {"kind": "outcome"},
		"action": "Watch the LED stay lit for 1 second.",
		"why": "The goal shows the measured LED brightness (at least 50%).",
		"targets": ["result:retry"]},
]

const FINISH: Array[Dictionary] = [
	{"id": "finish-line/attach-wheels", "phase": 0, "done": {"kind": "attached"},
		"action": "Drag “Grouser wheel 90 mm” onto a green motor shaft at the back. Do both sides (%d/2).",
		"why": "The motor turns its shaft, and the wheel turns with it. The front wheels just roll.",
		"targets": ["panel:tray", "tray:kit_wheel_grouser_90", "world:0"],
		"assemble": 0},
	{"id": "finish-line/power-driver", "phase": 1, "done": {"kind": "wired"},
		"action": WIRE_ACTION,
		"why": "Motors need strong current, so the battery feeds the motor driver first.",
		"targets": ["panel:wiring", "wiring:source", "wiring:pin", "wiring:connect"],
		"wire": {"a": ["motor_driver", "power_in"], "b": ["battery_holder_4aa", "power_out"]}},
	{"id": "finish-line/power-board", "phase": 1, "done": {"kind": "powered"},
		"action": WIRE_ACTION,
		"why": "The board gets power through the driver and tells it “turn” through pins 0, 8, 12 and 16.",
		"targets": ["panel:wiring", "wiring:source", "wiring:pin", "wiring:connect", "wiring:switch"],
		"wire": {"a": ["microbit", "power_in"], "b": ["motor_driver", "power_out"]}},
	{"id": "finish-line/start", "phase": 3, "done": {"kind": "run_started"},
		"action": "Press “Run” and watch how far the Rover drives.",
		"why": "While the code waits, the driver turns the wheels with battery power.",
		"targets": ["run"]},
	{"id": "finish-line/extend-drive", "phase": 2, "done": {"kind": "outcome"},
		"action": "Not past the line? Press “Try again”, make “Wait” longer in Blocks, then press “Run”.",
		"why": "Motors keep turning while the program waits. A longer wait drives farther.",
		"targets": ["result:retry", "panel:blocks", "blocks:arg:sleep:seconds", "run"],
		"arg": {"op": "sleep", "name": "seconds", "from": RoverPreset.STARTER_WAIT_MS}},
]

const GRIPPER: Array[Dictionary] = [
	{"id": "raise-flag/attach-gripper", "phase": 0, "done": {"kind": "attached"},
		"action": "Drag “Gripper carriage” onto the green hole at the tip of the servo link. Jaws are optional.",
		"why": "When the servo turns the link, the gripper at its tip rises with it.",
		"targets": ["panel:tray", "tray:kit_gripper_base", "world:0"],
		"assemble": 0},
	{"id": "raise-flag/power-arm", "phase": 1, "done": {"kind": "powered"},
		"action": WIRE_ACTION,
		"why": "The power wire gives the servo strength. The signal wire on pin 0 tells it the angle.",
		"targets": ["panel:wiring", "wiring:source", "wiring:pin", "wiring:connect", "wiring:switch"],
		"power_progress": true},
	{"id": "raise-flag/edit-angle", "phase": 2, "done": {"kind": "code_arg_changed"},
		"action": "In Blocks, change 0 in “Set relative angle” to a bigger angle.",
		"why": "A servo turns its shaft by the angle you give. A bigger angle lifts the arm higher.",
		"targets": ["panel:blocks", "blocks:arg:write_relative:angle"],
		"arg": {"op": "write_relative", "name": "angle", "from": 0}},
	{"id": "raise-flag/start", "phase": 3, "done": {"kind": "run_started"},
		"action": "Press “Run” and hold the gripper at the green line for 1 second.",
		"why": "The board sends a pulse on pin 0, and the pulse length sets the servo angle.",
		"targets": ["run"]},
	{"id": "raise-flag/tune-angle", "phase": 2, "done": {"kind": "outcome"},
		"action": "Too low? Press “Try again”, raise the angle in Blocks, then press “Run”.",
		"why": "Change one number at a time and compare the measured height.",
		"targets": ["result:retry", "panel:blocks", "blocks:arg:write_relative:angle", "run"],
		"arg": {"op": "write_relative", "name": "angle", "from": 0}},
]


static func steps(level_id: String) -> Array[Dictionary]:
	match level_id:
		"light-on": return LIGHT
		"finish-line": return FINISH
		"raise-flag": return GRIPPER
	return []


static func current(lesson: Array[Dictionary], context: Dictionary, skipped: Dictionary) -> int:
	for index: int in lesson.size():
		var step: Dictionary = lesson[index]
		if not skipped.has(step.id) and not is_done(step, context):
			return index
	return lesson.size()


static func is_done(step: Dictionary, context: Dictionary) -> bool:
	var graph: ConnectionGraph = context.graph
	match step.done.kind:
		"attached":
			var count: Vector2i = progress(step, context)
			return count.x == count.y
		"wired":
			var endpoints: Dictionary = live_wire(step.wire, graph, context.answer)
			return has_wire(graph, endpoints.get("a", {}), endpoints.get("b", {}))
		"powered":
			return PowerNet.evaluate(graph, true).problems.is_empty()
		"tab_seen":
			return context.tabs_seen.has(step.id)
		"code_arg_changed":
			if context.has_draft:
				return false
			var parsed: Dictionary = ServoProgram.parse(context.source, context.profile)
			return arg_changed(step.arg, parsed.get("instructions", []))
		"code_has_op":
			if context.has_draft:
				return false
			var parsed: Dictionary = ServoProgram.parse(context.source, context.profile)
			for command: Dictionary in parsed.get("instructions", []):
				if command.op == step.done.op:
					return true
			return false
		"run_started":
			return int(context.runs) > 0
		"outcome":
			return context.success
		"gallery_assembly":
			return GalleryMissions.build_ready(graph, context.answer)
		"gallery_wiring":
			return GalleryMissions.build_ready(graph, context.answer) and GalleryMissions.wire_suggestions(graph, context.answer).is_empty()
		"gallery_code":
			var source: String = context.source.strip_edges()
			return not context.has_draft and not source.is_empty() and source != GalleryMissions.START_SOURCE.strip_edges()
	return false


static func progress(step: Dictionary, context: Dictionary) -> Vector2i:
	if step.has("assemble"):
		var count: int = 0
		for spec: Dictionary in context.required:
			count += int(attached(context.graph, spec))
		return Vector2i(count, context.required.size())
	if step.get("power_progress", false):
		var links: Array[Dictionary] = StageLevels.answer_hint_links(context.answer).power
		var count: int = 0
		for row: Dictionary in links:
			var pair: Dictionary = power_endpoints(row, context.answer, context.graph)
			count += int(has_wire(context.graph, pair.a, pair.b))
		return Vector2i(count, links.size())
	return Vector2i.ZERO


static func parent_index(graph: ConnectionGraph, spec: Dictionary) -> int:
	return BeginnerBuilds._first(graph, StringName(spec.parent), spec.get("parent_ordinal", 0))


static func attached(graph: ConnectionGraph, spec: Dictionary) -> bool:
	var parent: int = parent_index(graph, spec)
	if parent < 0:
		return false
	for link: Dictionary in graph.links:
		if _attachment_matches(graph, spec, parent, link.a_part, link.a_port, link.b_part) or \
				_attachment_matches(graph, spec, parent, link.b_part, link.b_port, link.a_part):
			return true
	return false


static func _attachment_matches(graph: ConnectionGraph, spec: Dictionary, parent: int, part: int, port: StringName, child: int) -> bool:
	return parent == part and String(port) in spec.ports and graph.parts[child].part_def.id == StringName(spec.part) \
		and RunMode._port(graph.parts[parent].part_def, port).kind == Port.Kind.MECH


static func live_wire(spec: Dictionary, graph: ConnectionGraph, answer: ConnectionGraph) -> Dictionary:
	var pair: Dictionary = {}
	for side: String in ["a", "b"]:
		var endpoint: Array = spec[side]
		var answer_index: int = BeginnerBuilds._first(answer, StringName(endpoint[0]))
		pair[side] = {"part": StageLevels.live_index(answer, answer_index, graph), "port": StringName(endpoint[1]),
			"label": answer.parts[answer_index].part_def.display_name}
	return pair


static func power_endpoints(row: Dictionary, answer: ConnectionGraph, graph: ConnectionGraph) -> Dictionary:
	# The input is offered in the first menu and the provider in the second.
	var source: Dictionary = {"part": StageLevels.live_index(answer, row.source_part, graph), "port": row.source_port, "label": row.source}
	var target: Dictionary = {"part": StageLevels.live_index(answer, row.target_part, graph), "port": row.target_port, "label": row.target}
	return {"a": target, "b": source} if BeginnerBuilds._is_power(answer, row.source_part, row.source_port) and row.source_port != PowerNet.POWER_IN else {"a": source, "b": target}


static func next_power_wire(graph: ConnectionGraph, answer: ConnectionGraph) -> Dictionary:
	for row: Dictionary in StageLevels.answer_hint_links(answer).power:
		var pair: Dictionary = power_endpoints(row, answer, graph)
		if not has_wire(graph, pair.a, pair.b):
			return pair
	return {}


static func has_wire(graph: ConnectionGraph, a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty() or a.part < 0 or b.part < 0:
		return false
	for link: Dictionary in graph.links:
		if _end_matches(a, link.a_part, link.a_port) and _end_matches(b, link.b_part, link.b_port) or \
				_end_matches(b, link.a_part, link.a_port) and _end_matches(a, link.b_part, link.b_port):
			return true
	return false


static func remove_wire(graph: ConnectionGraph, spec: Dictionary) -> void:
	var pair: Dictionary = live_wire(spec, graph, graph)
	for index: int in range(graph.links.size() - 1, -1, -1):
		var link: Dictionary = graph.links[index]
		if _end_matches(pair.a, link.a_part, link.a_port) and _end_matches(pair.b, link.b_part, link.b_port) or \
				_end_matches(pair.b, link.a_part, link.a_port) and _end_matches(pair.a, link.b_part, link.b_port):
			graph.links.remove_at(index)


static func _end_matches(endpoint: Dictionary, part: int, port: StringName) -> bool:
	return endpoint.part == part and endpoint.port == port


static func arg_changed(arg: Dictionary, instructions: Array) -> bool:
	var value: Variant = arg_value(arg, instructions)
	return (value is int or value is float) and not is_equal_approx(float(value), float(arg.from))


static func arg_value(arg: Dictionary, instructions: Array) -> Variant:
	for item: Dictionary in instructions:
		if item.op == arg.op:
			return item.args.get(arg.name)
	return null


static func attachment_issue(step: Dictionary, graph: ConnectionGraph, required: Array, placement: Dictionary) -> String:
	if step.id == "light-on/wire-led":
		var led: int = BeginnerBuilds._first(graph, &"kit_led")
		for link: Dictionary in graph.links:
			if (link.a_part == led and link.a_port == &"signal_pin" and link.b_port != &"pin_0") or \
					(link.b_part == led and link.b_port == &"signal_pin" and link.a_port != &"pin_0"):
				return WRONG_PIN
	if step.has("assemble"):
		var id: String = String(step.targets[1]).get_slice(":", 1)
		if String(placement.get("definition_id", "")) == id and placement.get("reason", "") == "This spot is blocked. Try another hole.":
			for spec: Dictionary in required:
				if placement.target_part == parent_index(graph, spec) and String(placement.target_port) in spec.ports:
					return BLOCKED_POSE
		if step.has("starter_part_count"):
			var count: int = graph.parts.filter(func(part: Dictionary) -> bool: return String(part.part_def.id) == id).size()
			if count <= step.starter_part_count or required.all(func(spec: Dictionary) -> bool: return attached(graph, spec)):
				return "" # A supplied rail or stand is not a learner's mistaken placement.
		for link: Dictionary in graph.links:
			for flip: bool in [false, true]:
				var child: int = link.b_part if flip else link.a_part
				var parent: int = link.a_part if flip else link.b_part
				var parent_port: StringName = link.a_port if flip else link.b_port
				if graph.parts[child].part_def.id != StringName(id) or RunMode._port(graph.parts[parent].part_def, parent_port).kind != Port.Kind.MECH:
					continue
				if id == "kit_wheel_grouser_90" and graph.parts[parent].part_def.id == &"kit_wheel_bearing":
					continue
				if not required.any(func(spec: Dictionary) -> bool:
					return _attachment_matches(graph, spec, parent_index(graph, spec), parent, parent_port, child)):
					return WRONG_HOLE
		if id == "kit_wheel_grouser_90" and required.filter(func(spec: Dictionary) -> bool: return attached(graph, spec)).size() == 1:
			return ORBIT_ROVER
	return ""
