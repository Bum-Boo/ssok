# 0047 — Interchangeable covers, desktop servos and gripper contact surfaces

- Status: accepted
- Date: 2026-12-03
- Extends: [0009](0009-humanoid-actuation-and-contact-grasps.md), [0011](0011-elementary-construction-kit.md), [0039](0039-hole-targeted-snap-building.md) and [0045](0045-miniature-workshop-look.md).
- Partially supersedes: [0043](0043-two-way-title-and-lab-owned-extras.md), the Lab example roster and the standalone arm practice entry; [0044](0044-beginner-course-progressive-unlocks.md), the starter/answer robots, unlocks and stage 3 target; [0046](0046-opt-in-public-robot-library.md), the unconfigured Library tab's empty content.

## Decision

A `shell_*` is an individually removable, non-load-bearing 5–20 g cover with drilled M4 mounting flanges on the virtual 20 mm grid. Structural beams, servo mounts, wheels, sensors and controllers remain separate ConnectionGraph instances. Keep the ban on fused robot-specific structural meshes. A cover may be omitted or exchanged without changing the load path.

The virtual desktop servo `kit_servo_desk` has a 2.5 Nm torque budget, 55 g housing and ±150° travel. Its output is a rotating 8 mm shaft, its opposing idler a passive support datum. Wiring uses the graph's PWM signal and power ports. The rating describes this educational simulation in the STS3215 desktop class. A gripper can use the original ±45° passive pivots or the rigid jaw mates. The powered assembly bolts one jaw to the carriage and mates the opposite face of the other jaw to the servo output. Both jaws reuse `kit_gripper_finger`.

`contact_tags` is catalog metadata copied to the PartDef Resource as a PackedStringArray. The runtime requires both authored jaw colliders to contact the same free payload while the graph-wired servo is commanded closed. Opening releases the temporary constraints. This extends the contact rule in ADR 0009 to kit parts.

## Integration

The tray exposes the 14 lineup parts, including a Covers tab. Old arm, car and flag parts stay in the snapshot catalog for previously saved projects. The Lab's main examples are SSOK Arm, Rover, Pup, Claw Crane and Dash. Help → Experiments → Research robots holds the two bipeds, both humanoids and the kit bridge with the existing experiment tools.

The beginner course keeps all five saved progress IDs. Stages 1, 2 and 4 share the Rover family. Stage 3 (`raise-flag`) raises `kit_gripper_base` with one shoulder servo. Stage 5 starts empty and uses the Rover as its answer. The original LED, finish-line and three wall-brake rules and power tiers still apply.

The Library bundles five read-only Featured robots with locally loaded renderings and descriptions. Copy follows the existing project confirmation and loads the program without running it. Featured projects have no community remix origin or server record. The public library remains opt-in and its API, moderation rules and shared document schema are unchanged.

The revised lineup uses separate M4 mounting plates for the turntable bench, four-wheel deck,
quadruped frame and low racer. These plates supply clearances and retain independent graph
connections for each shell, actuator, sensor, battery and controller. Arm and Crane mount their
electronics behind the concentric turntable and ring. Rover uses two powered rear TT shafts and
two free-rolling front bearings, with the sensor mast on the centreline. Pup carries its compact
controller and inverted battery below the body plate. Dash adds two low-profile reflectance
sensors. The original reflectance sensor and controller IDs remain usable in saved graphs.

The five featured images use the graphs' rest transforms. The four beginner cards use
poses sampled from successful stage runs, including the powered Rover lamp and the measured
wall stop. See the [visual evidence](../evidence/robot_lineup_v2_visuals/README.md).
