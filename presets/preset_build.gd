class_name PresetBuild
extends RefCounted

const FLOOR_TOP: float = 0.05
const FLAT: Basis = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
const SIDE: Basis = Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)


static func add(graph: ConnectionGraph, id: String, origin: Vector3, basis: Basis = Basis.IDENTITY) -> int:
	var directory: String = "parts"
	if id.begins_with("kit_") or id.begins_with("shell_"):
		directory = "construction_kit/parts"
	elif id == "battery_holder_4aa":
		directory = "power/parts"
	var definition: PartDef = load("res://assets/%s/%s.tres" % [directory, id])
	graph.parts.append({"part_def": definition, "transform": Transform3D(basis, origin)})
	return graph.parts.size() - 1


static func attach(graph: ConnectionGraph, parent: int, parent_port: String, id: String, child_port: String, basis: Basis = Basis.IDENTITY) -> int:
	var child: int = add(graph, id, Vector3.ZERO, basis)
	var anchor: Vector3 = graph.parts[parent].transform * RunMode._port(graph.parts[parent].part_def, StringName(parent_port)).local_position
	var local: Vector3 = RunMode._port(graph.parts[child].part_def, StringName(child_port)).local_position
	graph.parts[child].transform.origin = anchor - basis * local
	link(graph, parent, parent_port, child, child_port)
	return child


static func link(graph: ConnectionGraph, a: int, a_port: String, b: int, b_port: String) -> void:
	graph.links.append({"a_part": a, "a_port": StringName(a_port), "b_part": b, "b_port": StringName(b_port)})


static func move_up(graph: ConnectionGraph, height: float) -> void:
	for part: Dictionary in graph.parts:
		part.transform.origin.y += height


static func drive_wiring(graph: ConnectionGraph, board: int, driver: int, left: int, right: int) -> void:
	for pin: int in [0, 8, 12, 16]:
		link(graph, board, "pin_%d" % pin, driver, "input_%d" % pin)
	link(graph, driver, "motor_1", left, "power")
	link(graph, driver, "motor_2", right, "power")


static func servo_wiring(graph: ConnectionGraph, board: int, servos: Array[int], first_pin: int = 2) -> void:
	for index: int in servos.size():
		link(graph, board, "pin_%d" % (first_pin + index), servos[index], "signal")


static func profile_board(graph: ConnectionGraph, deck: int, board_hole: String, battery_hole: String, basis: Basis = FLAT) -> int:
	var board: int = attach(graph, deck, board_hole, "kit_controller_16", "mount_0_back", basis)
	attach(graph, deck, battery_hole, "battery_holder_4aa", "kit_h0_back")
	return board
