class_name FinalMissionField
extends RefCounted

const FLOOR: float = CampaignField.FLOOR
const BLACK: Color = Color("#212831")
const ICE: Color = Color("#adcfdc")
const SAMPLE_RADIUS: float = 0.020


static func install(level: Dictionary, stage: StageLevel, root: Node3D, field: Dictionary) -> void:
	field.final_id = level.id
	field.chassis = "kit_mount_rover" if level.id == "3-11" else "kit_mount_dash"
	field.spawn_limit = 0.28 if level.id == "3-11" else 0.22
	match level.id:
		"3-9": _recover(stage, root, field)
		"3-11": _relay(stage, root, field)
		"3-12": _deliver(stage, root, field)
	stage.mission_sign = CampaignField._sign(root, stage.mission_anchor + Vector3(0, 0.025, -0.11), level.title, CampaignField.INK)


static func _recover(stage: StageLevel, root: Node3D, field: Dictionary) -> void:
	stage.play_area = AABB(Vector3(-0.19, FLOOR, -0.17), Vector3(1.18, 0.16, 0.34))
	_pad(root, Rect2(-0.19, -0.15, 1.18, 0.30), Color("#c9c4ae"))
	for z: float in [-0.15, 0.15]:
		CampaignField._box(root, Vector3(0.40, FLOOR + 0.003, z), Vector3(1.18, 0.004, 0.009), CampaignField.GOLD)
	var side: float = -1.0 if field.trial == 0 else 1.0
	var entry := Rect2(-0.16, -0.044, 0.36, 0.068)
	var tip := Rect2(0.20, -0.010 + side * 0.027 - 0.028, 0.065, 0.056)
	var lead := Rect2(0.34, side * 0.052 - 0.024, 0.063, 0.048)
	var next := Rect2(0.399, -0.01 + side * 0.044 - 0.048, 0.565, 0.096)
	for area: Rect2 in [entry, tip, lead, next]:
		_reflect(stage, area, true)
	field.tip = tip
	field.lead = lead
	field.recovery = next
	field.corridor = Rect2(-0.23, -0.15, 1.27, 0.30)
	stage.mission_anchor = Vector3(0.69, 0.085, 0)


static func _relay(stage: StageLevel, root: Node3D, field: Dictionary) -> void:
	var door: float = 0.49 if field.trial == 0 else 0.70
	var ceiling: float = 0.155
	var first := Rect2(door - 0.31, -0.22, 0.09, 0.44)
	var second := Rect2(door + 0.38, -0.22, 0.12, 0.44)
	stage.play_area = AABB(Vector3(-0.20, FLOOR, -0.24), Vector3(door + 0.80, 0.23, 0.48))
	_pad(root, Rect2(-0.2, -0.23, door + 0.80, 0.46), Color("#c4a39d"))
	_reflect(stage, first, true)
	_reflect(stage, second, true)
	CampaignField._obstacle(stage, Vector3(door, ceiling + 0.012, 0), Vector3(0.070, 0.024, 0.44), Color("#8d4e5a"))
	for z: float in [-0.209, 0.209]:
		CampaignField._obstacle(stage, Vector3(door, (FLOOR + ceiling) * 0.5, z), Vector3(0.070, ceiling - FLOOR, 0.022), Color("#8d4e5a"))
	var receiver := Rect2(second.position.x - 0.16, -0.17, 0.23, 0.34)
	_pad(root, receiver, Color("#87bfbb"))
	CampaignField._box(root, Vector3(second.get_center().x, 0.155, -0.20), Vector3(0.16, 0.008, 0.02), CampaignField.TEAL)
	field.first = first
	field.second = second
	field.receiver = receiver
	field.gate = Rect2(door - 0.035, -0.198, 0.070, 0.396)
	field.ceiling = ceiling
	stage.mission_anchor = Vector3(second.get_center().x, 0.155, -0.18)


static func _deliver(stage: StageLevel, root: Node3D, field: Dictionary) -> void:
	stage.play_area = AABB(Vector3(-0.23, FLOOR, -0.42), Vector3(1.18, 0.15, 0.84))
	_pad(root, Rect2(-0.23, -0.41, 1.18, 0.82), ICE)
	_reflect(stage, Rect2(-0.16, -0.11, 0.31, 0.22), field.trial == 0, 0.0012)
	var pockets: Array[AABB] = []
	var plates: Array[StaticBody3D] = []
	for sign: float in [-1.0, 1.0]:
		var z: float = sign * 0.215
		var color: Color = Color("#268584") if sign < 0.0 else Color("#446b9f")
		var cup := AABB(Vector3(0.57, FLOOR - 0.002, sign * 0.24 - 0.138), Vector3(0.152, 0.060, 0.276))
		pockets.append(cup)
		_pad(root, Rect2(cup.position.x - 0.12, cup.position.z, cup.size.x + 0.12, cup.size.z), color.lightened(0.25))
		CampaignField._box(root, Vector3(cup.end.x + 0.045, FLOOR + 0.003, z), Vector3(0.045, 0.004, 0.045),
			BLACK if sign < 0.0 else Color("#f1f3e7"))
		CampaignField._obstacle(stage, Vector3(cup.end.x + 0.007, FLOOR + 0.026, cup.get_center().z), Vector3(0.014, 0.052, cup.size.z + 0.012), color)
		for edge: float in [cup.position.z, cup.end.z]:
			CampaignField._obstacle(stage, Vector3(0.646, FLOOR + 0.008, edge), Vector3(0.152, 0.016, 0.010), color)
		var shoulder: float = 0.018 if sign < 0.0 else 0.055
		var plate: StaticBody3D = CampaignField._obstacle(stage, Vector3(0.641, 0.141, z + shoulder),
			Vector3(0.020, 0.014, 0.186), CampaignField.GOLD)
		# A smooth contact plate shouldn't grip the fork as the offset robot reverses.
		var contact_surface := PhysicsMaterial.new()
		contact_surface.friction = 0.12
		plate.physics_material_override = contact_surface
		plates.append(plate)
	field.pockets = pockets
	field.plates = plates
	field.ball = _ball(root, Vector3(0.103, FLOOR + SAMPLE_RADIUS, -0.011))
	stage.mission_anchor = Vector3(0.73, 0.10, -0.215 if field.trial == 0 else 0.215)


static func set_running(field: Dictionary, running: bool) -> void:
	var ball: RigidBody3D = field.get("ball")
	if not is_instance_valid(ball):
		return
	ball.freeze = not running
	ball.position = ball.get_meta(&"spawn")
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO


static func _ball(parent: Node3D, origin: Vector3) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = "Specimen"
	body.freeze = true
	body.mass = 0.025
	var physics := PhysicsMaterial.new()
	physics.friction = 0.20
	body.physics_material_override = physics
	body.linear_damp = 0.55
	body.angular_damp = 0.55
	body.continuous_cd = true
	body.position = origin
	body.set_meta(&"spawn", origin)
	var shape := SphereShape3D.new()
	shape.radius = SAMPLE_RADIUS
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	var sphere := SphereMesh.new()
	sphere.radius = SAMPLE_RADIUS
	sphere.height = 2.0 * SAMPLE_RADIUS
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#f0a43a")
	sphere.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = sphere
	body.add_child(visual)
	parent.add_child(body)
	return body


static func _reflect(stage: StageLevel, area: Rect2, dark: bool, elevation: float = 0.0025) -> void:
	var mid: Vector2 = area.get_center()
	var tile: StaticBody3D = CampaignField._obstacle(stage, Vector3(mid.x, FLOOR + elevation, mid.y),
		Vector3(area.size.x, 0.001, area.size.y), BLACK if dark else Color("#f1f3e7"), false)
	tile.set_meta(&"stage_reflectivity", 0.02 if dark else 0.95)


static func _pad(parent: Node3D, area: Rect2, color: Color) -> void:
	CampaignField._floor_tile(parent, area, color)
