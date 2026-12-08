class_name KitDrawer
extends Control

signal tab_changed(index: int)
signal pin_changed(pinned: bool)
signal close_requested

var tabs: KitSegmented
var pin: KitButton
var panel: ScrollContainer
var _body: ScrollContainer
var _pages: Array[VBoxContainer] = []
var _selected: int = -1
var _fade: Tween


static func create(title: String, tab_captions: PackedStringArray, pin_hint: String, close_hint: String) -> KitDrawer:
	assert(tab_captions.size() == 3)
	var drawer := KitDrawer.new()
	drawer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drawer.panel = ScrollContainer.new()
	drawer.panel.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	drawer.panel.follow_focus = true
	drawer.add_child(drawer.panel)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"DrawerPanel"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer.panel.add_child(frame)
	var layout := VBoxContainer.new()
	frame.add_child(layout)

	var header := HBoxContainer.new()
	layout.add_child(header)
	var heading: Label = Kit.label(title, SsokType.SECTION)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.clip_text = true
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.tooltip_text = title
	header.add_child(heading)
	drawer.pin = Kit.icon_button("pin", pin_hint)
	drawer.pin.toggle_mode = true
	header.add_child(drawer.pin)
	drawer.pin.toggled.connect(func(pinned: bool) -> void: drawer.pin_changed.emit(pinned))
	var close: KitButton = Kit.icon_button("x", close_hint)
	close.pressed.connect(func() -> void:
		drawer.hide()
		drawer.close_requested.emit())
	header.add_child(close)

	drawer.tabs = KitSegmented.create(tab_captions)
	drawer.tabs.tab_changed.connect(drawer._show_tab)
	layout.add_child(drawer.tabs)
	drawer._body = ScrollContainer.new()
	drawer._body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	drawer._body.follow_focus = true
	drawer._body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(drawer._body)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer._body.add_child(pages)
	for index: int in tab_captions.size():
		var page := VBoxContainer.new()
		page.hide()
		pages.add_child(page)
		drawer._pages.append(page)
	drawer._show_tab(0)
	drawer.resized.connect(drawer._fit_panel)
	drawer.visibility_changed.connect(drawer._fade_in)
	return drawer


func _ready() -> void:
	_fit_panel()


func page(index: int) -> VBoxContainer:
	return _pages[index]


func is_pinned() -> bool:
	return pin.button_pressed


func set_pinned(pinned: bool) -> void:
	pin.button_pressed = pinned


func select_tab(index: int, automatic: bool = false) -> bool:
	if index < 0 or index >= _pages.size() or (automatic and is_pinned()):
		return false
	tabs.current_tab = index
	return true


func _show_tab(index: int) -> void:
	if index == _selected or index < 0 or index >= _pages.size():
		return
	_selected = index
	for page_index: int in _pages.size():
		_pages[page_index].visible = page_index == index
	_body.scroll_vertical = 0
	tab_changed.emit(index)


func _fit_panel() -> void:
	var base: float = 440.0 if size.x >= 1900.0 else (400.0 if size.x >= 1420.0 else 360.0)
	var width: float = minf(base, floorf(size.x * SsokTokens.DRAWER_FRACTION))
	panel.position = Vector2(size.x - width, 0)
	panel.size = Vector2(width, size.y)


func _fade_in() -> void:
	if not is_visible_in_tree():
		return
	if _fade != null and _fade.is_running():
		_fade.kill()
	panel.modulate.a = 0.95
	_fade = create_tween()
	_fade.tween_property(panel, "modulate:a", 1.0, SsokTokens.MOTION_SECONDS)
