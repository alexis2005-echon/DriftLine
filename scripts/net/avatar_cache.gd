class_name AvatarCache
extends Node
## Downloads and caches custom WebP avatars from GET /avatars/:id?v=:rev into user://avatar_cache/.
## Preset and Driver avatars need zero network fetches.

signal loaded(cache_key: String, texture: Texture2D)

const CACHE_DIR := "user://avatar_cache"
const MAX_MEM := 64

static var current: AvatarCache

var _mem: Dictionary = {}        # cache_key -> ImageTexture
var _order: Array[String] = []
var _pending: Dictionary = {}    # cache_key -> true


func _enter_tree() -> void:
	current = self
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)


func _exit_tree() -> void:
	if current == self:
		current = null


static func key_of(av: Dictionary) -> String:
	return "%s_%s_v%d" % [str(av.get("type", "preset")), str(av.get("val", "helmet_green")), int(av.get("rev", 0))]


## Returns a cached Texture2D if ready, or null (and kicks off an async download for custom avatars).
func get_texture(av: Dictionary, http_base: String) -> Texture2D:
	if str(av.get("type", "preset")) != "custom":
		return null
	if not bool(Prefs.get_s("show_custom_avatars")):
		return null
	var pid := str(av.get("val", ""))
	var rev := int(av.get("rev", 0))
	if pid == "" or http_base == "":
		return null
	var k := key_of(av)
	if _mem.has(k):
		return _mem[k] as Texture2D
	var disk := "%s/%s.webp" % [CACHE_DIR, k]
	if FileAccess.file_exists(disk):
		var bytes := FileAccess.get_file_as_bytes(disk)
		var tex := _decode_webp(bytes)
		if tex != null:
			_remember(k, tex)
			return tex
	if not _pending.has(k):
		_pending[k] = true
		_fetch_async(k, "%s/avatars/%s?v=%d" % [http_base, pid, rev], disk)
	return null


func _fetch_async(k: String, url: String, disk: String) -> void:
	var req := HTTPRequest.new()
	req.timeout = 8.0
	add_child(req)
	req.request_completed.connect(func(_res: int, code: int, _hdrs: PackedStringArray, body: PackedByteArray) -> void:
		_pending.erase(k)
		req.queue_free()
		if code != 200 or body.size() < 12:
			return
		var tex := _decode_webp(body)
		if tex == null:
			return
		var f := FileAccess.open(disk, FileAccess.WRITE)
		if f != null:
			f.store_buffer(body)
			f.close()
		_remember(k, tex)
		loaded.emit(k, tex))
	if req.request(url) != OK:
		_pending.erase(k)
		req.queue_free()


static func _decode_webp(bytes: PackedByteArray) -> ImageTexture:
	var img := Image.new()
	if img.load_webp_from_buffer(bytes) != OK:
		return null
	return ImageTexture.create_from_image(img)


func _remember(k: String, tex: ImageTexture) -> void:
	_mem[k] = tex
	_order.erase(k)
	_order.append(k)
	while _order.size() > MAX_MEM:
		var old: String = _order.pop_front()
		_mem.erase(old)


## Crops an Image to a centered square, resizes to 128x128, and encodes as lossy WebP <= 25 KB.
static func prepare_custom_webp(src: Image) -> PackedByteArray:
	if src == null or src.is_empty():
		return PackedByteArray()
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var side := mini(img.get_width(), img.get_height())
	var x0 := (img.get_width() - side) / 2
	var y0 := (img.get_height() - side) / 2
	var sq := img.get_region(Rect2i(x0, y0, side, side))
	var dim := int(SocialText.avatars_cfg().get("custom_size", 128))
	sq.resize(dim, dim, Image.INTERPOLATE_LANCZOS)
	var max_bytes := int(SocialText.avatars_cfg().get("max_upload_bytes", 25600))
	for q in [0.78, 0.62, 0.48, 0.35]:
		var buf := sq.save_webp_to_buffer(true, q)
		if buf.size() > 0 and buf.size() <= max_bytes:
			return buf
	return PackedByteArray()
