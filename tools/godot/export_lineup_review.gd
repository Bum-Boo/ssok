extends SceneTree

## Export the exact baked triangles and ports used by the independent Blender proof.
## First argument is a scratch folder, then the requested catalog IDs.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var manifest := {}
	var finishes := {}
	for id: String in args.slice(1):
		var path := "res://assets/construction_kit/parts/" + id + ".tres"
		if not ResourceLoader.exists(path):
			path = "res://assets/parts/" + id + ".tres"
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
			file.store_line("usemtl " + mat.resource_name)
			if mat is StandardMaterial3D:
				finishes[mat.resource_name] = [mat.albedo_color.r,mat.albedo_color.g,mat.albedo_color.b,mat.metallic,mat.roughness]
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
