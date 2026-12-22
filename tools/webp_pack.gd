extends RefCounted
## How the card pictures are compressed: shared by make_sharp.gd, make_thumbs.gd and
## repack_pictures.gd. A picture and its mip levels go into one PortableCompressedTexture2D (WebP).
## The slowest WebP method makes a file about 13% smaller at the same quality number and is read
## just as fast. Compared by eye at 1:1: at 0.75 flat dark backgrounds get a visible grain, at 0.8
## they do not (tools/repack_pictures.gd --check measures a pack). It is slow to write (~3 s a
## card), so pictures are made on half the cores.

const SHARP_QUALITY := 0.8
const THUMB_QUALITY := 0.8
const METHOD := 6
const HEADER := 20             # bytes of PortableCompressedTexture2D before its first picture
const METHOD_SETTING := "rendering/textures/webp_compression/compression_method"

## Godot without a window (--headless) loses textures that several threads make at once: the
## pictures are compressed side by side, but the textures are made one at a time.
static var texture_lock := Mutex.new()


## Before the first save() or load, on the main thread. The setting is changed for this run only.
static func setup() -> void:
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	ProjectSettings.set_setting(METHOD_SETTING, METHOD)


## `img` (RGBA8 with its mip levels) as PortableCompressedTexture2D keeps it: what its
## create_from_image() makes, without making a texture.
static func pack(img: Image, quality: float) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(HEADER)
	out.encode_u16(0, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY)
	out.encode_u16(2, 3)        # WebP
	out.encode_u32(4, img.get_format())
	out.encode_u32(8, img.get_mipmap_count() + 1)
	out.encode_u32(12, img.get_width())
	out.encode_u32(16, img.get_height())
	var data := img.get_data()
	for level in img.get_mipmap_count() + 1:
		var w := maxi(1, img.get_width() >> level)
		var h := maxi(1, img.get_height() >> level)
		var from := img.get_mipmap_offset(level)
		var webp := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data.slice(from, from + w * h * 4)) \
				.save_webp_to_buffer(true, quality)
		var size := PackedByteArray([0, 0, 0, 0])
		size.encode_u32(0, webp.size())
		out.append_array(size)
		out.append_array(webp)
	return out


## The picture with its mip levels out of a saved .res file's bytes; null when it is not one of ours.
static func unpack(file: PackedByteArray) -> Image:
	var at := 0
	while true:                 # "RIFF" of the first level
		at = file.find(0x52, at)
		if at < 0:
			return null
		if file.slice(at, at + 4).get_string_from_ascii() == "RIFF":
			break
		at += 1
	var head := at - 4 - HEADER
	if head < 0 or file.decode_u16(head + 2) != 3 or file.decode_u32(head + 4) != Image.FORMAT_RGBA8:
		return null
	var w := file.decode_u32(head + 12)
	var h := file.decode_u32(head + 16)
	var data := PackedByteArray()
	at -= 4
	for level in file.decode_u32(head + 8):
		var size := file.decode_u32(at)
		var img := Image.new()
		if img.load_webp_from_buffer(file.slice(at + 4, at + 4 + size)) != OK \
				or img.get_width() != maxi(1, w >> level) or img.get_height() != maxi(1, h >> level):
			return null
		img.convert(Image.FORMAT_RGBA8)
		data.append_array(img.get_data())
		at += 4 + size
	return Image.create_from_data(w, h, data.size() > w * h * 4, Image.FORMAT_RGBA8, data)


static func save(img: Image, dst: String, quality: float) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dst.get_base_dir()))
	var data := pack(img, quality)
	texture_lock.lock()
	var tex := PortableCompressedTexture2D.new()
	tex.keep_compressed_buffer = true
	tex.set("_data", data)
	var err := ResourceSaver.save(tex, dst)
	tex = null
	texture_lock.unlock()
	if err == OK:
		return true
	push_error("cannot write " + dst)
	return false


## Calls work(i) for every i below n on half the cores; returns how many gave true. Call it with
## await: making a texture in a thread needs the main loop to go on.
static func parallel(n: int, work: Callable) -> int:
	if n == 0:
		return 0
	var done := []
	done.resize(n)
	done.fill(false)
	var lock := Mutex.new()
	var one := func(i: int) -> void:
		var ok: bool = work.call(i)
		lock.lock()
		done[i] = ok
		lock.unlock()
	var id := WorkerThreadPool.add_group_task(one, n, maxi(1, OS.get_processor_count() / 2), true, "pictures")
	var said := Time.get_ticks_msec()
	while not WorkerThreadPool.is_group_task_completed(id):
		await Engine.get_main_loop().process_frame
		OS.delay_msec(5)
		if Time.get_ticks_msec() - said > 15000:
			said = Time.get_ticks_msec()
			print("  %d of %d" % [WorkerThreadPool.get_group_processed_element_count(id), n])
	WorkerThreadPool.wait_for_group_task_completion(id)
	return done.count(true)
