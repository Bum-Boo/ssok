extends SceneTree

## Bakes component meshes and mechanical interfaces from the shared kit catalog.
const ROOT: String = "res://assets/construction_kit/"
const HardwareMeshes = preload("res://tools/godot/hardware_meshes.gd")
const PartMaterials = preload("res://tools/godot/part_materials.gd")


func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "catalog.json"))
	var requested: PackedStringArray = OS.get_cmdline_user_args()
	var generated: int = 0
	for entry: Dictionary in catalog.parts:
		if entry.geometry.type != "functional_v1":
			continue
		if not requested.is_empty() and entry.id not in requested:
			continue
		if write_definition(entry) != OK:
			quit(1)
			return
		generated += 1
	print("make_functional_parts: %d parts" % generated)
	quit(0 if generated > 0 and (requested.is_empty() or generated == requested.size()) else 1)


static func build_components(entry: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for component: Dictionary in entry.geometry.components:
		if component.type == "obj":
			if _append_insert(mesh, component) != OK:
				push_error("Could not fit %s to %s" % [component.source, entry.id])
				return null
			continue
		var primitive: PrimitiveMesh
		if component.type == "wedge":
			var size: Vector3 = _vector(component.size)
			var vertices: Array[Vector3] = [Vector3(-size.x/2,0,-size.z/2),Vector3(size.x/2,0,-size.z/2),Vector3(-size.x/2,0,size.z/2),Vector3(size.x/2,0,size.z/2),Vector3(-size.x/2,size.y,size.z/2),Vector3(size.x/2,size.y,size.z/2)]
			var triangles: Array[int] = [0,2,1,1,2,3,0,1,4,1,5,4,2,4,3,3,4,5,0,4,2,1,3,5]
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			# The slope, base, back and sides meet on hard edges.
			surface.set_smooth_group(-1)
			for index: int in triangles:
				surface.add_vertex(vertices[index] + _vector(component.position))
			surface.generate_normals()
			surface.set_material(load("res://assets/materials/" + component.get("material", "chassis_metal") + ".tres"))
			surface.commit(mesh)
			continue
		if component.type == "sphere":
			var sphere := SphereMesh.new()
			sphere.radius = component.radius
			sphere.height = 2 * component.radius
			primitive = sphere
		elif component.type == "cylinder":
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = component.radius
			cylinder.bottom_radius = component.radius
			cylinder.height = component.depth
			cylinder.radial_segments = 32
			primitive = cylinder
		else:
			var box := BoxMesh.new()
			box.size = _vector(component.size)
			primitive = box
		var arrays: Array = primitive.get_mesh_arrays()
		var pose := Transform3D(Basis(Vector3.RIGHT, PI / 2.0) if component.type == "cylinder" else Basis.IDENTITY, _vector(component.position))
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for index: int in vertices.size():
			vertices[index] = pose * vertices[index]
			normals[index] = pose.basis * normals[index]
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, load("res://assets/materials/" + component.get("material", "chassis_metal") + ".tres"))
	mesh.resource_name = entry.id
	return mesh


static func write_definition(entry: Dictionary) -> Error:
	if entry.get("visual_source", "") == "lineup":
		return OK if preload("res://tools/godot/lineup_mesh_bake.gd").bake(ROOT + "obj/" + entry.id + ".obj", entry.mesh) != null else FAILED
	var mesh := build_components(entry)
	if mesh == null:
		return ERR_INVALID_DATA
	var definition := PartDef.new()
	definition.id = entry.id
	definition.display_name = entry.name
	definition.mesh = mesh
	definition.mass_kg = entry.mass_kg
	definition.merge_fixed_connections = true
	definition.sphere_radius = entry.get("sphere_radius", 0.0)
	definition.environment_role = entry.get("environment_role", "")
	for point: Array in entry.get("collision_points", []):
		definition.collision_points.append(_vector(point))
	if entry.has("cup_inner_bounds"):
		definition.cup_inner_bounds = AABB(_vector(entry.cup_inner_bounds.position), _vector(entry.cup_inner_bounds.size))
	definition.surface_marker = entry.get("surface_marker", false)
	definition.device_kind = entry.get("device_kind", "")
	definition.needs_power = entry.get("needs_power", false)
	definition.gear_ratio = entry.get("gear_ratio", 0.0)
	definition.passive_hinge = entry.get("passive_hinge", false)
	definition.actuator_min_deg = entry.get("min_deg", -90.0)
	definition.actuator_max_deg = entry.get("max_deg", 90.0)
	definition.wheel_radius = entry.get("wheel_radius", 0.0)
	definition.wheel_width = entry.get("wheel_width", 0.0)
	for bounds: Dictionary in entry.collision_boxes:
		var size: Vector3 = _vector(bounds.size)
		definition.collision_boxes.append(AABB(_vector(bounds.position) - size * 0.5, size))
	for spec: Dictionary in entry.ports:
		var port := Port.new()
		port.id = spec.id
		port.kind = Port.Kind.ELEC if spec.get("kind", "MECH") == "ELEC" else Port.Kind.MECH
		port.local_position = _vector(spec.position)
		port.local_normal = _vector(spec.normal)
		port.tag = spec.tag
		for tag: String in spec.accepts:
			port.accepts.append(StringName(tag))
		port.rotates = spec.get("rotates", false)
		definition.ports.append(port)
	if entry.id in HardwareMeshes.KIT_IDS:
		var detail: ArrayMesh = HardwareMeshes.build(definition, mesh.get_aabb())
		if detail == null:
			return ERR_INVALID_DATA
		mesh = detail
		definition.mesh = mesh
	if ResourceSaver.save(mesh, entry.mesh, ResourceSaver.FLAG_COMPRESS) != OK:
		return FAILED
	mesh.take_over_path(entry.mesh)
	if ResourceSaver.save(definition, ROOT + "parts/" + entry.id + ".tres") != OK:
		return FAILED
	return OK


## Fit a visual insert to the catalog's component box in part space. The shared stock and
## its drilled holes are built separately, so fitting the switch cannot shift a mount.
static func _append_insert(mesh: ArrayMesh, component: Dictionary) -> Error:
	var source := load(component.source) as ArrayMesh
	if source == null:
		return ERR_CANT_OPEN
	var bounds := source.get_aabb()
	if not bounds.has_volume():
		return ERR_INVALID_DATA
	var size := _vector(component.size)
	var center := _vector(component.position)
	var scale_factors := size / bounds.size
	for surface: int in source.get_surface_count():
		var finish: Material = source.surface_get_material(surface)
		if finish == null:
			return ERR_INVALID_DATA
		var material := load(PartMaterials.material_path(finish.resource_name)) as StandardMaterial3D
		if material == null:
			return ERR_INVALID_DATA
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i: int in vertices.size():
			var unit := (vertices[i] - bounds.position) / bounds.size - Vector3.ONE * 0.5
			vertices[i] = center + unit * size
			normals[i] = (normals[i] / scale_factors).normalized()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		# The insert uses object-space triplanar finishes. Discard the source tangent frame
		# before packing the transformed normals, including on platforms that synthesize it.
		arrays[Mesh.ARRAY_TANGENT] = null
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return OK


static func _vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])
