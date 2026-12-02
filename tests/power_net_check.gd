extends SceneTree

## Tier 1 power: a robot only moves while its parts lead back to a switched-on battery.

var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error("FAIL " + label)


func _index(graph: ConnectionGraph, id: StringName) -> int:
	for part: int in graph.parts.size():
		if graph.parts[part].part_def.id == id:
			return part
	return -1


func _bare_rover() -> ConnectionGraph:
	return BeginnerBuilds.without(RoverPreset.build(), [&"battery_holder_4aa"])


func _drive(run: RunMode, graph: ConnectionGraph, tier: int, switched_on: bool) -> float:
	run.power_tier = tier
	run.power_on = switched_on
	run.build(graph)
	for tick: int in 30:
		await physics_frame
	var before: float = run.part_global_transform(0).origin.x
	for pin: int in [0, 12]:
		var motor: DriveMotor = run.motor_on_pin(pin)
		if motor != null:
			motor.motor_on("forward", 55)
	for tick: int in 120:
		await physics_frame
	var moved: float = run.part_global_transform(0).origin.x - before
	run.teardown()
	return moved


func _run() -> void:
	var holder: PartDef = load("res://assets/power/parts/battery_holder_4aa.tres")
	_check(holder != null and holder.power_source_voltage > 0.0 and holder.mesh != null, "battery holder is a power source with a mesh")
	_check("battery_holder_4aa" in PartTray.ids(), "battery holder is in the tray")

	var bare: ConnectionGraph = _bare_rover()
	var report: Dictionary = PowerNet.evaluate(bare)
	var board: int = PowerNet.board_part(bare)
	_check(board >= 0 and not report.powered[board], "a car without a battery has an unpowered board")
	_check(report.problems[0].code == PowerNet.NO_SOURCE, "the first problem names the missing battery")

	var wired: ConnectionGraph = RoverPreset.build()
	report = PowerNet.evaluate(wired)
	_check(report.problems.is_empty(), "battery, driver, board and sensor in a chain are all powered")
	var powered_motors: int = 0
	var bearings: int = 0
	for part: int in wired.parts.size():
		var id: StringName = wired.parts[part].part_def.id
		if id == &"tt_motor":
			powered_motors += int(report.powered[part])
		else:
			_check(report.powered[part], "powered " + String(id))
			if id == &"kit_wheel_bearing":
				bearings += int(wired.parts[part].part_def.passive_hinge)
	_check(powered_motors == 2 and bearings == 2, "only the rear axle is powered")

	report = PowerNet.evaluate(wired, false)
	_check(report.problems[0].code == PowerNet.SWITCH_OFF, "switching the battery off is the first problem")
	_check(not report.powered[PowerNet.board_part(wired)], "switching off removes power from the board")

	var loose: ConnectionGraph = RoverPreset.build()
	loose.links = loose.links.filter(func(link: Dictionary) -> bool: return link.b_port != &"power_in" or loose.parts[link.b_part].part_def.id != &"hc_sr04")
	report = PowerNet.evaluate(loose)
	var sonar: int = _index(loose, &"hc_sr04")
	_check(report.problems.size() == 1 and report.problems[0].part == sonar and report.problems[0].code == PowerNet.NOT_CONNECTED, "an unplugged sensor is the only problem")
	_check(report.powered[PowerNet.board_part(loose)], "the board keeps its power when a sensor is unplugged")

	var broken: ConnectionGraph = RoverPreset.build()
	broken.links = broken.links.filter(func(link: Dictionary) -> bool: return link.b_port != &"power_in" or broken.parts[link.b_part].part_def.id != &"motor_driver")
	report = PowerNet.evaluate(broken)
	_check(report.problems[0].part == PowerNet.board_part(broken) and report.problems[0].code == PowerNet.UPSTREAM, "a board fed by an unpowered driver is reported first")

	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 0.1, 20)
	collision.shape = box
	floor_body.add_child(collision)
	world.add_child(floor_body)
	var run := RunMode.new()
	world.add_child(run)

	var legacy: float = await _drive(run, _bare_rover(), 0, true)
	_check(legacy > 0.1, "tier 0 keeps the original always-powered drive (%.3f m)" % legacy)
	var unpowered: float = await _drive(run, _bare_rover(), 1, true)
	_check(absf(unpowered) < 0.01, "tier 1 without a battery does not move (%.3f m)" % unpowered)
	var powered: float = await _drive(run, RoverPreset.build(), 1, true)
	_check(powered > 0.1, "tier 1 with a wired battery drives (%.3f m)" % powered)
	var switched_off: float = await _drive(run, RoverPreset.build(), 1, false)
	_check(absf(switched_off) < 0.01, "tier 1 with the switch off does not move (%.3f m)" % switched_off)
	print("POWER_MEASUREMENTS ", JSON.stringify({"legacy_m": legacy, "unpowered_m": unpowered, "powered_m": powered, "switched_off_m": switched_off}))

	world.free()
	await process_frame
	print("power_net_check: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
