class_name RobotTopology
extends RefCounted

## Logical rigid groups include bolted parts even when the solver keeps separate bodies.
## Hinge direction is from the rotating port's housing to its connected output.
var groups: Array[int] = []
var hinges: Array[Dictionary] = []
var connected_parts: Dictionary = {}


func _init(graph: ConnectionGraph) -> void:
	for part: int in graph.parts.size():
		groups.append(part)
	for link: Dictionary in graph.links:
		var a_def: PartDef = graph.parts[link.a_part].part_def
		var b_def: PartDef = graph.parts[link.b_part].part_def
		var a: Port = Wiring._find_port(a_def, link.a_port)
		var b: Port = Wiring._find_port(b_def, link.b_port)
		if a == null or b == null or a.kind != Port.Kind.MECH or b.kind != Port.Kind.MECH:
			continue
		connected_parts[link.a_part] = true
		connected_parts[link.b_part] = true
		if is_gear_shaft(a_def, a.id) or is_gear_shaft(b_def, b.id):
			continue
		if a.rotates != b.rotates:
			hinges.append({
				"owner": link.a_part if a.rotates else link.b_part,
				"output": link.b_part if a.rotates else link.a_part,
				"port": a if a.rotates else b,
				"owner_is_a": a.rotates,
			})
		elif not a.rotates and not b.rotates:
			var first: int = groups[link.a_part]
			var second: int = groups[link.b_part]
			if first != second:
				groups[maxi(first, second)] = mini(first, second)
				# Resolve representatives before the next union.
				for index: int in groups.size():
					groups[index] = groups[groups[index]]


static func is_gear_shaft(definition: PartDef, port: StringName) -> bool:
	return definition.gear_ratio > 0.0 and port in [&"input", &"output"]
