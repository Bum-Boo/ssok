class_name StageCatalog
extends RefCounted


static func builtins() -> Array[Dictionary]:
	var stages: Array[Dictionary] = [
		StageDefinition.create("raise-flag", "Raise the gripper", ArmPreset.beginner(), ArmPreset.BEGINNER_CODE,
			[StageDefinition.rule("max_height", "kit_gripper_base", 0.155, 100.0, 1.0)]),
		StageDefinition.create("finish-line", "Cross the finish line", RoverPreset.build(), RoverPreset.ANSWER_CODE,
			[StageDefinition.rule("min_x", "*", 0.5, 100.0)]),
		StageDefinition.create("wall-brake", "Brake before the wall", RoverPreset.build(0.8), RoverPreset.BRAKE_CODE,
			[StageDefinition.rule("wall_distance", "*", 0.05, 0.10, 0.3), StageDefinition.rule("robot_speed", "*", 0.0, 0.015, 0.3), StageDefinition.rule("wall_contact", "*", 0, 0)]),
		StageDefinition.create("first-robot", "My first robot", RoverPreset.build(), RoverPreset.ANSWER_CODE,
			[StageDefinition.rule("min_x", "*", 0.5, 100.0)]),
		StageDefinition.create("light-on", "Light the Rover's eye", RoverPreset.light_board(), BeginnerBuilds.LED_CODE,
			[StageDefinition.rule("led_lit", "*", 0.5, 1.0, 1.0)]),
	]
	return stages
