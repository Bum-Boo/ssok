extends SceneTree

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	StageProgress.path = "user://campaign-check-%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(StageProgress.path)
	var legacy: Dictionary = StageLevels.stage_definition(StageLevels.find("light-on"))
	_check(StageProgress.mark_cleared("light-on", true) == OK, "write classic progress")
	_check(StageProgress.save_workspace("light-on", legacy.scene, true) == OK, "write classic workspace")
	_check(not CampaignMissions.unlocked(StageLevels.find("1-2"), StageProgress.load_cleared()), "legacy clear does not unlock a different mission")
	var ids: Dictionary = {}
	for level: Dictionary in CampaignMissions.all():
		_check(not ids.has(level.id) and (not level.available or StageDefinition.valid(StageLevels.stage_definition(level))), level.id + " unique valid mission")
		ids[level.id] = true
	_check(ids.size() == 36, "12 mission IDs for each of three worlds")
	var targets: PackedStringArray = PackedStringArray(["1-1", "1-2", "1-3", "1-4"])
	if not OS.get_cmdline_user_args().is_empty():
		var selection: String = OS.get_cmdline_user_args()[0]
		targets = selection.split(",")
		if selection == "enabled":
			targets.clear()
			for level: Dictionary in CampaignMissions.all():
				if level.available:
					targets.append(level.id)
	for id: String in targets:
		var level: Dictionary = StageLevels.find(id)
		var stage: Dictionary = StageLevels.stage_definition(level)
		if stage.is_empty():
			_check(false, id + " not implemented")
			continue
		var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		main.session = {"mode": "stage", "level": level}
		root.add_child(main)
		await process_frame
		await process_frame
		_check(not StageProgress.is_cleared(id) and main.stages.evaluator.status == "idle", id + " loading does not run or clear")
		if id != "1-1":
			await _attempt(main)
			_check(not main.stages.evaluator.success, id + " starter does not clear")
			main._reset_attempt()
		if id == "1-4":
			for source: String in [
				"led = LED(pin0)\nled.on()\nsleep(100)\nled.off()\nsleep(700)\n",
				"led = LED(pin0)\nled.on()\nsleep(2000)\nled.off()\nsleep(700)\n",
				"led = LED(pin0)\nled.off()\nsleep(1300)\n",
			]:
				main._load_preset(ProjectStore.graph_from(stage.author_solution), source, "")
				await _attempt(main)
				_check(not main.stages.evaluator.success, id + " rejects too-short, too-long and never-lit pulses")
				main._reset_attempt()
			main._load_preset(ProjectStore.graph_from(stage.author_solution),
				"led = LED(pin0)\nled.on()\nsleep(450)\nsleep(450)\nled.off()\nsleep(550)\n", "")
			await _attempt(main)
			_check(main.stages.evaluator.success, "1-4 alternative timing with two waits clears by observation")
			main._reset_attempt()
		if id == "1-3":
			main._load_preset(ProjectStore.graph_from(stage.author_solution),
				RoverPreset.DRIVE_PREFIX + "sleep(1020)\nstop()\n", "")
			await _attempt(main)
			_check(not main.stages.evaluator.success, "1-3 powered short trip does not clear")
			main._reset_attempt()
		if id != "1-1":
			main._load_preset(ProjectStore.graph_from(stage.author_solution), stage.author_solution.source, "")
		await _attempt(main)
		_check(main.stages.evaluator.success and StageProgress.is_cleared(id), id + " measured clear " + str(main.stages.evaluator.result()))
		if not main.stages.evaluator.success:
			print("Details %s runtime=%s HUD=%s" % [id, main.runtime.last_failure, main.stage_hud._result_detail.text])
			for index: int in main.run_mode.bodies.size():
				var name: StringName = main.run_mode._graph.parts[index].part_def.id
				if name in [&"kit_gripper_base", &"kit_mount_dash", &"kit_line_sensor_low"]:
					print("part %s bounds=%s" % [name, StageEvaluator.part_bounds(main.run_mode, index)])
		if CampaignMissions.trial_count(level) > 1:
			_check(main._mission_trials.size() == CampaignMissions.trial_count(level), id + " all physical trials")
		_check(main._save_stage_workspace(), id + " saves workspace")
		_check(StageProgress.load_workspace(id).get("project", {}).get("source", "") == stage.author_solution.source, id + " reloads own source")
		var next: Dictionary = CampaignMissions.next_after(id)
		_check(next.is_empty() or CampaignMissions.unlocked(next, StageProgress.load_cleared()), id + " opens next mission")
		main.queue_free()
		await process_frame
	_check(StageProgress.cleared_with_solution("light-on") and StageProgress.load_workspace("light-on").used_solution, "classic progress and workspace survive")
	DirAccess.remove_absolute(StageProgress.path)
	print("Campaign checks: %d, failures: %d" % [_checks, _failures])
	quit(int(_failures > 0))


func _attempt(main: Node3D) -> void:
	main._on_run_button_pressed()
	for tick: int in 1080:
		await physics_frame
		if main.stages.evaluator.status == "success" and not main.stage_hud.result.visible:
			continue
		if main.stages.evaluator.status in ["success", "not_met", "indeterminate", "cancelled"] or not main.mode_button.button_pressed:
			break


func _check(condition: bool, report: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
	print(("PASS " if condition else "FAIL ") + report)
