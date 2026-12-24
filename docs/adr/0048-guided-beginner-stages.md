# 0048 — Guide beginners through assembly, wiring, blocks and actual runs

- Status: accepted
- The manual apply and dropdown-first coach actions are superseded by [0053](0053-block-auto-apply-and-checklist.md).
- The coach placement, first-visit overview and phase panel rules are superseded by [0051](0051-workshop-drawer-and-coach.md).
- Date: 2026-12-03
- Implements: the owner's request for button-by-button guidance and explanations through stage 3, with decisions D1–D4 from the 2026-12-03 StageCoach design.
- Partially supersedes: [0044](0044-beginner-course-progressive-unlocks.md), for the power-wires-only starting builds in stages 1–3, the hidden Blocks tab in stages 1–2, and the ready-to-pass stage 2 program. The cumulative tray, tier 1 power, stable stage IDs and stages 4–5 remain accepted.
- Extends: [0039](0039-hole-targeted-snap-building.md), [0041](0041-docked-panels-and-picture-stage-cards.md) and [0047](0047-robot-lineup-shells-and-desk-servos.md).

## Decision

| Stage | Assembly exercise | Programming exercise |
|---|---|---|
| Light the Rover's eye | Add the LED to the mast and reconnect Pin 0 and battery power | Inspect the LED blocks and watch the measured brightness hold |
| Cross the finish line | Attach the two rear wheels and power the motor driver and board | Run with a 1,000 ms wait, then lengthen it in Blocks and try again |
| Raise the gripper | Attach the gripper carriage and connect power to the board and servo | Change the relative servo angle, apply and watch the measured height hold |

Blocks opens from stage 1 and the text Code tab unlocks at stage 3. The gripper jaws are optional.
The first visit shows a coach in the goal card. A cleared stage starts with a collapsed guide
button. Learners can browse, skip or collapse at any time. A guide step can highlight the
next control or a real assembly port. The guide derives completion from the graph, the viewed
tab, the applied source, and the stage evaluator. The guide can scroll its target into view.
Panel visibility changes only through the normal workshop controls and initial layout.
The rear-wheel exercise starts at the visible shaft. After the first wheel, the guide explains
how to orbit to the other side. The TT shafts and servo-link tip use their mounting faces for
the placement overlap check, allowing the normal snap gesture at those connections.

`StageLevels.practice_graph()` derives the new practice starts from `starting_graph()`.
The latter continues to provide the answer pose, with or without power as requested.
Hints show the live part numbers, including the missing parts and signal wires. Saved graphs
and source keep their existing format. Guide navigation lives in the current visit.

## Consequences

- A learner can bypass the guide and run a valid solution directly. Only the evaluator's
  observed success clears a stage.
- The first two stages use editable Blocks without revealing the text editor. Stage 2 offers a
  deliberate unsuccessful first trial and a measurable comparison after a source edit.
- The visual and educational effect still needs learner observation in the first five minutes.
