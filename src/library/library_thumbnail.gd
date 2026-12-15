class_name LibraryThumbnail
extends RefCounted

## Library card pictures: a 16:9 crop of the run viewport, small enough for the free tier.
const WIDTH: int = 480
const HEIGHT: int = 270


## Center-crop any image to 16:9 and scale it to the card size. Returns null for empty input.
static func from_image(source: Image) -> Image:
	if source == null or source.is_empty() or source.get_width() < 16 or source.get_height() < 9:
		return null
	var image: Image = source.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGB8)
	var width: int = image.get_width()
	var height: int = image.get_height()
	var crop := Rect2i(0, 0, width, height)
	if float(width) / float(height) > float(WIDTH) / float(HEIGHT):
		crop.size.x = roundi(height * float(WIDTH) / float(HEIGHT))
		crop.position.x = (width - crop.size.x) / 2
	else:
		crop.size.y = roundi(width * float(HEIGHT) / float(WIDTH))
		crop.position.y = (height - crop.size.y) / 2
	image = image.get_region(crop)
	image.resize(WIDTH, HEIGHT, Image.INTERPOLATE_LANCZOS)
	return image


## WebP keeps cards small; PNG is the fallback when the encoder is unavailable.
static func encode(image: Image) -> Dictionary:
	if image == null or image.is_empty():
		return {}
	var bytes: PackedByteArray = image.save_webp_to_buffer(true, 0.8)
	if not bytes.is_empty() and bytes.size() <= SupabaseLibrary.MAX_THUMBNAIL_BYTES:
		return {"bytes": bytes, "mime": "image/webp", "extension": "webp"}
	bytes = image.save_png_to_buffer()
	if bytes.is_empty() or bytes.size() > SupabaseLibrary.MAX_THUMBNAIL_BYTES:
		return {}
	return {"bytes": bytes, "mime": "image/png", "extension": "png"}


static func texture_from_bytes(bytes: PackedByteArray) -> Texture2D:
	if bytes.size() < 12 or bytes.size() > SupabaseLibrary.MAX_THUMBNAIL_BYTES:
		return null
	var image := Image.new()
	var error: Error = ERR_FILE_UNRECOGNIZED
	if bytes[0] == 0x89 and bytes[1] == 0x50:
		error = image.load_png_from_buffer(bytes)
	elif bytes.slice(0, 4).get_string_from_ascii() == "RIFF" and bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		error = image.load_webp_from_buffer(bytes)
	if error != OK or image.is_empty() or image.get_width() > 2048 or image.get_height() > 2048:
		return null
	return ImageTexture.create_from_image(image)
