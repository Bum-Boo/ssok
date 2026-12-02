class_name LegacyProjectFixture
extends RefCounted

const ROOT: String = "res://tests/fixtures/legacy_projects/"
const CAR_BRAKE: String = "left = Motor(pin0)\nright = Motor(pin12)\nsonar = Sonar(pin1, pin2)\nwhile sonar.distance_cm() > 10:\n    left.motor_on(\"forward\", 25)\n    right.motor_on(\"forward\", 25)\n    sleep(20)\nstop()\n"


static func record(id: String) -> Dictionary:
	return ProjectStore.parse(FileAccess.get_file_as_string(ROOT + id + ".json"))


static func arm() -> ConnectionGraph:
	return ProjectStore.graph_from(record("arm"))


static func microbit_arm() -> ConnectionGraph:
	var graph: ConnectionGraph = arm()
	graph.parts[3].part_def = load("res://assets/parts/microbit.tres")
	graph.links[-1].b_port = &"pin_0"
	return graph


static func arm_code() -> String:
	return record("arm").source


static func microbit_code() -> String:
	return arm_code().replace("Servo(9)", "Servo(pin0)").replace("sleep(1)", "sleep(1000)")


static func car(wall_x: float = 0.0) -> ConnectionGraph:
	var graph: ConnectionGraph = ProjectStore.graph_from(record("car"))
	if wall_x > 0.0:
		PresetBuild.add(graph, "stage_wall", Vector3(wall_x, 0.15, 0))
	return graph


static func car_code() -> String:
	return record("car").source


static func place(graph: ConnectionGraph, a: int, a_port: String, b: int, b_port: String, basis: Basis = Basis.IDENTITY) -> void:
	var pa: Port = RunMode._port(graph.parts[a].part_def, a_port)
	var pb: Port = RunMode._port(graph.parts[b].part_def, b_port)
	var anchor: Vector3 = graph.parts[a].transform * pa.local_position
	graph.parts[b].transform = Transform3D(basis, anchor - basis * pb.local_position)
	PresetBuild.link(graph, a, a_port, b, b_port)
