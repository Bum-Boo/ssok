class_name ProjectPanel
extends Window

## The Load window (ADR 0046): [Library | My robots | Code · JSON]. The public library opens
## first when it is configured; otherwise everything stays local, as before.
signal panel_closed
signal project_saved(record: Dictionary)
signal project_loaded(record: Dictionary)
## The library robot a loaded project was copied from ({} for local or imported work).
signal project_origin(origin: Dictionary)
signal recapture_requested

const TAB_LIBRARY: int = 0
const TAB_MINE: int = 1
const TAB_TRANSFER: int = 2
const NOT_ELIGIBLE: String = "Run your robot once without errors to share it."

var title_edit: LineEdit
var library: ItemList
var transfer_edit: TextEdit
var message: Label
var tabs: TabContainer
var save_button: Button
var open_button: Button
var delete_button: Button
var import_button: Button
var browser: LibraryBrowser
var upload_dialog: LibraryUploadDialog
var library_client: SupabaseLibrary
var share_button: Button
var shared_list: ItemList
var shared_copy_button: Button
var shared_delete_button: Button
var _read_document: Callable
var _prepare_document: Callable
var _share_state: Callable
var _records: Array[Dictionary] = []
var _shared: Array = []
var _confirmation: ConfirmationDialog
var _pending: Dictionary = {}
var _pending_origin: Dictionary = {}
var _pending_copy: bool = false
var _delete_id: String = ""
var _delete_robot: Dictionary = {}
var _empty_library: Label
var _dialog_panel: StyleBoxFlat
var _shared_section: VBoxContainer
var _share_reason: Label


func configure(read_document: Callable, prepare_document: Callable = Callable()) -> void:
	_read_document = read_document
	_prepare_document = prepare_document


## share_state returns {eligible, document, image, parent, title}.
func configure_library(client: SupabaseLibrary, share_state: Callable = Callable()) -> void:
	library_client = client
	_share_state = share_state
	if is_node_ready():
		browser.configure(client)
		upload_dialog.configure(client)
		_refresh_share_section()


func library_enabled() -> bool:
	return library_client != null and library_client.enabled()


func _ready() -> void:
	title = "Load"
	visible = false
	exclusive = true
	transient = true
	unresizable = true
	min_size = Vector2i(640, 450)
	size = Vector2i(900, 640)
	close_requested.connect(close_panel)
	var background := Panel.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 18)
	add_child(margin)
	var layout := VBoxContainer.new()
	margin.add_child(layout)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.tab_changed.connect(_on_tab_changed)
	layout.add_child(tabs)
	browser = LibraryBrowser.new()
	tabs.add_child(browser)
	browser.status_changed.connect(func(source: String, arguments: Array, is_error: bool) -> void: _status(source, is_error, arguments))
	browser.copy_requested.connect(_request_library_copy)
	browser.delete_requested.connect(request_shared_delete)
	_build_mine()
	_build_transfer()
	var footer := HBoxContainer.new()
	layout.add_child(footer)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(message)
	var close_button: Button = _full_label(SsokTheme.button("Close"))
	close_button.pressed.connect(close_panel)
	footer.add_child(close_button)
	_confirmation = ConfirmationDialog.new()
	_confirmation.theme = theme
	_confirmation.title = "Confirm project action"
	_confirmation.dialog_autowrap = true
	# SsokTheme defines no AcceptDialog panel; use this window's surface so body text follows the palette.
	_dialog_panel = StyleBoxFlat.new()
	_dialog_panel.bg_color = SsokTheme.BG
	_dialog_panel.set_content_margin_all(12)
	_confirmation.add_theme_stylebox_override("panel", _dialog_panel)
	_confirmation.confirmed.connect(_confirm_action)
	add_child(_confirmation)
	upload_dialog = LibraryUploadDialog.new()
	upload_dialog.theme = theme
	add_child(upload_dialog)
	upload_dialog.recapture_requested.connect(func() -> void: recapture_requested.emit())
	upload_dialog.uploaded.connect(func(_robot: Dictionary) -> void: _refresh_shared())
	upload_dialog.dialog_closed.connect(func() -> void:
		if visible:
			share_button.grab_focus())
	if library_client != null:
		browser.configure(library_client)
		upload_dialog.configure(library_client)
	_refresh_actions()
	_refresh_share_section()


func _build_mine() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "My robots"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	tabs.add_child(scroll)
	var saved := VBoxContainer.new()
	saved.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saved.size_flags_vertical = Control.SIZE_EXPAND_FILL
	saved.add_theme_constant_override("separation", 8)
	scroll.add_child(saved)
	var heading := Label.new()
	heading.text = "Keep building. Pick up where you left off."
	heading.label_settings = SsokTheme.title_settings()
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	saved.add_child(heading)
	var note := Label.new()
	note.text = "Saved on this device. Export a copy before clearing browser data or changing devices."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	saved.add_child(note)
	var block_note := Label.new()
	block_note.text = "Saving or exporting applies valid blocks to your code."
	block_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	saved.add_child(block_note)
	title_edit = LineEdit.new()
	title_edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title_edit.placeholder_text = tr("Project name")
	title_edit.max_length = 80
	saved.add_child(title_edit)
	var save_row: HFlowContainer = _action_row()
	saved.add_child(save_row)
	save_button = _full_label(SsokTheme.button("Save a snapshot", "save"))
	save_button.pressed.connect(save_current)
	save_row.add_child(save_button)
	var export_button: Button = _full_label(SsokTheme.button("Export project", "download"))
	export_button.pressed.connect(export_current)
	save_row.add_child(export_button)
	library = ItemList.new()
	library.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	library.custom_minimum_size.y = 120
	library.item_selected.connect(func(_index: int) -> void: _refresh_actions())
	library.item_activated.connect(func(_index: int) -> void: request_open())
	saved.add_child(library)
	_empty_library = Label.new()
	_empty_library.text = "No saved projects yet. Save your first snapshot above."
	_empty_library.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	saved.add_child(_empty_library)
	var actions: HFlowContainer = _action_row()
	saved.add_child(actions)
	open_button = _full_label(SsokTheme.button("Open selected", "folder-open"))
	open_button.pressed.connect(request_open)
	actions.add_child(open_button)
	delete_button = _full_label(SsokTheme.button("Delete snapshot", "trash"))
	delete_button.pressed.connect(request_delete)
	actions.add_child(delete_button)
	_shared_section = VBoxContainer.new()
	_shared_section.name = "SharedRobots"
	_shared_section.add_theme_constant_override("separation", 8)
	saved.add_child(_shared_section)
	var section := Label.new()
	section.text = "Shared to the library"
	section.theme_type_variation = &"SectionLabel"
	_shared_section.add_child(section)
	var share_row: HFlowContainer = _action_row()
	_shared_section.add_child(share_row)
	share_button = MenuScreen.primary(_full_label(SsokTheme.button("Share this robot", "upload")))
	share_button.name = "ShareRobot"
	share_button.pressed.connect(open_share)
	share_row.add_child(share_button)
	_share_reason = Label.new()
	_share_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_share_reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_share_reason.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	share_row.add_child(_share_reason)
	var device_note := Label.new()
	device_note.text = "Your anonymous library ID is kept on this device or browser. If it is cleared, you can no longer delete robots you shared."
	device_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	device_note.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	_shared_section.add_child(device_note)
	shared_list = ItemList.new()
	shared_list.name = "SharedList"
	shared_list.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	shared_list.custom_minimum_size.y = 96
	shared_list.item_selected.connect(func(_index: int) -> void: _refresh_actions())
	_shared_section.add_child(shared_list)
	var shared_actions: HFlowContainer = _action_row()
	_shared_section.add_child(shared_actions)
	shared_copy_button = _full_label(SsokTheme.button("Copy code and link", "copy"))
	shared_copy_button.pressed.connect(func() -> void:
		var robot: Dictionary = _selected_shared()
		if not robot.is_empty():
			browser.copy_share(robot))
	shared_actions.add_child(shared_copy_button)
	shared_delete_button = _full_label(SsokTheme.button("Delete from the library", "trash"))
	shared_delete_button.pressed.connect(func() -> void:
		var robot: Dictionary = _selected_shared()
		if not robot.is_empty():
			request_shared_delete(robot))
	shared_actions.add_child(shared_delete_button)


func _build_transfer() -> void:
	var transfer := VBoxContainer.new()
	transfer.name = "Code · JSON"
	tabs.add_child(transfer)
	var instructions := Label.new()
	instructions.text = "Copy this project JSON to share it, or paste a project here to import. Imported code never runs automatically."
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	transfer.add_child(instructions)
	transfer_edit = TextEdit.new()
	transfer_edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	transfer_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	transfer_edit.custom_minimum_size.y = 96
	transfer.add_child(transfer_edit)
	var transfer_actions: HFlowContainer = _action_row()
	transfer.add_child(transfer_actions)
	var copy_button: Button = _full_label(SsokTheme.button("Copy JSON", "copy"))
	copy_button.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(transfer_edit.text)
		_status("Project JSON copied."))
	transfer_actions.add_child(copy_button)
	import_button = _full_label(SsokTheme.button("Import project", "upload"))
	import_button.pressed.connect(request_import)
	transfer_actions.add_child(import_button)


## `tab` < 0 opens the library when it is configured, otherwise My robots.
func open_panel(tab: int = -1) -> void:
	var record: Dictionary = _read_document.call()
	title_edit.text = record.get("title", "")
	refresh_library()
	_refresh_share_section()
	_status("Save creates a new snapshot; earlier versions are kept.")
	var available: Vector2i = _available_size()
	popup_centered(Vector2i(mini(roundi(900 * SsokTheme.ui_scale), available.x), mini(roundi(640 * SsokTheme.ui_scale), available.y)))
	var target: int = tab if tab >= 0 else (TAB_LIBRARY if library_enabled() else TAB_MINE)
	if tabs.current_tab == target:
		_on_tab_changed(target)
	else:
		tabs.current_tab = target
	if target == TAB_MINE:
		title_edit.grab_focus()
	elif target == TAB_LIBRARY and library_enabled():
		browser.search_edit.grab_focus()


## Open a shared robot from a link or code (asks before replacing the workbench).
func open_shared_code(code: String) -> void:
	open_panel(TAB_LIBRARY)
	browser.open_code(code, true)


func close_panel() -> void:
	if upload_dialog.visible:
		upload_dialog.hide()
	hide()
	panel_closed.emit()


func _input(event: InputEvent) -> void:
	if visible and not _confirmation.visible and not upload_dialog.visible and event.is_action_pressed("ui_cancel"):
		set_input_as_handled()
		close_panel()


func _on_tab_changed(tab: int) -> void:
	if not visible:
		return
	if tab == TAB_LIBRARY:
		browser.activate()
	elif tab == TAB_MINE:
		_refresh_share_section()
		_refresh_shared()


func save_current() -> void:
	var record: Dictionary = _current()
	if record.has("error"):
		_status(record.error, true)
		return
	var result: Dictionary = ProjectStore.save(record)
	if result.has("error"):
		_status(result.error, true)
		return
	# A snapshot of a loaded library robot keeps its author and remix parent.
	var origin: Dictionary = _share_state.call().get("parent", {}) if _share_state.is_valid() else {}
	if not origin.is_empty() and library_client != null:
		library_client.session.set_origin(result.id, {"id": origin.get("robot_id", ""), "share_code": origin.get("share_code", ""),
			"title": origin.get("title", ""), "nickname": origin.get("nickname", "")})
		library_client.session.save()
	refresh_library()
	project_saved.emit(record)
	_status("Project saved. Your previous snapshots are still available.")


func export_current() -> void:
	var record: Dictionary = _current()
	if record.has("error"):
		_status(record.error, true)
		return
	var text: String = ProjectStore.serialize(record)
	if text.is_empty():
		_status("Project data is invalid or too large.", true)
		return
	transfer_edit.text = text
	tabs.current_tab = TAB_TRANSFER
	transfer_edit.select_all()
	transfer_edit.grab_focus()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), "ssok-project.json", "application/json")
	_status("Project JSON is ready. Keep a copy outside this device.")


func request_open() -> void:
	var selected: PackedInt32Array = library.get_selected_items()
	if selected.is_empty():
		return
	var id: String = _records[selected[0]].id
	_pending = ProjectStore.load_project(id)
	_pending_origin = _origins().get(id, {})
	_pending_copy = false
	_request_replace()


func request_import() -> void:
	_pending = ProjectStore.parse(transfer_edit.text)
	_pending_origin = {}
	_pending_copy = false
	_request_replace()


func _request_replace() -> void:
	if _pending.is_empty():
		_status("This is not a valid ssok project. Your current work is unchanged.", true)
		return
	_delete_id = ""
	_delete_robot = {}
	_confirmation.dialog_text = "Replace the current assembly and code? Save a snapshot first if you want to keep them."
	_popup_confirmation()


## A library robot becomes a local copy only after this confirmation.
func _request_library_copy(record: Dictionary, robot: Dictionary) -> void:
	_pending = record
	_pending_copy = true
	_delete_id = ""
	_delete_robot = {}
	if robot.get("featured", false):
		_pending_origin = {}
		_confirmation.dialog_text = TranslationServer.translate("Load a copy of %s? Save a snapshot first to keep your current assembly and code.") % robot.title
	else:
		_pending_origin = {"robot_id": str(robot.get("id", "")), "share_code": str(robot.get("share_code", "")),
			"title": str(robot.get("title", "")), "nickname": str(robot.get("nickname", ""))}
		_confirmation.dialog_text = TranslationServer.translate("Load a copy of “%s” by %s? It replaces the current assembly and code (save a snapshot first to keep them). Its code runs only when you press “Run”.") % [_pending_origin.title, _pending_origin.nickname]
	_popup_confirmation()


func request_delete() -> void:
	var selected: PackedInt32Array = library.get_selected_items()
	if selected.is_empty():
		return
	_delete_id = _records[selected[0]].id
	_delete_robot = {}
	_pending = {}
	_confirmation.dialog_text = "Delete this saved snapshot? Other snapshots and your open project are kept."
	_popup_confirmation()


func request_shared_delete(robot: Dictionary) -> void:
	_delete_robot = robot
	_delete_id = ""
	_pending = {}
	_confirmation.dialog_text = TranslationServer.translate("Delete “%s” from the public library? Copies other people already loaded are kept.") % str(robot.get("title", ""))
	_popup_confirmation()


func _confirm_action() -> void:
	if not _delete_robot.is_empty():
		var robot: Dictionary = _delete_robot
		_delete_robot = {}
		await browser.delete_robot(robot)
		_refresh_shared()
	elif not _delete_id.is_empty():
		var error: Error = ProjectStore.remove(_delete_id)
		_delete_id = ""
		refresh_library()
		_status("Snapshot deleted." if error == OK else "Could not delete this snapshot.", error != OK)
	elif not _pending.is_empty():
		var record: Dictionary = _pending
		var origin: Dictionary = _pending_origin
		var copy: bool = _pending_copy
		_pending = {}
		_pending_origin = {}
		_pending_copy = false
		if copy:
			# Keep a local copy in My robots, remembering where it came from.
			var saved: Dictionary = ProjectStore.save(record)
			if saved.has("error"):
				_status(saved.error, true)
				return
			if library_client != null and not origin.is_empty():
				library_client.session.origins[saved.id] = origin
				library_client.session.save()
		project_loaded.emit(record)
		project_origin.emit(origin)
		close_panel()


func refresh_library() -> void:
	_records = ProjectStore.list_projects()
	library.clear()
	_empty_library.visible = _records.is_empty()
	var origins: Dictionary = _origins()
	for item: Dictionary in _records:
		var text: String = "%s  ·  %s UTC" % [item.record.title, item.record.saved_utc.replace("T", " ")]
		if origins.has(item.id):
			text += "  ·  " + TranslationServer.translate("from %s (%s)") % [origins[item.id].nickname, origins[item.id].share_code]
		library.add_item(text)
	_refresh_actions()


func _origins() -> Dictionary:
	return library_client.session.origins if library_client != null else {}


func _refresh_actions() -> void:
	if open_button != null:
		open_button.disabled = library.get_selected_items().is_empty()
		delete_button.disabled = open_button.disabled
	if shared_list != null:
		shared_copy_button.disabled = shared_list.get_selected_items().is_empty()
		shared_delete_button.disabled = shared_copy_button.disabled


func _refresh_share_section() -> void:
	if _shared_section == null:
		return
	_shared_section.visible = library_enabled()
	var state: Dictionary = _share_state.call() if _share_state.is_valid() else {}
	share_button.disabled = not state.get("eligible", false)
	SsokLocale.bind(_share_reason, "" if not share_button.disabled else NOT_ELIGIBLE)


func _refresh_shared() -> void:
	if not library_enabled() or not library_client.session.signed_in():
		_shared = []
		_fill_shared()
		return
	var response: Dictionary = await library_client.mine()
	if not is_inside_tree():
		return
	if not response.ok:
		_status(response.error, true)
		return
	_shared = response.rows
	_fill_shared()


func _fill_shared() -> void:
	shared_list.clear()
	for robot: Dictionary in _shared:
		var text: String = "%s  ·  %s  ·  %s" % [str(robot.get("title", "")), str(robot.get("share_code", "")), TranslationServer.translate("%d likes") % int(robot.get("like_count", 0))]
		if robot.get("hidden", false):
			text += "  ·  " + TranslationServer.translate("hidden after reports")
		shared_list.add_item(text)
	_refresh_actions()


func _selected_shared() -> Dictionary:
	var selected: PackedInt32Array = shared_list.get_selected_items()
	return _shared[selected[0]] if not selected.is_empty() and selected[0] < _shared.size() else {}


## Open the share form for the current robot (from My robots or the run-finished screen).
func open_share() -> void:
	if not library_enabled():
		return
	if not visible:
		open_panel(TAB_MINE)
	elif tabs.current_tab != TAB_MINE:
		tabs.current_tab = TAB_MINE
	var state: Dictionary = _share_state.call() if _share_state.is_valid() else {}
	if not state.get("eligible", false):
		_status(NOT_ELIGIBLE, true)
		return
	var document: Dictionary = _current()
	if document.has("error"):
		_status(document.error, true)
		return
	upload_dialog.open_dialog({"document": document, "image": state.get("image"), "parent": state.get("parent", {}), "title": document.get("title", "")})


func _current() -> Dictionary:
	var record: Dictionary = _prepare_document.call() if _prepare_document.is_valid() else _read_document.call()
	if record.has("error"):
		return record
	record["title"] = title_edit.text.strip_edges()
	return record


func _status(source: String, error: bool = false, arguments: Array = []) -> void:
	SsokLocale.bind(message, source, arguments)
	message.modulate = Color("ff9292") if error else Color.WHITE


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		title_edit.placeholder_text = tr("Project name")
		tabs.set_tab_title(TAB_LIBRARY, tr("Library"))
		tabs.set_tab_title(TAB_MINE, tr("My robots"))
		tabs.set_tab_title(TAB_TRANSFER, tr("Code · JSON"))
	elif what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_sync_dialog_panel()


func _action_row() -> HFlowContainer:
	# Actions wrap to another line instead of compressing labels at large text sizes.
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	return row


func _full_label(button: Button) -> Button:
	# SsokTheme.button lets labels shrink to an ellipsis; these actions must keep their whole label.
	button.clip_text = false
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	return button


func _available_size() -> Vector2i:
	# Embedded titles sit above the centered content rect, so reserve one title height on each side.
	var area := Vector2i(get_tree().root.get_visible_rect().size)
	return area - Vector2i(32, 2 * SsokTheme.font_size(36) + 16)


func _popup_confirmation() -> void:
	_sync_dialog_panel()
	# A fixed width lets the wrapped body grow downward within the screen.
	_confirmation.popup_centered(Vector2i(mini(SsokTheme.font_size(420), _available_size().x), 0))


func _sync_dialog_panel() -> void:
	# The shared remember/adapt pass is not known to reach this Window override, so read the live palette here.
	# Skipping equal colors avoids a redundant stylebox change notification.
	if _dialog_panel.bg_color != SsokTheme.BG:
		_dialog_panel.bg_color = SsokTheme.BG
