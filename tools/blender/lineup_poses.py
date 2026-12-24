"""Port-snapped proportion studies. Only mesh instances and checked mechanical edges."""

import json
import math
from mathutils import Matrix, Vector


def rot(axis, angle):
    return Matrix.Rotation(math.radians(angle), 4, axis)


IDENTITY = Matrix.Identity(4)
FLAT = rot("X", -90)
LONG = rot("Y", 90) @ FLAT


class Study:
    def __init__(self, name, data, root, basis):
        self.name, self.data = name, data
        self.parts = [(root, basis)]
        self.edges = []
        self.used = set()

    def port(self, index, key):
        id, matrix = self.parts[index]
        record = self.data[id]["ports"][key]
        return (
            record,
            matrix @ Vector(record["position"]),
            matrix.to_3x3() @ Vector(record["normal"]),
        )

    def fit(self, parent, key, id, mate, basis=IDENTITY):
        target, anchor, normal = self.port(parent, key)
        src = self.data[id]["ports"][mate]
        assert src["tag"] in target["accepts"] and target["tag"] in src["accepts"], (
            key,
            mate,
        )
        assert (parent, key) not in self.used, (self.name, parent, key)
        orientation = basis.to_3x3()
        local_normal = orientation @ Vector(src["normal"])
        if local_normal.dot(-normal) < 0.99999:
            orientation = (
                local_normal.rotation_difference(-normal).to_matrix() @ orientation
            )
        pose = orientation.to_4x4()
        pose.translation = anchor - orientation @ Vector(src["position"])
        child = len(self.parts)
        self.parts.append((id, pose))
        _, point, child_normal = self.port(child, mate)
        assert (anchor - point).length < 1e-6 and normal.dot(child_normal) < -0.99999
        self.used.update(((parent, key), (child, mate)))
        self.edges.append(
            dict(
                parent=parent,
                port=key,
                child=child,
                mate=mate,
                error_m=(anchor - point).length,
                normal_dot=normal.dot(child_normal),
            )
        )
        return child

    def plate(self, id, mate, basis, wanted, side="front"):
        # Choose the actual free stock hole nearest the requested station in mm.
        point = Vector(wanted) * 0.001
        holes = [
            k
            for k in self.data[self.parts[0][0]]["ports"]
            if k.endswith("_" + side) and (0, k) not in self.used
        ]
        key = min(holes, key=lambda k: (self.port(0, k)[1] - point).length)
        return self.fit(0, key, id, mate, basis)

    def jaw(self, base, basis):
        for side, twist, key in [("left", 0, "pivot"), ("right", 180, "pivot_reverse")]:
            self.fit(
                base,
                "pivot_" + side,
                "kit_gripper_finger",
                key,
                basis @ rot("Y", twist),
            )


def mobile(data, dash):
    m = Study(
        "SSOK Dash" if dash else "SSOK Rover",
        data,
        "kit_plate_120_80" if dash else "kit_plate_220_120",
        LONG,
    )
    w = 30 if dash else 50
    wheel = "kit_wheel_40" if dash else "kit_wheel_grouser_90"
    stations = [28] if dash else [-80, 0, 80]
    for z in stations:
        for side in [-1, 1]:
            basis = rot("Y", side * 90)
            motor = m.plate("tt_motor", "kit_h0_front", basis, (side * w, 0, z), "back")
            m.fit(motor, "shaft_right", wheel, "hub", basis)
    shell = "shell_dash_nose" if dash else "shell_rover_deck"
    hole = data[shell]["ports"]["mount_0_back"]["position"]
    m.plate(shell, "mount_0_back", IDENTITY, Vector(hole) * 1000)
    if dash:
        m.plate("ball_caster", "kit_h0_front", IDENTITY, (0, 0, -48), "back")
        m.plate("kit_line_sensor", "mount_0_front", FLAT, (10, 0, -48), "back")
        m.plate("microbit", "kit_h0_back", IDENTITY, (0, 0, 40))
    else:
        mast = m.plate("kit_sensor_mast", "base_0_back", IDENTITY, (0, 0, -90))
        m.fit(mast, "head_0_back", "hc_sr04", "kit_h1_back", rot("Y", 180))
        m.plate("microbit", "kit_h0_back", IDENTITY, (0, 0, 70))
    return m


def manipulator(data, crane):
    m = Study(
        "SSOK Claw Crane" if crane else "SSOK Arm", data, "kit_plate_120_80", FLAT
    )
    m.plate("shell_arm_base", "mount_0_back", IDENTITY, (-50, 0, -30))
    drive = m.plate("kit_servo_desk", "mount_0_back", rot("X", -90), (-30, 0, 10))
    disk = m.fit(drive, "output", "kit_turntable_120", "hub")
    if crane:
        angle = m.fit(disk, "mount_4_front", "kit_angle_bracket", "base_2_back")
        tower = m.fit(angle, "upright_3_front", "kit_beam_140", "h0_back")
        joint = m.fit(
            tower, "h6_front", "kit_servo_desk", "mount_0_back", rot("Z", -90)
        )
        boom = m.fit(joint, "output", "kit_servo_link_100", "horn_a", rot("Z", -62))
        brace = m.fit(tower, "h3_back", "kit_angle_bracket", "upright_3_front")
        m.fit(brace, "base_2_front", "kit_weight_300", "mount_0_back", FLAT)
        carriage_basis = rot("Z", 180)
        jib = m.fit(boom, "tip_b_front", "kit_beam_100", "h0_back", rot("Z", -83))
        hand = m.fit(
            jib, "h4_front", "kit_gripper_base", "mount_1_back", carriage_basis
        )
    else:
        shoulder = m.fit(disk, "mount_4_front", "kit_servo_desk", "base_0_back")
        upper = m.fit(shoulder, "output", "kit_servo_link_100", "horn_a", rot("Z", -26))
        elbow = m.fit(
            upper, "tip_b_front", "kit_servo_desk", "mount_1_back", rot("Z", 22)
        )
        fore = m.fit(elbow, "output", "kit_servo_link_80", "horn_a", rot("Z", -76))
        wrist = m.fit(
            fore, "tip_b_front", "kit_servo_desk", "mount_0_back", rot("Z", -68)
        )
        # The reusable mounting bridge is bolted to the wrist carrier.
        last = m.fit(wrist, "output", "kit_servo_link_80", "horn_a", rot("Z", -114))
        carriage_basis = rot("Z", -154)
        hand = m.fit(
            last, "tip_b_front", "kit_gripper_base", "mount_0_back", carriage_basis
        )
    m.jaw(hand, carriage_basis)
    return m


def quadruped(data):
    m = Study("SSOK Pup", data, "kit_plate_120_80", LONG)
    for end in [-1, 1]:
        for side in [-1, 1]:
            lateral = rot("Y", side * 90)
            hip = m.plate(
                "kit_servo_desk",
                "base_0_back" if side > 0 else "base_1_back",
                lateral @ rot("Z", 180),
                (side * 30, 0, end * 50),
                "back",
            )
            upper = m.fit(
                hip,
                "output",
                "kit_servo_link_80",
                "horn_a",
                lateral @ rot("Z", 180 + side * end * 38),
            )
            knee = m.fit(
                upper,
                "tip_b_back",
                "kit_servo_desk",
                "mount_0_front",
                lateral @ rot("Z", 90),
            )
            lower = m.fit(
                knee,
                "output",
                "kit_servo_link_80",
                "horn_a",
                lateral @ rot("Z", 180 - side * end * 28),
            )
            m.fit(
                lower,
                "end_front",
                "kit_foot_tip",
                "mount_front",
                lateral @ rot("Z", -side * end * 28),
            )
    m.plate("shell_pup_body", "mount_0_back", IDENTITY, (-30, 0, -50))
    # The neck rail mounts to the chassis; the two shell pieces carry no leg loads.
    rail = m.plate("kit_beam_100", "h4_back", FLAT, (-10, 0, 10))
    head = m.fit(rail, "h0_front", "shell_pup_head", "mount_0_back", rot("Y", 180))
    m.fit(head, "sensor_0_back", "hc_sr04", "kit_h1_back", IDENTITY)
    return m


def assemblies(data, scratch):
    results = [
        (manipulator(data, False), (-0.38, 0.48, 1.7)),
        (mobile(data, False), (1.15, 0.8, -1.2)),
        (quadruped(data), (1.2, 0.65, 1.5)),
        (manipulator(data, True), (-0.38, 0.48, 1.7)),
        (mobile(data, True), (1.05, 0.68, -1.4)),
    ]
    proof = []
    for m, direction in results:
        proof.append(
            dict(
                name=m.name,
                parts=[
                    dict(id=id, transform=[list(row) for row in pose])
                    for id, pose in m.parts
                ],
                links=m.edges,
            )
        )
        yield m.name, m.parts, direction
    (scratch / "assembly-ports.json").write_text(json.dumps(proof, indent=2) + "\n")
