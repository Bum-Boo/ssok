class_name PupPreset
extends RefCounted


static func build() -> ConnectionGraph:
	var graph := ConnectionGraph.new()
	var deck: int = PresetBuild.add(graph, "kit_plate_220_120", Vector3.ZERO, PresetBuild.SIDE)
	var shell: int = PresetBuild.attach(graph, deck, "h1_front", "shell_pup_body", "mount_0_back")
	var neck: int = PresetBuild.attach(graph, deck, "h16_front", "kit_beam_60", "h0_back", PresetBuild.SIDE)
	var head: int = PresetBuild.attach(graph, neck, "h2_front", "shell_pup_head", "mount_3_back", Basis(Vector3.UP, PI))
	PresetBuild.attach(graph, head, "sensor_0_back", "hc_sr04", "kit_h1_back")
	var board: int = PresetBuild.profile_board(graph, deck, "h5_front", "h2_front", PresetBuild.SIDE)
	var toes: Array[int] = []
	var servos: Array[int] = []
	for corner: int in 4:
		var right: bool = corner % 2 == 1
		var front: bool = corner < 2
		var axis: Vector3 = Vector3.RIGHT if right else Vector3.LEFT
		var hip_basis := Basis(Vector3.BACK if right else Vector3.FORWARD, Vector3.DOWN, axis)
		var hips: Array[String] = ["h22_back", "h23_back", "h6_back", "h7_back"]
		var plate_hole: String = hips[corner]
		var hip: int = PresetBuild.attach(graph, deck, plate_hole, "kit_servo_desk", "base_0_back", hip_basis)
		var straight := Basis(Vector3.DOWN.cross(axis), Vector3.DOWN, axis)
		var bend: float = deg_to_rad(-54.0)
		var thigh_basis: Basis = Basis(Vector3.RIGHT, bend) * straight
		var shin_basis: Basis = Basis(Vector3.RIGHT, -bend) * straight
		var thigh: int = PresetBuild.attach(graph, hip, "output", "kit_servo_link_80", "horn_a", thigh_basis)
		var knee: int = PresetBuild.attach(graph, thigh, "tip_b_back", "kit_servo_desk", "mount_0_front", hip_basis)
		var shin: int = PresetBuild.attach(graph, knee, "output", "kit_servo_link_80", "horn_a", shin_basis)
		var foot_basis: Basis = Basis(Vector3.RIGHT, -bend)
		var toe: int = PresetBuild.attach(graph, shin, "end_front", "kit_foot_tip", "mount_front", foot_basis)
		toes.append(toe)
		servos.append_array([hip, knee])
	var floor_y: float = INF
	for toe: int in toes:
		floor_y = minf(floor_y, graph.parts[toe].transform.origin.y - graph.parts[toe].part_def.sphere_radius)
	PresetBuild.move_up(graph, -floor_y + 0.052)
	PresetBuild.servo_wiring(graph, board, servos)
	var sonar: int = BeginnerBuilds._first(graph, &"hc_sr04")
	PresetBuild.link(graph, board, "pin_10", sonar, "trig_pin")
	PresetBuild.link(graph, board, "pin_11", sonar, "echo_pin")
	return BeginnerBuilds.wire_power(graph)


static func answer_code(graph: ConnectionGraph) -> String:
	var topology: Dictionary = QuadrupedGait.discover(graph)
	var wiring: Dictionary = Wiring.pin_map(graph)
	var pins: Dictionary = {}
	for pin: int in wiring:
		pins[wiring[pin].part] = pin
	var lines: PackedStringArray = []
	for name: StringName in topology.legs:
		var leg: Dictionary = topology.legs[name]
		lines.append("%s_hip = Servo(%d)" % [name, pins[leg.hip]])
		lines.append("%s_knee = Servo(%d)" % [name, pins[leg.knee]])
	lines.append("for cycle in range(5):")
	for phase: int in 12:
		var targets: Dictionary = QuadrupedGait.phase_targets(phase / 12.0, Vector2(0, 1))
		for name: StringName in topology.legs:
			var leg: Dictionary = topology.legs[name]
			lines.append("    %s_hip.write_relative(%.2f)" % [name, targets[name].hip * leg.hip_sign])
			lines.append("    %s_knee.write_relative(%.2f)" % [name, targets[name].knee * leg.knee_sign])
		lines.append("    sleep(0.15)")
	return "\n".join(lines) + "\n"
