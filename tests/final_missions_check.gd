extends SceneTree

const IDS: Array[String] = ["3-9", "3-11", "3-12"]
var failures: int = 0
var checks: int = 0
var trace: bool = false
var diagnose_docking: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	trace = "--trace" in args
	diagnose_docking = "--diagnose-docking" in args
	StageProgress.path = "user://final-missions-%d.json" % OS.get_process_id()
	var ids: Array[String] = IDS.duplicate()
	if not args.is_empty() and args[0] in IDS:
		ids.assign([args[0]])
	for id: String in ids:
		var level: Dictionary = StageLevels.find(id)
		var def: Dictionary = StageLevels.stage_definition(level)
		_check(level.available and StageDefinition.valid(def), id + " available, valid contract")
		if def.is_empty():
			continue
		var mount_issues: Array[String] = _mount_clearances(def)
		_check(mount_issues.is_empty(), id + " added parts fit the editor preview: " + str(mount_issues))
		if "--fit" in args:
			continue
		var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		main.session = {"mode": "stage", "level": level}
		root.add_child(main)
		await process_frame
		await process_frame
		_check(main.stages.evaluator.status == "idle" and not StageProgress.is_cleared(id), id + " loading does not clear")
		_check(def.scene.graph.parts.size() < def.author_solution.graph.parts.size(), id + " supplies a build exercise")
		await _attempt(main)
		_check(not main.stages.evaluator.success and not StageProgress.is_cleared(id), id + " starter run does not clear")
		main._reset_attempt()
		var source: String = def.author_solution.source
		if not trace:
			if id == "3-9":
				main._load_preset(ProjectStore.graph_from(def.author_solution), FinalMissionBuilds.DRIVE +
					"left.forward(20)\nright.forward(20)\nsleep(4500)\nstop()\n", "")
				await _attempt(main)
				_check(main._mission_trials.is_empty() and not main.stages.evaluator.success, id + " straight driving cannot recover the shifted lead")
				main._reset_attempt()
				await _rebuild_sensors(main, ProjectStore.graph_from(def.author_solution))
			if id == "3-12":
				main._load_preset(ProjectStore.graph_from(def.author_solution), source.replace("dark = eye.is_dark()", "dark = True"), "")
				await _attempt(main)
				_check(main._mission_trial == 1 and main._mission_trials.size() == 1 and not StageProgress.is_cleared(id),
					id + " hardcoded branch clears first trial only and cannot save a clear")
				main._reset_attempt()
			main._load_preset(ProjectStore.graph_from(def.author_solution), near_miss(id, source), "")
			await _attempt(main)
			_check(main.stages.evaluator.status == "not_met" and not StageProgress.is_cleared(id), id + " near miss not cleared")
			var near: Dictionary = main.stages.evaluator.result()
			match id:
				"3-9": _check(near.events.size() == 3, id + " near miss recovers the line but stops short")
				"3-11": _check(near.wall_contact and near.reason == "relay_contact", id + " near miss hits the actual lintel")
				"3-12": _check(near.events.size() == 4 and near.observed.inside and near.observed.clearance < 0.12,
					id + " near miss seats the sample and releases the plunger but blocks the unloading zone")
			print("NEAR ", id, " ", JSON.stringify(main.stages.evaluator.result()))
			main._reset_attempt()
			_check(main._mission_trial == 0 and main._mission_trials.is_empty(), id + " retry resets attempts")
		main._load_preset(ProjectStore.graph_from(def.author_solution), source, "")
		await _attempt(main, trace)
		var success: bool = main.stages.evaluator.success and StageProgress.is_cleared(id)
		_check(success and main._mission_trials.size() == 2, id + " clears both layouts")
		var next: Dictionary = CampaignMissions.next_after(id)
		_check(next.is_empty() or CampaignMissions.unlocked(next, StageProgress.load_cleared()), id + " stage progress uses the existing unlock path")
		print("FINAL ", id, " ", JSON.stringify(main._mission_trials if success else [main.stages.evaluator.result()]))
		if not success:
			print("DETAIL ", main.runtime.last_failure, " ", main.stage_hud._result_detail.text)
		_check(main._save_stage_workspace() and StageProgress.load_workspace(id).project.source == source,
			id + " saves edited source under its own ID")
		main.queue_free()
		await process_frame
	DirAccess.remove_absolute(StageProgress.path)
	print("Final mission checks: %d, failures: %d" % [checks, failures])
	quit(int(failures > 0))


static func near_miss(id: String, source: String) -> String:
	match id:
		"3-9": return source.replace("range(290)", "range(93)")
		"3-11": return source.replace("antenna.write_relative(0)", "antenna.write_relative(90)")
		"3-12": return source.replace("sleep(2400)", "sleep(120)")
	return ""


func _rebuild_sensors(main: Node3D, solution: ConnectionGraph) -> void:
	var assembly: AssemblyMode = main.assembly
	assembly.load_graph(ProjectStore.graph_from(StageLevels.stage_definition(main.session.level).scene))
	var placed: int = assembly.graph.parts.size()
	var board: int = PowerNet.board_part(assembly.graph)
	for side: int in 2:
		var ref: Dictionary = solution.parts[BeginnerBuilds._first(solution, &"kit_line_sensor_low", side)]
		var sensor: PartNode = assembly.spawn_part(ref.part_def, ref.transform)
		var hole: StringName = &"left_sensor_front" if side == 0 else &"right_sensor_front"
		_check(assembly.snap(sensor, &"mount_1_back", assembly._part_nodes[0], hole), "3-9 snaps each sensor to a separate chassis hole")
		_check(assembly.connect_wire(board, StringName("pin_%d" % (side + 1)), placed + side, &"signal_pin")
			and assembly.connect_wire(board, StringName("power_out_%d" % (side + 1)), placed + side, &"power_in"),
			"3-9 wires both signal and power through the editor")
	main.code_edit.text = StageLevels.stage_definition(main.session.level).author_solution.source
	await _attempt(main)
	_check(main._mission_trials.size() == 2 and main.stages.evaluator.success, "3-9 editor-built assembly succeeds")
	# Isolate this real-build proof from the following retry cases.
	main._reset_attempt()
	DirAccess.remove_absolute(StageProgress.path)


func _mount_clearances(definition: Dictionary) -> Array[String]:
	var solution: ConnectionGraph = ProjectStore.graph_from(definition.author_solution)
	var starter: ConnectionGraph = ProjectStore.graph_from(definition.scene)
	var already: Array[int] = []
	var issues: Array[String] = []
	for index: int in solution.parts.size():
		var part: Dictionary = solution.parts[index]
		if starter.parts.any(func(other: Dictionary) -> bool:
			return other.part_def.id == part.part_def.id and other.transform.is_equal_approx(part.transform)):
			already.append(index)
	for index: int in solution.parts.size():
		if index in already:
			continue
		var part: Dictionary = solution.parts[index]
		var mounted: Dictionary = {}
		for link: Dictionary in solution.links:
			if link.b_part != index or link.a_part not in already:
				continue
			var own: Port = RunMode._port(part.part_def, link.b_port)
			if own.kind != Port.Kind.MECH:
				continue
			var neighbor: Dictionary = solution.parts[link.a_part]
			var socket: Port = RunMode._port(neighbor.part_def, link.a_port)
			var aligned: Transform3D = AssemblyMode.align_port_transform(part.transform, own,
				neighbor.transform * socket.local_position, neighbor.transform.basis * socket.local_normal)
			if not aligned.is_equal_approx(part.transform):
				issues.append("%s port alignment" % part.part_def.id)
			mounted[link.a_part] = socket
		if mounted.is_empty():
			issues.append("%s missing mount" % part.part_def.id)
		for previous: int in already:
			var neighbor: Dictionary = solution.parts[previous]
			var socket: Port = mounted.get(previous)
			for box: AABB in AssemblyMode._definition_boxes(part.part_def):
				var size: Vector3 = (box.size - Vector3.ONE * 0.004).max(Vector3.ONE * 0.000001)
				var inset := AABB(box.get_center() - size * 0.5, size)
				for obstacle: AABB in AssemblyMode._definition_boxes(neighbor.part_def):
					if socket != null and socket.snap_mount_face:
						obstacle = AssemblyMode._behind_mounting_face(obstacle, socket)
					if obstacle.has_volume() and AssemblyMode._boxes_overlap(part.transform, inset, neighbor.transform, obstacle):
						issues.append("%s overlaps %s" % [part.part_def.id, neighbor.part_def.id])
		already.append(index)
	return issues


func _attempt(main: Node3D, diagnostics: bool = false) -> void:
	main._on_run_button_pressed()
	for tick: int in 1800:
		await physics_frame
		var evaluator: StageEvaluator = main.stages.evaluator
		if diagnostics and tick % 20 == 0:
			print("TRACE ", main.session.level.id, " ", main._mission_trial, " ", tick, " ",
				evaluator.mission.final_mission.phase, " ", JSON.stringify(evaluator.mission.final_mission.telemetry))
		if diagnose_docking and main.session.level.id == "3-12" and evaluator.mission.final_mission.phase >= 3 \
				and main.run_mode.is_built() and tick % 30 == 0:
			var drive: Array = []
			for motor: DriveMotor in main.run_mode.motors.values():
				drive.append([motor.duty, motor.measured_rad_s, motor.supply_ok])
			var contacts: Dictionary = {}
			for part: int in main.run_mode.bodies.size():
				var body: RigidBody3D = main.run_mode.bodies[part]
				for other: Node3D in body.get_colliding_bodies():
					if other is StaticBody3D:
						contacts[main.run_mode._graph.parts[part].part_def.id] = [body.name, other.name]
			print("DOCK ", main._mission_trial, " ", tick, " ", evaluator.mission.final_mission.phase, " ", drive,
				" ", contacts, " ", JSON.stringify(evaluator.mission.final_mission.telemetry))
		if evaluator.status == "success" and not main.stage_hud.result.visible:
			continue
		if tick > 2 and evaluator.status == "idle" and not main.runtime.is_running():
			break
		if evaluator.status in ["success", "not_met", "indeterminate", "cancelled"] or not main.mode_button.button_pressed:
			break


func _check(value: bool, label: String) -> void:
	checks += 1
	failures += int(not value)
	print(("PASS " if value else "FAIL ") + label)
