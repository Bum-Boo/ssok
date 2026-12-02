# Stage card pictures

| File | Card | Pose |
|---|---|---|
| `lab.jpg` | Stage 1 · Light the Rover's eye | The complete four-wheel Rover, with its front LED switched on through the board |
| `finish-line.jpg` | Stages 2 and 5 · Cross the finish line | The Rover has just crossed the checked finish line |
| `raise-flag.jpg` | Stage 3 · Raise the gripper | The single-servo Arm holds its gripper above the 0.155 m target |
| `wall-brake.jpg` | Stage 4 · Brake before the wall | The mast sonar has stopped the Rover in front of the bundled stage wall |

## Provenance

Rendered on 2026-12-03 using Blender 5.2.2 in background mode. Godot 4.7.2 headless
ran the example programs and exported the baked meshes and body transforms at the frame
where each stage's evaluator reported success. The bench, road, checker, height marker
and yellow braking zone are Blender scene props. The Rover, Arm and wall use the
application's geometry. The 960×540 JPEGs retain the 16:9 aspect ratio and quality setting
of the previous card art. [Stage card review and reproduction commands](../../../docs/evidence/robot_lineup_v2_visuals/README.md)
