class_name QuadrupedGait
extends RobotMotionProgram

## Root-local +Z is forward, +X right, and +Y up. Angles are relative to a planted rest pose.
enum Gait { CRAWL, TROT }

const LEGS: Array[StringName] = [&"front_left", &"front_right", &"rear_left", &"rear_right"]
const CRAWL_OFFSETS: Array[float] = [0.0, 0.5, 0.75, 0.25]
const TROT_OFFSETS: Array[float] = [0.0, 0.5, 0.5, 0.0]
const STRIDE_DEGREES: float = 20.0
const LIFT_DEGREES: float = 22.0

var body_part: int = -1
var gait: Gait = Gait.CRAWL
var phase: float = 0.0
var _legs: Dictionary = {}
var _drives: Dictionary[int, ServoDrive] = {}
var _command: Vector2 = Vector2.ZERO


static func recognizes(graph: ConnectionGraph) -> bool:
	return not discover(graph).is_empty()


## Returns a root part and four geometric leg descriptors containing hip/knee part indices and signs.
static func discover(graph: ConnectionGraph) -> Dictionary:
	if graph == null or graph.parts.size() < 9:
		return {}
	var topology := RobotTopology.new(graph)
	var outgoing: Dictionary = {}
	var incoming: Dictionary = {}
	for hinge: Dictionary in topology.hinges:
		var parent: int = topology.groups[hinge.owner]
		var child: int = topology.groups[hinge.output]
		if not outgoing.has(parent):
			outgoing[parent] = []
		outgoing[parent].append(hinge)
		incoming[child] = int(incoming.get(child, 0)) + 1
	var found: Dictionary = {}
	for group: int in outgoing:
		if outgoing[group].size() != 4 or incoming.has(group):
			continue
		var candidate: Dictionary = _find_legs(graph, topology, outgoing, incoming, group)
		if not candidate.is_empty():
			if not found.is_empty():
				return {}
			found = candidate
	return found


static func _find_legs(graph: ConnectionGraph, topology: RobotTopology, outgoing: Dictionary,
		incoming: Dictionary, group: int) -> Dictionary:
	var hips: Array = outgoing[group]
	var center: Vector3 = Vector3.ZERO
	var hip_parts: Array[int] = []
	for hip: Dictionary in hips:
		center += _pivot(graph, hip) * 0.25
		hip_parts.append(hip.owner)
	var root: int = group
	var best_distance: float = INF
	for part: int in graph.parts.size():
		if topology.groups[part] != group or part in hip_parts:
			continue
		if graph.parts[part].part_def.get_meta(&"quadruped_body", false) == true:
			root = part
			break
		var distance: float = center.distance_squared_to(graph.parts[part].transform.origin)
		if distance < best_distance:
			root = part
			best_distance = distance
	var frame: Basis = graph.parts[root].transform.basis.orthonormalized()
	var legs: Dictionary = {}
	for hip: Dictionary in hips:
		var thigh: int = topology.groups[hip.output]
		var knees: Array = outgoing.get(thigh, [])
		if int(incoming.get(thigh, 0)) != 1 or knees.size() != 1:
			return {}
		var knee: Dictionary = knees[0]
		var shin: int = topology.groups[knee.output]
		if int(incoming.get(shin, 0)) != 1 or outgoing.has(shin):
			return {}
		var hip_sign: float = _servo_sign(graph, hip, frame.x)
		var knee_sign: float = _servo_sign(graph, knee, frame.x)
		var offset: Vector3 = frame.transposed() * (_pivot(graph, hip) - center)
		var height: float = (_pivot(graph, hip) - _pivot(graph, knee)).dot(frame.y)
		if hip_sign == 0.0 or knee_sign == 0.0 or absf(offset.x) < 0.001 or absf(offset.z) < 0.001 or height < 0.001:
			return {}
		var corner: int = (0 if offset.z > 0.0 else 2) + (0 if offset.x < 0.0 else 1)
		if legs.has(LEGS[corner]):
			return {}
		legs[LEGS[corner]] = {"hip": hip.owner, "knee": knee.owner, "hip_sign": hip_sign, "knee_sign": knee_sign}
	return {"body_part": root, "legs": legs}


static func _pivot(graph: ConnectionGraph, hinge: Dictionary) -> Vector3:
	return graph.parts[hinge.owner].transform * hinge.port.local_position


static func _servo_sign(graph: ConnectionGraph, hinge: Dictionary, right: Vector3) -> float:
	var definition: PartDef = graph.parts[hinge.owner].part_def
	if definition.dc_motor or definition.passive_hinge:
		return 0.0
	var axis: Vector3 = graph.parts[hinge.owner].transform.basis * hinge.port.local_normal
	var alignment: float = axis.normalized().dot(right)
	if absf(alignment) < 0.9:
		return 0.0
	if definition.actuator_torque_nm > 0.0:
		return signf(alignment) * (1.0 if definition.actuator_drives_connected_body else -1.0)
	return signf(alignment) * (-1.0 if hinge.owner_is_a else 1.0)


func configure(hardware: RunMode, graph: ConnectionGraph) -> bool:
	super.configure(hardware, graph)
	_legs.clear()
	_drives.clear()
	body_part = -1
	if hardware == null or not hardware.is_built() or hardware._graph != graph:
		return false
	var topology: Dictionary = discover(graph)
	if topology.is_empty():
		return false
	var channels: Dictionary = {}
	for channel: Dictionary in hardware.wired_servo_channels():
		if channels.has(channel.part):
			channels[channel.part] = -1
		else:
			channels[channel.part] = channel.pin
	for leg: Dictionary in topology.legs.values():
		if channels.get(leg.hip, -1) < 0 or channels.get(leg.knee, -1) < 0:
			return false
	_legs = topology.legs
	body_part = topology.body_part
	for leg: Dictionary in _legs.values():
		leg.hip_pin = channels[leg.hip]
		leg.knee_pin = channels[leg.knee]
		_drives[leg.hip_pin] = hardware.servos[leg.hip]
		_drives[leg.knee_pin] = hardware.servos[leg.knee]
	_supported = true
	return true


func set_enabled(enabled: bool) -> void:
	super.set_enabled(enabled)
	phase = 0.0
	_command = Vector2.ZERO


func set_gait(mode: Gait) -> void:
	gait = mode


## Phase is in turns, with x = right turn and y = forward as in ManualController.
## Returns canonical hip/knee degrees and contact phase in root space for each corner.
static func phase_targets(cycle: float, movement: Vector2, mode: Gait = Gait.CRAWL) -> Dictionary:
	var result: Dictionary = {}
	var command: Vector2 = movement.limit_length() if movement.is_finite() else Vector2.ZERO
	var offsets: Array[float] = CRAWL_OFFSETS if mode == Gait.CRAWL else TROT_OFFSETS
	var stance: float = 0.80 if mode == Gait.CRAWL else 0.55
	var turn_phase: float = cycle if is_finite(cycle) else 0.0
	for index: int in LEGS.size():
		var local: float = fposmod(turn_phase + offsets[index], 1.0)
		var direction: float = clampf(command.y + command.x * (1.0 if index % 2 == 0 else -1.0), -1.0, 1.0)
		var swing: bool = local >= stance and not is_zero_approx(direction)
		var swing_progress: float = (local - stance) / (1.0 - stance)
		var sweep: float = 1.0 - 2.0 * smoothstep(0.0, 1.0, swing_progress) if local >= stance else 2.0 * local / stance - 1.0
		var bend: float = LIFT_DEGREES * sin(PI * swing_progress) * absf(direction) if swing else 0.0
		result[LEGS[index]] = {"hip": STRIDE_DEGREES * sweep * direction - bend * 0.5, "knee": bend, "swing": swing}
	return result


## Converts canonical motion to the exact signed commands used by Servo(pin).write_relative(angle).
func servo_targets(cycle: float, movement: Vector2) -> Dictionary:
	var result: Dictionary = {}
	var targets: Dictionary = phase_targets(cycle, movement, gait)
	for name: StringName in _legs:
		var leg: Dictionary = _legs[name]
		var target: Dictionary = targets[name]
		result[leg.hip_pin] = target.hip * leg.hip_sign
		result[leg.knee_pin] = target.knee * leg.knee_sign
	return result


func _physics_process(delta: float) -> void:
	if not _enabled:
		return
	if not is_instance_valid(_hardware) or not _hardware.is_built() or _hardware._graph != _graph:
		set_enabled(false)
		return
	_command = _command.move_toward(_move_input, delta * 2.0)
	var rate: float = maxf(absf(_command.x), absf(_command.y))
	phase = fposmod(phase + delta * rate / (1.8 if gait == Gait.CRAWL else 0.9), 1.0) if rate > 0.0 else 0.0
	var targets: Dictionary = servo_targets(phase, _command)
	for pin: int in targets:
		# A RunMode rebuild of the same graph also invalidates the old actuators.
		if not is_instance_valid(_drives[pin]) or not _drives[pin].is_inside_tree():
			set_enabled(false)
			return
	for pin: int in targets:
		_drives[pin].write_relative(targets[pin])
