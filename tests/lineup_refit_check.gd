extends SceneTree

## Godot 4.7.2 binary Variant snapshots captured from v0.3.2-library (9248d30).
## Include implicit AABB collision, every explicit proxy and ordered port contract.
const BASELINE := {
	"kit_env_cup": "a729b882744660c9cb552d2ea3b960bdb9dbbebd82b7fd626ca3c6982e79a579",
	"kit_motor_12": "35bfa9ac626b1f3468c0eb4e1fc0b0993e57ff72827ec759587a47a8d2a9f5bf",
	"kit_motor_35": "6b5cca369bf97aa244c041bfe6193ddda466860f986b6c9d4efbe40d43922f0e",
	"kit_weight_100": "e90bb6874c17f7658af00da3453ddaf779f579d192108aa15f50e0a4b3946c95",
	"kit_weight_300": "fc842090315ad8869bde9ce1cf10269d388c7a163245cce21267419fec60b443",
	"stage_wall": "0e130e8a3b45e96b043aa004f551c8a891df7a2380f1fcc9a1effa60767cb36d",
}


func _initialize() -> void:
	var failures := 0
	for id: String in BASELINE:
		var directory := "res://assets/parts/" if id == "stage_wall" else "res://assets/construction_kit/parts/"
		var def := load(directory + id + ".tres") as PartDef
		var snapshot: Array = [def.mesh.get_aabb(), def.mass_kg, def.collision_boxes, def.sphere_radius,
			def.wheel_radius, def.wheel_width, def.collision_points, def.cup_inner_bounds]
		for p: Port in def.ports:
			snapshot.append([p.id, p.local_position, p.local_normal, p.kind, p.tag, p.accepts, p.rotates])
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(var_to_bytes(snapshot))
		var triangles := def.mesh.get_faces().size() / 3
		var limit := 2000 if id.begins_with("kit_motor") else (1000 if id == "stage_wall" else 1200)
		if digest.finish().hex_encode() != BASELINE[id] or triangles > limit:
			push_error("%s refit broke its baseline contract or triangle budget" % id)
			failures += 1
	print("lineup_refit_check: %d parts, %d failures" % [BASELINE.size(), failures])
	quit(1 if failures else 0)
