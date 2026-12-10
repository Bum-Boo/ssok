class_name RobotLineup
extends RefCounted

const ROBOTS: Array[Dictionary] = RobotShowcase.ROBOTS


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
	return RobotShowcase.thumbnail(robot)
