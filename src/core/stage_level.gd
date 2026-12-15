class_name StageLevel
extends Node3D

## Root of a stage environment scene. The ground keeps the workshop floor height so graph
## presets stay valid; props and markers never become part of the learner's ConnectionGraph.

@export var play_area: AABB = AABB(Vector3(-0.25, 0.0, -0.2), Vector3(0.5, 0.3, 0.4))
@export var floor_top: float = 0.05
## Starting camera direction; yaw 0 looks from +Z toward -Z.
@export var view_yaw_degrees: float = 30.0
@export var view_pitch_degrees: float = 25.0
var mission_anchor: Vector3
var mission_sign: MeshInstance3D
var mission_field: Dictionary = {}


func show_mission_result(cleared: bool) -> void:
	if is_instance_valid(mission_sign):
		var material: StandardMaterial3D = mission_sign.mesh.material
		material.albedo_color = CampaignField.TEAL.darkened(0.55) if cleared else CampaignField.INK
		material.emission_enabled = cleared
		material.emission = CampaignField.TEAL
		material.emission_energy_multiplier = 0.25


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_instance_valid(mission_sign):
		for child: Node in mission_sign.get_children():
			if child is Label3D and child.has_meta(&"mission_caption"):
				child.text = tr(child.get_meta(&"mission_caption"))


## Physical environment props stay outside the editable learner graph.
func install_wall(x: float) -> void:
	var wall := StaticBody3D.new()
	wall.name = "stage_wall"
	wall.collision_layer = 3
	var definition: PartDef = load("res://assets/parts/stage_wall.tres")
	var mesh := MeshInstance3D.new()
	mesh.mesh = definition.mesh
	WorkshopMaterials.dress(mesh)
	wall.add_child(mesh)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = definition.mesh.get_aabb().size
	collision.shape = box
	collision.position = definition.mesh.get_aabb().get_center()
	wall.add_child(collision)
	add_child(wall)
	wall.position = Vector3(x, 0.15, 0)


func wall_bounds() -> Array[AABB]:
	var walls: Array[AABB] = []
	for child: Node in get_children():
		if child is StaticBody3D and child.name.begins_with("stage_wall"):
			var mesh: MeshInstance3D = child.get_child(0)
			walls.append(mesh.global_transform * mesh.mesh.get_aabb())
	return walls
