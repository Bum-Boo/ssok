class_name PortWireController
extends Node3D

## The held endpoint and its previews are transient. AssemblyMode owns every wire edit.
signal port_wire_started(endpoint: Dictionary)
signal port_wire_connected(first: Dictionary, second: Dictionary)
signal port_wire_cancelled
signal port_wire_rejected(reason_key: String)
signal port_hovered(endpoint: Dictionary)

const PORT_RADIUS_PX := 6.0
const CABLE_HALF_WIDTH_PX := 1.25
const COINCIDENT_PORT_SPACING := 0.008

var _assembly: AssemblyMode
var _camera: Camera3D
var _source: Dictionary = {}
var _hover: Dictionary = {}
var _endpoints: Array[Dictionary] = []
var _occupied: Dictionary = {}
var _compatible: Dictionary = {}
var _local_centers: Dictionary = {}
var _ring_state: Array = []
var _rings: MultiMeshInstance3D
var _line: MeshInstance3D
var _ribbon := ImmediateMesh.new()
var _line_material: StandardMaterial3D


func _init(assembly: AssemblyMode, camera: Camera3D) -> void:
	_assembly = assembly
	_camera = camera
	name = "PortWireController"
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = PortIndicators.ring_mesh()
	var ring_material: StandardMaterial3D = _preview_material()
	ring_material.vertex_color_use_as_albedo = true
	_rings = MultiMeshInstance3D.new()
	_rings.name = "ElectricalPortRings"
	_rings.multimesh = instances
	_rings.material_override = ring_material
	_rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rings)
	_line_material = _preview_material()
	_line = MeshInstance3D.new()
	_line.name = "HeldWire"
	_line.mesh = _ribbon
	_line.material_override = _line_material
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)


func _ready() -> void:
	_assembly.graph_changed.connect(_refresh_graph)
	_assembly.placement_changed.connect(_cancel_if_disabled)
	_assembly.transform_active_changed.connect(func(_active: bool) -> void: _cancel_if_disabled())
	get_window().focus_exited.connect(cancel_wire)
	_refresh_graph()


func _process(_delta: float) -> void:
	var active: bool = _can_wire()
	_rings.visible = active
	if not active:
		cancel_wire()
		_update_hover({})
		return
	_refresh_rings()
	if get_viewport().gui_get_hovered_control() != null:
		_update_hover({})
	_refresh_line(get_viewport().get_mouse_position())


func _unhandled_input(event: InputEvent) -> void:
	if not _can_wire():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not _source.is_empty():
		cancel_wire()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		_update_hover(port_at(event.position) if get_viewport().gui_get_hovered_control() == null else {})
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.alt_pressed and get_viewport().gui_get_hovered_control() == null:
		var endpoint: Dictionary = port_at(event.position)
		if endpoint.is_empty():
			return
		get_viewport().gui_release_focus()
		get_viewport().set_input_as_handled()
		_click_port(endpoint, event.position)


func _can_wire() -> bool:
	return _assembly.is_visible_in_tree() and _assembly.process_mode != Node.PROCESS_MODE_DISABLED \
		and not _assembly.placement_active and not _assembly.transform_active \
		and (_assembly.navigation == null or _assembly.navigation.navigation_enabled)


func cancel_wire() -> void:
	if _source.is_empty():
		return
	_source.clear()
	_compatible.clear()
	_line.hide()
	port_wire_cancelled.emit()


func _cancel_if_disabled() -> void:
	if not _can_wire():
		cancel_wire()


func _click_port(endpoint: Dictionary, screen_position: Vector2) -> void:
	if _source.is_empty():
		if _is_occupied(endpoint):
			port_wire_rejected.emit("This port already has a wire.")
			return
		_source = endpoint.duplicate()
		_compatible.clear()
		for target: Dictionary in _endpoints:
			if _assembly.wire_rejection(_source.part, _source.port, target.part, target.port).is_empty():
				_compatible[[target.part, target.port]] = true
		_refresh_line(screen_position)
		port_wire_started.emit(endpoint)
		return
	var first: Dictionary = _source
	var reason: String = _assembly.wire_rejection(first.part, first.port, endpoint.part, endpoint.port)
	if not reason.is_empty():
		port_wire_rejected.emit(reason)
		return
	_source = {}
	if _assembly.connect_wire(first.part, first.port, endpoint.part, endpoint.port):
		_line.hide()
		port_wire_connected.emit(first, endpoint)
	else:
		_source = first
		port_wire_rejected.emit("These ports do not match.")


func _update_hover(endpoint: Dictionary) -> void:
	if endpoint != _hover:
		_hover = endpoint.duplicate()
		port_hovered.emit(endpoint)


func _refresh_graph() -> void:
	cancel_wire()
	_update_hover({})
	_endpoints.clear()
	_occupied.clear()
	_local_centers.clear()
	_ring_state.clear()
	for link: Dictionary in _assembly.graph.links:
		_occupied[[link.a_part, link.a_port]] = true
		_occupied[[link.b_part, link.b_port]] = true
	for index: int in _assembly.graph.parts.size():
		var at_position: Dictionary = {}
		for port: Port in _assembly.graph.parts[index].part_def.ports:
			if port.kind == Port.Kind.ELEC:
				_endpoints.append({"part": index, "port": port.id})
				if not at_position.has(port.local_position):
					at_position[port.local_position] = []
				at_position[port.local_position].append(port)
		for group: Array in at_position.values():
			for slot: int in group.size():
				var port: Port = group[slot]
				var normal: Vector3 = port.local_normal.normalized()
				var tangent: Vector3 = normal.cross(Vector3.FORWARD).normalized()
				if tangent.is_zero_approx():
					tangent = Vector3.RIGHT
				# Some catalog pins share a terminal location. Fan out the pick rings
				# on the face while preserving the authored graph and cable endpoints.
				var spacing: float = (slot - (group.size() - 1) * 0.5) * COINCIDENT_PORT_SPACING
				_local_centers[[index, port.id]] = port.local_position + normal * PortIndicators.FACE_OFFSET + tangent * spacing


## Use the same offset for drawing, ray picking, and coach labels.
func port_world_position(endpoint: Dictionary) -> Variant:
	var index: int = endpoint.get("part", -1)
	var center: Variant = _local_centers.get([index, endpoint.get("port", &"")])
	if center is not Vector3:
		return null
	var pose: Transform3D = _assembly.graph.parts[index].transform
	return _assembly.to_global(pose * center)


func port_at(screen_position: Vector2) -> Dictionary:
	var origin: Vector3 = _camera.project_ray_origin(screen_position)
	var direction: Vector3 = _camera.project_ray_normal(screen_position)
	var nearest: float = INF
	var front: float = INF
	var result: Dictionary = {}
	for endpoint: Dictionary in _endpoints:
		var point: Variant = port_world_position(endpoint)
		if point is not Vector3 or _camera.is_position_behind(point):
			continue
		var radius: float = PortIndicators.world_radius_at(_camera, point, PORT_RADIUS_PX)
		var offset: Vector3 = point - origin
		var along: float = offset.dot(direction)
		var perpendicular: float = (offset - direction * along).length_squared()
		if along <= 0.0 or perpendicular > radius * radius:
			continue
		var pixels: float = _camera.unproject_position(point).distance_squared_to(screen_position)
		var entry: float = along - sqrt(maxf(0.0, radius * radius - perpendicular))
		# Prefer the closest ring centre when adjacent pins have overlapping hit spheres.
		if pixels < nearest or (is_equal_approx(pixels, nearest) and entry < front):
			nearest = pixels
			front = entry
			result = endpoint
	return result.duplicate()


func _is_occupied(endpoint: Dictionary) -> bool:
	return _occupied.has([endpoint.part, endpoint.port])


func _refresh_rings() -> void:
	var state: Array = [_camera.global_transform, _camera.size, _camera.fov, _camera.projection,
		_camera.keep_aspect, _camera.h_offset, _camera.v_offset, get_viewport().get_visible_rect(),
		_source.duplicate(), _hover.duplicate(), SsokTheme.ACCENT, SsokTheme.POWER_WIRE, SsokTheme.SIGNAL_WIRE]
	if state == _ring_state:
		return
	_ring_state = state
	var poses: Array[Transform3D] = []
	var colors: Array[Color] = []
	var face := Basis(_camera.global_basis.x, _camera.global_basis.z, -_camera.global_basis.y)
	for endpoint: Dictionary in _endpoints:
		var point: Variant = port_world_position(endpoint)
		if point is not Vector3 or _camera.is_position_behind(point):
			continue
		var radius: float = PortIndicators.world_radius_at(_camera, point, PORT_RADIUS_PX)
		poses.append(Transform3D(face.scaled(Vector3.ONE * radius / PortIndicators.HALO_OUTER_RADIUS), to_local(point)))
		var color: Color = _port_color(endpoint)
		if endpoint == _source or endpoint == _hover and _source.is_empty() and not _is_occupied(endpoint):
			color = SsokTheme.ACCENT
		elif not _source.is_empty():
			var compatible: bool = _compatible.has([endpoint.part, endpoint.port])
			color = Color(color.lightened(0.35), 1.0) if compatible else Color(color, 0.22)
		else:
			color.a = 0.3 if _is_occupied(endpoint) else 0.78
		colors.append(color)
	if _rings.multimesh.instance_count != poses.size():
		_rings.multimesh.instance_count = poses.size()
	for index: int in poses.size():
		_rings.multimesh.set_instance_transform(index, poses[index])
		_rings.multimesh.set_instance_color(index, colors[index])


func _refresh_line(screen_position: Vector2) -> void:
	var start: Variant = port_world_position(_source)
	_line.visible = start is Vector3 and not _camera.is_position_behind(start)
	if not _line.visible:
		return
	var plane := Plane(_camera.global_basis.z, start)
	var finish: Variant = plane.intersects_ray(_camera.project_ray_origin(screen_position), _camera.project_ray_normal(screen_position))
	_ribbon.clear_surfaces()
	if finish is not Vector3:
		return
	var direction: Vector3 = (finish - (start as Vector3)).normalized()
	var width: float = PortIndicators.world_radius_at(_camera, start, CABLE_HALF_WIDTH_PX)
	var side: Vector3 = direction.cross(_camera.global_basis.z).normalized() * width
	if side.is_zero_approx():
		return
	_line_material.albedo_color = _port_color(_source)
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	_ribbon.surface_add_vertex(to_local(start + side))
	_ribbon.surface_add_vertex(to_local(start - side))
	_ribbon.surface_add_vertex(to_local(finish + side))
	_ribbon.surface_add_vertex(to_local(finish - side))
	_ribbon.surface_end()


func _port_color(endpoint: Dictionary) -> Color:
	return WireVisuals.wire_color(WireVisuals.is_power_port(_assembly.electrical_port(endpoint.part, endpoint.port)))


func _preview_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.render_priority = 2
	return material
