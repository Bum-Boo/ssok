extends RefCounted

const PartMaterials = preload("res://tools/godot/part_materials.gd")

## Keep imported surface arrays intact. Only their shared workshop finishes change.
static func bake(source_path: String, target_path: String) -> ArrayMesh:
	var source := load(source_path) as ArrayMesh
	if source == null:
		return null
	var mesh := source.duplicate() as ArrayMesh
	for index: int in mesh.get_surface_count():
		var imported := source.surface_get_material(index)
		if imported == null:
			return null
		var finish := load(PartMaterials.material_path(imported.resource_name)) as StandardMaterial3D
		if finish == null:
			return null
		mesh.surface_set_material(index, finish)
	mesh.resource_name = target_path.get_file().get_basename()
	if ResourceSaver.save(mesh, target_path, ResourceSaver.FLAG_COMPRESS) != OK:
		return null
	mesh.take_over_path(target_path)
	return mesh
