extends SceneTree
## Makes a lighter copy of a ready pack (CardWars.pck) without the scans: the card pictures
## inside are compressed again as tools/webp_pack.gd says, every other file is copied as it is.
## The pack it reads is not changed. With the scans use make_pictures.gd: compressing a
## picture that was compressed already loses more than compressing the scan once.
##   godot --headless --path . -s res://tools/repack_pictures.gd -- <old.pck> <new.pck>
##   godot --headless --path . -s res://tools/repack_pictures.gd -- --check <old.pck> <new.pck>
## --check opens every picture of both packs and compares the lists, sizes and pixels.

const WebpPack = preload("res://tools/webp_pack.gd")
const PACK_MAGIC := 0x43504447
const TMP := "user://repack"
const PSNR_WARN := 28.0

var _files := {}         # path -> [offset, size]
var _failed := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var check := args.size() > 0 and args[0] == "--check"
	if check:
		args = args.slice(1)
	if args.size() != 2 or args[0].simplify_path() == args[1].simplify_path():
		print("usage: -- [--check] <old.pck> <new.pck>")
		quit(1)
		return
	if check:
		await _check(args[0], args[1])
	else:
		await _repack(args[0], args[1])
	quit(1 if _failed else 0)


func _repack(from: String, to: String) -> void:
	if FileAccess.file_exists(to):
		_fail("already there: " + to)
		return
	_files = read_list(from)
	if _files.is_empty():
		_fail("cannot read " + from)
		return
	WebpPack.setup()
	DirAccess.make_dir_recursive_absolute(TMP)
	var t0 := Time.get_ticks_msec()
	var pics: Array = _files.keys().filter(is_picture)
	var made := await WebpPack.parallel(pics.size(), func(i: int) -> bool:
		var img := WebpPack.unpack(read_bytes(from, _files[pics[i]]))
		if img == null:
			push_error("cannot read " + pics[i])
			return false
		var quality := WebpPack.THUMB_QUALITY if pics[i].contains("/thumbs/") else WebpPack.SHARP_QUALITY
		return WebpPack.save(img, TMP.path_join("new_%d.res" % i), quality))
	if made != pics.size():
		_fail("only %d of %d pictures made" % [made, pics.size()])
	var packer := PCKPacker.new()
	if not _failed and packer.pck_start(to) != OK:
		_fail("cannot write " + to)
	var f := FileAccess.open(from, FileAccess.READ)
	for path: String in ([] if _failed else _files.keys()):
		var at := pics.find(path)
		var bytes := PackedByteArray()
		if at >= 0:
			bytes = FileAccess.get_file_as_bytes(TMP.path_join("new_%d.res" % at))
		# A picture that did not get smaller stays as it was.
		if at < 0 or bytes.is_empty() or bytes.size() >= int(_files[path][1]):
			f.seek(_files[path][0])
			bytes = f.get_buffer(_files[path][1])
		if packer.add_file_from_buffer(path, bytes) != OK:
			_fail("cannot add " + path)
	if not _failed and packer.flush() != OK:
		_fail("cannot write " + to)
	for i in pics.size():
		DirAccess.remove_absolute(TMP.path_join("new_%d.res" % i))
	if not _failed:
		print("%d files, %d pictures made again in %d s: %.1f MB -> %.1f MB" % [_files.size(), pics.size(),
				(Time.get_ticks_msec() - t0) / 1000, _mb(from), _mb(to)])


func _check(from: String, to: String) -> void:
	WebpPack.setup()      # keeps the compressed pictures, as the game's tools do
	var old := read_list(from)
	var new := read_list(to)
	if old.is_empty() or new.is_empty():
		_fail("cannot read the packs")
	for path: String in old:
		if not new.has(path):
			_fail("missing: " + path)
	for path: String in new:
		if not old.has(path):
			_fail("not in the old pack: " + path)
	if _failed:
		return
	var paths := old.keys()
	var worst := {}
	var lock := Mutex.new()
	var ok := await WebpPack.parallel(paths.size(), func(i: int) -> bool:
		var path: String = paths[i]
		if not is_picture(path):
			return read_bytes(from, old[path]) == read_bytes(to, new[path])
		var x := WebpPack.unpack(read_bytes(from, old[path]))
		var y := open_picture(to, new[path], "new_%d" % i)      # as the game does
		if x == null or y == null or y.is_empty() or x.get_size() != y.get_size() \
				or x.get_format() != y.get_format() or x.get_mipmap_count() != y.get_mipmap_count():
			push_error("cannot open it, or it has another size: " + path)
			return false
		var p := psnr(x, y)
		lock.lock()
		worst[path] = p
		lock.unlock()
		return p >= PSNR_WARN)
	var by_psnr := worst.keys()
	by_psnr.sort_custom(func(p, q): return worst[p] < worst[q])
	print("%d files, %d of them pictures; good: %d" % [paths.size(), worst.size(), ok])
	for path: String in by_psnr.slice(0, 8):
		print("  %.1f dB  %s" % [worst[path], path])
	if ok != paths.size():
		_fail("%d files are broken, differ or are below %d dB" % [paths.size() - ok, PSNR_WARN])


## Likeness of the first mip level in dB, from every 7th pixel (enough to find a broken picture).
static func psnr(x: Image, y: Image) -> float:
	var a := x.get_data()
	var b := y.get_data()
	var sum := 0.0
	var n := 0
	for at in range(0, x.get_width() * x.get_height() * 4, 28):
		if a[at + 3] < 250:
			continue
		for c in 3:
			var d := float(a[at + c] - b[at + c])
			sum += d * d
		n += 3
	return 99.0 if sum == 0.0 else 10.0 * log(65025.0 * n / sum) / log(10.0)


static func is_picture(path: String) -> bool:
	return path.ends_with(".res") and (path.contains("/sharp/") or path.contains("/thumbs/"))


## The picture of a texture that Godot itself reads from the pack; null when it cannot.
static func open_picture(pck: String, at: Array, name: String) -> Image:
	DirAccess.make_dir_recursive_absolute(TMP)
	var tmp := TMP.path_join(name + ".res")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_buffer(read_bytes(pck, at))
	f.close()
	WebpPack.texture_lock.lock()
	var tex := ResourceLoader.load(tmp, "", ResourceLoader.CACHE_MODE_IGNORE) as PortableCompressedTexture2D
	var img := tex.get_image() if tex != null else null
	tex = null
	WebpPack.texture_lock.unlock()
	DirAccess.remove_absolute(tmp)
	return img


static func read_bytes(pck: String, at: Array) -> PackedByteArray:
	var f := FileAccess.open(pck, FileAccess.READ)
	f.seek(at[0])
	return f.get_buffer(at[1])


## Every file of a pack: path -> [offset, size]. {} when it is no pack or is encrypted.
static func read_list(pck: String) -> Dictionary:
	var f := FileAccess.open(pck, FileAccess.READ)
	if f == null or f.get_32() != PACK_MAGIC:
		return {}
	var version := f.get_32()
	f.seek(f.get_position() + 12)
	var flags := f.get_32()
	var base := f.get_64()
	if version < 2 or flags & 1:
		return {}
	if version >= 3:
		f.seek(f.get_64())
	else:
		f.seek(f.get_position() + 64)
	var out := {}
	for i in f.get_32():
		var path := f.get_buffer(f.get_32()).get_string_from_utf8()
		var offset := f.get_64()
		var size := f.get_64()
		f.seek(f.get_position() + 20)
		if not path.begins_with("res://"):
			path = "res://" + path
		out[path] = [base + offset, size]
	return out


func _fail(text: String) -> void:
	_failed = true
	push_error(text)


static func _mb(path: String) -> float:
	return FileAccess.open(path, FileAccess.READ).get_length() / 1048576.0
