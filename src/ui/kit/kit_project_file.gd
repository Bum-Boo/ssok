class_name KitProjectFile
extends KitModal

signal file_selected(path: String)

var saving: bool
var _directory: String = "user://"
var _field: LineEdit
var _files: VBoxContainer
var _folder: Label
var _up: KitButton
var _accept: KitButton
var _replace: KitConfirm
var _pending_path: String


func _ready() -> void:
	setup("Project files")
	var row := HBoxContainer.new()
	body.add_child(row)
	_up = Kit.icon_button("arrow-left", "Up one folder")
	_up.pressed.connect(func() -> void:
		_directory = _directory.get_base_dir()
		_refresh())
	row.add_child(_up)
	_folder = Kit.label("", SsokType.CAPTION)
	_folder.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	row.add_child(_folder)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 160
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	_files = VBoxContainer.new()
	_files.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_files)
	_field = LineEdit.new()
	_field.max_length = 120
	_field.placeholder_text = "Project file name"
	_field.text_changed.connect(func(_value: String) -> void: _refresh_accept())
	_field.text_submitted.connect(func(_value: String) -> void: _choose_file())
	body.add_child(_field)
	_accept = Kit.button("", "", &"primary")
	_accept.pressed.connect(_choose_file)
	actions.add_child(_accept)
	_replace = KitConfirm.create_confirmation("Replace this project file?", "Saving here will replace the existing file.")
	_replace.confirmed.connect(func() -> void: _send_path(_pending_path))
	add_child(_replace)


func choose(save: bool) -> void:
	saving = save
	_field.text = "ssok-project.json" if save else ""
	title_label.text = "Export to file" if save else "Import from file"
	_accept.text = title_label.text
	_refresh()
	present(Vector2(500, 420), _field if saving else _up)


func _refresh() -> void:
	_folder.text = _directory.trim_prefix("user://")
	_up.disabled = _directory == "user://"
	for child: Node in _files.get_children():
		_files.remove_child(child)
		child.queue_free()
	for directory: String in DirAccess.get_directories_at(_directory):
		var item: KitButton = _item(directory, "folder-open")
		item.pressed.connect(func() -> void:
			_directory = _directory.path_join(directory)
			_refresh())
	for filename: String in DirAccess.get_files_at(_directory):
		if filename.get_extension().to_lower() == "json":
			var item: KitButton = _item(filename, "code-xml")
			item.pressed.connect(func() -> void:
				_field.text = filename
				_refresh_accept()
				_accept.grab_focus())
	_refresh_accept()


func _item(caption: String, icon: String) -> KitButton:
	var item: KitButton = Kit.button(caption, icon, &"ghost")
	item.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	item.clip_text = true
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_files.add_child(item)
	return item


func _refresh_accept() -> void:
	var filename: String = _field.text.strip_edges()
	_accept.disabled = not filename.is_valid_filename() or filename.get_extension().to_lower() != "json"


func _choose_file() -> void:
	if _accept.disabled:
		return
	var path: String = _directory.path_join(_field.text.strip_edges())
	if saving and FileAccess.file_exists(path):
		_pending_path = path
		_replace.ask()
	else:
		_send_path(path)


func _send_path(path: String) -> void:
	close()
	file_selected.emit(path)
