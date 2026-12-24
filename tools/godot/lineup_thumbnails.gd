extends SceneTree

## Trim the transparent Blender studio renders and write 128 px Godot tray images
## without initializing a graphics device. Supply the render folder and catalog IDs.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for id: String in args.slice(1):
		var shot := Image.load_from_file(args[0].path_join(id + "-front.png"))
		if shot == null or shot.get_used_rect().size == Vector2i.ZERO:
			quit(1)
			return
		var cropped := shot.get_region(shot.get_used_rect())
		var size := Vector2(cropped.get_size())
		size *= 118.0 / maxf(size.x, size.y)
		cropped.resize(maxi(1,roundi(size.x)),maxi(1,roundi(size.y)),Image.INTERPOLATE_LANCZOS)
		var pic := Image.create_empty(128,128,false,Image.FORMAT_RGBA8)
		cropped.convert(Image.FORMAT_RGBA8)
		pic.blit_rect(cropped,Rect2i(Vector2i.ZERO,cropped.get_size()),(Vector2i(128,128)-cropped.get_size())/2)
		if pic.save_png("res://assets/part_thumbnails/" + id + ".png") != OK:
			quit(1)
			return
	print("lineup_thumbnails: %d pictures" % (args.size()-1))
	quit()
