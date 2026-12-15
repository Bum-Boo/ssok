# 0050 — Open the robot library directly from the title and workshop

- Status: accepted
- Date: 2026-12-03
- Implements: owner decisions D2 and D3 for the UI/UX overhaul.
- Partially supersedes: [0043](0043-two-way-title-and-lab-owned-extras.md) for the number of title routes and [0046](0046-opt-in-public-robot-library.md) for the always-confirm copy flow and initial tab placement.
- Extends: [0046](0046-opt-in-public-robot-library.md) for browsing and opening robot copies. Anonymous sharing, moderation, project validation and remix lineage still follow that decision.

## Decision

The title shows three bundled previews and an independent community library route. The workshop and each stage expose the same library at the top. The community tab lists only community uploads and uses a dedicated featured tab for the five bundled robots. Unavailable service or an empty community list keeps the bundled robots accessible. Public requests begin when the learner chooses to browse and never when the title loads.

Cards open validated documents as stopped local copies. The confirmation appears before replacing dirty work, and existing share links also retain their confirmation. A stage saves its own workspace before opening the copy in a new Free building session. Sharing still requires a clean run of the exact current workshop state. Saved robots use cards with local relative dates. JSON import and export are available in the project file menu.

## Verification

Check the one-click title and workshop routes, clean and dirty loading paths, stage workspace isolation, offline recommendations and the existing mocked transport. Record four-language coverage and Windows headless results with the source commit.
