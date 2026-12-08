extends SceneTree

const FONT_DIR: String = "res://assets/fonts/"
const LIMIT: int = 4_000_000
const SOURCE_EXTENSIONS: PackedStringArray = ["gd", "tscn", "tres", "import", "godot", "py", "md", "json"]

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SsokLocale.update_fonts()
	var font_files: Array[String] = []
	var total: int = 0
	for name: String in DirAccess.get_files_at(FONT_DIR):
		if name.get_extension() not in ["otf", "ttf", "woff", "woff2"]:
			continue
		var path: String = FONT_DIR + name
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		var font: FontFile = load(path) as FontFile
		_check(font != null and not font.allow_system_fallback, name + " uses bundled fallback only")
		font_files.append(name)
		total += file.get_length()
	_check(font_files.size() == 5 and total <= LIMIT, "five faces fit the raw font budget")
	print("Raw font bytes: %d / %d" % [total, LIMIT])

	var english: Dictionary = {}
	for locale: String in ["ko", "ja", "zh_CN"]:
		var catalog: Translation = load("res://assets/locales/%s.po" % locale) as Translation
		_check(catalog != null, locale + " catalog loads")
		if catalog == null:
			continue
		var glyphs: Dictionary = {}
		for key: String in catalog.get_message_list():
			_glyphs(key, english)
			_glyphs(catalog.get_message(key), glyphs)
		_check_glyphs(locale, glyphs)
	# English source strings are the msgids in this repository's catalogs.
	_check_glyphs("en", english)

	var hangul: Dictionary = {}
	for point: int in range(0xAC00, 0xD7A4):
		hangul[point] = true
	_check_glyphs("modern Hangul", hangul)
	_check(SsokLocale.ui_font.get_font_weight() == 400, "regular face")
	_check(SsokLocale.ui_medium_font.get_font_weight() == 500, "medium face")
	_check(SsokLocale.ui_bold_font.get_font_weight() == 700, "bold face")
	_check(not SsokLocale.ui_font.get_supported_chars().is_empty(), "Pretendard face loaded")
	_check(not SsokLocale.bundled_font.has_char(0xAC00) and not SsokLocale.bundled_font.has_char(0x41), "CJK face removes Hangul and Latin")
	for font: Font in [SsokLocale.ui_medium_font, SsokLocale.ui_bold_font, SsokLocale.code_font]:
		_check(font.has_char(0xD7A3) and font.has_char(0x3042) and font.has_char(0x4E2D), "fallback reaches full Hangul, kana and Han")

	var tabular: Font = SsokType.measurements_font()
	var width: float = _digit_width("0", tabular)
	for digit: String in "123456789":
		_check(is_equal_approx(_digit_width(digit, tabular), width), "tabular advance: " + digit)
	var base: Font = SsokType.font(SsokType.BODY)
	_check(not is_equal_approx(_digit_width("1", base), _digit_width("0", base)), "body digits stay proportional")

	var property: String = "_".join(["variation", "embolden"])
	_scan("res://", property)
	print("font_coverage_check: %d failure(s)" % _failures)
	quit(1 if _failures else 0)


func _digit_width(digit: String, font: Font) -> float:
	var line := TextLine.new()
	line.add_string(digit, font, 20)
	return line.get_line_width()


func _glyphs(message: String, points: Dictionary) -> void:
	for character: String in message:
		var point: int = character.unicode_at(0)
		if point >= 32 and point not in [0x200B, 0x200C, 0x200D, 0xFE0F, 0xFEFF]:
			points[point] = true


func _check_glyphs(name: String, points: Dictionary) -> void:
	_check(not points.is_empty(), name + " has a character inventory")
	var missing := PackedStringArray()
	for point: int in points:
		if not SsokLocale.ui_font.has_char(point):
			missing.append("U+%04X" % point)
	_check(missing.is_empty(), name + " missing glyphs: " + ", ".join(missing))
	print("%s: %d covered / %d unique code points" % [name, points.size() - missing.size(), points.size()])


func _scan(path: String, property: String) -> void:
	var directory: DirAccess = DirAccess.open(path)
	if directory == null:
		return
	for file: String in directory.get_files():
		if file.get_extension() in SOURCE_EXTENSIONS:
			var source: String = path.path_join(file)
			_check(not FileAccess.get_file_as_string(source).contains(property), "synthetic bold in " + source)
	for child: String in directory.get_directories():
		if not child.begins_with(".") and child not in ["build", "__pycache__", "node_modules"]:
			_scan(path.path_join(child), property)


func _check(ok: bool, context: String) -> void:
	if not ok:
		_failures += 1
		push_error(context)
