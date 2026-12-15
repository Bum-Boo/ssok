extends SceneTree

const STRAIGHT: String = GalleryMissions.DRIVE + "left.forward(18)\nright.forward(18)\nsleep(4300)\nstop()\n"
var _failures: int = 0
var _checks: int = 0
var _trace: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	StageProgress.path = "user://gallery-check-%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(StageProgress.path)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_trace = args.has("trace")
	var classic: Dictionary = StageLevels.stage_definition(StageLevels.find("light-on"))
	_check(StageProgress.mark_cleared("light-on", false) == OK and StageProgress.save_workspace("light-on", classic.scene, false) == OK, "store Classic record")
	var classic_before: Dictionary = StageProgress.load_workspace("light-on")
	_check(CampaignMissions.unlocked(StageLevels.find("2-7"), {}) and CampaignMissions.unlocked(StageLevels.find("2-11"), {}), "preserve prior independent entries")
	_check(not CampaignMissions.unlocked(StageLevels.find("2-6"), {}) and not CampaignMissions.unlocked(StageLevels.find("2-12"), {}), "new missions retain prerequisites")
	_check(CampaignMissions.unlocked(StageLevels.find("2-6"), {"2-5": true}) and CampaignMissions.unlocked(StageLevels.find("2-12"), {"2-11": true}), "verified prerequisites open new missions")
	for id: String in GalleryMissions.IDS:
		if not args.is_empty() and args[0] not in ["all", "trace", id]:
			continue
		await _play(id)
	_check(StageProgress.is_cleared("light-on") and StageProgress.load_workspace("light-on") == classic_before, "Classic workspace untouched")
	DirAccess.remove_absolute(StageProgress.path)
	print("Gallery checks: %d, failures: %d" % [_checks, _failures])
	quit(int(_failures > 0))


func _play(id: String) -> void:
	var level: Dictionary = StageLevels.find(id)
	var definition: Dictionary = StageLevels.stage_definition(level)
	_check(level.available and StageDefinition.valid(definition), id + " registered and valid")
	if definition.is_empty():
		return
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.session = {"mode": "stage", "level": level}
	root.add_child(main)
	await process_frame
	await process_frame
	_check(main.stages.evaluator.status == "idle" and not StageProgress.is_cleared(id), id + " entering never runs the starter")
	var starter: ConnectionGraph = ProjectStore.graph_from(definition.scene)
	var answer: ConnectionGraph = ProjectStore.graph_from(definition.author_solution)
	_check(starter.parts.size() < answer.parts.size() and starter.links.size() < answer.links.size(), id + " starter is missing hardware and wiring")
	_check(not GalleryMissions.build_ready(starter, answer) and GalleryMissions.build_ready(answer, answer), id + " coach reads real mechanical progress")
	for language: String in ["ko", "zh_CN", "ja"]:
		var catalog: Translation = load("res://assets/locales/" + language + ".po") as Translation
		for message: String in [level.title, level.goal, GalleryMissions.hint(id), GalleryMissions.code_hint(id)]:
			_check(not catalog.get_message(message).is_empty(), id + " " + language + " explicit " + message)
	var unsolicited: Dictionary = await _attempt(main)
	_check(unsolicited.status != "success" and not StageProgress.is_cleared(id), id + " starter does not clear")
	main._reset_attempt()
	var prepositioned: ConnectionGraph = ProjectStore.graph_from(definition.author_solution)
	for part: Dictionary in prepositioned.parts:
		part.transform.origin.x += 0.78
	main._load_preset(prepositioned, definition.author_solution.source, "")
	var wrong_start: Dictionary = await _attempt(main)
	_check(wrong_start.reason == "mission_start" and not StageProgress.is_cleared(id), id + " rejects starting at the far end")
	main._reset_attempt()
	var near: String = _near_miss(id, definition.author_solution.source)
	main._load_preset(answer, near, "")
	var failure: Dictionary = await _attempt(main, "near")
	_check(failure.status == "not_met" and not StageProgress.is_cleared(id), id + " observed near miss " + str(failure))
	if not failure.measurements.is_empty():
		var details: Dictionary = failure.measurements[0].get("details", {})
		match id:
			"2-5": _check(failure.reason == "gallery_off_ribbon" and details.get("max_deviation_m", 0.0) > 0.12, "straight drive leaves the physical corridor")
			"2-6": _check(failure.measurements[0].value == 1 and details.get("withdrawal_m", 1.0) < 0.036, "moon enters before the rover fails to withdraw")
			"2-10": _check(failure.wall_contact and details.get("contact", false), "premature raising makes real tunnel contact")
			"2-12": _check(failure.reason == "gallery_wrong_lane", "fixed branch reaches the wrong lane in the second layout")
	if id == "2-12":
		_check(main._mission_trial == 1 and main._mission_trials.size() == 1, "fixed left clears dark only and does not record completion")
	main._reset_attempt()
	_check(main.assembly.graph == answer and main.code_edit.text == near and main._mission_trial == 0, id + " retry keeps the build and code but resets the trials")
	main._load_preset(answer, definition.author_solution.source, "")
	var clear: Dictionary = await _attempt(main, "clear")
	_check(clear.status == "success" and StageProgress.is_cleared(id), id + " observed clear " + str(clear))
	if id == "2-12" and main._mission_trials.size() == 2:
		var a: Dictionary = main._mission_trials[0]
		var b: Dictionary = main._mission_trials[1]
		_check(a.workspace_key == b.workspace_key and a.measurements[0].details.start_reflectance < 512 and b.measurements[0].details.start_reflectance > 512,
			"both reflectances succeeded with identical graph and code")
	elif id == "2-12":
		_check(false, "both trials required")
	var saved: bool = main._save_stage_workspace()
	_check(saved and StageProgress.load_workspace(id).project.source == definition.author_solution.source, id + " preserves work under its stable key")
	main.queue_free()
	await process_frame


func _attempt(main: Node3D, kind: String = "starter") -> Dictionary:
	main._on_run_button_pressed()
	for tick: int in 880:
		await physics_frame
		var observation: Dictionary = main.stages.evaluator.result()
		if _trace and tick % 20 == 0 and kind != "starter" and observation.status == "running":
			var chassis: Vector3 = main.run_mode.part_global_transform(0).origin
			print("TRACE ", main.session.level.id, " ", kind, " trial=", main._mission_trial, " tick=", tick, " p=", chassis, " ", observation.measurements)
		if main.stage_hud.result.visible or not main.mode_button.button_pressed:
			break
		if observation.status == "idle" and not main.runtime.is_running():
			break
	return main.stages.evaluator.result()


static func _near_miss(id: String, source: String) -> String:
	match id:
		"2-5": return STRAIGHT
		"2-6": return GalleryMissions.MOON_FORWARD + "sleep(1800)\nstop()\nsleep(1000)\n"
		"2-10": return GalleryMissions.FOLD + "left.forward(25)\nright.forward(25)\nsleep(1350)\nantenna.write_relative(0)\nsleep(1500)\nstop()\n"
		"2-12": return GalleryMissions.TICKET + GalleryMissions.TICKET_BRANCH.replace("dark = ticket.is_dark()", "dark = True")
	return ""


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
	print(("PASS " if ok else "FAIL ") + message)
