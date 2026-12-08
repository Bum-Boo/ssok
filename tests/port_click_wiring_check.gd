extends SceneTree

var _checks: int
var _failures: int


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1440, 900)
	StageProgress.path = "user://port_click_wiring_%d.json" % OS.get_process_id()
	for id: String in ["light-on", "finish-line", "raise-flag"]:
		await _check_stage(id)
	await _check_dual_projection()
	DirAccess.remove_absolute(StageProgress.path)
	print("port_click_wiring_check: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)


func _check_stage(id: String) -> void:
	var workshop: Node3D = load("res://scenes/main.tscn").instantiate()
	var level: Dictionary = StageLevels.find(id)
	workshop.session = {"mode": "stage", "level": level}
	root.add_child(workshop)
	await process_frame
	# This fixture jumps straight to wiring after assembly, so the opening overview is over.
	if is_instance_valid(workshop._overview):
		workshop._overview.dismiss()
	var assembly: AssemblyMode = workshop.assembly
	var wires: PortWireController = workshop._port_wire
	var answer: ConnectionGraph = workshop._coach_answer
	var practice: ConnectionGraph = assembly.graph
	var assembled := ConnectionGraph.new()
	assembled.parts.assign(answer.parts.duplicate(true))
	var missing: Array[Dictionary] = []
	for link: Dictionary in answer.links:
		var port: Port = RunMode._port(answer.parts[link.a_part].part_def, link.a_port)
		var a: Dictionary = {"part": StageLevels.live_index(answer, link.a_part, practice), "port": link.a_port}
		var b: Dictionary = {"part": StageLevels.live_index(answer, link.b_part, practice), "port": link.b_port}
		# Seed the completed mechanical exercise and pre-wired starter links.
		if port.kind == Port.Kind.MECH or StageTutorials.has_wire(practice, a, b):
			assembled.links.append(link.duplicate())
		else:
			missing.append(link)
	workshop._load_preset(assembled, level.starter_code, "")
	for frame: int in 5:
		await process_frame
	_expect(missing.size() >= 2, id + " fixture contains the open learning circuit")
	_expect(workshop.highlight.projected_world_labels().size() == 2, id + " coach projects a two-port wiring pair")
	if id == "finish-line":
		var driver: int = BeginnerBuilds._first(assembly.graph, &"motor_driver")
		var power: Dictionary = {"part": driver, "port": &"power_out"}
		var motor: Dictionary = {"part": driver, "port": &"motor_2"}
		_expect(wires.port_world_position(power) != wires.port_world_position(motor), "coincident driver terminals have distinct pick rings")
	var poses: Array[Transform3D] = []
	for part: PartNode in assembly._part_nodes:
		poses.append(part.global_transform)

	var starts: Array[Dictionary] = []
	var connections: Array[Array] = []
	var rejections: Array[String] = []
	var hover: Array[Dictionary] = []
	var cancellations: Array[bool] = []
	wires.port_wire_started.connect(func(endpoint: Dictionary) -> void: starts.append(endpoint))
	wires.port_wire_connected.connect(func(first: Dictionary, second: Dictionary) -> void: connections.append([first, second]))
	wires.port_wire_rejected.connect(func(reason: String) -> void: rejections.append(reason))
	wires.port_hovered.connect(func(endpoint: Dictionary) -> void: hover.append(endpoint))
	wires.port_wire_cancelled.connect(func() -> void: cancellations.append(true))

	if id == "light-on":
		await _check_rejections(workshop, rejections, cancellations)
		starts.clear()
	var initial: int = assembly.graph.links.size()
	for link: Dictionary in missing:
		var a: Dictionary = {"part": link.a_part, "port": link.a_port}
		var b: Dictionary = {"part": link.b_part, "port": link.b_port}
		var previous: int = starts.size()
		_expect(await _click_port(workshop, a), id + " click reaches " + str(a))
		_expect(starts.size() == previous + 1 and starts.back() == a, id + " emits the actual first port")
		_expect(wires.get_node("HeldWire").visible, id + " shows the pending 3D line")
		_expect(await _click_port(workshop, b), id + " click reaches " + str(b))
		_expect(StageTutorials.has_wire(assembly.graph, a, b), id + " commits the expected electrical pair")
		_expect(not wires.get_node("HeldWire").visible, id + " clears the pending line after commit")
	_expect(connections.size() == missing.size() and assembly.graph.links.size() == initial + missing.size(),
		id + " completes all missing wires using viewport clicks")
	if not missing.is_empty():
		var connected: Dictionary = missing.back()
		_expect(await _click_port(workshop, {"part": connected.a_part, "port": connected.a_port})
			and rejections.back() == "This port already has a wire.", id + " occupied ring emits its specific rejection")
	_expect(hover.any(func(endpoint: Dictionary) -> bool: return not endpoint.is_empty()), id + " emits hover endpoints")
	for index: int in poses.size():
		_expect(assembly.graph.parts[index].transform == poses[index] and assembly._part_nodes[index].global_transform == poses[index],
			id + " preserves exact position and rotation of part %d" % index)
	_expect(assembly.undo() and assembly.graph.links.size() == initial + missing.size() - 1, id + " wire participates in Undo")
	_expect(assembly.redo() and assembly.graph.links.size() == initial + missing.size(), id + " wire participates in Redo")
	workshop.free()
	await process_frame


func _check_rejections(workshop: Node3D, rejections: Array[String], cancellations: Array[bool]) -> void:
	var assembly: AssemblyMode = workshop.assembly
	var initial: int = assembly.graph.links.size()
	var board: int = BeginnerBuilds._first(assembly.graph, &"microbit")
	var battery: int = BeginnerBuilds._first(assembly.graph, &"battery_holder_4aa")
	_expect(await _click_port(workshop, {"part": battery, "port": &"power_out"}), "pick up the battery's power port")
	_expect(await _click_port(workshop, {"part": board, "port": &"pin_0"}), "click a signal port while holding power")
	_expect(rejections == ["Power and signal ports connect separately."], "wrong kind emits a specific rejection key")
	_expect(assembly.graph.links.size() == initial and workshop._port_wire.get_node("HeldWire").visible, "failed click keeps the held wire and graph")
	_key(KEY_ESCAPE)
	_expect(cancellations.size() == 1 and not workshop._port_wire.get_node("HeldWire").visible, "Esc cancels only the held wire")
	_expect(await _click_port(workshop, {"part": board, "port": &"power_in"}), "pick up the board power input")
	_expect(await _click_port(workshop, {"part": board, "port": &"pin_0"}), "click another pin on the same part")
	_expect(rejections.back() == "Choose a port on another part." and assembly.graph.links.size() == initial,
		"same part emits a reason without adding a link")
	_key(KEY_ESCAPE)


func _click_port(workshop: Node3D, endpoint: Dictionary) -> bool:
	var wires: PortWireController = workshop._port_wire
	var camera: Camera3D = root.get_camera_3d()
	var point: Variant = wires.port_world_position(endpoint)
	if point is not Vector3:
		return false
	for attempt: int in 8:
		var position: Vector2 = camera.unproject_position(point)
		_motion(position)
		if not camera.is_position_behind(point) and workshop._camera_framing_rect().has_point(position) \
				and root.gui_get_hovered_control() == null and wires.port_at(position) == endpoint:
			_button(MOUSE_BUTTON_LEFT, true, position)
			_button(MOUSE_BUTTON_LEFT, false, position)
			return true
		var pad: Control = workshop._ui_root.get_node("CameraPad")
		var clockwise: Button = pad.get_child(0).get_child(7 if attempt == 3 else 1)
		var rotate: Vector2 = clockwise.get_global_rect().get_center()
		_motion(rotate)
		_button(MOUSE_BUTTON_LEFT, true, rotate)
		_button(MOUSE_BUTTON_LEFT, false, rotate)
		await process_frame
	if not camera.is_position_behind(point):
		var screen: Vector2 = camera.unproject_position(point)
		print("Unreachable projected port ", endpoint, " at ", screen, " in ", workshop._camera_framing_rect(),
			" picked ", wires.port_at(screen), " hovered ", root.gui_get_hovered_control())
	return false


func _check_dual_projection() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position.z = 2.0
	camera.make_current()
	var highlight := GuideHighlight.new()
	highlight.camera = camera
	root.add_child(highlight)
	var first := Vector3(-0.4, 0.2, 0.0)
	var second := Vector3(0.3, -0.1, 0.0)
	highlight.world_point = first
	highlight.refresh()
	_expect(highlight.projected_world_labels().size() == 1 and highlight.projected_world_labels()[0].text == tr("Here"),
		"legacy single point still projects with its original label")
	highlight.world_points = [{"point": first, "label": "① Click here"}, {"point": second, "label": "② Connect here"}]
	highlight.refresh()
	var labels: Array[Dictionary] = highlight.projected_world_labels()
	_expect(labels.size() == 2, "dual guide draws both world labels")
	if labels.size() == 2:
		_expect(labels[0].position.is_equal_approx(camera.unproject_position(first))
			and labels[1].position.is_equal_approx(camera.unproject_position(second)), "each label projects its own world point")
		var right_half := Rect2(Vector2(root.size.x * 0.5, 0.0), Vector2(root.size.x * 0.5, root.size.y))
		highlight.world_area = func() -> Rect2: return right_half
		highlight.refresh()
		labels = highlight.projected_world_labels()
		_expect(labels.size() == 1 and labels[0].text == tr("② Connect here"), "workspace clipping keeps the remaining endpoint")
	for locale: String in SsokLocale.LOCALES:
		SsokLocale.select_locale(locale, false)
		highlight.world_area = Callable()
		highlight.refresh()
		labels = highlight.projected_world_labels()
		_expect(labels.size() == 2 and labels[0].text == tr("① Click here") and labels[1].text == tr("② Connect here"),
			locale + " renders localized dual labels")
	highlight.free()
	camera.free()


func _motion(position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	root.push_input(event)


func _button(index: MouseButton, pressed: bool, position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = index
	event.pressed = pressed
	root.push_input(event)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
