class_name CampaignField
extends RefCounted

## Mission landmarks are stage-owned scenery. They are never learner graph parts.
const FLOOR: float = 0.05
const GOLD: Color = Color("#ffb863")
const TEAL: Color = Color("#62d8ba")
const INK: Color = Color("#26374c")


static func install(level: Dictionary, stage: StageLevel, trial: int = 0) -> Dictionary:
	var old_markers: Node = stage.get_node_or_null("Markers")
	if old_markers != null:
		stage.remove_child(old_markers)
		old_markers.queue_free()
	var old_props: Node = stage.get_node_or_null("Props")
	if old_props != null:
		stage.remove_child(old_props)
		old_props.queue_free()
	for child: Node in stage.get_children():
		if child is StaticBody3D and (child.name.begins_with("stage_wall") or child.name.begins_with("reflective_surface")):
			stage.remove_child(child)
			child.queue_free()
	var root := Node3D.new()
	root.name = "Markers"
	stage.add_child(root)
	var field: Dictionary = {"trial": trial}
	if String(level.id) in GalleryMissions.IDS:
		var gallery: Dictionary = GalleryField.install(level.id, level.title, root, field)
		stage.mission_anchor = gallery.anchor
		stage.mission_sign = gallery.sign
		stage.mission_field = field
		return field
	if level.id in FinalMissionBuilds.IDS:
		FinalMissionField.install(level, stage, root, field)
		stage.mission_field = field
		return field
	var anchor: Vector3
	var reward: MeshInstance3D
	match level.challenge:
		"beacon":
			_box(root, Vector3(0.035, FLOOR + 0.001, 0), Vector3(0.30, 0.002, 0.29), Color("#1e3359"))
			_box(root, Vector3(-0.06, FLOOR + 0.038, -0.14), Vector3(0.095, 0.076, 0.07), Color("#344866"))
			for p: Vector2 in [Vector2(-0.08, -0.12), Vector2(0.13, -0.10), Vector2(0.15, 0.11)]:
				_box(root, Vector3(p.x, FLOOR + 0.007, p.y), Vector3(0.014, 0.014, 0.014), GOLD)
			reward = _sign(root, Vector3(0.12, FLOOR + 0.075, -0.145), "Observatory", INK)
			anchor = Vector3(0.04, 0.14, -0.05)
		"lift":
			var height: float = float(level.get("height", 0.155))
			for z: float in [-0.13, 0.13]:
				_box(root, Vector3(0.10, (FLOOR + height) / 2.0, z), Vector3(0.022, height - FLOOR, 0.022), Color("#b84a6b"))
			_box(root, Vector3(0.10, height, 0), Vector3(0.005, 0.005, 0.26), TEAL)
			reward = _sign(root, Vector3(0.10, height + 0.045, -0.13), "Theatre stage", INK)
			field.lift_limit = height
			anchor = Vector3(0.10, height, 0)
		"drive":
			var x: float = float(level.get("target_x", 0.5))
			_lane(root, x)
			for z: float in [-0.16, 0.16]:
				_box(root, Vector3(x, FLOOR + 0.075, z), Vector3(0.018, 0.15, 0.018), GOLD)
			reward = _sign(root, Vector3(x, FLOOR + 0.145, 0), "Mail shutter", INK)
			field.spawn_limit = x - 0.04
			anchor = Vector3(x, FLOOR + 0.14, 0)
		"signal", "flashes":
			_box(root, Vector3(0.065, FLOOR + 0.001, 0), Vector3(0.38, 0.002, 0.30), Color("#22546a"))
			_box(root, Vector3(0.19, FLOOR + 0.015, -0.07), Vector3(0.095, 0.03, 0.055), Color("#d79559"))
			_box(root, Vector3(0.19, FLOOR + 0.034, -0.07), Vector3(0.046, 0.02, 0.04), Color("#faf4da"))
			reward = _sign(root, Vector3(0.17, FLOOR + 0.075, -0.14), level.title, INK)
			field.light_seconds = 0.25 if level.challenge == "flashes" else 0.8
			field.light_max = 0.65 if level.challenge == "flashes" else 1.4
			field.dark_seconds = 0.25 if level.challenge == "flashes" else 0.3
			anchor = Vector3(0.14, 0.10, -0.09)
		"wheel", "gear":
			_box(root, Vector3(0, FLOOR + 0.016, 0), Vector3(0.17, 0.032, 0.19), Color("#835f45"))
			for span: float in [-0.11, 0.11]:
				_box(root, Vector3(-0.05, FLOOR + 0.08, span), Vector3(0.014, 0.13, 0.014), GOLD)
			reward = _sign(root, Vector3(0.04, FLOOR + 0.10, -0.16), level.title, INK)
			anchor = Vector3(0.03, FLOOR + 0.09, -0.08)
		"barrier", "reach", "expose", "sample":
			_box(root, Vector3(0.08, FLOOR + 0.001, 0), Vector3(0.40, 0.002, 0.37), Color("#63516f"))
			reward = _sign(root, Vector3(0.11, FLOOR + 0.17, -0.16), level.title, INK)
			anchor = Vector3(0.09, FLOOR + 0.12, 0)
			match level.challenge:
				"barrier":
					field.sequence = [_phase(0.15, [["max_height", 0.155, 1.0, "kit_gripper_base"]]), _phase(0.8, [["max_height", 0, 0.13, "kit_gripper_base"]]), _phase(0.5, [["max_height", 0.155, 1.0, "kit_gripper_base"]])]
					_box(root, Vector3(0.10, FLOOR + 0.022, -0.10), Vector3(0.13, 0.04, 0.046), GOLD)
				"reach":
					field.tool_zone = Vector3(0.0378, 0.1727, 0.0316)
					_sphere(root, field.tool_zone, 0.025)
					_obstacle(stage, Vector3(0.20, 0.115, -0.10), Vector3(0.015, 0.13, 0.10), INK)
				"expose":
					field.sequence = [_phase(0.4, [["max_height", 0.09, 0.13, "kit_gripper_base"], ["led_lit", 0.5, 1]]), _phase(0, [["max_height", 0.135, 0.145, "kit_gripper_base"], ["led_lit", 0, 0.05]]), _phase(0.4, [["max_height", 0.155, 1, "kit_gripper_base"], ["led_lit", 0.5, 1]])]
					for y: float in [0.12, 0.155]:
						_box(root, Vector3(0.14, y, -0.065), Vector3(0.13, 0.005, 0.035), TEAL)
				"sample":
					_install_sample(stage, root, field)
					field.sequence = [_phase(0, [["object_lift", 0.035, 1]]), _phase(0.5, [["sample_in_cup", 1, 1]])]
		"park", "reverse":
			var bay := Rect2(-0.60, -0.16, 0.34, 0.32) if level.challenge == "reverse" else Rect2(0.35, -0.16, 0.15, 0.32)
			field.parking = bay
			_floor_tile(root, bay, Color("#278879"))
			anchor = Vector3(bay.get_center().x, FLOOR + 0.07, 0)
			reward = _sign(root, anchor + Vector3(0, 0, -0.18), level.title, INK)
			if level.challenge == "reverse":
				_obstacle(stage, Vector3(-0.64, FLOOR + 0.07, 0), Vector3(0.04, 0.14, 0.38), INK)
				_obstacle(stage, Vector3(0.21, FLOOR + 0.05, 0.17), Vector3(0.12, 0.10, 0.028), GOLD)
				field.reverse_entry = bay.end.x + 0.05
			else:
				field.spawn_limit = 0.32
		"brake", "beacon_stop", "correct", "dock":
			var x: float = 0.8
			if level.challenge == "correct":
				x = 0.74 if trial == 0 else 0.26
			elif level.challenge == "dock":
				x = 0.60 if trial == 0 else 1.0
			stage.install_wall(x)
			_lane(root, x)
			_floor_tile(root, Rect2(x - 0.12, -0.14, 0.05, 0.28), TEAL)
			anchor = Vector3(x - 0.08, FLOOR + 0.065, -0.10)
			reward = _sign(root, Vector3(x, FLOOR + 0.12, 0.17), level.title, INK)
			field.spawn_limit = 0.19
			if level.challenge == "beacon_stop":
				field.sequence = [_phase(0, [["min_x", 0.035, 3], ["led_lit", 0, 0.05]]), _phase(0.5, [["wall_distance", 0.05, 0.10], ["robot_speed", 0, 0.015], ["led_lit", 0.5, 1]])]
		"mat", "strips", "filter", "reflect":
			var strips: Array[Rect2] = [Rect2(0.44, -0.19, 0.12, 0.38)]
			if level.challenge == "strips":
				strips = [Rect2(0.23, -0.19, 0.065, 0.38), Rect2(0.40, -0.19, 0.065, 0.38), Rect2(0.60, -0.19, 0.15, 0.38)]
			elif level.challenge == "filter":
				strips.push_front(Rect2(0.23, -0.19, 0.008 if trial == 0 else 0.013, 0.38))
			elif level.challenge == "reflect":
				strips = [Rect2(-0.17, -0.19, 0.34, 0.38)]
				field.reference_dark = trial == 0
			for stripe: Rect2 in strips:
				var dark: bool = level.challenge != "reflect" or field.reference_dark
				_floor_tile(root, stripe, Color("#24232f") if dark else Color("#fafaf0"))
				var tile: StaticBody3D = _obstacle(stage, Vector3(stripe.get_center().x, FLOOR + 0.0015, stripe.get_center().y), Vector3(stripe.size.x, 0.001, stripe.size.y), Color("#24232f") if dark else Color("#fafaf0"), false)
				tile.set_meta(&"stage_reflectivity", 0.025 if dark else 0.95)
			field.eye_zone = strips.back()
			field.strips = strips
			anchor = Vector3(strips.back().get_center().x, FLOOR + 0.08, 0)
			reward = _sign(root, anchor + Vector3(0, 0, -0.19), level.title, INK)
		"turn":
			_floor_tile(root, Rect2(-0.16, -0.16, 0.32, 0.32), Color("#835286"))
			_box(root, Vector3(0, FLOOR + 0.03, -0.18), Vector3(0.26, 0.06, 0.028), GOLD)
			reward = _sign(root, Vector3(0, FLOOR + 0.09, -0.16), level.title, INK)
			anchor = Vector3(0, FLOOR + 0.08, -0.10)
		"ramp":
			var ramp: PartDef = load("res://assets/construction_kit/parts/kit_env_ramp_10.tres")
			var body := StaticBody3D.new()
			body.name = "stage_wall_ramp"
			stage.add_child(body)
			body.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.39, FLOOR, 0))
			var ramp_mesh := MeshInstance3D.new()
			ramp_mesh.mesh = ramp.mesh
			body.add_child(ramp_mesh)
			# A continuous profile avoids the duplicate contact edge at the crest.
			var shape := ConvexPolygonShape3D.new()
			var profile := PackedVector3Array()
			for z: float in [-0.17, 0.17]:
				for point: Vector2 in [Vector2(0.19, FLOOR), Vector2(0.59, FLOOR + 0.07053), Vector2(0.99, FLOOR + 0.07053), Vector2(0.99, FLOOR)]:
					profile.append(body.transform.affine_inverse() * Vector3(point.x, point.y, z))
			shape.points = profile
			var collider := CollisionShape3D.new()
			collider.shape = shape
			body.add_child(collider)
			_box(root, Vector3(0.79, FLOOR + 0.035265, 0), Vector3(0.40, 0.07053, 0.34), Color("#496469"))
			field.parking = Rect2(0.59, -0.125, 0.30, 0.25)
			field.sequence = [_phase(0.1, [["chassis_height", 0.08, 0.125]]),
				_phase(0.5, [["platform_wheels", 1, 1], ["robot_speed", 0, 0.015]])]
			anchor = Vector3(0.79, 0.19, 0)
			reward = _sign(root, anchor + Vector3(0, 0, -0.16), level.title, INK)
		"ticket", "doorbell":
			_lane(root, 0.4)
			var center_y: float = FLOOR + 0.055 if level.challenge == "ticket" else 0.179
			var height: float = 0.11 if level.challenge == "ticket" else 0.020
			var plate: StaticBody3D = _obstacle(stage, Vector3(0.415, center_y, 0), Vector3(0.025, height, 0.32), Color("#bd6b4a"))
			plate.set_meta(&"campaign_contact", &"service_plate")
			anchor = Vector3(0.40, 0.16, 0)
			reward = _sign(root, anchor, level.title, INK)
			field.spawn_limit = 0.26
			field.button_target = &"service_plate"
			field.button_light_only = level.challenge == "doorbell"
			var end_checks: Array = [["button_contact", 0, 0], ["wired_light", 0, 0.05]]
			if level.challenge == "ticket":
				end_checks.append_array([["spawn_distance", 0, 0.08], ["robot_speed", 0, 0.015]])
			field.sequence = [_phase(0.1, [["button_contact", 0, 0], ["wired_light", 0, 0.05]]),
				_phase(0.3 if level.challenge == "ticket" else 0.4, [["button_contact", 1, 1], ["wired_light", 0.5, 1]]),
				_phase(0.5 if level.challenge == "ticket" else 0.3, end_checks)]
		"pier", "hysteresis", "carry", "pointer":
			var scenery: Dictionary = FieldMissionScenery.install(level.id, level.title, root, trial)
			field = scenery.field
			anchor = scenery.anchor
			reward = scenery.sign
	stage.mission_anchor = anchor
	stage.mission_sign = reward
	stage.mission_field = field
	return field


## The supplied bench owns the ball and cup. Learners cannot drag them into a winning pose.
static func _install_sample(stage: StageLevel, root: Node3D, field: Dictionary) -> void:
	var layout: ConnectionGraph = ClawCranePreset.build()
	var props := ConnectionGraph.new()
	for id: StringName in [&"kit_env_ball", &"kit_env_cup"]:
		var entry: Dictionary = layout.parts[BeginnerBuilds._first(layout, id)].duplicate()
		props.parts.append(entry)
	props.parts[1].transform.origin.z = -0.237
	var pickup: Vector3 = props.parts[0].transform.origin
	var rig := RunMode.new()
	rig.name = "SpecimenBench"
	root.add_child(rig)
	rig.build(props)
	rig.bodies[0].freeze = true
	rig.bodies[0].continuous_cd = true
	rig.bodies[0].linear_damp = 0.45
	field.sample_rig = String(rig.get_path())
	field.sample_origin = pickup
	# A low cradle stops idle rolling without squeezing the sphere or touching the jaws.
	for edge: Vector2 in [Vector2(0.020, 0), Vector2(-0.020, 0), Vector2(0, 0.020), Vector2(0, -0.020)]:
		var along_x: bool = edge.x != 0.0
		var lip_size := Vector3(0.004 if along_x else 0.038, 0.007, 0.038 if along_x else 0.004)
		_obstacle(stage, Vector3(pickup.x + edge.x, FLOOR + 0.0035, pickup.z + edge.y), lip_size, GOLD)
	_obstacle(stage, Vector3(0.207, FLOOR + 0.035, -0.07), Vector3(0.18, 0.07, 0.014), INK)


static func sample_payloads(stage: StageLevel, running: bool) -> Array[RigidBody3D]:
	var payloads: Array[RigidBody3D] = []
	if not is_instance_valid(stage) or not stage.mission_field.has("sample_rig"):
		return payloads
	var rig: RunMode = stage.get_node_or_null(NodePath(stage.mission_field.sample_rig)) as RunMode
	if rig == null or not rig.is_built():
		return payloads
	var ball: RigidBody3D = rig.bodies[0]
	ball.freeze = not running
	ball.global_position = stage.mission_field.sample_origin
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	if running:
		payloads.append(ball)
	return payloads


static func _lane(parent: Node3D, end_x: float) -> void:
	_box(parent, Vector3(end_x * 0.5, FLOOR + 0.001, 0), Vector3(end_x + 0.27, 0.001, 0.32), INK)
	for i: int in 12:
		_box(parent, Vector3(end_x, FLOOR + 0.002, (float(i) - 5.5) * 0.024),
			Vector3(0.016, 0.001, 0.022), GOLD if i % 2 == 0 else Color.WHITE)


static func _phase(seconds: float, checks: Array) -> Dictionary:
	return {"seconds": seconds, "checks": checks}


static func _floor_tile(parent: Node3D, area: Rect2, color: Color) -> void:
	var mid: Vector2 = area.get_center()
	_box(parent, Vector3(mid.x, FLOOR + 0.001, mid.y), Vector3(area.size.x, 0.001, area.size.y), color)


static func _obstacle(parent: Node3D, center: Vector3, size: Vector3, color: Color, wall: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "stage_wall_%d" % parent.get_child_count() if wall else "reflective_surface_%d" % parent.get_child_count()
	body.collision_layer = 3 if wall else 4
	body.collision_mask = 1 if wall else 0
	parent.add_child(body)
	body.position = center
	_box(body, Vector3.ZERO, size, color)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	return body


static func _sphere(parent: Node3D, center: Vector3, radius: float) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 1.0, 0.6, 0.35)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sphere.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = sphere
	visual.position = center
	parent.add_child(visual)


static func _sign(parent: Node3D, center: Vector3, title: String, color: Color) -> MeshInstance3D:
	var sign: MeshInstance3D = _box(parent, center, Vector3(0.17, 0.036, 0.005), color)
	var caption := Label3D.new()
	caption.text = parent.tr(title)
	caption.pixel_size = 0.00024
	caption.font_size = 36
	caption.outline_size = 8
	caption.position.z = 0.003
	caption.no_depth_test = false
	caption.set_meta(&"mission_caption", title)
	sign.add_child(caption)
	return sign


static func _box(parent: Node3D, center: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	box.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = box
	visual.position = center
	parent.add_child(visual)
	return visual
