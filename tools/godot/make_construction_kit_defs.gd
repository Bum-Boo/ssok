extends SceneTree

const ROOT: String = "res://assets/construction_kit/"
const FUNCTIONAL_PARTS = preload("res://tools/godot/make_functional_parts.gd")
const MeshBake = preload("res://tools/godot/lineup_mesh_bake.gd")
var _failed: bool = false


func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + "catalog.json"))
	var selected: PackedStringArray = OS.get_cmdline_user_args()
	if selected.size() == 2 and selected[0] == "--part":
		selected = PackedStringArray([selected[1]])
	var generated: int = 0
	DirAccess.make_dir_recursive_absolute(ROOT + "parts")
	DirAccess.make_dir_recursive_absolute(ROOT + "meshes")
	for entry: Dictionary in catalog.parts:
		if not selected.is_empty() and entry.id not in selected:
			continue
		generated += 1
		if entry.get("visual_source", "") == "lineup":
			_failed = MeshBake.bake(ROOT + "obj/" + entry.id + ".obj", entry.mesh) == null or _failed
			continue
		if entry.geometry.type == "functional_v1":
			_failed = FUNCTIONAL_PARTS.write_definition(entry) != OK or _failed
			continue
		var mesh := MeshBake.bake(ROOT + "obj/" + entry.id + ".obj", entry.mesh)
		if mesh == null:
			_failed = true
			continue
		var definition := PartDef.new()
		definition.id = StringName(entry.id)
		definition.display_name = entry.name
		definition.mass_kg = entry.mass_kg
		definition.sphere_radius = entry.get("sphere_radius", 0.0)
		definition.wheel_radius = entry.get("wheel_radius", 0.0)
		definition.wheel_width = entry.get("wheel_width", 0.0)
		definition.needs_power = entry.get("needs_power", false)
		definition.board_profile_id = entry.get("board_profile_id", "")
		definition.passive_hinge = entry.get("passive_hinge", false)
		if entry.has("contact_tags"):
			definition.set_meta(&"contact_tags", PackedStringArray(entry.contact_tags))
		if entry.get("quadruped_body", false):
			definition.set_meta(&"quadruped_body", true)
		definition.mesh = mesh
		definition.merge_fixed_connections = true
		definition.physics_frame_priority = int(entry.get("physics_frame_priority", 100 if entry.kind == "controller" else 0))
		definition.actuator_torque_nm = float(entry.geometry.get("torque_nm", 0.0))
		definition.actuator_min_deg = float(entry.get("min_deg", -140.0))
		definition.actuator_max_deg = float(entry.get("max_deg", 140.0))
		definition.actuator_drives_connected_body = definition.actuator_torque_nm > 0.0
		for bounds: Dictionary in entry.get("collision_boxes", []):
			var size: Vector3 = _vector(bounds.size)
			definition.collision_boxes.append(AABB(_vector(bounds.position) - size * 0.5, size))
		for item: Dictionary in entry.ports:
			var port := Port.new()
			port.id = StringName(item.id)
			port.local_position = _vector(item.position)
			port.local_normal = _vector(item.normal)
			port.kind = Port.Kind.ELEC if item.get("kind", "MECH") == "ELEC" else Port.Kind.MECH
			port.tag = StringName(item.tag)
			for accepted: String in item.accepts:
				port.accepts.append(StringName(accepted))
			port.rotates = bool(item.get("rotates", false))
			port.snap_mount_face = bool(item.get("snap_mount_face", false))
			definition.ports.append(port)
		if ResourceSaver.save(definition, ROOT + "parts/" + String(entry.id) + ".tres") != OK:
			_failed = true
	if "stage_wall" in selected:
		generated += 1
		_failed = MeshBake.bake("res://assets/parts/stage_wall.obj", "res://assets/meshes/stage_wall.res") == null or _failed
	_failed = _failed or generated == 0 or (not selected.is_empty() and generated != selected.size())
	print("make_construction_kit_defs: %d generic construction parts; failed=%s" % [generated, _failed])
	quit(1 if _failed else 0)


func _vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])
