class_name BeginnerBuilds
extends RefCounted

## Graph helpers for the beginner course (design 2026-11-11, sections 6 and 7 E3).
## Practice starts use an answer graph with the exercise parts and power cables removed.

const BATTERY: String = "res://assets/power/parts/battery_holder_4aa.tres"
const LED_CODE: String = "led = LED(pin0)\nled.on()\nsleep(3000)\n"


## Stacks a battery holder on the free top holes of the board, or of the motor driver
## when `on_driver` (keeps the weight over the wheels of the compact car). Mechanical only.
static func with_battery(graph: ConnectionGraph, on_driver: bool = false) -> ConnectionGraph:
	var board: int = _first(graph, &"motor_driver") if on_driver else -1
	if board < 0:
		board = PowerNet.board_part(graph)
	if board < 0:
		return graph
	var holder: PartDef = load(BATTERY)
	var basis: Basis = graph.parts[board].transform.basis
	graph.parts.append({"part_def": holder, "transform": Transform3D(basis, Vector3.ZERO)})
	var battery: int = graph.parts.size() - 1
	var anchor: Vector3 = graph.parts[board].transform * RunMode._port(graph.parts[board].part_def, &"kit_h0_front").local_position
	graph.parts[battery].transform.origin = anchor - basis * RunMode._port(holder, &"kit_h0_back").local_position
	PresetBuild.link(graph, board, "kit_h0_front", battery, "kit_h0_back")
	return graph


## Adds power cables: battery to driver (or board), driver to board, board to the rest.
static func wire_power(graph: ConnectionGraph) -> ConnectionGraph:
	var battery: int = _first(graph, &"battery_holder_4aa")
	var board: int = PowerNet.board_part(graph)
	if battery < 0:
		return graph
	var feed: int = battery
	var feed_port: String = "power_out"
	for driver_id: StringName in [&"motor_driver", &"tb6612_driver"]:
		var driver: int = _first(graph, driver_id)
		if driver >= 0:
			PresetBuild.link(graph, feed, feed_port, driver, "power_in")
			feed = driver
			feed_port = "power_out"
			break
	if board < 0:
		return graph
	PresetBuild.link(graph, feed, feed_port, board, "power_in")
	var output: int = 1
	for part: int in graph.parts.size():
		var definition: PartDef = graph.parts[part].part_def
		if part == board or not definition.needs_power or definition.id in [&"motor_driver", &"tb6612_driver"]:
			continue
		if RunMode._port(definition, PowerNet.POWER_IN) == null or RunMode._port(graph.parts[board].part_def, StringName("power_out_%d" % output)) == null:
			continue
		PresetBuild.link(graph, board, "power_out_%d" % output, part, "power_in")
		output += 1
	return graph


## Removes every power cable, keeping mechanical and signal links.
static func strip_power(graph: ConnectionGraph) -> ConnectionGraph:
	graph.links = graph.links.filter(func(link: Dictionary) -> bool:
		return not (_is_power(graph, link.a_part, link.a_port) or _is_power(graph, link.b_part, link.b_port)))
	return graph


## Removes parts by id and renumbers the remaining links.
static func without(graph: ConnectionGraph, ids: Array[StringName]) -> ConnectionGraph:
	var indices: Array[int] = []
	for index: int in graph.parts.size():
		if graph.parts[index].part_def.id in ids:
			indices.append(index)
	_remove_indices(graph, indices)
	return graph


## Remove each exercise part and any descendants that have no other mechanical support.
static func detach(graph: ConnectionGraph, specs: Array) -> ConnectionGraph:
	var neighbors: Array[Array] = []
	for index: int in graph.parts.size():
		neighbors.append([])
	for link: Dictionary in graph.links:
		if RunMode._port(graph.parts[link.a_part].part_def, link.a_port).kind == Port.Kind.MECH:
			neighbors[link.a_part].append(link.b_part)
			neighbors[link.b_part].append(link.a_part)
	var removed: Array[int] = []
	for spec: Dictionary in specs:
		var parent: int = _first(graph, StringName(spec.parent), spec.get("parent_ordinal", 0))
		if parent < 0:
			continue
		for link: Dictionary in graph.links:
			var child: int = -1
			if link.a_part == parent and link.a_port == spec.ports[0]:
				child = link.b_part
			elif link.b_part == parent and link.b_port == spec.ports[0]:
				child = link.a_part
			if child < 0 or graph.parts[child].part_def.id != StringName(spec.part):
				continue
			var supported: Array[int] = _reachable(neighbors, parent, child)
			for index: int in _reachable(neighbors, child, parent):
				if index not in supported and index not in removed:
					removed.append(index)
			break
	_remove_indices(graph, removed)
	return graph


static func _reachable(neighbors: Array[Array], start: int, blocked: int) -> Array[int]:
	var seen: Array[int] = [start]
	var cursor: int = 0
	while cursor < seen.size():
		for next: int in neighbors[seen[cursor]]:
			if next != blocked and next not in seen:
				seen.append(next)
		cursor += 1
	return seen


static func _remove_indices(graph: ConnectionGraph, indices: Array[int]) -> void:
	indices.sort()
	indices.reverse()
	for index: int in indices:
		graph.parts.remove_at(index)
		graph.links = graph.links.filter(func(link: Dictionary) -> bool: return link.a_part != index and link.b_part != index)
		for link: Dictionary in graph.links:
			if link.a_part > index:
				link.a_part -= 1
			if link.b_part > index:
				link.b_part -= 1


static func _is_power(graph: ConnectionGraph, part: int, port_id: StringName) -> bool:
	var port: Port = RunMode._port(graph.parts[part].part_def, port_id)
	return port != null and port.kind == Port.Kind.ELEC and (port.id == PowerNet.POWER_IN or port.tag == PowerNet.SOURCE_TAG)


static func _first(graph: ConnectionGraph, id: StringName, ordinal: int = 0) -> int:
	for part: int in graph.parts.size():
		if graph.parts[part].part_def.id == id:
			if ordinal == 0:
				return part
			ordinal -= 1
	return -1
