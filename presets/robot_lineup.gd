class_name RobotLineup
extends RefCounted

const ROBOTS: Array[Dictionary] = [
	{"id": "arm", "title": "SSOK Arm", "description": "A desktop arm with a turntable, articulated links and a powered gripper."},
	{"id": "rover", "title": "SSOK Rover", "description": "An exploration rover with grouser wheels, an ultrasonic mast and an LED headlight."},
	{"id": "pup", "title": "SSOK Pup", "description": "An eight-servo robot dog that crawls on four rubber feet."},
	{"id": "claw-crane", "title": "SSOK Claw Crane", "description": "A rotating crane with a counterweighted boom that moves a ball into a cup."},
	{"id": "dash", "title": "SSOK Dash", "description": "A three-wheel racer that steers using two line sensors."},
]


static func build(id: String) -> Dictionary:
	match id:
		"arm": return {"graph": ArmPreset.build(), "code": ArmPreset.ANSWER_CODE}
		"rover": return {"graph": RoverPreset.build(), "code": RoverPreset.ANSWER_CODE}
		"pup":
			var graph: ConnectionGraph = PupPreset.build()
			return {"graph": graph, "code": PupPreset.answer_code(graph)}
		"claw-crane": return {"graph": ClawCranePreset.build(), "code": ClawCranePreset.ANSWER_CODE}
		"dash": return {"graph": DashPreset.build(), "code": DashPreset.ANSWER_CODE}
	return {}


static func project(robot: Dictionary) -> Dictionary:
	var preset: Dictionary = build(robot.id)
	return ProjectStore.document(robot.title, preset.graph, preset.code)


static func thumbnail(robot: Dictionary) -> Texture2D:
	return load("res://assets/featured_robots/" + robot.id + ".png")
