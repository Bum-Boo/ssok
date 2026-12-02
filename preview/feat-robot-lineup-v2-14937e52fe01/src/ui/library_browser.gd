class_name LibraryBrowser
extends VBoxContainer

## The Library tab of the Load window (ADR 0046): public robot cards with search, sort and
## tag filters, a share-code box and a detail view with likes, reports and remix lineage.
## Loading always goes through the owner's confirmation; loaded code never runs by itself.
signal status_changed(source: String, arguments: Array, is_error: bool)
signal copy_requested(record: Dictionary, robot: Dictionary)
signal delete_requested(robot: Dictionary)

const CARD_WIDTH: float = 208.0
const UNAVAILABLE: String = "The online robot library is not set up in this version. Your projects stay on this device."

var client: SupabaseLibrary
var search_edit: LineEdit
var sort_picker: OptionButton
var tag_picker: OptionButton
var code_edit: LineEdit
var grid: GridContainer
var more_button: Button
var detail: VBoxContainer
var load_button: Button
var like_button: Button
var copy_button: Button
var report_button: MenuButton
var delete_button: Button
var current: Dictionary = {}
var rows: Array = []

var _browse: VBoxContainer
var _unavailable: Label
var _empty: Label
var _scroll: ScrollContainer
var _featured_grid: GridContainer
var _online_filters: Array[Control] = []
var _detail_thumb: TextureRect
var _detail_title: Label
var _detail_byline: Label
var _detail_tags: Label
var _detail_code: Label
var _parent_button: LinkButton
var _remix_heading: Label
var _remix_list: HFlowContainer
var _liked: Dictionary = {}
var _generation: int = 0
## Separate from _generation so opening a robot (for example from a share link) does not
## cancel the list loading behind it.
var _list_generation: int = 0
var _loaded_once: bool = false
var _busy: bool = false


func _ready() -> void:
	name = "Library"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_unavailable = Label.new()
	_unavailable.text = UNAVAILABLE
	_unavailable.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_unavailable)
	_build_browse()
	_build_detail()
	_refresh_availability()


func configure(library: SupabaseLibrary) -> void:
	client = library
	if is_node_ready():
		_refresh_availability()


func available() -> bool:
	return client != null and client.enabled()


func _refresh_availability() -> void:
	_unavailable.visible = not available()
	_browse.visible = not detail.visible
	for control: Control in _online_filters:
		control.visible = available()


func _build_browse() -> void:
	_browse = VBoxContainer.new()
	_browse.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_browse.add_theme_constant_override("separation", 8)
	add_child(_browse)
	var filters: HFlowContainer = _row()
	_browse.add_child(filters)
	_online_filters.append(filters)
	search_edit = LineEdit.new()
	search_edit.name = "LibrarySearch"
	search_edit.placeholder_text = "Search titles or nicknames"
	search_edit.max_length = LibraryRules.QUERY_MAX
	search_edit.custom_minimum_size.x = 220
	search_edit.clear_button_enabled = true
	search_edit.text_submitted.connect(func(_text: String) -> void: refresh())
	filters.add_child(search_edit)
	sort_picker = OptionButton.new()
	sort_picker.name = "LibrarySort"
	sort_picker.add_item("Newest", 0)
	sort_picker.add_item("Popular", 1)
	sort_picker.tooltip_text = "Sort"
	sort_picker.item_selected.connect(func(_index: int) -> void: refresh())
	filters.add_child(sort_picker)
	tag_picker = OptionButton.new()
	tag_picker.name = "LibraryTag"
	tag_picker.add_item("All tags")
	tag_picker.set_item_metadata(0, "")
	for tag: String in RobotTags.USER + RobotTags.AUTO:
		tag_picker.add_item(RobotTags.label(tag))
		tag_picker.set_item_metadata(tag_picker.item_count - 1, tag)
	tag_picker.tooltip_text = "Tag"
	tag_picker.item_selected.connect(func(_index: int) -> void: refresh())
	filters.add_child(tag_picker)
	var search: Button = _full(SsokTheme.button("Search", "search"))
	search.pressed.connect(refresh)
	filters.add_child(search)
	var code_row: HFlowContainer = _row()
	_browse.add_child(code_row)
	_online_filters.append(code_row)
	var code_label := Label.new()
	code_label.text = "Have a share code?"
	code_row.add_child(code_label)
	code_edit = LineEdit.new()
	code_edit.name = "LibraryCode"
	code_edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	code_edit.placeholder_text = "K7Q-29M"
	code_edit.max_length = 9
	code_edit.custom_minimum_size.x = 120
	code_edit.text_submitted.connect(func(_text: String) -> void: open_code(code_edit.text))
	code_row.add_child(code_edit)
	var code_button: Button = _full(SsokTheme.button("Load by code", "download"))
	code_button.pressed.connect(func() -> void: open_code(code_edit.text))
	code_row.add_child(code_button)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size.y = 160
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_browse.add_child(_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	var featured_heading := Label.new()
	featured_heading.text = "Featured robots"
	featured_heading.theme_type_variation = &"SectionLabel"
	list.add_child(featured_heading)
	_featured_grid = GridContainer.new()
	_featured_grid.name = "FeaturedRobots"
	_featured_grid.add_theme_constant_override("h_separation", 10)
	_featured_grid.add_theme_constant_override("v_separation", 10)
	list.add_child(_featured_grid)
	for robot: Dictionary in RobotLineup.ROBOTS:
		_featured_grid.add_child(_card(robot, true))
	var community_heading := Label.new()
	community_heading.text = "Shared robots"
	community_heading.theme_type_variation = &"SectionLabel"
	list.add_child(community_heading)
	_online_filters.append(community_heading)
	grid = GridContainer.new()
	grid.name = "LibraryCards"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	list.add_child(grid)
	_empty = Label.new()
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.visible = false
	list.add_child(_empty)
	more_button = _full(SsokTheme.button("Show more", "chevron-right"))
	more_button.visible = false
	more_button.pressed.connect(func() -> void: _load_page(rows.size()))
	list.add_child(more_button)
	_scroll.resized.connect(_fit_columns)


func _build_detail() -> void:
	detail = VBoxContainer.new()
	detail.name = "LibraryDetail"
	detail.visible = false
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(detail)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	detail.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	var back: Button = _full(SsokTheme.button("Back to the library", "arrow-left"))
	back.name = "LibraryBack"
	back.pressed.connect(show_list)
	body.add_child(back)
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 14)
	top.add_theme_constant_override("v_separation", 8)
	body.add_child(top)
	_detail_thumb = TextureRect.new()
	_detail_thumb.custom_minimum_size = Vector2(320, 180)
	_detail_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(_detail_thumb)
	var info := VBoxContainer.new()
	info.custom_minimum_size.x = 240
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	_detail_title = Label.new()
	_detail_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_title.label_settings = SsokTheme.title_settings()
	info.add_child(_detail_title)
	_detail_byline = Label.new()
	_detail_byline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_detail_byline)
	_detail_tags = Label.new()
	_detail_tags.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_detail_tags.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_tags.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	info.add_child(_detail_tags)
	_detail_code = Label.new()
	_detail_code.name = "LibraryDetailCode"
	info.add_child(_detail_code)
	_parent_button = _link(LinkButton.new())
	_parent_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_parent_button.visible = false
	_parent_button.pressed.connect(func() -> void:
		var parent: Variant = current.get("parent")
		if parent is Dictionary:
			open_robot(str(parent.get("id", ""))))
	info.add_child(_parent_button)
	var actions: HFlowContainer = _row()
	body.add_child(actions)
	load_button = MenuScreen.primary(_full(SsokTheme.button("Load a copy", "download")))
	load_button.name = "LibraryLoad"
	load_button.pressed.connect(request_copy)
	actions.add_child(load_button)
	like_button = _full(SsokTheme.button("Like", "heart"))
	like_button.name = "LibraryLike"
	like_button.toggle_mode = true
	like_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	like_button.pressed.connect(_toggle_like)
	actions.add_child(like_button)
	copy_button = _full(SsokTheme.button("Copy code and link", "copy"))
	copy_button.name = "LibraryCopy"
	copy_button.pressed.connect(func() -> void: copy_share(current))
	actions.add_child(copy_button)
	report_button = MenuButton.new()
	report_button.name = "LibraryReport"
	report_button.text = "Report"
	report_button.flat = false
	report_button.get_popup().add_item("Inappropriate", 0)
	report_button.get_popup().add_item("Personal information", 1)
	report_button.get_popup().add_item("Spam", 2)
	report_button.get_popup().add_item("Something else", 3)
	report_button.get_popup().id_pressed.connect(func(id: int) -> void: _report(SupabaseLibrary.REPORT_REASONS[id]))
	actions.add_child(report_button)
	delete_button = _full(SsokTheme.button("Delete from the library", "trash"))
	delete_button.name = "LibraryDelete"
	delete_button.pressed.connect(func() -> void: delete_requested.emit(current))
	actions.add_child(delete_button)
	var note := Label.new()
	note.text = "Loading makes a copy in My robots. Its code runs only when you press “Run”."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	body.add_child(note)
	_remix_heading = Label.new()
	_remix_heading.text = "Remixes of this robot"
	_remix_heading.theme_type_variation = &"SectionLabel"
	_remix_heading.visible = false
	body.add_child(_remix_heading)
	_remix_list = _row()
	body.add_child(_remix_list)


## Called when the Library tab is shown. Only now does the app contact the server.
func activate() -> void:
	_refresh_availability()
	if available() and not _loaded_once and not detail.visible:
		refresh()


func refresh() -> void:
	if not available():
		return
	_loaded_once = true
	show_list()
	_load_page(0)


func show_list() -> void:
	detail.visible = false
	_browse.visible = true
	current = {}


func options(offset: int = 0) -> Dictionary:
	return {"sort": "popular" if sort_picker.selected == 1 else "newest", "tag": str(tag_picker.get_item_metadata(tag_picker.selected)),
		"query": search_edit.text, "offset": offset, "limit": SupabaseLibrary.PAGE_SIZE}


func _load_page(offset: int) -> void:
	_list_generation += 1
	var generation: int = _list_generation
	if offset == 0:
		rows.clear()
		for child: Node in grid.get_children():
			child.queue_free()
	more_button.visible = false
	_empty.visible = false
	status_changed.emit("Loading robots...", [], false)
	var response: Dictionary = await client.list(options(offset))
	if generation != _list_generation or not is_inside_tree():
		return
	if not response.ok:
		status_changed.emit(response.error, [], true)
		_show_empty("Could not load the library.")
		return
	var page: Array = response.rows
	rows.append_array(page)
	for robot: Dictionary in page:
		grid.add_child(_card(robot))
	_fit_columns()
	more_button.visible = page.size() >= SupabaseLibrary.PAGE_SIZE
	if rows.is_empty():
		_show_empty("No robots match. Try another search or tag." if not search_edit.text.strip_edges().is_empty() or tag_picker.selected > 0 else "No robots have been shared yet. Run one of yours and share it!")
	status_changed.emit("Showing %d shared robots.", [rows.size()], false)
	_load_thumbnails(page, generation)


func _show_empty(source: String) -> void:
	SsokLocale.bind(_empty, source)
	_empty.visible = true


func _card(robot: Dictionary, featured: bool = false) -> Control:
	var card := PanelContainer.new()
	card.name = "Featured_" + str(robot.id) if featured else "Card_" + str(robot.get("share_code", "")).replace("-", "")
	card.custom_minimum_size.x = CARD_WIDTH * SsokTheme.ui_scale
	card.focus_mode = Control.FOCUS_ALL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.tooltip_text = str(robot.get("title", ""))
	card.set_meta("robot", robot)
	var normal: StyleBoxFlat = _card_style(SsokTheme.BORDER)
	var focused: StyleBoxFlat = _card_style(SsokTheme.ACCENT)
	card.add_theme_stylebox_override("panel", normal)
	card.focus_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", focused))
	card.focus_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", normal))
	card.gui_input.connect(func(event: InputEvent) -> void:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if (click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
			card.accept_event()
			if featured:
				_open_featured(robot)
			else:
				open_robot(str(robot.get("id", ""))))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 2)
	card.add_child(box)
	var picture := TextureRect.new()
	picture.name = "Thumbnail"
	picture.custom_minimum_size = Vector2(CARD_WIDTH - 16, (CARD_WIDTH - 16) * 9.0 / 16.0) * SsokTheme.ui_scale
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(picture)
	var title := Label.new()
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title.text = str(robot.get("title", ""))
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_font_size_override("font_size", SsokTheme.font_size(16))
	box.add_child(title)
	if featured:
		picture.texture = RobotLineup.thumbnail(robot)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return card
	var byline := Label.new()
	byline.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	byline.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	byline.add_theme_font_size_override("font_size", SsokTheme.font_size(14))
	byline.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	byline.text = "%s · %s" % [str(robot.get("nickname", "")), _date(robot)]
	box.add_child(byline)
	# The bundled font has no heart glyph, so likes use the icon set.
	var meta_row := HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 4)
	box.add_child(meta_row)
	var heart := TextureRect.new()
	heart.texture = SsokTheme.icon("heart")
	heart.custom_minimum_size = Vector2.ONE * SsokTheme.font_size(14)
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	heart.modulate = SsokTheme.TEXT_DIM
	meta_row.add_child(heart)
	var meta := Label.new()
	meta.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_theme_font_size_override("font_size", SsokTheme.font_size(14))
	meta.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	meta.text = "%d  %s" % [int(robot.get("like_count", 0)), _tag_text(robot)]
	meta_row.add_child(meta)
	for child: Control in [title, byline, meta_row, heart, meta]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return card


func _card_style(border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = SsokTheme.BG_RAISED
	style.border_color = border
	style.set_border_width_all(2 if border == SsokTheme.ACCENT else 1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(8)
	return style


func _load_thumbnails(page: Array, generation: int) -> void:
	for robot: Dictionary in page:
		var path: Variant = robot.get("thumbnail_path")
		if not path is String or path.is_empty():
			continue
		var texture: Texture2D = await client.thumbnail(path)
		if generation != _list_generation or not is_inside_tree():
			return
		var card: Node = grid.get_node_or_null("Card_" + str(robot.get("share_code", "")).replace("-", ""))
		if card != null and texture != null:
			(card.get_child(0).get_child(0) as TextureRect).texture = texture


func _fit_columns() -> void:
	var width: float = _scroll.size.x - 12.0
	grid.columns = maxi(1, int(width / (CARD_WIDTH * SsokTheme.ui_scale + 10.0)))
	_featured_grid.columns = grid.columns


func open_code(text: String, ask_to_load: bool = false) -> void:
	var code: String = ShareCode.normalize(text)
	if code.is_empty():
		status_changed.emit("Share codes look like K7Q-29M: six letters and digits.", [], true)
		return
	if not available():
		status_changed.emit(UNAVAILABLE, [], true)
		return
	_generation += 1
	var generation: int = _generation
	status_changed.emit("Looking up %s...", [code], false)
	var response: Dictionary = await client.find_code(code)
	if generation != _generation or not is_inside_tree():
		return
	if not response.ok:
		status_changed.emit(response.error, [], true)
	elif response.robot.is_empty():
		status_changed.emit("No shared robot uses the code %s. It may have been deleted or hidden.", [code], true)
	else:
		code_edit.text = code
		await _show_detail(response.robot, generation)
		if ask_to_load and generation == _generation:
			request_copy()


func _open_featured(robot: Dictionary) -> void:
	_generation += 1
	current = robot.duplicate()
	current["featured"] = true
	current["project"] = RobotLineup.project(robot)
	_browse.hide()
	detail.show()
	_detail_title.text = robot.title
	SsokLocale.bind(_detail_byline, robot.description)
	_detail_byline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_thumb.texture = RobotLineup.thumbnail(robot)
	_detail_tags.text = _tag_text({"auto_tags": RobotTags.auto_tags(current.project.get("graph", {}))})
	for control: Control in [_detail_code, _parent_button, like_button, copy_button, report_button,
		delete_button, _remix_heading, _remix_list]:
		control.hide()
	load_button.grab_focus.call_deferred()
	status_changed.emit("", [], false)


func open_robot(id: String) -> void:
	if not available():
		return
	_generation += 1
	var generation: int = _generation
	status_changed.emit("Opening the robot...", [], false)
	var response: Dictionary = await client.detail(id)
	if generation != _generation or not is_inside_tree():
		return
	if not response.ok or response.robot.is_empty():
		status_changed.emit(response.error if not response.ok else "This robot is no longer in the library.", [], true)
		return
	await _show_detail(response.robot, generation)


func _show_detail(robot: Dictionary, generation: int) -> void:
	current = robot
	_browse.visible = false
	detail.visible = true
	_detail_title.text = str(robot.get("title", ""))
	for control: Control in [_detail_code, like_button, copy_button, _remix_list]:
		control.show()
	SsokLocale.bind(_detail_byline, "by %s · shared %s", [str(robot.get("nickname", "")), _date(robot)])
	_detail_tags.text = _tag_text(robot)
	SsokLocale.bind(_detail_code, "Share code: %s", [str(robot.get("share_code", ""))])
	var parent: Variant = robot.get("parent")
	_parent_button.visible = parent is Dictionary
	if parent is Dictionary:
		_parent_button.text = TranslationServer.translate("Remix of “%s” by %s") % [str(parent.get("title", "")), str(parent.get("nickname", ""))]
	elif robot.get("parent_id") is String:
		_parent_button.visible = false
	var mine: bool = client.session.signed_in() and str(robot.get("owner_id", "")) == client.session.user_id
	delete_button.visible = mine
	report_button.visible = not mine
	_detail_thumb.texture = null
	_update_like()
	for child: Node in _remix_list.get_children():
		child.queue_free()
	_remix_heading.visible = false
	load_button.grab_focus.call_deferred()
	status_changed.emit("", [], false)
	var id: String = str(robot.get("id", ""))
	var path: Variant = robot.get("thumbnail_path")
	if path is String and not path.is_empty():
		var texture: Texture2D = await client.thumbnail(path)
		if generation != _generation or current.get("id") != id:
			return
		_detail_thumb.texture = texture
	_liked.merge(await client.liked([id]), true)
	if generation != _generation or current.get("id") != id:
		return
	_update_like()
	var remixes: Dictionary = await client.remixes(id)
	if generation != _generation or current.get("id") != id or not remixes.ok:
		return
	for remix: Dictionary in remixes.rows:
		var link: LinkButton = _link(LinkButton.new())
		link.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		link.text = "%s · %s" % [str(remix.get("title", "")), str(remix.get("nickname", ""))]
		var remix_id: String = str(remix.get("id", ""))
		link.pressed.connect(func() -> void: open_robot(remix_id))
		_remix_list.add_child(link)
	_remix_heading.visible = not remixes.rows.is_empty()


func _update_like() -> void:
	var liked: bool = _liked.get(str(current.get("id", "")), false)
	like_button.set_pressed_no_signal(liked)
	# Pressed styling shows my like; the label names the action and the count.
	like_button.text = TranslationServer.translate("Liked · %d" if liked else "Like · %d") % int(current.get("like_count", 0))
	like_button.tooltip_text = TranslationServer.translate("Unlike" if liked else "Like")


func _toggle_like() -> void:
	if current.is_empty() or current.get("featured", false) or _busy:
		return
	var id: String = str(current.get("id", ""))
	var liked: bool = not _liked.get(id, false)
	_busy = true
	like_button.disabled = true
	var response: Dictionary = await client.set_like(id, liked)
	_busy = false
	if not is_inside_tree():
		return
	like_button.disabled = false
	if not response.ok:
		status_changed.emit(response.error, [], true)
		_update_like()
		return
	if current.get("id") == id:
		_liked[id] = liked
		current.like_count = maxi(0, int(current.get("like_count", 0)) + (1 if liked else -1))
		_update_like()
	if client.identity_replaced:
		_identity_notice()


func _report(reason: String) -> void:
	if current.is_empty() or current.get("featured", false):
		return
	var response: Dictionary = await client.report(str(current.get("id", "")), reason)
	if not is_inside_tree():
		return
	if not response.ok:
		status_changed.emit(response.error, [], true)
	elif response.get("duplicate", false):
		status_changed.emit("You already reported this robot.", [], false)
	else:
		status_changed.emit("Thanks. Robots with several reports are hidden for review.", [], false)


func request_copy() -> void:
	if current.is_empty():
		return
	var record: Dictionary = ProjectStore.parse(JSON.stringify(current.get("project", {})))
	if record.is_empty():
		status_changed.emit("This shared robot cannot be opened here. It may need a newer version of ssok.", [], true)
		return
	copy_requested.emit(record, current)


func copy_share(robot: Dictionary) -> void:
	var code: String = str(robot.get("share_code", ""))
	if not ShareCode.is_valid(code):
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set("%s %s" % [code, client.config.share_link(code)])
	status_changed.emit("Copied %s and its link.", [code], false)


## Called by the Load window after the owner confirmed a delete.
func delete_robot(robot: Dictionary) -> void:
	var response: Dictionary = await client.remove(robot)
	if not is_inside_tree():
		return
	if not response.ok:
		status_changed.emit(response.error, [], true)
		return
	status_changed.emit("Deleted from the library.", [], false)
	rows = rows.filter(func(row: Dictionary) -> bool: return row.get("id") != robot.get("id"))
	var card: Node = grid.get_node_or_null("Card_" + str(robot.get("share_code", "")).replace("-", ""))
	if card != null:
		card.queue_free()
	if current.get("id") == robot.get("id"):
		show_list()


func _identity_notice() -> void:
	status_changed.emit("Your earlier library ID expired. Robots you shared before can no longer be deleted from this device.", [], true)
	client.identity_replaced = false


func _tag_text(robot: Dictionary) -> String:
	var names: PackedStringArray = PackedStringArray()
	for key: String in ["user_tags", "auto_tags"]:
		var tags: Variant = robot.get(key, [])
		if tags is Array:
			for tag: Variant in tags:
				if tag is String and RobotTags.LABELS.has(tag):
					names.append("#" + TranslationServer.translate(RobotTags.label(tag)))
	return " ".join(names)


static func _date(robot: Dictionary) -> String:
	return str(robot.get("created_at", "")).left(10)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		# Cards hold translated tag names; rebuild them from the rows already loaded.
		for child: Node in grid.get_children():
			var robot: Dictionary = child.get_meta("robot", {})
			if not robot.is_empty():
				var meta: Label = child.get_child(0).get_child(3).get_child(1)
				meta.text = "%d  %s" % [int(robot.get("like_count", 0)), _tag_text(robot)]
		if not current.is_empty():
			_detail_tags.text = _tag_text(current)
			_update_like()
			var parent: Variant = current.get("parent")
			if parent is Dictionary:
				_parent_button.text = TranslationServer.translate("Remix of “%s” by %s") % [str(parent.get("title", "")), str(parent.get("nickname", ""))]


## SsokTheme has no LinkButton colors; the engine default is unreadable on the light panel.
func _link(link: LinkButton) -> LinkButton:
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		link.add_theme_color_override(state, SsokTheme.ACCENT)
	return link


func _row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	return row


func _full(button: Button) -> Button:
	button.clip_text = false
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	return button
