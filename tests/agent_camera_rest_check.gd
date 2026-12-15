extends SceneTree

## Rendered regression: a ready camera must not keep approaching during model latency.
var app: Node3D
var failures: int = 0
var checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _ready_camera(request: Dictionary) -> bool:
	if not (request.get("enabled", false) or request.get("pending", false)):
		_check(false, "Camera request failed: %s" % request)
		return false
	for tick: int in 600:
		if app.agent_loop.state == "ready":
			return true
		if not app.agent_loop.enabled:
			break
		await physics_frame
	_check(false, "Camera/action failed to settle (state=%s, physics_tick=%d, settle_ticks=%d)" % [
		app.agent_loop.state, Engine.get_physics_frames(), app.agent_loop._settle_elapsed])
	return false


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Rendered desktop required")
		quit(1)
		return
	root.size = Vector2i(1600, 1000)
	app = load("res://scenes/main.tscn").instantiate() as Node3D
	root.add_child(app)
	await process_frame
	app._load_preset(LegacyProjectFixture.car(0.6), LegacyProjectFixture.CAR_BRAKE, "")
	app.control_source.select(app.CONTROL_CODE)
	app.mode_button.button_pressed = true
	if not await _ready_camera(app.agent_loop.begin()):
		_finish()
		return
	var body: RigidBody3D = app.run_mode.bodies[0]
	var start: Vector3 = body.global_position
	for step: int in 3:
		var meta: Dictionary = app.agent_loop.metadata
		var action: Dictionary = app.agent_loop.drive_step({"episode_id": meta.episode_id, "frame_id": meta.frame_id,
			"revision": meta.revision, "control_generation": meta.control_generation,
			"action": "forward", "ticks": 25})
		if not await _ready_camera(action):
			_finish()
			return
		if not await _ready_camera(app.agent_loop.observe()):
			_finish()
			return
	_check(body.global_position.x - start.x > 0.03, "Idle regression follows real motor-driven travel")
	var before: Vector3 = body.global_position
	for tick: int in 600:
		await physics_frame
		if not app.agent_loop.enabled or app.agent_loop.state != "ready":
			_check(false, "Idle camera lost ready state at idle tick %d" % (tick + 1))
			_finish()
			return
	var drift: float = body.global_position.distance_to(before)
	print("idle_drift_m=", drift, " delta=", body.global_position - before)
	_check(drift <= 0.002, "Ready camera drifts at most 2mm over 10 seconds")
	app._on_stop_pressed()
	_check(not app.agent_loop.enabled, "Local Stop revokes holding ownership")
	for drive: DriveMotor in app.run_mode.motors.values():
		_check(drive.duty == 0.0, "Revocation leaves no active motor duty")
	_finish()


func _finish() -> void:
	app.free()
	print("agent_camera_rest_check: ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
