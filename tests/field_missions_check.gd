extends SceneTree

## Public campaign APIs, the real Main run path, and intentionally wrong learner builds.
const CASES: Dictionary = {
	"3-4": ["misses < 4", "misses < 1", "field_pier_gap"],
	"3-5": ["d > 24", "d > 18", "field_vent_boundary"],
	"3-6": ["sleep(1900)", "sleep(1550)", "program_finished"],
	"3-7": ["needle.write_relative(-35)", "needle.write_relative(35)", "field_pointer_wrong"],
}
var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if "locale-preview" in OS.get_cmdline_user_args():
		await _capture_locales()
		return
	var placement_only: bool = "placement" in OS.get_cmdline_user_args()
	StageProgress.path = "user://field-check-%d.json" % OS.get_process_id()
	DirAccess.remove_absolute(StageProgress.path)
	_check(StageProgress.mark_cleared("3-3", false) == OK, "set up prior campaign progress")
	for id: String in FieldMissionRecipes.IDS:
		var level: Dictionary = StageLevels.find(id)
		var stage: Dictionary = StageLevels.stage_definition(level)
		_check(level.available and (placement_only or CampaignMissions.unlocked(level, StageProgress.load_cleared())), id + " available from preceding clear")
		_check(StageDefinition.valid(stage) and stage.scene.source != stage.author_solution.source, id + " valid, different starter and answer")
		var starter: ConnectionGraph = ProjectStore.graph_from(stage.scene)
		var answer: ConnectionGraph = ProjectStore.graph_from(stage.author_solution)
		_check(starter.parts.size() < answer.parts.size() and starter.links.size() < answer.links.size(), id + " has real building and wiring work")
		var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
		main.session = {"mode": "stage", "level": level}
		root.add_child(main)
		await process_frame
		await physics_frame
		_check(main.stages.evaluator.status == "idle" and not StageProgress.is_cleared(id), id + " does not clear on entry")
		var guide: Dictionary = CampaignMissions.guide(level)[0]
		_check(StageTutorials.attachment_issue(guide, main.assembly.graph, level.assemble, {}).is_empty(),
			id + " supplied attachments do not show a wrong-hole warning")
		_check(_assemble(main, level, answer), id + " exercise can snap through real editor placement")
		for spec: Dictionary in FieldMissionRecipes.wires(id):
			var pair: Dictionary = StageTutorials.live_wire(spec, main.assembly.graph, answer)
			var a: Dictionary = pair.get("a", {})
			var b: Dictionary = pair.get("b", {})
			_check(not a.is_empty() and not b.is_empty() and a.part >= 0 and b.part >= 0
				and main.assembly.connect_wire(a.part, a.port, b.part, b.port),
				id + " actual editor wire " + str(spec.a[1]))
		if placement_only:
			main.queue_free()
			await process_frame
			continue
		var learner_build: Dictionary = MotionSnapshot.encode(main.assembly.graph)
		_check(not learner_build.is_empty(), id + " editor-authored build round-trips")
		var source: String = stage.author_solution.source
		var shifted: ConnectionGraph = ProjectStore.graph_from(stage.author_solution)
		for part: Dictionary in shifted.parts:
			part.transform.origin.x += 0.4
		main._load_preset(shifted, source, "")
		await _attempt(main)
		_check(main.stages.evaluator.reason == "mission_start", id + " rejects moving the build to the finish before Run")
		main._reset_attempt()
		var near: Array = CASES[id]
		main._load_preset(answer, source.replace(near[0], near[1]), "")
		await _attempt(main)
		var failed: Dictionary = main.stages.evaluator.result()
		_check(failed.status == "not_met" and failed.reason == near[2] and not StageProgress.is_cleared(id),
			id + " rejects close miss " + JSON.stringify(failed))
		if id == "3-7":
			_check(main._mission_trials.size() == 1 and main._mission_trial == 1, id + " passes dark and fails white without recording a clear")
		main._reset_attempt()
		if id == "3-6":
			var no_lip: ConnectionGraph = ProjectStore.graph_from(stage.author_solution)
			BeginnerBuilds.detach(no_lip, [{"part": "kit_beam_60", "parent": FieldMissionRecipes.TRAY, "ports": ["h1_front"]}])
			main._load_preset(no_lip, source, "")
			await _attempt(main)
			_check(main.stages.evaluator.reason == "field_carry_drop" and main.stages.evaluator.elapsed > 0.2,
				id + " physical ball drop with open rear edge after movement " + JSON.stringify(main.stages.evaluator.result()))
			main._reset_attempt()
		main._load_preset(MotionSnapshot.decode(learner_build), source, "")
		await _attempt(main)
		var retried: Dictionary = main.stages.evaluator.result()
		_check(retried.success and StageProgress.is_cleared(id), id + " retry passed with measured result " + JSON.stringify(retried))
		if id == "3-7":
			var trials: Array[Dictionary] = main._mission_trials
			_check(trials.size() == 2, id + " requires both trials after reset")
			if trials.size() == 2:
				_check(trials[0].workspace_hash == trials[1].workspace_hash and not trials[0].workspace_hash.is_empty(), id + " same actual graph and code hash")
				_check(trials[0].measurements[0].evidence.card_dark and not trials[1].measurements[0].evidence.card_dark, id + " dark and white physical cards")
		_check(main._save_stage_workspace(), id + " save workspace")
		_check(StageProgress.load_workspace(id).project.source == source, id + " round-trip source")
		main.queue_free()
		await process_frame
	DirAccess.remove_absolute(StageProgress.path)
	print("Field mission checks: %d, failures: %d" % [_checks, _failures])
	quit(int(_failures > 0))


func _capture_locales() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Locale previews require a renderer.")
		quit(1)
		return
	var output: String = "user://field-locale-previews"
	DirAccess.make_dir_recursive_absolute(output)
	for locale: String in SsokLocale.LOCALES:
		SsokLocale.select_locale(locale, false)
		for id: String in FieldMissionRecipes.IDS:
			var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
			main.session = {"mode": "stage", "level": StageLevels.find(id)}
			root.add_child(main)
			for frame: int in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			var path: String = "%s/%s-%s.png" % [output, locale, id]
			_check(image != null and image.save_png(path) == OK, "capture %s %s" % [locale, id])
			main.queue_free()
			await process_frame
	print(ProjectSettings.globalize_path(output))
	quit(int(_failures > 0))


func _attempt(main: Node3D) -> void:
	main._on_run_button_pressed()
	for tick: int in 960:
		await physics_frame
		if main.stages.evaluator.status == "success" and not main.stage_hud.result.visible:
			continue
		if main.stages.evaluator.status != "running":
			break


func _assemble(main: Node3D, level: Dictionary, answer: ConnectionGraph) -> bool:
	var spec: Dictionary = level.assemble[0]
	var assembly: AssemblyMode = main.assembly
	var target: int = StageTutorials.parent_index(assembly.graph, spec)
	if target < 0:
		return false
	var answer_target: int = StageTutorials.parent_index(answer, spec)
	var local_anchor: StringName
	var reference: Transform3D
	for link: Dictionary in answer.links:
		if link.a_part == answer_target and link.a_port == spec.ports[0] and answer.parts[link.b_part].part_def.id == spec.part:
			local_anchor = link.b_port
			reference = answer.parts[link.b_part].transform
			break
	var definition: PartDef = MotionSnapshot._catalog()[spec.part]
	var target_node: PartNode = assembly._part_nodes[target]
	var camera: Camera3D = main.get_node("Camera3D")
	var at: Vector3 = target_node.get_port_global_position(StringName(spec.ports[0]))
	var screen: Vector2 = camera.unproject_position(at)
	if not assembly.begin_place(definition):
		return false
	assembly.update_place_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen), screen)
	var visited: Array[String] = []
	for anchor_attempt: int in definition.ports.size():
		for turn: int in 4:
			var preview: Dictionary = assembly.placement_state()
			var pose: Transform3D = preview.transform
			var trace: String = "%s/%s/%d %s %s" % [preview.target_port, preview.anchor_port, preview.twist, preview.reason, pose]
			if trace not in visited:
				visited.append(trace)
			if not preview.blocked and preview.anchor_port == local_anchor and preview.target_port == spec.ports[0] and pose.is_equal_approx(reference):
				return assembly.commit_place() >= 0
			assembly.rotate_place(1)
		assembly.cycle_anchor()
	assembly.cancel_place()
	print("Snap fixture %s expected %s %s seen %s" % [level.id, local_anchor, reference, visited])
	return false


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
	print(("PASS " if condition else "FAIL ") + label)
