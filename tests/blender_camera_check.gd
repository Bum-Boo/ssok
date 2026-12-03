extends SceneTree

var _failed: bool = false
var _camera: Camera3D
var _navigation: BlenderCamera
var _editor: CodeEdit
var _pointer := Vector2(450, 250)
var _selected_bounds: AABB = AABB(Vector3(-0.01, 0.02, -0.03), Vector3(0.04, 0.08, 0.06))
var _scene_bounds: AABB = AABB(Vector3(-0.3, 0.0, -0.2), Vector3(0.6, 0.5, 0.4))


func _initialize() -> void:
	call_deferred(&"_run_check")


func _run_check() -> void:
	root.size = Vector2i(1280, 720)
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.look_at_from_position(Vector3(0.2, 0.18, 0.26), Vector3(0.05, 0.09, 0.0))
	_navigation = BlenderCamera.new(_camera)
	_navigation.bounds_provider = func() -> AABB: return _selected_bounds
	_navigation.scene_bounds_provider = func() -> AABB: return _scene_bounds
	root.add_child(_navigation)
	_editor = CodeEdit.new()
	_editor.position = Vector2(900, 0)
	_editor.size = Vector2(380, 720)
	root.add_child(_editor)
	await process_frame
	_check_mouse_navigation()
	_check_views_and_framing()
	_check_reserved_framing()
	_check_focus_and_modal_guards()
	await _check_assembly_input()
	print("blender_camera_check: %s" % ("FAIL" if _failed else "PASS"))
	quit(1 if _failed else 0)


func _check_mouse_navigation() -> void:
	var original: Transform3D = _camera.global_transform
	var pivot_before: Vector3 = _navigation.pivot
	var distance_before: float = _camera.global_position.distance_to(pivot_before)
	_mouse_button(MOUSE_BUTTON_MIDDLE, true)
	_mouse_motion(Vector2(38.0, -21.0))
	_assert(not _camera.global_basis.is_equal_approx(original.basis), "MMB orbit must rotate camera")
	_assert(_navigation.pivot.is_equal_approx(pivot_before), "orbit must preserve pivot")
	_assert(is_equal_approx(_camera.global_position.distance_to(pivot_before), distance_before), "orbit must preserve distance")
	_assert(_camera.global_basis.z.dot((_camera.global_position - pivot_before).normalized()) > 0.999, "orbit must look at pivot")
	_assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "navigation must not capture the pointer")
	var basis_before: Basis = _camera.global_basis
	_mouse_motion(Vector2(30.0, -12.0), true)
	_assert(not _navigation.pivot.is_equal_approx(pivot_before), "Shift+MMB must pan pivot")
	_assert(_camera.global_basis.is_equal_approx(basis_before), "pan must preserve orientation")
	distance_before = _camera.global_position.distance_to(_navigation.pivot)
	_mouse_motion(Vector2(0.0, -20.0), false, true)
	_assert(_camera.global_position.distance_to(_navigation.pivot) < distance_before, "Ctrl+MMB must zoom")
	_mouse_button(MOUSE_BUTTON_MIDDLE, false)
	_assert(not _navigation.is_navigating(), "MMB release must end navigation")
	distance_before = _camera.global_position.distance_to(_navigation.pivot)
	_mouse_button(MOUSE_BUTTON_WHEEL_UP, true)
	_assert(_camera.global_position.distance_to(_navigation.pivot) < distance_before, "wheel up must zoom in")
	_mouse_button(MOUSE_BUTTON_WHEEL_DOWN, true)
	_assert(is_equal_approx(_camera.global_position.distance_to(_navigation.pivot), distance_before), "inverse wheel steps must restore distance")
	original = _camera.global_transform
	_mouse_button(MOUSE_BUTTON_RIGHT, true)
	_mouse_motion(Vector2(4.0, 0.0))
	_assert(_camera.global_transform.is_equal_approx(original), "four pixels still count as a click")
	_mouse_motion(Vector2(30.0, 0.0))
	_assert(not is_equal_approx(_camera.global_basis.z.x, original.basis.z.x), "RMB drag must change yaw")
	original = _camera.global_transform
	_key(KEY_W)
	_mouse_button(MOUSE_BUTTON_RIGHT, false, _pointer)
	_assert(_camera.global_transform.is_equal_approx(original), "WASD remains free of fly navigation")
	_mouse_button(MOUSE_BUTTON_LEFT, true, _pointer, true)
	_mouse_motion(Vector2(30, 0))
	_mouse_button(MOUSE_BUTTON_LEFT, false, _pointer, true)
	_assert(not is_equal_approx(_camera.global_basis.z.x, original.basis.z.x), "Alt+left drag must change yaw")
	original = _camera.global_transform
	var pan := InputEventPanGesture.new()
	pan.position = _pointer
	pan.delta = Vector2(2.0, 0.0)
	root.push_input(pan)
	_assert(not is_equal_approx(_camera.global_basis.z.x, original.basis.z.x), "two-finger swipe must change yaw")
	pivot_before = _navigation.pivot
	basis_before = _camera.global_basis
	pan.shift_pressed = true
	root.push_input(pan)
	_assert(not _navigation.pivot.is_equal_approx(pivot_before) and _camera.global_basis.is_equal_approx(basis_before),
		"Shift+swipe pans without rotating")
	pivot_before = _navigation.pivot
	_mouse_button(MOUSE_BUTTON_RIGHT, true)
	_mouse_motion(Vector2(30, 0), true)
	_mouse_button(MOUSE_BUTTON_RIGHT, false, _pointer)
	_assert(not _navigation.pivot.is_equal_approx(pivot_before) and _camera.global_basis.is_equal_approx(basis_before),
		"Shift+RMB pans without rotating")
	var pinch := InputEventMagnifyGesture.new()
	pinch.position = _pointer
	pinch.factor = 1.2
	distance_before = _camera.global_position.distance_to(_navigation.pivot)
	root.push_input(pinch)
	_assert(_camera.global_position.distance_to(_navigation.pivot) < distance_before, "pinch must zoom")


func _check_views_and_framing() -> void:
	for entry: Array in [[KEY_KP_1, Vector3.BACK], [KEY_KP_3, Vector3.RIGHT], [KEY_KP_7, Vector3.UP]]:
		_key(entry[0])
		_assert(_camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "axis views must be orthographic")
		_assert(_camera.global_basis.z.is_equal_approx(entry[1]), "numpad axis must face the expected direction")
		_key(entry[0], true)
		_assert(_camera.global_basis.z.is_equal_approx(-entry[1]), "Ctrl+numpad must show opposite axis")
	for entry: Array in [[KEY_1, Vector3.BACK], [KEY_3, Vector3.RIGHT], [KEY_7, Vector3.UP]]:
		_key(entry[0])
		_assert(_camera.global_basis.z.is_equal_approx(entry[1]), "number row must select the expected axis")
	_key(KEY_KP_5)
	_assert(_camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "Numpad5 must toggle perspective")
	_key(KEY_KP_5)
	_assert(_camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "Numpad5 must toggle orthographic")
	var size_before: float = _camera.size
	_mouse_button(MOUSE_BUTTON_WHEEL_UP, true)
	_assert(_camera.size < size_before, "orthographic zoom must change view size")
	_key(KEY_KP_PERIOD)
	_assert(_navigation.pivot.is_equal_approx(_selected_bounds.get_center()), "Numpad period must frame selected bounds")
	_assert_bounds_visible(_selected_bounds)
	_key(KEY_HOME)
	_assert(_navigation.pivot.is_equal_approx(_scene_bounds.get_center()), "Home must frame scene bounds")
	_assert(_camera.size > _scene_bounds.size.length(), "framing must include bounds with margin")
	_assert_bounds_visible(_scene_bounds)
	_key(KEY_KP_5)
	_key(KEY_KP_PERIOD)
	_assert_bounds_visible(_selected_bounds)
	_key(KEY_KP_7)
	_mouse_button(MOUSE_BUTTON_MIDDLE, true)
	_mouse_motion(Vector2(8.0, 8.0))
	_mouse_button(MOUSE_BUTTON_MIDDLE, false)
	_assert(_camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "orbiting an axis view must restore perspective")
	_assert(_camera.global_transform.is_finite(), "top-view orbit must remain finite")


func _check_focus_and_modal_guards() -> void:
	_editor.grab_focus()
	var original: Transform3D = _camera.global_transform
	_key(KEY_KP_1)
	_key(KEY_7)
	_key(KEY_HOME)
	_assert(_camera.global_transform.is_equal_approx(original), "focused text editor must keep camera shortcuts")
	_mouse_button(MOUSE_BUTTON_WHEEL_UP, true, Vector2(1000, 100))
	_mouse_button(MOUSE_BUTTON_MIDDLE, true, Vector2(1000, 100))
	_assert(not _navigation.is_navigating(), "middle click over GUI must not start navigation")
	_assert(_camera.global_transform.is_equal_approx(original), "scrolling a GUI panel must not zoom camera")
	_mouse_button(MOUSE_BUTTON_MIDDLE, false, Vector2(1000, 100))
	_mouse_button(MOUSE_BUTTON_MIDDLE, true)
	_assert(root.gui_get_focus_owner() == null, "viewport navigation must release stale GUI focus")
	_mouse_button(MOUSE_BUTTON_MIDDLE, false, Vector2(1000, 100))
	_assert(not _navigation.is_navigating(), "MMB release over GUI must not leave navigation stuck")
	_mouse_motion(Vector2(45.0, 12.0))
	_assert(_camera.global_transform.is_equal_approx(original), "motion after GUI release must not navigate")
	_mouse_button(MOUSE_BUTTON_MIDDLE, true)
	root.focus_exited.emit()
	_assert(not _navigation.is_navigating(), "focus loss must end navigation")
	_mouse_button(MOUSE_BUTTON_MIDDLE, true)
	_navigation.navigation_enabled = false
	_assert(not _navigation.is_navigating(), "modal disable must cancel navigation")
	_mouse_motion(Vector2(60.0, 60.0))
	_mouse_button(MOUSE_BUTTON_WHEEL_UP, true)
	_key(KEY_KP_3)
	_assert(_camera.global_transform.is_equal_approx(original), "modal disable must block all camera inputs")
	_navigation.navigation_enabled = true
	_mouse_button(MOUSE_BUTTON_MIDDLE, false)
	_key(KEY_KP_1)
	_assert(_camera.global_basis.z.is_equal_approx(Vector3.BACK), "navigation must recover after modal editing")


func _check_assembly_input() -> void:
	var assembly := AssemblyMode.new()
	assembly.navigation = _navigation
	root.add_child(assembly)
	var definition: PartDef = load("res://assets/construction_kit/parts/kit_plate_120_80.tres")
	var part: PartNode = assembly.spawn_part(definition, Transform3D.IDENTITY)
	assembly.select_part(part)
	await physics_frame
	await process_frame
	var empty := Vector2(50, 600)
	var before: Basis = _camera.global_basis
	_mouse_button(MOUSE_BUTTON_LEFT, true, empty)
	_mouse_motion(Vector2(30, 0))
	_mouse_button(MOUSE_BUTTON_LEFT, false, _pointer)
	_assert(not is_equal_approx(_camera.global_basis.z.x, before.z.x) and assembly.selected_part == part,
		"empty-floor drag changes yaw without clearing selection")
	_mouse_button(MOUSE_BUTTON_LEFT, true, empty)
	_mouse_motion(Vector2(4, 0))
	_mouse_button(MOUSE_BUTTON_LEFT, false, _pointer)
	_assert(assembly.selected_part == null, "empty-floor movement of four pixels still deselects")
	assembly.begin_place(definition)
	var twist: int = assembly.placement_state().twist
	var distance: float = _camera.global_position.distance_to(_navigation.pivot)
	_mouse_button(MOUSE_BUTTON_WHEEL_UP, true, empty, false, true)
	_assert(_camera.global_position.distance_to(_navigation.pivot) < distance and assembly.placement_state().twist == twist,
		"Ctrl+wheel while placing zooms without turning the part")
	before = _camera.global_basis
	_mouse_button(MOUSE_BUTTON_RIGHT, true, empty)
	_mouse_motion(Vector2(25, 0))
	_mouse_button(MOUSE_BUTTON_RIGHT, false, _pointer)
	_assert(assembly.placement_active and not _camera.global_basis.is_equal_approx(before), "right drag while placing orbits")
	_mouse_button(MOUSE_BUTTON_RIGHT, true, empty)
	OS.delay_msec(210)
	_mouse_button(MOUSE_BUTTON_RIGHT, false, empty)
	_assert(assembly.placement_active, "holding RMB beyond 200 ms does not cancel placement")
	_mouse_button(MOUSE_BUTTON_RIGHT, true, empty)
	_mouse_motion(Vector2(4, 0))
	_mouse_button(MOUSE_BUTTON_RIGHT, false, _pointer)
	_assert(not assembly.placement_active, "short RMB release cancels placement")

	assembly.select_part(part)
	_assert(assembly.begin_transform(&"translate", empty), "advanced transform begins")
	before = _camera.global_basis
	var pose: Transform3D = part.global_transform
	_mouse_button(MOUSE_BUTTON_RIGHT, true, empty)
	_mouse_motion(Vector2(25, 0))
	_mouse_button(MOUSE_BUTTON_RIGHT, false, _pointer)
	_assert(assembly.transform_active and not _camera.global_basis.is_equal_approx(before)
		and part.global_transform.is_equal_approx(pose), "right drag orbits without changing an active transform")
	_mouse_button(MOUSE_BUTTON_RIGHT, true, _pointer)
	_mouse_button(MOUSE_BUTTON_RIGHT, false, _pointer)
	_assert(not assembly.transform_active, "short right click cancels advanced transform")
	_check_snap_extent(assembly)
	assembly.free()


func _check_snap_extent(assembly: AssemblyMode) -> void:
	assembly.load_graph(ConnectionGraph.new())
	var plate := PartDef.new()
	plate.id = &"snap_radius_fixture"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.08, 0.02, 0.08)
	plate.mesh = mesh
	var hole := Port.new()
	hole.id = &"center"
	hole.local_position = Vector3(0, 0.01, 0)
	hole.tag = &"radius_fixture"
	hole.accepts = [&"radius_fixture"]
	plate.ports = [hole]
	var part: PartNode = assembly.spawn_part(plate, Transform3D.IDENTITY)
	_navigation.show_axis(0.0, PI * 0.5)
	_navigation.frame_bounds(part.global_transform * mesh.get_aabb())
	var center: Vector3 = part.get_port_global_position(hole.id)
	var screen: Vector2 = _camera.unproject_position(center)
	assembly.begin_place(plate)
	assembly.update_place_cursor(screen + Vector2(23, 0))
	_assert(assembly.placement_state().target_port == hole.id, "placement targets a compatible hole within 24 screen pixels")
	assembly.update_place_cursor(screen + Vector2(25, 0))
	_assert(assembly.placement_state().target_part == -1, "placement does not snap beyond 24 screen pixels")
	var halo_radius: float = PortIndicators.world_radius_at(_camera, center, 12.0)
	_assert(is_equal_approx(_camera.unproject_position(center + _camera.global_basis.x * halo_radius).distance_to(screen), 12.0),
		"the halo's world radius projects to a 24-pixel diameter")
	assembly.cancel_place()


func _check_reserved_framing() -> void:
	var bounds: AABB = AABB(Vector3(-0.07, 0.05, -0.15), Vector3(0.61, 0.17, 0.19))
	for available: Rect2 in [Rect2(260, 158, 644, 490), Rect2(10, 60, 280, 600)]:
		_navigation.framing_rect_provider = func() -> Rect2: return available
		for keep: Camera3D.KeepAspect in [Camera3D.KEEP_WIDTH, Camera3D.KEEP_HEIGHT]:
			_camera.keep_aspect = keep
			for projection: Camera3D.ProjectionType in [Camera3D.PROJECTION_PERSPECTIVE, Camera3D.PROJECTION_ORTHOGONAL]:
				_camera.projection = projection
				for fov: float in [45.0, 95.0]:
					_camera.fov = fov
					_navigation.frame_bounds(bounds)
					_assert(_navigation.pivot.is_equal_approx(bounds.get_center()), "UI framing preserves the orbit pivot")
					_assert(_camera.unproject_position(bounds.get_center()).distance_to(available.get_center()) < 0.01, "frame center uses the unobscured area")
					for corner: int in 8:
						_assert(available.has_point(_camera.unproject_position(bounds.get_endpoint(corner))), "every framed corner stays outside reserved UI space")
					var ray_origin: Vector3 = _camera.project_ray_origin(available.get_center())
					var ray_direction: Vector3 = _camera.project_ray_normal(available.get_center())
					var plane: Plane = Plane(_camera.global_basis.z, bounds.get_center())
					var hit: Variant = plane.intersects_ray(ray_origin, ray_direction)
					_assert(hit is Vector3 and hit.distance_to(bounds.get_center()) < 0.0001, "picking rays agree with the offset rendered view")
	for invalid: Rect2 in [Rect2(2000, 2000, 10, 10), Rect2(260, 150, -100, 300), Rect2(260, 150, 300, -100), Rect2(260, 150, 0, 0)]:
		_navigation.framing_rect_provider = func() -> Rect2: return invalid
		_navigation.frame_bounds(bounds)
		_assert(is_zero_approx(_camera.h_offset) and is_zero_approx(_camera.v_offset), "invalid or unfinished UI layout falls back to the whole viewport")
	_navigation.framing_rect_provider = Callable()
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.fov = 75.0
	_navigation.frame_bounds(bounds)


func _assert_bounds_visible(bounds: AABB) -> void:
	var viewport_rect: Rect2 = root.get_visible_rect()
	for index: int in range(8):
		var corner: Vector3 = bounds.get_endpoint(index)
		_assert(not _camera.is_position_behind(corner), "framed corners must be in front of camera")
		_assert(viewport_rect.has_point(_camera.unproject_position(corner)), "framed corners must fit the viewport")


func _mouse_button(button: MouseButton, pressed: bool, position: Vector2 = Vector2(450, 250), alt: bool = false, ctrl: bool = false) -> void:
	if pressed:
		_mouse_motion(position - _pointer)
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.position = position
	event.global_position = position
	event.alt_pressed = alt
	event.ctrl_pressed = ctrl
	root.push_input(event)
	if button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN:
		event.pressed = false
		root.push_input(event)


func _mouse_motion(relative: Vector2, shift: bool = false, ctrl: bool = false) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	_pointer += relative
	event.position = _pointer
	event.global_position = _pointer
	event.relative = relative
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	root.push_input(event)


func _key(keycode: Key, ctrl: bool = false) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	event.ctrl_pressed = ctrl
	root.push_input(event)


func _assert(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	_failed = true
