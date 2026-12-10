extends SceneTree

var _files: Array[String] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3 or not ProjectSettings.load_resource_pack(args[0]):
		push_error("Expected a readable export pack and output manifest path")
		quit(1)
		return
	# The Web title starts from glyph subsets; its deferred packs bring everything else.
	if args[2] == "Web":
		for font_name: String in ["Pretendard-Regular.otf", "Pretendard-Medium.otf", "Pretendard-Bold.otf", "SsokCJK-Regular.otf"]:
			if args.size() > 3 and ResourceLoader.exists("res://assets/fonts/" + font_name):
				push_error("Full font in the Web boot pack: " + font_name)
				quit(1)
				return
	for index: int in range(3, args.size()):
		if args[2] != "Web" or not ProjectSettings.load_resource_pack(args[index]):
			push_error("Expected a readable deferred Web pack: " + args[index])
			quit(1)
			return
	_scan("res://")
	_files.sort()
	var output: FileAccess = FileAccess.open(args[1], FileAccess.WRITE)
	output.store_string(JSON.stringify(_files, "  ") + "\n")
	var failures: int = 0
	for path: String in _files:
		if path.begins_with("res://tools/") or path.begins_with("res://tests/") or path.begins_with("res://docs/") or path.begins_with("res://build/") or ".blend" in path or path.get_file().begins_with(".env"):
			push_error("Development-only resource included in export: " + path)
			failures += 1
		if args[2] == "Web" and (path.begins_with("res://assets/construction_kit/obj/") \
				or path.begins_with("res://assets/modular_humanoid/obj/")):
			push_error("Mesh generator source included in Web export: " + path)
			failures += 1
	for scene: String in ["res://scenes/app.tscn", "res://scenes/main.tscn", "res://stages/raise_flag/level.tscn"]:
		if not ResourceLoader.exists(scene):
			push_error("Missing application scene: " + scene)
			failures += 1
	for font_name: String in ["Pretendard-Regular.otf", "Pretendard-Medium.otf", "Pretendard-Bold.otf", "SsokCJK-Regular.otf", "JetBrainsMono-Regular.ttf"]:
		var font: FontFile = load("res://assets/fonts/" + font_name) as FontFile
		if font == null or font.allow_system_fallback:
			push_error("Missing or misconfigured bundled workshop font: " + font_name)
			failures += 1
	for id: String in ["arm", "rover", "pup", "claw-crane", "dash"]:
		if not ResourceLoader.exists("res://assets/featured_robots/" + id + ".png", "Texture2D"):
			push_error("Missing featured robot thumbnail: " + id)
			failures += 1
	for id: String in ["lab", "finish-line", "raise-flag", "wall-brake"]:
		if not ResourceLoader.exists("res://assets/stages/art/" + id + ".jpg", "Texture2D"):
			push_error("Missing beginner stage card art: " + id)
			failures += 1
	var identity: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/stage_runtime_identity.json")) if FileAccess.file_exists("res://assets/stage_runtime_identity.json") else {}
	if not identity is Dictionary or not identity.has("res://src/runtime/stage_evaluator.gd"):
		push_error("Missing stage runtime/model identity manifest")
		failures += 1
	print("Export resource audit: %d files, %d failures" % [_files.size(), failures])
	quit(1 if failures else 0)


func _scan(path: String) -> void:
	var directory: DirAccess = DirAccess.open(path)
	if directory == null:
		return
	for file: String in directory.get_files():
		_files.append(path.path_join(file))
	for child: String in directory.get_directories():
		_scan(path.path_join(child))
