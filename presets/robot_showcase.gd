class_name RobotShowcase
extends RefCounted

## The title can show the same previews without loading the robot builders.
const ROBOTS: Array[Dictionary] = [
	{"id": "arm", "title": "SSOK Arm", "description": "A desktop arm with a turntable, articulated links and a powered gripper."},
	{"id": "rover", "title": "SSOK Rover", "description": "An exploration rover with grouser wheels, an ultrasonic mast and an LED headlight."},
	{"id": "pup", "title": "SSOK Pup", "description": "An eight-servo robot dog that crawls on four rubber feet."},
	{"id": "claw-crane", "title": "SSOK Claw Crane", "description": "A rotating crane with a counterweighted boom that moves a ball into a cup."},
	{"id": "dash", "title": "SSOK Dash", "description": "A three-wheel racer that steers using two line sensors."},
]


static func thumbnail(robot: Dictionary) -> Texture2D:
	return load("res://assets/featured_robots/" + robot.id + ".png")
