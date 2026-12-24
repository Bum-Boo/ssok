class_name GalleryField
extends RefCounted

const FLOOR: float = CampaignField.FLOOR
const GOLD: Color = CampaignField.GOLD
const TEAL: Color = CampaignField.TEAL
const INK: Color = CampaignField.INK
const TUNNEL_IN: float = 0.30
const TUNNEL_OUT: float = 0.55
const TUNNEL_ROOF: float = 0.161
const TUNNEL_HALF_WIDTH: float = 0.155
const BALL_START: Vector3 = Vector3(0.195, FLOOR + 0.0202, -0.010)
# The cup's lower inner face is 1.5 mm below the worktop, so normal floor
# contact penetration cannot put the rolling sphere outside the cup volume.
const CUP_BASE: Vector3 = Vector3(0.55, FLOOR + 0.0785, -0.010)
const TICKET_LEFT: Vector2 = Vector2(0.265, -0.21)
const TICKET_RIGHT: Vector2 = Vector2(0.265, 0.21)
const RIBBON_PATH: Array[Vector2] = [
	Vector2(-0.10, 0), Vector2(0.12, 0), Vector2(0.29, -0.035),
	Vector2(0.47, -0.105), Vector2(0.66, -0.175), Vector2(0.84, -0.20),
	Vector2(1.07, -0.20),
]
const RIBBON_ZONES: Array[Vector2] = [Vector2(0.15, -0.006), Vector2(0.53, -0.129), Vector2(0.93, -0.20)]


static func install(id: String, title: String, root: Node3D, field: Dictionary) -> Dictionary:
	field.gallery_id = id
	var focus: Vector3
	var sign_position: Vector3
	match id:
		"2-5":
			_deck(root, Rect2(-0.21, -0.39, 1.38, 0.60), Color("#b7adc8"))
			for i: int in RIBBON_PATH.size() - 1:
				_strip(root, RIBBON_PATH[i], RIBBON_PATH[i + 1], 0.028, Color("#202332"), 0.025)
			for point: Vector2 in RIBBON_ZONES:
				_ring(root, point, 0.09, GOLD)
			for i: int in 8:
				var height: float = 0.045 + (i % 4) * 0.025
				CampaignField._box(root, Vector3(0.36 + 0.069 * i, FLOOR + height / 2.0, -0.36),
					Vector3(0.065, height, 0.014), [Color("#584d8b"), Color("#9b5489"), Color("#bf746d"), GOLD][i % 4])
			focus = Vector3(0.93, FLOOR + 0.05, -0.20)
			sign_position = Vector3(0.93, FLOOR + 0.095, -0.36)
		"2-6":
			_deck(root, Rect2(-0.19, -0.23, 1.01, 0.46), Color("#525f7e"))
			for i: int in 6:
				_ring(root, Vector2(0.15 + 0.085 * i, BALL_START.z), 0.03, Color("#a9b5d7"))
			_ring(root, Vector2(BALL_START.x, BALL_START.z), 0.047, GOLD)
			var hardware := RunMode.new()
			hardware.name = "MoonExhibit"
			root.add_child(hardware)
			var props := ConnectionGraph.new()
			PresetBuild.add(props, "kit_env_ball", BALL_START)
			PresetBuild.add(props, "kit_env_cup", CUP_BASE, Basis(Vector3.BACK, PI / 2.0))
			hardware.build(props)
			hardware.bodies[0].freeze = true
			# Seat the stationary ball just inside the nominal containment volume.
			# Without the rubber backstop, solver jitter can straddle the hard rim bound.
			CampaignField._obstacle(root, CUP_BASE + Vector3(-0.0055, -0.038, 0),
				Vector3(0.003, 0.080, 0.15), Color("#c3a8ef"))
			field.moon_hardware = String(hardware.get_path())
			focus = CUP_BASE + Vector3(-0.091, 0.05, 0)
			sign_position = Vector3(0.58, FLOOR + 0.18, -0.18)
		"2-10":
			_deck(root, Rect2(-0.20, -0.22, 1.22, 0.44), Color("#526f79"))
			for gate: float in [TUNNEL_IN, TUNNEL_OUT]:
				CampaignField._floor_tile(root, Rect2(gate - 0.008, -TUNNEL_HALF_WIDTH, 0.016, 2 * TUNNEL_HALF_WIDTH), GOLD)
			for side: float in [-1.0, 1.0]:
				CampaignField._obstacle(root, Vector3((TUNNEL_IN + TUNNEL_OUT) / 2.0, (FLOOR + TUNNEL_ROOF) / 2.0,
					side * (TUNNEL_HALF_WIDTH + 0.009)), Vector3(TUNNEL_OUT - TUNNEL_IN, TUNNEL_ROOF - FLOOR, 0.018), Color("#427e8a"))
			var roof: StaticBody3D = CampaignField._obstacle(root, Vector3((TUNNEL_IN + TUNNEL_OUT) / 2.0, TUNNEL_ROOF + 0.006, 0),
				Vector3(TUNNEL_OUT - TUNNEL_IN, 0.012, 2 * TUNNEL_HALF_WIDTH + 0.036), Color(0.24, 0.66, 0.73, 0.42))
			var roof_mesh: MeshInstance3D = roof.get_child(0) as MeshInstance3D
			(roof_mesh.mesh.material as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			CampaignField._box(root, Vector3(TUNNEL_IN - 0.045, (FLOOR + TUNNEL_ROOF) / 2.0, -0.18),
				Vector3(0.012, TUNNEL_ROOF - FLOOR, 0.012), GOLD)
			for tick: int in 5:
				CampaignField._box(root, Vector3(TUNNEL_IN - 0.045, TUNNEL_ROOF - tick * 0.02, -0.168),
					Vector3(0.029 if tick == 0 else 0.019, 0.004, 0.01), Color.WHITE)
			_ring(root, Vector2(0.80, 0), 0.09, TEAL)
			focus = Vector3(0.74, FLOOR + 0.15, 0)
			sign_position = Vector3(0.59, FLOOR + 0.20, -0.20)
		"2-12":
			_deck(root, Rect2(-0.20, -0.41, 0.83, 0.82), Color("#636786"))
			var dark: bool = field.trial == 0
			var ticket: Color = Color("#202331") if dark else Color("#f8f1dd")
			_strip(root, Vector2(-0.12, 0), Vector2(0.12, 0), 0.23, ticket, 0.025 if dark else 0.95)
			_ticket_lane(root, TICKET_LEFT, Color("#30344b"), dark)
			_ticket_lane(root, TICKET_RIGHT, Color("#ece1c4"), not dark)
			var target: Vector2 = TICKET_LEFT if dark else TICKET_RIGHT
			focus = Vector3(target.x, FLOOR + 0.08, target.y)
			sign_position = Vector3(0.35, FLOOR + 0.15, -0.39)
	return {"anchor": focus, "sign": CampaignField._sign(root, sign_position, title, INK)}


static func reset_moon(stage: StageLevel) -> void:
	var hardware: RunMode = stage.get_node_or_null("Markers/MoonExhibit") as RunMode
	if hardware == null or not hardware.is_built():
		return
	var ball: RigidBody3D = hardware.bodies[0]
	ball.freeze = true
	ball.global_transform = Transform3D(Basis.IDENTITY, BALL_START)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO


static func _ticket_lane(root: Node3D, target: Vector2, color: Color, active: bool) -> void:
	_strip(root, Vector2(0.12, signf(target.y) * 0.068), target, 0.165, color)
	_ring(root, target, 0.10, TEAL if active else Color("#b18da4"))
	for side: float in [-1.0, 1.0]:
		CampaignField._box(root, Vector3(target.x + 0.105, FLOOR + 0.045, target.y + side * 0.093),
			Vector3(0.018, 0.09, 0.018), color)
	CampaignField._box(root, Vector3(target.x + 0.105, FLOOR + 0.089, target.y), Vector3(0.023, 0.014, 0.204), color)


static func _deck(root: Node3D, rect: Rect2, color: Color) -> void:
	CampaignField._floor_tile(root, rect, color)


## The raycast layer is separate from wheel contacts. The visual strip and its reflectance
## share a transform, and painted stage decorations never change tire friction.
static func _strip(root: Node3D, a: Vector2, b: Vector2, width: float, color: Color, reflectance: float = -1.0) -> void:
	var center: Vector2 = (a + b) / 2.0
	var length: float = a.distance_to(b)
	var at := Vector3(center.x, FLOOR + 0.002, center.y)
	var size := Vector3(length + 0.003, 0.001, width)
	var segment: Node3D
	if reflectance >= 0.0:
		segment = CampaignField._obstacle(root, at, size, color, false)
		segment.set_meta(&"stage_reflectivity", reflectance)
	else:
		segment = CampaignField._box(root, at, size, color)
	segment.rotation.y = -(b - a).angle()


static func _ring(root: Node3D, center: Vector2, radius: float, color: Color) -> void:
	var mesh := TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius - 0.003
	mesh.rings = 24
	mesh.ring_segments = 6
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.position = Vector3(center.x, FLOOR + 0.0028, center.y)
	root.add_child(ring)
