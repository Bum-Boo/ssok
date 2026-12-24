# 0054 — Separate mission worlds from the Classic course

Status: accepted for the local campaign candidate.
Date: 2026-12-08.
Extends: 0025, 0028, 0036, 0044, 0048 and 0051.
Partially supersedes: 0028, only the assumption that the single stage map lists one course. The route, editable graph boundaries, and legacy level scenes are retained.

## Decision

Three school worlds use IDs `1-1` to `3-12`. Classic stages stay selectable under
their existing IDs, with their existing progress and workspaces. An available mission
opens after the preceding one is cleared, or as an entry point where no preceding
mission exists or the preceding recipe is still being calibrated. A row without a
calibrated judge and known valid build stays visible as coming soon and cannot launch.

Each playable mission has a supplied graph and source distinct from its optional
reference solution. Players may change either and can deliberately restore the
supplied versions. An entry, guide, preview, or loaded solution never starts a
program. The observatory's prepared program is intentionally sufficient after the
player presses Run. Classic clear records do not clear or unlock a different mission.

Level-owned scenery supplies terrain and targets outside the learner graph. The
evaluator reads poses and real device state and records ordered events over the
current execution. Two-layout missions restart the same editor graph and code
without saving an intermediate clear. The result persists only after both runs
succeed. Player Stop, Reset and stage exit still cancel the old execution.

Terrain-dependent built-in missions are not exported as portable challenges, whose
existing v1/v2 files carry no campaign scenery or ordered environment. The prior
share-as-project route and graph/source wire formats are unaffected.

## Consequences

The map may include unavailable designs until their hardware, scene, and reference
program have been verified on the candidate renderer and physics. The design brief
and the evidence matrix list implemented and pending work independently.
