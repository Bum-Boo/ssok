class_name ContactGripper
extends RefCounted

## A free payload must touch both authored jaw parts while all driven jaws are commanded closed.
const DEFAULT_CLOSED_ANGLE: float = 25.0
var _hardware: RunMode
var _jaw_parts: Array[int] = []
var _servo_limits: Dictionary[ServoDrive, float] = {}
var _closed_commands: Dictionary[ServoDrive, bool] = {}
var _payloads: Dictionary[RigidBody3D, bool] = {}
var _joints: Array[PinJoint3D] = []


static func is_jaw(definition: PartDef) -> bool:
	if (definition.get_meta(&"grip_surface", false) == true
			or &"grip_surface" in definition.get_meta(&"contact_tags", PackedStringArray())
			or String(definition.id).begins_with("kit_gripper_finger")):
		return true
	for port: Port in definition.ports:
		if port.tag in [&"grip_surface", &"gripper_finger"]:
			return true
	return false


static func discover(hardware: RunMode, graph: ConnectionGraph, stage_payloads: Array[RigidBody3D] = []) -> Array[ContactGripper]:
	var bases: Array[int] = []
	var jaws: Array[int] = []
	for part: int in graph.parts.size():
		var definition: PartDef = graph.parts[part].part_def
		if definition.get_meta(&"gripper_base", false) == true or String(definition.id).begins_with("kit_gripper_base"):
			bases.append(part)
		elif is_jaw(definition):
			jaws.append(part)
	var result: Array[ContactGripper] = []
	if bases.is_empty() or jaws.size() < 2:
		return result
	var topology := RobotTopology.new(graph)
	var wired: Dictionary = {}
	for channel: Dictionary in hardware.wired_servo_channels():
		wired[channel.part] = hardware.servos[channel.part]
	var payloads: Dictionary[RigidBody3D, bool] = {}
	for payload: RigidBody3D in stage_payloads:
		if is_instance_valid(payload):
			payloads[payload] = true
	for part: int in graph.parts.size():
		var definition: PartDef = graph.parts[part].part_def
		if not topology.connected_parts.has(part) and (definition.get_meta(&"graspable", false) == true
				or definition.environment_role in ["object", "cup"] or definition.id == &"cargo_box"):
			payloads[hardware.bodies[part]] = true
	var claimed_bases: Dictionary = {}
	for base: int in bases:
		var group: int = topology.groups[base]
		if claimed_bases.has(group):
			continue
		claimed_bases[group] = true
		var mounts: Dictionary = {group: []}
		for hinge: Dictionary in topology.hinges:
			if topology.groups[hinge.owner] == group:
				var output: int = topology.groups[hinge.output]
				if not mounts.has(output):
					mounts[output] = []
				mounts[output].append(hinge.owner)
		var fingers: Array[int] = []
		var limits: Dictionary[ServoDrive, float] = {}
		var valid: bool = true
		for jaw: int in jaws:
			var jaw_group: int = topology.groups[jaw]
			if not mounts.has(jaw_group):
				continue
			fingers.append(jaw)
			if jaw_group == group:
				continue
			if mounts[jaw_group].size() != 1 or not wired.has(mounts[jaw_group][0]):
				valid = false
				break
			var owner: int = mounts[jaw_group][0]
			var definition: PartDef = graph.parts[owner].part_def
			var threshold: Variant = definition.get_meta(&"grip_closed_angle_deg", DEFAULT_CLOSED_ANGLE)
			if typeof(threshold) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(threshold)) or is_zero_approx(float(threshold)):
				valid = false
				break
			limits[wired[owner]] = float(threshold)
		if valid and fingers.size() == 2 and not limits.is_empty() and hardware.bodies[fingers[0]] != hardware.bodies[fingers[1]]:
			var gripper := ContactGripper.new()
			gripper._hardware = hardware
			gripper._jaw_parts = fingers
			gripper._payloads = payloads
			gripper._servo_limits = limits
			for servo: ServoDrive in limits:
				servo.target_commanded.connect(gripper._on_target_commanded.bind(servo))
			result.append(gripper)
	return result


func _on_target_commanded(degrees: float, servo: ServoDrive) -> void:
	var threshold: float = _servo_limits[servo]
	_closed_commands[servo] = degrees * signf(threshold) >= absf(threshold)
	if not _closed_commands[servo]:
		release_pair(_joints)


func advance() -> void:
	for servo: ServoDrive in _servo_limits:
		if not servo.supply_ok:
			reset()
			return
		if not _closed_commands.get(servo, false):
			return
	if is_holding():
		return
	var first: RigidBody3D = _hardware.bodies[_jaw_parts[0]]
	var second: RigidBody3D = _hardware.bodies[_jaw_parts[1]]
	var contacts: Dictionary = _jaw_contacts(first, _jaw_parts[0])
	if contacts.is_empty():
		return
	var other_contacts: Dictionary = _jaw_contacts(second, _jaw_parts[1])
	for target: RigidBody3D in contacts:
		if other_contacts.has(target):
			attach_pair(_hardware, first, second, target, contacts[target], other_contacts[target], _joints)
			return


func is_holding() -> bool:
	return not _joints.is_empty()


func reset() -> void:
	_closed_commands.clear()
	release_pair(_joints)


func _jaw_contacts(body: RigidBody3D, part: int) -> Dictionary:
	var result: Dictionary = {}
	var state: PhysicsDirectBodyState3D = PhysicsServer3D.body_get_direct_state(body.get_rid())
	if state == null:
		return result
	for contact: int in state.get_contact_count():
		var target: RigidBody3D = state.get_contact_collider_object(contact) as RigidBody3D
		if target == null or target.freeze or not _payloads.has(target):
			continue
		var owner: int = body.shape_find_owner(state.get_contact_local_shape(contact))
		var shape: Object = body.shape_owner_get_owner(owner)
		if shape.get_meta(&"grip_surface_part", -1) == part:
			result[target] = state.get_contact_collider_position(contact)
	return result


static func attach_pair(parent: Node3D, first: RigidBody3D, second: RigidBody3D, target: RigidBody3D,
		first_anchor: Vector3, second_anchor: Vector3, joints: Array[PinJoint3D]) -> void:
	for index: int in 2:
		var joint := PinJoint3D.new()
		parent.add_child(joint)
		joint.global_position = first_anchor if index == 0 else second_anchor
		joint.node_a = (first if index == 0 else second).get_path()
		joint.node_b = target.get_path()
		joints.append(joint)


static func release_pair(joints: Array[PinJoint3D]) -> void:
	for joint: PinJoint3D in joints:
		if is_instance_valid(joint) and not joint.is_queued_for_deletion():
			joint.get_parent().remove_child(joint)
			joint.queue_free()
	joints.clear()
