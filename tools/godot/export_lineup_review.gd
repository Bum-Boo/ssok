extends SceneTree

## Export the exact baked triangles and ports used by the independent Blender proof.
## First argument is a scratch folder, then the requested catalog IDs.
func _initialize() -> void:
	_export.call_deferred()


func _export() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var ids: PackedStringArray = args.slice(1)
	if ids == PackedStringArray(["--featured"]):
		ids = _featured(out)
	elif ids == PackedStringArray(["--visual-review"]):
		ids = _featured(out)
		if not await _stage_cards(out, ids):
			quit(1)
			return
	var manifest := {}
	var finishes := {}
	for id: String in ids:
		var path := "res://assets/construction_kit/parts/" + id + ".tres"
		if not ResourceLoader.exists(path):
			path = "res://assets/parts/" + id + ".tres"
		if id == "battery_holder_4aa":
			path = BeginnerBuilds.BATTERY
		var def := load(path) as PartDef
		if def == null:
			quit(1)
			return
		var ports := {}
		for p: Port in def.ports:
			ports[p.id] = {"position": [p.local_position.x,p.local_position.y,p.local_position.z], "normal": [p.local_normal.x,p.local_normal.y,p.local_normal.z], "tag": p.tag, "accepts": p.accepts}
		var file := FileAccess.open(out.path_join(id + ".obj"), FileAccess.WRITE)
		var offset := 1
		var count := 0
		for i: int in def.mesh.get_surface_count():
			var arrays := def.mesh.surface_get_arrays(i)
			var mat := def.mesh.surface_get_material(i)
			var material: String = mat.resource_name if mat != null and not mat.resource_name.is_empty() else "default_" + id
			file.store_line("usemtl " + material)
			if mat is StandardMaterial3D:
				finishes[material] = [mat.albedo_color.r, mat.albedo_color.g, mat.albedo_color.b, mat.metallic,
					mat.roughness, mat.albedo_color.a]
			else:
				finishes[material] = [0.36, 0.4, 0.44, 0.0, 0.65, 1.0]
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v: Vector3 in verts:
				file.store_line("v %.9f %.9f %.9f" % [v.x, v.y, v.z])
			var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var indexed := not ix.is_empty()
			for j: int in range(0, ix.size() if indexed else verts.size(), 3):
				# Godot triangles wind clockwise.
				var a := Vector3i(ix[j], ix[j+2], ix[j+1]) if indexed else Vector3i(j, j+2, j+1)
				file.store_line("f %d %d %d" % [a.x+offset, a.y+offset, a.z+offset])
				count += 1
			offset += verts.size()
		manifest[id] = {"name": def.display_name, "ports": ports, "triangles": count}
	var data := FileAccess.open(out.path_join("ports.json"), FileAccess.WRITE)
	data.store_string(JSON.stringify(manifest,"\t"))
	var finishes_file := FileAccess.open(out.path_join("finishes.json"), FileAccess.WRITE)
	finishes_file.store_string(JSON.stringify(finishes))
	quit()


func _featured(out: String) -> PackedStringArray:
	var ids: PackedStringArray = []
	var manifest: Dictionary = {}
	for robot: Dictionary in RobotLineup.ROBOTS:
		var graph: ConnectionGraph = RobotLineup.build(robot.id).graph
		manifest[robot.id] = _records(graph, ids)
	_write_json(out, "featured.json", manifest)
	return ids


func _stage_cards(out: String, ids: PackedStringArray) -> bool:
	var floor := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var plane := BoxShape3D.new()
	plane.size = Vector3(8, PresetBuild.FLOOR_TOP * 2, 8)
	collision.shape = plane
	floor.add_child(collision)
	root.add_child(floor)
	var hardware := RunMode.new()
	hardware.power_tier = 1
	root.add_child(hardware)
	var runtime := MiniRuntime.new()
	runtime.hardware = hardware
	root.add_child(runtime)
	var cards: Dictionary = {}
	var ok: bool = true
	for stage: Dictionary in StageCatalog.builtins():
		if stage.id == "first-robot":
			continue
		var graph: ConnectionGraph = ProjectStore.graph_from(stage.author_solution)
		var code: String = stage.author_solution.source
		var name: String = stage.id
		if stage.id == "light-on":
			name = "lab"
			graph = RoverPreset.build()
			code = "led = LED(pin13)\nled.on()\nsleep(3000)\n"
		var board: int = PowerNet.board_part(graph)
		runtime.sleep_scale = BoardProfile.for_id(graph.parts[board].part_def.board_profile_id).sleep_unit_seconds
		hardware.build(graph)
		var evaluator := StageEvaluator.new()
		evaluator.configure(stage, graph)
		evaluator.start(graph)
		runtime.run(code)
		for tick: int in 360:
			await physics_frame
			evaluator.observe(hardware, graph, 1.0 / 60.0)
			if evaluator.success:
				break
		print("Stage card ", name, ": ", JSON.stringify(evaluator.result()))
		if evaluator.success:
			cards[name] = _records(graph, ids, hardware)
		else:
			ok = false
		runtime.stop()
		hardware.teardown()
		await process_frame
	runtime.free()
	hardware.free()
	floor.free()
	if ok:
		_write_json(out, "stage_cards.json", cards)
	return ok


func _records(graph: ConnectionGraph, ids: PackedStringArray, hardware: RunMode = null) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	for index: int in graph.parts.size():
		var part: Dictionary = graph.parts[index]
		var id: String = part.part_def.id
		if part.part_def.surface_marker:
			continue
		if id not in ids:
			ids.append(id)
		var pose: Transform3D = part.transform if hardware == null else hardware.part_global_transform(index)
		var matrix: Array = []
		for axis: int in 3:
			matrix.append([pose.basis.x[axis], pose.basis.y[axis], pose.basis.z[axis], pose.origin[axis]])
		matrix.append([0, 0, 0, 1])
		var record: Dictionary = {"id": id, "transform": matrix}
		if hardware != null and hardware.leds.has(index):
			var led: LEDDevice = hardware.leds[index]
			record["lens"] = part.part_def.mesh.surface_get_material(LEDDevice.lens_surface(part.part_def.mesh)).resource_name
			record["brightness"] = led.brightness
		records.append(record)
	return records


func _write_json(out: String, name: String, data: Dictionary) -> void:
	var file := FileAccess.open(out.path_join(name), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
