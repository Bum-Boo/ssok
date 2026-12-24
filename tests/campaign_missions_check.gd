extends SceneTree

var _failures: int = 0
var _checks: int = 0
var _trace: bool = false
const NEAR_PATH: String = "res://tests/fixtures/campaign_calibration_near.json"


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
	var near_cases: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NEAR_PATH))
	var targets: PackedStringArray = PackedStringArray(["1-1", "1-2", "1-3", "1-4"])
	if not OS.get_cmdline_user_args().is_empty():
		_trace = "trace" in OS.get_cmdline_user_args()
		var selection: String = OS.get_cmdline_user_args()[0]
		targets = selection.split(",")
		if selection in ["enabled", "all"]:
			targets.clear()
			for level: Dictionary in CampaignMissions.all():
				if selection == "all":
					_check(level.available, level.id + " available in the full candidate")
				if level.available:
					targets.append(level.id)
		elif selection == "routes":
			targets.clear()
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
		if near_cases.has(id):
			var near_source: String = stage.author_solution.source
			for patch: Array in near_cases[id]:
				_check(near_source.contains(patch[0]), id + " near-case changes an existing command")
				near_source = near_source.replace(patch[0], patch[1])
			main._load_preset(ProjectStore.graph_from(stage.author_solution), near_source, "")
			await _attempt(main)
			var rejected: Dictionary = main.stages.evaluator.result()
			_check(rejected.status == "not_met" and not rejected.measurements.is_empty()
				and rejected.reason != "program_error" and not StageProgress.is_cleared(id),
				id + " physical near-miss rejected " + str(rejected))
			main._reset_attempt()
		if id == "3-1":
			var wrong_ratio: ConnectionGraph = ProjectStore.graph_from(stage.author_solution)
			var reducer: int = BeginnerBuilds._first(wrong_ratio, &"kit_gear_3")
			wrong_ratio.parts[reducer].part_def = MotionSnapshot._catalog()["kit_gear_2"]
			main._load_preset(wrong_ratio, stage.author_solution.source, "")
			await _attempt(main)
			var wrong_result: Dictionary = main.stages.evaluator.result()
			var observed_ratio: float = 0.0
			for sample: Dictionary in wrong_result.measurements:
				observed_ratio = float(sample.value) if sample.metric == "gear_ratio" else observed_ratio
			_check(wrong_result.status == "not_met" and not StageProgress.is_cleared(id),
				"3-1 running the 1:2 reducer cannot clear the 1:3 target (%s)" % observed_ratio)
			main._reset_attempt()
		if id != "1-1":
			main._load_preset(ProjectStore.graph_from(stage.author_solution), stage.author_solution.source, "")
		if _trace:
			print("TRACE START %s %s" % [id, main.stages.evaluator.mission.field])
		await _attempt(main)
		_check(main.stages.evaluator.success and StageProgress.is_cleared(id), id + " measured clear " + str(main.stages.evaluator.result()))
		if id == "2-4" and main.stages.evaluator.success:
			_check_ramp_connections(main, stage)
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
	_check_campaign_route()
	if "write-progress" in OS.get_cmdline_user_args():
		var output: FileAccess = FileAccess.open("res://build/campaign-verified-progress.json", FileAccess.WRITE)
		output.store_string(FileAccess.get_file_as_string(StageProgress.path))
	DirAccess.remove_absolute(StageProgress.path)
	print("Campaign checks: %d, failures: %d" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_ramp_connections(main: Node3D, stage: Dictionary) -> void:
	var judge: StageEvaluator = main.stages.evaluator
	var parked: RunMode = main.run_mode
	_check(judge.mission.observe("platform_wheels", parked, judge).get("value") == 1.0,
		"2-4 all four connected wheels are on the deck after the real run")
	var loose_graph: ConnectionGraph = ProjectStore.graph_from(stage.author_solution)
	var loose_wheel: int = BeginnerBuilds._first(loose_graph, &"kit_wheel_grouser_90")
	_check(loose_wheel >= 0, "2-4 detached-wheel control uses a reference wheel")
	if loose_wheel < 0:
		return
	for index: int in loose_graph.parts.size():
		loose_graph.parts[index].transform = parked.part_global_transform(index)
	loose_graph.links = loose_graph.links.filter(func(link: Dictionary) -> bool:
		return link.a_part != loose_wheel and link.b_part != loose_wheel)
	var loose_mode := RunMode.new()
	root.add_child(loose_mode)
	loose_mode.build(loose_graph)
	# Read the same actual parked poses before another physics tick moves the detached wheel.
	_check(judge.mission.observe("platform_wheels", loose_mode, judge).get("value") == 0.0,
		"2-4 identical parked poses fail with a disconnected wheel")
	loose_mode.free()


func _check_campaign_route() -> void:
	var previous_path: String = StageProgress.path
	StageProgress.path = previous_path + ".route"
	var enabled: int = 0
	var entered: Dictionary = {}
	for level: Dictionary in CampaignMissions.all():
		if not level.available:
			_check(not CampaignMissions.unlocked(level, StageProgress.load_cleared()), level.id + " disabled ID cannot open")
			continue
		enabled += 1
		var previous: Dictionary = CampaignMissions.find("%s-%d" % [level.id.get_slice("-", 0), int(level.id.get_slice("-", 1)) - 1])
		var entry: bool = not previous.get("available", false) or level.id in ["2-7", "2-11"]
		_check(CampaignMissions.unlocked(level, {}) == entry, level.id + " clean profile follows prerequisite")
		_check(CampaignMissions.unlocked(level, StageProgress.load_cleared()), level.id + " opens in course order")
		var stage: Dictionary = StageLevels.stage_definition(level)
		var project: Dictionary = stage.scene
		var serialized: Variant = JSON.parse_string(JSON.stringify(project))
		_check(StageProgress.save_workspace(level.id, project, false) == OK and StageProgress.load_workspace(level.id).project == serialized,
			level.id + " independent workspace round-trip")
		entered[level.id] = true
		_check(StageProgress.mark_cleared(level.id) == OK, level.id + " test clear persists")
	_check(StageProgress.load_opened() == entered, "%d workspace keys remain accessible" % enabled)
	_check(CampaignMissions.unlocked(StageLevels.find("1-2"), {}, StageProgress.load_opened()), "older saved mission stays accessible without a new prerequisite")
	DirAccess.remove_absolute(StageProgress.path)
	StageProgress.path = previous_path


func _attempt(main: Node3D) -> void:
	main._on_run_button_pressed()
	for tick: int in 1080:
		await physics_frame
		if _trace and tick % 15 == 0 and main.run_mode.is_built():
			_sample(main)
		if main.stages.evaluator.status == "success" and not main.stage_hud.result.visible:
			continue
		if main.stages.evaluator.status in ["success", "not_met", "indeterminate", "cancelled"] or not main.mode_button.button_pressed:
			break


func _sample(main: Node3D) -> void:
	var mode: RunMode = main.run_mode
	var judge: StageEvaluator = main.stages.evaluator
	var parts: Dictionary = {}
	var keys: Array[StringName] = [&"kit_mount_dash", &"kit_mount_rover", &"kit_contact_button", &"kit_line_sensor_low",
		&"kit_env_ball", &"kit_env_cup", &"kit_gripper_base", &"hc_sr04"]
	for key: StringName in keys:
		var index: int = BeginnerBuilds._first(mode._graph, key)
		if index >= 0:
			var pose: Transform3D = mode.part_global_transform(index)
			parts[String(key)] = [pose.origin, mode.bodies[index].linear_velocity.length()]
			if key == &"kit_contact_button":
				parts["button"] = mode.buttons[index].is_pressed()
			if key == &"hc_sr04":
				var sonar: SonarSensor = mode.sonar_for_part(index)
				parts["sonar"] = sonar.last_distance_cm if sonar != null else -1.0
	for index: int in mode.gears:
		var gear: GearConstraint = mode.gears[index]
		parts["gear"] = [gear.input.angular_velocity, gear.output.angular_velocity]
	if not mode.buttons.is_empty():
		parts["led"] = judge.measurement("led_lit", -1, mode).get("value")
	if not judge.environment_walls.is_empty():
		parts["gap"] = judge.measurement("wall_distance", -1, mode).get("value")
	if judge.mission.field.has("sample_rig"):
		var rig: RunMode = mode.get_node_or_null(NodePath(judge.mission.field.sample_rig)) as RunMode
		if rig != null and rig.is_built():
			parts["bench_ball"] = rig.bodies[0].global_position
			parts["bench_cup"] = rig.cup_object_count()
			parts["jaw_holding"] = mode._grippers.any(func(gripper: ContactGripper) -> bool: return gripper.is_holding())
	print("TRACE %s #%d %.3f %s %s power=%s %s phase=%d/%0.2f" % [main.session.level.id, main._mission_trial, judge.elapsed,
		main.runtime.state, main.runtime.last_failure, mode.power_problems(), parts, judge.mission._step, judge.mission._step_hold])


func _check(condition: bool, report: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
	print(("PASS " if condition else "FAIL ") + report)
