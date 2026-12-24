extends SceneTree

var _overrides: int = 0
var _styleboxes: int = 0
var _pattern: RegEx = RegEx.create_from_string("\\badd_theme_[a-z_]+_override\\s*\\(")
var _boxes: RegEx = RegEx.create_from_string("\\bStyleBoxFlat\\.new\\s*\\(")


func _initialize() -> void:
	_scan("res://src")
	_scan("res://scenes")
	_scan("res://stages")
	print("UI kit boundary: %d theme override calls, %d StyleBoxFlat constructors outside the kit" % [_overrides, _styleboxes])
	var strict: bool = "--strict" in OS.get_cmdline_user_args()
	quit(1 if strict and (_overrides > 0 or _styleboxes > 0) else 0)


func _scan(path: String) -> void:
	if path == "res://src/ui/kit":
		return
	for file: String in DirAccess.get_files_at(path):
		if file.get_extension() != "gd":
			continue
		var source: String = path.path_join(file)
		var overrides: int = 0
		var styleboxes: int = 0
		for line: String in FileAccess.get_file_as_string(source).split("\n", false):
			if line.strip_edges().begins_with("#"):
				continue
			overrides += _pattern.search_all(line).size()
			styleboxes += _boxes.search_all(line).size()
		if overrides > 0 or styleboxes > 0:
			print("%s: %d overrides, %d StyleBoxFlat constructors" % [source, overrides, styleboxes])
		_overrides += overrides
		_styleboxes += styleboxes
	for directory: String in DirAccess.get_directories_at(path):
		_scan(path.path_join(directory))
