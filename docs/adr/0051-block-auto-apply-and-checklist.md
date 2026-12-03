# 0051 — Apply valid block edits automatically and wire from a checklist

- Status: accepted
- Date: 2026-12-03
- Implements: Wave 2 milestone 1 block and wiring changes.
- Partially supersedes: [0048](0048-guided-beginner-stages.md), only its manual apply step and dropdown-first coaching for wiring.
- Extends: [0022](0022-electrical-links-preserve-placement.md) and [0052](0052-viewport-gestures-and-direct-wiring.md). ConnectionGraph remains the assembly and wiring authority.

## Decision

Offer a checklist composed from current unconnected ports. In the guided stages use the matching recommended answer connection from the existing stage predicates. In free building prefer the first compatible free port in graph order. Keep the alternate two-step picker available. Point the coach at the checklist action and continue to derive progress from the actual graph.

Expose operations in groups derived from the board profile. Blocks insert below the selected block, and dropping on a control block can indent an entire moved block. When the Blocks tab is visible, debounce valid updates for 300 ms and apply only against the source the draft was based on. A conflict offers an explicit choice to use the blocks or keep the code. Run still owns execution, including when a learner presses Run before the scheduled apply.
