class_name RobotTags
extends RefCounted

## Library tags. Automatic tags come from the parts in the shared graph; learners add one
## to three tags from a fixed list. There are no free-text tags (ADR 0046). The server
## accepts exactly these ids (supabase/migrations/*_robot_library.sql).
const AUTO: Array[String] = ["wheeled", "legged", "arm", "sensor", "light", "gears", "microbit", "arduino"]
const USER: Array[String] = ["race", "carry", "dance", "mission", "free", "push", "art"]
const MAX_USER: int = 3
## English source labels; they are translated where they are shown.
const LABELS: Dictionary = {
	"wheeled": "Wheels", "legged": "Legs", "arm": "Arm", "sensor": "Sensors", "light": "Lights",
	"gears": "Gears", "microbit": "micro:bit", "arduino": "Arduino",
	"race": "Racing", "carry": "Carrying", "dance": "Dancing", "mission": "Mission",
	"free": "Free play", "push": "Pushing", "art": "Art",
}

const _WHEELS: Array[String] = ["wheel_65", "kit_wheel_40", "kit_wheel_90", "kit_wheel_grouser_90", "car_chassis"]
const _LEGS: Array[String] = ["leg_link", "foot", "biped_body", "yaw_biped_body", "yaw_leg_link",
	"humanoid_thigh", "humanoid_shin", "humanoid_foot", "modular_thigh_frame", "modular_shin_frame",
	"kit_foot_tip", "modular_foot", "modular_leg_bracket", "modular_hip_servo", "modular_knee_servo", "modular_ankle_servo"]
const _ARM_PARTS: Array[String] = ["arm_link", "kit_gripper_base", "servo_bracket", "humanoid_upper_arm", "humanoid_forearm",
	"modular_upper_arm_frame", "modular_forearm_frame", "modular_gripper_hand", "modular_arm_bracket"]
const _SERVOS: Array[String] = ["servo", "torque_micro_servo", "kit_servo_desk"]
const _SENSORS: Array[String] = ["hc_sr04", "learning_hc_sr04", "kit_line_sensor", "kit_contact_button", "kit_optical_sensor"]
const _LIGHTS: Array[String] = ["kit_led"]
const _GEARS: Array[String] = ["kit_gear_2", "kit_gear_3"]


## `graph` is the serialized graph of an ssok-project (MotionSnapshot format).
static func auto_tags(graph: Dictionary) -> Array[String]:
	var ids: Dictionary = {}
	var parts: Variant = graph.get("parts", [])
	if parts is Array:
		for part: Variant in parts:
			if part is Dictionary and part.get("id") is String:
				ids[part.id] = true
	var legged: bool = _any(ids, _LEGS)
	var found: Dictionary = {
		"wheeled": _any(ids, _WHEELS),
		"legged": legged,
		# A servo on a legged robot is a joint, not an arm.
		"arm": _any(ids, _ARM_PARTS) or (_any(ids, _SERVOS) and not legged),
		"sensor": _any(ids, _SENSORS),
		"light": _any(ids, _LIGHTS),
		"gears": _any(ids, _GEARS),
		"microbit": ids.has("microbit"),
		"arduino": ids.has("arduino_uno"),
	}
	var tags: Array[String] = []
	for tag: String in AUTO:
		if found[tag]:
			tags.append(tag)
	return tags


static func valid_user_tags(tags: Array) -> bool:
	if tags.is_empty() or tags.size() > MAX_USER:
		return false
	var seen: Dictionary = {}
	for tag: Variant in tags:
		if not tag is String or not USER.has(tag) or seen.has(tag):
			return false
		seen[tag] = true
	return true


static func label(tag: String) -> String:
	return LABELS.get(tag, tag)


static func _any(ids: Dictionary, wanted: Array[String]) -> bool:
	for id: String in wanted:
		if ids.has(id):
			return true
	return false
