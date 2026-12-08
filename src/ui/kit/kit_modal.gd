class_name KitModal
extends Control

signal closed

const ACTIVE_MODAL: StringName = &"ssok_active_modal"

var body: VBoxContainer
var actions: HBoxContainer
var dismiss_button: KitButton
var frame: PanelContainer
var title_label: Label
var _preferred_size: Vector2
var _previous_focus: WeakRef
var _previous_modal: WeakRef


static func create(title: String, close_hint: String) -> KitModal:
	var modal := KitModal.new()
	modal.setup(title, close_hint)
	return modal


func setup(title: String, close_hint: String = "Close") -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = SsokTokens.DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	frame = PanelContainer.new()
	frame.theme_type_variation = &"ModalPanel"
	center.add_child(frame)
	var layout := VBoxContainer.new()
	frame.add_child(layout)
	var chrome := HBoxContainer.new()
	layout.add_child(chrome)
	title_label = Kit.label(title, SsokType.TITLE)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chrome.add_child(title_label)
	dismiss_button = Kit.icon_button("x", close_hint)
	dismiss_button.pressed.connect(close)
	chrome.add_child(dismiss_button)
	body = VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(body)
	actions = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	layout.add_child(actions)
	resized.connect(_fit_frame)


func present(preferred_size: Vector2, initial_focus: Control = null) -> void:
	_preferred_size = preferred_size
	_fit_frame()
	open(initial_focus)
	_fit_frame.call_deferred()


func _fit_frame() -> void:
	var available: Vector2 = get_viewport_rect().size - Vector2.ONE * SsokTokens.S6
	frame.custom_minimum_size = _preferred_size.min(available).max(Vector2.ZERO)


func _enter_tree() -> void:
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func _exit_tree() -> void:
	_restore_focus()
	get_viewport().gui_focus_changed.disconnect(_on_focus_changed)


func open(initial_focus: Control = null) -> void:
	if visible or not is_inside_tree():
		return
	var viewport: Viewport = get_viewport()
	var focus: Control = viewport.gui_get_focus_owner()
	_previous_focus = weakref(focus) if focus != null else null
	_previous_modal = viewport.get_meta(ACTIVE_MODAL, null) as WeakRef if viewport.has_meta(ACTIVE_MODAL) else null
	var previous: KitModal = _previous_modal.get_ref() as KitModal if _previous_modal != null else null
	z_index = previous.z_index + 1 if previous != null else 60
	viewport.set_meta(ACTIVE_MODAL, weakref(self))
	move_to_front()
	show()
	if not is_instance_valid(initial_focus) or not is_ancestor_of(initial_focus) or not _focusable(initial_focus):
		initial_focus = dismiss_button
	initial_focus.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	_restore_focus()
	closed.emit()


func _restore_focus() -> void:
	if not _is_active():
		return
	var viewport: Viewport = get_viewport()
	var previous_modal: KitModal = _previous_modal.get_ref() as KitModal if _previous_modal != null else null
	if previous_modal != null and previous_modal.visible:
		viewport.set_meta(ACTIVE_MODAL, _previous_modal)
	else:
		viewport.remove_meta(ACTIVE_MODAL)
	var previous: Control = _previous_focus.get_ref() as Control if _previous_focus != null else null
	if previous != null and _focusable(previous):
		previous.grab_focus()
	_previous_focus = null
	_previous_modal = null


func _is_active() -> bool:
	var viewport: Viewport = get_viewport()
	if viewport == null or not viewport.has_meta(ACTIVE_MODAL):
		return false
	var active: WeakRef = viewport.get_meta(ACTIVE_MODAL)
	return active.get_ref() == self


func _input(event: InputEvent) -> void:
	if not visible or not _is_active():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed(&"ui_focus_next", true, true) or event.is_action_pressed(&"ui_focus_prev", true, true):
		get_viewport().set_input_as_handled()
		var inputs: Array[Control] = []
		_collect_focus(self, inputs)
		if inputs.is_empty():
			return
		var current: int = inputs.find(get_viewport().gui_get_focus_owner())
		var next: int = current + (1 if event.is_action_pressed(&"ui_focus_next", true, true) else -1)
		inputs[posmod(next, inputs.size())].grab_focus()


func _on_focus_changed(control: Control) -> void:
	if visible and _is_active() and (control == null or not is_ancestor_of(control)):
		_recover_focus.call_deferred()


func _recover_focus() -> void:
	if visible and _is_active():
		var focus: Control = get_viewport().gui_get_focus_owner()
		if focus == null or not is_ancestor_of(focus):
			dismiss_button.grab_focus()


func _collect_focus(parent: Node, inputs: Array[Control]) -> void:
	for child: Node in parent.get_children():
		if child is Control and _focusable(child):
			inputs.append(child)
		_collect_focus(child, inputs)


func _focusable(control: Control) -> bool:
	return control.is_visible_in_tree() and control.focus_mode == Control.FOCUS_ALL and not (control is BaseButton and control.disabled)
