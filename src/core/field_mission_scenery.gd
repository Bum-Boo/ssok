class_name FieldMissionScenery
extends RefCounted

## Scene-owned physical targets never travel in a learner project or the solution graph.
const PIER_GAP_START: float = 0.23
const PIER_GAP_END: float = 0.302
const PIER_RAIL_END: float = 0.65
const PIER_SAFETY_LINE: float = 0.83
const BALL_RADIUS: float = 0.014
const VENT_DISTANCES: Array[float] = [28.0, 16.0, 21.0, 19.0, 23.0, 28.0]
const VENT_TIMES: Array[float] = [0.67, 1.0, 0.50, 0.50, 0.56]


static func install(id: String, title: String, root: Node3D, trial: int) -> Dictionary:
	var reference: ConnectionGraph = FieldMissionRecipes.build(id)
	var anchor: Vector3
	var sign_position: Vector3
	var field: Dictionary = {"field_id": id, "trial": trial}
	match id:
		"3-4":
			CampaignField._lane(root, PIER_SAFETY_LINE)
			var sonar: Transform3D = _pose(reference, &"hc_sr04")
			var side: float = signf(sonar.basis.z.z)
			var z: float = sonar.origin.z + side * 0.22
			for limits: Vector2 in [Vector2(-0.21, PIER_GAP_START), Vector2(PIER_GAP_END, PIER_RAIL_END)]:
				CampaignField._obstacle(root, Vector3((limits.x + limits.y) / 2.0, 0.142, z),
					Vector3(limits.y - limits.x, 0.184, 0.024), Color("#416b82"))
			CampaignField._floor_tile(root, Rect2(PIER_SAFETY_LINE - 0.12, -0.16, 0.12, 0.32), Color("#316e77"))
			CampaignField._box(root, Vector3(0.43, 0.051, z + side * 0.061), Vector3(1.18, 0.002, 0.09), Color("#214e68"))
			anchor = Vector3(PIER_SAFETY_LINE, 0.12, 0)
			sign_position = Vector3(PIER_SAFETY_LINE, 0.115, z)
		"3-5":
			var sonar: Transform3D = _pose(reference, &"hc_sr04")
			var beam_origin: Vector3 = sonar * Vector3(0, 0, 0.012)
			var direction: Vector3 = sonar.basis.z
			var sledge := AnimatableBody3D.new()
			sledge.sync_to_physics = false
			sledge.collision_layer = 2
			sledge.collision_mask = 0
			root.add_child(sledge)
			sledge.basis = sonar.basis
			var size := Vector3(0.065, 0.069, 0.025)
			_box_shape(sledge, size)
			CampaignField._box(sledge, Vector3.ZERO, size, Color("#b96d37"))
			CampaignField._box(sledge, Vector3(0, -0.043, 0.004), Vector3(0.073, 0.012, 0.044), CampaignField.GOLD)
			field.sledge = sledge
			field.sledge_start = beam_origin + direction * (size.z * 0.5)
			field.sledge_direction = direction
			set_vent_station(field, 0)
			CampaignField._floor_tile(root, Rect2(beam_origin.x + 0.139, beam_origin.z - 0.055, 0.19, 0.11), Color("#445f50"))
			for distance: float in VENT_DISTANCES:
				CampaignField._box(root, Vector3(beam_origin.x + distance * 0.01, 0.052, beam_origin.z + 0.049),
					Vector3(0.004, 0.003, 0.012), CampaignField.GOLD)
			for z: float in [-0.086, 0.086]:
				CampaignField._box(root, Vector3(0.11, 0.135, z), Vector3(0.012, 0.17, 0.012), Color("#478065"))
			CampaignField._box(root, Vector3(0.11, 0.22, 0), Vector3(0.012, 0.012, 0.18), Color("#478065"))
			anchor = Vector3(0.11, 0.185, 0)
			sign_position = Vector3(0.11, 0.245, -0.066)
		"3-6":
			var tray: Transform3D = _pose(reference, FieldMissionRecipes.TRAY)
			var spawn: Vector3 = tray * Vector3(0, 0, 0.002 + BALL_RADIUS + 0.001)
			var ball := RigidBody3D.new()
			ball.mass = 0.018
			ball.freeze = true
			ball.collision_layer = 1
			ball.collision_mask = 0
			ball.continuous_cd = true
			root.add_child(ball)
			ball.position = spawn
			var collider := CollisionShape3D.new()
			var sphere := SphereShape3D.new()
			sphere.radius = BALL_RADIUS
			collider.shape = sphere
			ball.add_child(collider)
			var ceramic := SphereMesh.new()
			ceramic.radius = BALL_RADIUS
			ceramic.height = BALL_RADIUS * 2.0
			var visual := MeshInstance3D.new()
			visual.mesh = ceramic
			var glaze := StandardMaterial3D.new()
			glaze.albedo_color = Color("#fff1d6")
			glaze.roughness = 0.26
			visual.material_override = glaze
			ball.add_child(visual)
			field.ball = ball
			field.ball_start = spawn
			CampaignField._lane(root, 0.55)
			var rack := Rect2(0.55 + tray.origin.x - 0.10, -0.13, 0.20, 0.26)
			field.rack = rack
			CampaignField._floor_tile(root, rack, Color("#417d70"))
			for z: float in [-0.145, 0.145]:
				CampaignField._box(root, Vector3(rack.get_center().x, 0.079, z), Vector3(0.22, 0.058, 0.018), Color("#6b463f"))
			anchor = Vector3(rack.get_center().x, 0.125, 0)
			sign_position = Vector3(rack.get_center().x, 0.13, -0.145)
		"3-7":
			var turntable: Transform3D = _pose(reference, &"kit_turntable_120")
			var home: Vector3 = _pose(reference, FieldMissionRecipes.POINTER) * FieldMissionRecipes.TIP
			var axis: Vector3 = turntable.origin
			var left: Vector3 = axis + (home - axis).rotated(Vector3.UP, deg_to_rad(35))
			var right: Vector3 = axis + (home - axis).rotated(Vector3.UP, deg_to_rad(-35))
			field.card_dark = trial == 0
			field.home = home
			field.shelf = left if field.card_dark else right
			field.wrong_shelf = right if field.card_dark else left
			CampaignField._sphere(root, home, 0.014)
			for p: Vector3 in [left, right]:
				CampaignField._sphere(root, p, 0.025)
				CampaignField._box(root, Vector3(p.x, (0.05 + p.y - 0.025) * 0.5, p.z),
					Vector3(0.035, p.y - 0.075, 0.034), CampaignField.INK if p == left else Color("#e4dbc7"))
			var eye: Transform3D = _pose(reference, &"kit_line_sensor_low")
			var card_center := Vector3(eye.origin.x, 0.052, eye.origin.z)
			var card: StaticBody3D = CampaignField._obstacle(root, card_center,
				Vector3(0.028, 0.002, 0.028), Color("#272535") if field.card_dark else Color("#faf7e9"), false)
			card.set_meta(&"stage_reflectivity", 0.025 if field.card_dark else 0.95)
			anchor = home
			sign_position = Vector3(home.x + 0.028, home.y + 0.053, -0.11)
	var sign: MeshInstance3D = CampaignField._sign(root, sign_position, title, CampaignField.INK)
	var label: Label3D = sign.get_child(0)
	label.font = SsokLocale.ui_medium_font
	return {"field": field, "anchor": anchor, "sign": sign}


static func set_vent_station(field: Dictionary, station: int) -> void:
	var sledge: AnimatableBody3D = field.sledge
	sledge.position = field.sledge_start + field.sledge_direction * (VENT_DISTANCES[station] * 0.01)


static func _box_shape(body: PhysicsBody3D, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collider.shape = box
	body.add_child(collider)


static func _pose(graph: ConnectionGraph, id: StringName) -> Transform3D:
	return graph.parts[BeginnerBuilds._first(graph, id)].transform
