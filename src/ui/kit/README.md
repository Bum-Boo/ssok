# SSOK UI kit

Attach a fresh Theme to a screen or overlay root. Kit controls inherit their style and type roles from that root, so swapping the Theme preserves nodes, focus and drafts.

```gdscript
SsokThemeBuilder.apply(screen_root, dark, text_scale, code_scale)
var card: KitCard = KitCard.create(Kit.label("Tutorial", SsokType.SECTION))
var action: KitButton = Kit.button("Run", "play", &"primary")
```

Pass existing translation keys to native text-bearing controls. Pass translated text to `KitToast.show_message` and supply the screen's status label or connect `announced` to the status handler. Pass every icon-only action a localized tooltip key. Use `MeasurementLabel` for measurements with tabular digits.

- `Kit.field(caption, line_edit)` attaches a caption and an accessible label association. `Kit.number` uses a bounded, stepped value and emits `value_changed`.
- `KitSegmented.create(captions)` and `KitSelect.create(captions)` use native tab/selection signals.
- `KitStepper.create(captions)` takes four captions. Call `set_progress(current, completed)` with the zero-based current index (or −1 for none) and completion flags from the screen's actual state.
- Attach one `KitDrawer` to a full-size overlay root. Add content to each `page(index)`. Use `select_tab(index, true)` for automatic selection so the pin is respected.
- Attach `KitModal` and `KitToast` above screen content. Put modal controls in `body` and `actions`, then call `open(initial_focus)` or `close()`. The toast is nonblocking and dismisses after 2.5 seconds.
- `KitListRow.create` takes the title, optional metadata, thumbnail, dot color and trailing action. Use `KitEmptyState.create` with the title, description and optional action.

Use a single primary action per screen. Keep overrides and StyleBox creation inside this directory. `tests/ui_kit_boundary_check.gd -- --strict` checks the boundary once existing screens have migrated. Wave 1 includes the compatibility facade in `src/ui/ssok_theme.gd` for existing screens and windows.
