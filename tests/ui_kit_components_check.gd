extends SceneTree

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1152, 648)
	var ui := Control.new()
	root.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card: KitCard = KitCard.create()
	ui.add_child(card)
	var stack := VBoxContainer.new()
	card.add_child(stack)
	var primary: KitButton = Kit.button("Run", "play", &"primary")
	stack.add_child(primary)
	for variant: StringName in [&"secondary", &"ghost", &"danger"]:
		stack.add_child(Kit.button("Continue building", "", variant))
	var icon: KitButton = Kit.icon_button("x", "Close")
	stack.add_child(icon)
	var segmented: KitSegmented = KitSegmented.create(["Parts", "Wiring", "Code"])
	stack.add_child(segmented)
	var select: KitSelect = KitSelect.create(["Run", "Stop"])
	stack.add_child(select)
	var number: KitNumber = Kit.number(-1.0, 2.0, 0.25, 0.0, "Decrease", "Increase")
	stack.add_child(number)
	var bounded: KitNumber = Kit.number(0.0, 1.0, 0.3)
	_check(bounded.value == bounded.minimum and bounded.decrease.disabled, "number defaults to its lower bound")
	bounded.value = bounded.maximum
	bounded.decrease.pressed.emit()
	_check(is_equal_approx(bounded.value, 0.9), "number steps from an unaligned upper bound")
	bounded.free()
	var action: KitButton = Kit.button("Connect")
	stack.add_child(KitListRow.create("Motor", "Signal", SsokTheme.icon("cpu"), Color.BLUE, action))
	stack.add_child(KitEmptyState.create("box", "No saved robots", "Build a robot to get started.", Kit.button("Start")))
	var status := Label.new()
	stack.add_child(status)
	var field: VBoxContainer = Kit.field("Robot name", LineEdit.new())
	stack.add_child(field)

	var stepper: KitStepper = KitStepper.create(["Assembly", "Wiring", "Program", "Run"])
	ui.add_child(stepper)
	stepper.position = Vector2(390, 10)
	stepper.size = Vector2(300, 48)
	stepper.set_progress(1, [1, 0, 0, 0])
	var drawer: KitDrawer = KitDrawer.create("Workshop", ["부품", "배선", "코드"], "Pin", "Close")
	ui.add_child(drawer)
	drawer.page(0).add_child(Kit.label("Parts"))
	drawer.page(1).add_child(Kit.label("Wiring"))
	drawer.page(2).add_child(Kit.label("Code"))
	var toast: KitToast = KitToast.create()
	ui.add_child(toast)
	var modal: KitModal = KitModal.create("Confirmation", "Close")
	ui.add_child(modal)
	var first := LineEdit.new()
	var last: KitButton = Kit.button("Done")
	modal.body.add_child(first)
	modal.actions.add_child(last)
	await process_frame

	var previous_theme: Theme
	for dark: bool in [false, true]:
		for scale: float in [1.0, 1.25, 1.5]:
			var theme: Theme = SsokThemeBuilder.apply(ui, dark, scale, 1.25)
			await process_frame
			var colors: Dictionary = SsokTokens.palette(dark)
			_check(theme != previous_theme and action.get_theme_font_size(&"font_size") == SsokType.size(SsokType.BODY, scale), "new theme propagates through existing component tree")
			previous_theme = theme
			_check(select.get_theme_icon(&"arrow") != null and select.item_count == 2, "select uses theme arrow with original items")
			_check(primary.get_theme_font(&"font").get_font_weight() == 500, "button labels are real Medium")
			_check(icon.accessibility_name == "Close" and icon.tooltip_text == "Close", "icon button is named")
			_check((theme.get_stylebox(&"normal", &"Button") as StyleBoxFlat).get_border_width_min() == 0, "quiet buttons and chips have no default border")
			_check((theme.get_stylebox(&"normal", &"SecondaryButton") as StyleBoxFlat).border_width_left == 1, "secondary button has a border")
			_check((theme.get_stylebox(&"panel", &"ItemList") as StyleBoxFlat).bg_color == colors[&"surface"] and theme.get_color(&"font_color", &"ItemList") == colors[&"ink"], "item list uses surface and ink")
			_check(theme.get_color(&"font_color", &"WarningLabel") == colors[&"warning"], "warning uses the theme token")
			_check((card.get_theme_stylebox(&"panel") as StyleBoxFlat).corner_radius_top_left == 4, "card radius")
			_check(drawer.panel.size.x <= floorf(root.size.x * SsokTokens.DRAWER_FRACTION), "drawer caps width at 34%")
			_check(stepper.size.x <= 301.0, "stepper can shrink within the 1152px layout")
			for index: int in KitStepper.NUMBERS.size():
				_check(stepper._numbers[index].text == KitStepper.NUMBERS[index] and stepper._numbers[index].is_visible_in_tree() and stepper._numbers[index].size.x > 0.0, "narrow stepper keeps number %d" % (index + 1))
			_check(stepper._checks[0].visible and stepper._numbers[1].theme_type_variation == &"StepperCurrent", "stepper completion and active state")

	_check(drawer.select_tab(1, true) and drawer.page(1).visible and not drawer.page(0).visible, "automatic drawer tab selection")
	drawer.set_pinned(true)
	_check(drawer.is_pinned() and not drawer.select_tab(2, true) and drawer.tabs.current_tab == 1, "pin stops automatic drawer changes")
	_check(drawer.select_tab(2) and drawer.page(2).visible and drawer.is_pinned(), "manual tab selection still works when pinned")
	drawer.set_pinned(false)
	_check(drawer.select_tab(0, true) and drawer.page(0).visible, "unpin resumes automatic selection")
	number.increase.pressed.emit()
	_check(is_equal_approx(number.value, 0.25), "number increases by step")
	number.field.text = "3"
	number.commit()
	_check(number.value == 2.0 and number.increase.disabled, "number clamps to maximum")
	var previous_number: String = number.field.text
	number.field.text = "-"
	number.commit()
	_check(number.field.text == previous_number and number.value == 2.0, "invalid number restores the prior value")

	primary.grab_focus()
	modal.open(first)
	_check(root.gui_get_focus_owner() == first, "modal gives focus to its initial control")
	_key(KEY_TAB)
	_check(root.gui_get_focus_owner() == last, "Tab advances within modal")
	_key(KEY_TAB)
	_check(root.gui_get_focus_owner() == modal.dismiss_button, "Tab wraps to modal close")
	_key(KEY_TAB, true)
	_check(root.gui_get_focus_owner() == last, "Shift+Tab wraps within modal")
	primary.grab_focus()
	await process_frame
	_check(modal.is_ancestor_of(root.gui_get_focus_owner()), "modal recovers focus moved outside")
	_key(KEY_ESCAPE)
	_check(not modal.visible and root.gui_get_focus_owner() == primary, "Esc closes modal and restores outside focus")

	toast.show_message("Saved", status)
	_check(toast.is_showing() and status.text == "Saved" and toast.mouse_filter == Control.MOUSE_FILTER_IGNORE, "toast announces without blocking")
	await create_timer(SsokTokens.TOAST_SECONDS + 0.1).timeout
	_check(not toast.is_showing(), "toast dismisses after 2.5 seconds")
	ui.free()
	print("ui_kit_components_check: %d checks, %d failure(s)" % [_checks, _failures])
	quit(1 if _failures else 0)


func _key(keycode: Key, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _check(ok: bool, description: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(description)
