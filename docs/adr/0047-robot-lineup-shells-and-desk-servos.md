# 0047 — Interchangeable covers, desktop servos and gripper contact surfaces

- Status: proposed
- Date: 2026-12-03
- Extends: [0011](0011-elementary-construction-kit.md), [0039](0039-hole-targeted-snap-building.md) and [0045](0045-miniature-workshop-look.md).

## Decision

A `shell_*` is an individually removable, non-load-bearing 5–20 g cover with drilled M4 mounting flanges on the virtual 20 mm grid. Structural beams, servo mounts, wheels, sensors and controllers remain separate ConnectionGraph instances. Keep the ban on fused robot-specific structural meshes. A cover may be omitted or exchanged without changing the load path.

The virtual desktop servo `kit_servo_desk` has a 2.5 Nm torque budget, 55 g housing and ±150° travel. Its output is a rotating 8 mm shaft, its opposing idler a passive support datum. Wiring uses the graph's PWM signal and power ports. The rating describes this educational simulation in the STS3215 desktop class. Each jaw owns a passive hinge with ±45° travel at its selected pivot face. Both jaw sides reuse `kit_gripper_finger`; flip it about its long axis and use the opposite pivot face.

`contact_tags` is catalog metadata copied to the PartDef Resource as a PackedStringArray. A jaw with `grip_surface` may participate in contact-based grasp detection. The tag identifies the contact candidate and grants no attachment on its own. Runtime ownership and contact evaluation belong to the runtime track.

## Integration

The catalog loaders discover these definitions by directory. Keep the existing learner tray allowlist for this track. The 128 px images and shared PBR material slots are available for later tray and preset integration. No additional project save fields are required.
