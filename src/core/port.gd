class_name Port
extends Resource

enum Kind { MECH, ELEC }

@export var id: StringName
@export var kind: Kind = Kind.MECH
@export var local_position: Vector3 = Vector3.ZERO
@export var local_normal: Vector3 = Vector3.UP
@export var tag: StringName
@export var accepts: Array[StringName] = []
## A MECH port that rotates about its normal when linked (a motor shaft) instead of locking rigidly.
@export var rotates: bool = false
## Clip the receiving part's placement bounds at this face. The run-mode shape stays intact.
@export var snap_mount_face: bool = false
