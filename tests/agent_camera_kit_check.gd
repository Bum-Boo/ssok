extends SceneTree

var _failures: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var graph: ConnectionGraph = RoverPreset.build()
	var config: Dictionary = AgentCameraLoop.robot_configuration(graph)
	_check(not config.is_empty(), "stock kit rover is eligible without car_chassis")
	if not config.is_empty():
		_check(not config.legacy and config.pins.size() == 2, "two distinct wheel channels are eligible")
		_check(graph.parts[config.camera_part].part_def.id == &"hc_sr04", "camera follows the mounted sonar")
		var pose: Transform3D = graph.parts[config.camera_part].transform * config.mount
		_check((-pose.basis.z).dot(Vector3.RIGHT) > 0.99, "camera faces the kit rover's forward direction")
	_check(not AgentCameraLoop.robot_configuration(LegacyProjectFixture.car()).is_empty(), "legacy chassis remains eligible")
	var app: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.assembly.load_graph(graph)
	_check(app.agent_loop.describe().robot_supported, "the real camera panel sees kit eligibility in Edit")
	app.mode_button.button_pressed = true
	_check(app.agent_loop.describe().robot_supported, "kit eligibility survives entering Run")
	_check(app.run_mode.motor_on_pin(0) != null and app.run_mode.motor_on_pin(12) != null, "both eligible graph pins resolve to live motor drives")
	_check(app.agent_loop._bind_robot(), "the camera start path recognizes the built kit rover")
	_check(app.agent_loop._channels.size() == 2 and app.agent_loop._camera_part == config.get("camera_part", -1),
		"start binds both live drive channels and the sonar part")
	_check(app.agent_loop.begin().get("error") == "rendered_desktop_required", "headless still rejects image capture")
	app.mode_button.button_pressed = false

	var wires: Dictionary = Wiring.pin_map(graph)
	var sensor: int = wires[1].part
	var wheel_link: Dictionary = {}
	for link: Dictionary in graph.links.duplicate():
		if link.b_part == sensor or link.a_part == sensor:
			graph.links.erase(link)
		elif link.a_port == &"shaft_left" and graph.parts[link.a_part].part_def.dc_motor:
			wheel_link = link
	_check(AgentCameraLoop.robot_configuration(graph).is_empty(), "a disconnected sensor cannot supply the camera mount")
	var deck: PartDef = graph.parts[0].part_def.duplicate() as PartDef
	graph.parts[0].part_def = deck
	var local_camera: Basis = graph.parts[0].transform.basis.inverse() * Basis(Vector3.UP, -PI / 2.0)
	deck.set_meta(&"camera_mount", Transform3D(local_camera, Vector3.ZERO))
	var mounted: Dictionary = AgentCameraLoop.robot_configuration(graph)
	_check(not mounted.is_empty() and mounted.camera_part == 0, "an authored camera fixture can replace sonar")
	graph.links.erase(wheel_link)
	_check(AgentCameraLoop.robot_configuration(graph).is_empty(), "two wired motors with only one driven wheel are ineligible")
	graph.links.append(wheel_link)
	var spare: PartDef = LegacyProjectFixture.car().parts[0].part_def
	graph.parts.append({"part_def": spare, "transform": Transform3D.IDENTITY})
	_check(not AgentCameraLoop.robot_configuration(graph).get("legacy", true), "a spare legacy chassis does not shadow the eligible rover")
	for link: Dictionary in graph.links.duplicate():
		if link.a_port == &"pin_8" or link.b_port == &"pin_8":
			graph.links.erase(link)
	_check(AgentCameraLoop.robot_configuration(graph).is_empty(), "a missing paired driver input makes one motor ineligible")
	app.free()
	await process_frame
	print("agent_camera_kit_check: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures else 0)


func _check(value: bool, label: String) -> void:
	_checks += 1
	if not value:
		_failures += 1
		push_error(label)
