# 0051 — Put workshop tools in one drawer and guide stages beside the robot

- Status: accepted
- Date: 2026-12-03
- Implements: the owner's Wave 2 decisions for the drawer, first-visit coaching, and common modals.
- Partially supersedes: [0041](0041-docked-panels-and-picture-stage-cards.md) for dual panels and the rule against later automatic openings, and [0048](0048-guided-beginner-stages.md) for the guide's location and presentation.
- Extends: [0052](0052-viewport-gestures-and-direct-wiring.md) and [0053](0053-block-auto-apply-and-checklist.md). Graph, runtime, and observed success remain authoritative.

## Decision

The routed workshop presents one right drawer. Parts, Wiring and Code are independently selectable. A stage can offer each applicable tab once on entry to its phase. The learner can pin the drawer or close it to suspend automatic offers. Free building is manual. Run hides the drawer and returning to edit restores the previous state. `W` remains reserved for forward driving.

The first visit can show a short, non-blocking overview. Stage progress stays visible as four numbered positions. The coach sits at the lower left with a current action, optional explanation and part cues. Completed actions and phases produce brief feedback from observed state. Browsing or skipping guide content does not complete work.

Use app-owned KitModal controls for settings, projects, experiments and confirmation. Theme changes replace the shared Theme without rebuilding the current screen or editing learner state.

## Verification

Check first visit, user dismissal, pinning, compact geometry, numbered progress, keyboard focus and Escape. Continue checking the existing portable projects and graph-derived stage outcomes.
