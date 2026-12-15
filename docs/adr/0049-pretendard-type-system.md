# 0049 — Use a bundled Pretendard type system and semantic UI theme

- Status: accepted
- Date: 2026-12-03
- Implements: the owner's Wave 1 UI/UX decisions D1 (font stack) and D5 (warning color).
- Partially supersedes: [0034](0034-correct-workshop-type-roles.md), specifically the three fixed size tiers, the existing one-face font requirement and synthetic heading weight.
- Extends: [0026](0026-interface-preferences.md) with a Theme factory and attach API for kit controls. The existing workshop shares a Theme resource across its windows and still updates the shared resource in place until migration.

## Decision

Use Pretendard 1.3.9 Regular, Medium and Bold, JetBrains Mono 2.304 Regular for code, and the regional Ssok CJK fallback derived from the existing Noto subset. The Pretendard derivatives use the family name Ssok UI under OFL 1.1. Medium and Bold fall back to Regular for uncommon modern Hangul, then to Ssok CJK for kana and Han. Code also falls back to the UI stack for comments. Godot disables system-font fallback on each face. Bundle a tabular-number variation for measurements.

Use six typography roles, scaled by the relevant local preference. Sizes at 100% are Display 28 bold, Title 20 bold, Section 17 bold, Body 15 regular, Caption 14 regular and Code 14 mono. Buttons and tabs use UI Medium. The planned stage goal role is Title. The unmigrated stage strip and other numeric callers retain their compatibility sizes in Wave 1. The strip layout, label and hint behavior, focus, full tooltips and result emphasis described in ADR 0034 still apply.

Shared kit styles use a 4px radius, separate light/dark tokens, and warning colors `#8A5A00` and `#F0B45A`. Kit controls inherit these styles from a newly built Theme. Existing screens can adopt kit controls incrementally. Presentation remains separate from graph, physics, completion and preference storage.

## Verification

The [font rebuild instructions](../../assets/fonts/README.md) pin source bytes and document the character sets. The glyph audit checks the English source and three translated catalogs, all 11,172 modern Hangul syllables, real face weights, tabular advances and the 4 MB raw limit.
