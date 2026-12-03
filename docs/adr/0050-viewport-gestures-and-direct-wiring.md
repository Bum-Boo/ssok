# 0050 — Share viewport gestures between navigation, placement and direct wiring

- Status: accepted
- Date: 2026-12-03
- Extends: 0007 and 0022. Camera inputs remain separate from robot commands, and wire edits continue to preserve placement.
- Partially supersedes: [0039](0039-hole-targeted-snap-building.md), only body-wide nearest-hole picking and cancellation on any right click.

## Context

The owner’s UI/UX overhaul specifies camera access on a trackpad, visible snap targets at
different zoom levels, and a path from the 3D view to the electrical graph. The same primary
button selects parts, places the held part, clicks ports and orbits when dragged over empty space.

## Decision

- A viewport right press becomes orbit or Shift-pan once it travels more than four screen pixels.
  A release within four pixels and 200 ms cancels the active placement or advanced transform.
  A viewport drag retains its release over panels. GUI controls retain gestures that start on them.
- In edit mode, a plain primary click on an electrical ring belongs to direct wiring. A body
  hit can select or re-place a part, and a gizmo hit can begin a transform. A primary click on
  empty space deselects on release within four pixels or orbits once it travels farther.
  Alt-primary, middle drag and trackpad gestures navigate. Wheel zoom is available during placement.
- Placement selects a visible compatible hole within 24 screen pixels. The visible halo scales
  with the camera, and overlap, compatibility, and coincident-link checks still decide the commit.
- Direct wiring is a second view of the existing electrical graph. A 3D ray tests virtual port
  spheres and a local preview follows the pointer. Both this view and the Wiring tab commit
  through `AssemblyMode.connect_wire()`, with the same occupancy, compatibility, and undo rules.
  A failed target click explains the reason and leaves the source held.

## Consequences

Camera motion never commits a placement or a wire. Text input and modal overlays keep their
input boundaries. Run mode and part editing block direct wire changes. No collision objects,
saved data, wire constraints, or robot command ownership are added. See [Controls](../CONTROLS.md)
for the supported gestures and checks.
