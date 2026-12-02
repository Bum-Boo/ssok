class_name LibraryUploadDialog
extends Window

## Share one robot to the public library (ADR 0046). Only a robot that ran without errors
## in this session reaches this dialog; its picture comes from that run and can be retaken.
signal recapture_requested
signal uploaded(robot: Dictionary)
signal dialog_closed

var client: SupabaseLibrary
var title_edit: LineEdit
var nickname_edit: LineEdit
var share_button: Button
var thumbnail_view: TextureRect
var tag_boxes: Dictionary = {}
var message: Label
var result_box: VBoxContainer
var form: VBoxContainer
var _auto_label: Label
var _remix_label: Label
var _code_label: Label
var _document: Dictionary = {}
var _parent: Dictionary = {}
var _picture: Dictionary = {}
var _robot: Dictionary = {}
var _busy: bool = false


func _ready() -> void:
	title = "Share to the library"
	visible = false
	exclusive = true
	transient = true
	unresizable = true
	close_requested.connect(close_dialog)
	var background := Panel.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 16)
	add_child(margin)
	var layout := VBoxContainer.new()
	margin.add_child(layout)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	layout.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	form = VBoxContainer.new()
	form.add_theme_constant_override("separation", 8)
	body.add_child(form)
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 12)
	top.add_theme_constant_override("v_separation", 8)
	form.add_child(top)
	var picture_box := VBoxContainer.new()
	top.add_child(picture_box)
	thumbnail_view = TextureRect.new()
	thumbnail_view.custom_minimum_size = Vector2(240, 135)
	thumbnail_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumbnail_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture_box.add_child(thumbnail_view)
	var retake: Button = _full(SsokTheme.button("Retake picture", "scan-line"))
	retake.name = "RetakePicture"
	retake.pressed.connect(func() -> void: recapture_requested.emit())
	picture_box.add_child(retake)
	var fields := VBoxContainer.new()
	fields.custom_minimum_size.x = 260
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(fields)
	var title_label := Label.new()
	title_label.text = "Robot title"
	fields.add_child(title_label)
	title_edit = LineEdit.new()
	title_edit.name = "ShareTitle"
	title_edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title_edit.max_length = LibraryRules.TITLE_MAX
	fields.add_child(title_edit)
	var nickname_label := Label.new()
	nickname_label.text = "Nickname"
	fields.add_child(nickname_label)
	nickname_edit = LineEdit.new()
	nickname_edit.name = "ShareNickname"
	nickname_edit.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nickname_edit.max_length = LibraryRules.NICKNAME_MAX
	fields.add_child(nickname_edit)
	var privacy := Label.new()
	privacy.text = "Do not use your real name, school, phone number or e-mail in the title or nickname."
	privacy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	privacy.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	fields.add_child(privacy)
	var tag_label := Label.new()
	tag_label.text = "Pick 1-3 tags"
	form.add_child(tag_label)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 8)
	form.add_child(tags)
	for tag: String in RobotTags.USER:
		var box := CheckBox.new()
		box.text = RobotTags.label(tag)
		box.toggled.connect(func(_on: bool) -> void: _limit_tags())
		tags.add_child(box)
		tag_boxes[tag] = box
	_auto_label = Label.new()
	_auto_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_auto_label.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	form.add_child(_auto_label)
	_remix_label = Label.new()
	_remix_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_remix_label.visible = false
	form.add_child(_remix_label)
	var public_note := Label.new()
	public_note.text = "Shared robots are public right away: anyone can see the title, nickname, picture, parts and code."
	public_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(public_note)
	var device_note := Label.new()
	device_note.text = "No account is needed. An anonymous library ID is kept on this device or browser; if it is cleared, you can no longer delete what you shared."
	device_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	device_note.add_theme_color_override("font_color", SsokTheme.TEXT_DIM)
	form.add_child(device_note)
	result_box = VBoxContainer.new()
	result_box.visible = false
	result_box.add_theme_constant_override("separation", 10)
	body.add_child(result_box)
	var done_title := Label.new()
	done_title.text = "Shared! Others can now find your robot."
	done_title.label_settings = SsokTheme.title_settings()
	done_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_box.add_child(done_title)
	_code_label = Label.new()
	_code_label.name = "SharedCode"
	result_box.add_child(_code_label)
	var copy: Button = _full(SsokTheme.button("Copy code and link", "copy"))
	copy.name = "CopyShared"
	copy.pressed.connect(func() -> void:
		var code: String = str(_robot.get("share_code", ""))
		if ShareCode.is_valid(code):
			if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
				DisplayServer.clipboard_set("%s %s" % [code, client.config.share_link(code)])
			_status("Copied %s and its link.", [code]))
	result_box.add_child(copy)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	layout.add_child(footer)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(message)
	var cancel: Button = _full(SsokTheme.button("Close"))
	cancel.pressed.connect(close_dialog)
	footer.add_child(cancel)
	share_button = MenuScreen.primary(_full(SsokTheme.button("Share", "upload")))
	share_button.name = "ShareButton"
	share_button.pressed.connect(share)
	footer.add_child(share_button)


func configure(library: SupabaseLibrary) -> void:
	client = library


## state: {document, image, parent, title}
func open_dialog(state: Dictionary) -> void:
	_document = state.get("document", {})
	_parent = state.get("parent", {})
	_robot = {}
	form.visible = true
	result_box.visible = false
	share_button.visible = true
	title_edit.text = str(state.get("title", _document.get("title", ""))).left(LibraryRules.TITLE_MAX)
	nickname_edit.text = client.session.nickname if client != null else ""
	for box: CheckBox in tag_boxes.values():
		box.set_pressed_no_signal(false)
	_limit_tags()
	var found: Array[String] = RobotTags.auto_tags(_document.get("graph", {}))
	var names: PackedStringArray = PackedStringArray()
	for tag: String in found:
		names.append(TranslationServer.translate(RobotTags.label(tag)))
	if names.is_empty():
		_auto_label.visible = false
	else:
		_auto_label.visible = true
		SsokLocale.bind(_auto_label, "Tags from your parts: %s", [", ".join(names)])
	_remix_label.visible = not _parent.is_empty()
	if _remix_label.visible:
		SsokLocale.bind(_remix_label, "This is a remix of “%s” by %s. The library links back to it.", [str(_parent.get("title", "")), str(_parent.get("nickname", ""))])
	set_image(state.get("image"))
	_status("")
	var area := Vector2i(get_tree().root.get_visible_rect().size) - Vector2i(32, 2 * SsokTheme.font_size(36) + 16)
	popup_centered(Vector2i(mini(roundi(620 * SsokTheme.ui_scale), area.x), mini(roundi(600 * SsokTheme.ui_scale), area.y)))
	title_edit.grab_focus()


func set_image(image: Variant) -> void:
	var card: Image = LibraryThumbnail.from_image(image as Image) if image is Image else null
	_picture = LibraryThumbnail.encode(card) if card != null else {}
	thumbnail_view.texture = ImageTexture.create_from_image(card) if card != null else null
	if _picture.is_empty():
		_status("Take a picture of your robot first.", [], true)
	elif not _busy:
		_status("")


func selected_tags() -> Array[String]:
	var tags: Array[String] = []
	for tag: String in RobotTags.USER:
		if tag_boxes[tag].button_pressed:
			tags.append(tag)
	return tags


func _limit_tags() -> void:
	var full: bool = selected_tags().size() >= RobotTags.MAX_USER
	for box: CheckBox in tag_boxes.values():
		box.disabled = full and not box.button_pressed


func share() -> void:
	if _busy or client == null:
		return
	for problem: String in [LibraryRules.check_title(title_edit.text), LibraryRules.check_nickname(nickname_edit.text)]:
		if not problem.is_empty():
			_status(problem, [], true)
			return
	if not RobotTags.valid_user_tags(selected_tags()):
		_status(LibraryRules.ERROR_TAGS, [], true)
		return
	if _picture.is_empty():
		_status("Take a picture of your robot first.", [], true)
		return
	_busy = true
	share_button.disabled = true
	_status("Sharing...")
	var result: Dictionary = await client.upload(_document, title_edit.text, nickname_edit.text, selected_tags(), _picture, str(_parent.get("robot_id", "")))
	_busy = false
	if not is_inside_tree():
		return
	share_button.disabled = false
	if not result.ok:
		_status(result.error, [], true)
		return
	_robot = result.robot
	form.visible = false
	share_button.visible = false
	result_box.visible = true
	SsokLocale.bind(_code_label, "Share code: %s", [str(_robot.get("share_code", ""))])
	_status("")
	uploaded.emit(_robot)


func close_dialog() -> void:
	hide()
	dialog_closed.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		set_input_as_handled()
		close_dialog()


func _status(source: String, arguments: Array = [], error: bool = false) -> void:
	SsokLocale.bind(message, source, arguments)
	message.modulate = Color("ff9292") if error else Color.WHITE


func _full(button: Button) -> Button:
	button.clip_text = false
	button.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	return button
