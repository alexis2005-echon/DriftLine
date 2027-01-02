class_name PhotoStore
extends RefCounted
## UI-26: crops a screen picture to the chosen shape and saves it: always kept in the game's album (user://photos) so it
## is viewable in-game, and also exported to the device's Pictures/DriftLine folder (via Android MediaStore on Android, or
## direct file write on desktop / older Android).

const ALBUM := "user://photos"
const FOLDER_NAME := "DriftLine"


## The largest centred part of a picture with this shape.
static func crop_rect(size: Vector2i, w: float, h: float) -> Rect2i:
	var k := minf(size.x / w, size.y / h)
	var out := Vector2i(floori(w * k), floori(h * k))
	return Rect2i((size - out) / 2, out)


static func pictures_dir() -> String:
	var base := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	return base.path_join(FOLDER_NAME) if base != "" else ""


static func file_name(unix: float) -> String:
	var t := Time.get_datetime_dict_from_unix_time(int(unix) + int(Time.get_time_zone_from_system().bias) * 60)
	return "DriftLine_%04d%02d%02d_%02d%02d%02d_%02d.png" % [t.year, t.month, t.day, t.hour, t.minute, t.second, int(fposmod(unix, 1.0) * 100.0)]


## Saves the picture into the game's album and exports a copy to the device's Pictures folder.
## Returns {ok, path, album_path, device_path, saved_to_device, in_game}.
static func save(img: Image, dir: String = pictures_dir(), album_dir: String = ALBUM) -> Dictionary:
	var name_ := file_name(Time.get_unix_time_from_system())
	var album_path := _write_png(img, album_dir, name_)
	var device := _export_image(img, album_path, name_, dir)
	var saved_device := bool(device.ok)
	var device_path := str(device.path)
	var ok := album_path != "" or saved_device
	return {
		"ok": ok,
		"path": device_path if saved_device else album_path,
		"album_path": album_path,
		"device_path": device_path,
		"saved_to_device": saved_device,
		"in_game": ok and not saved_device,
	}


## Exports an already-saved album PNG to the device's Pictures/DriftLine folder.
static func export_file_to_device(album_path: String, dir: String = pictures_dir()) -> Dictionary:
	if album_path == "" or not FileAccess.file_exists(album_path):
		return {"ok": false, "path": ""}
	var img := Image.load_from_file(album_path)
	if img == null:
		return {"ok": false, "path": ""}
	return _export_image(img, album_path, album_path.get_file(), dir)


static func _write_png(img: Image, dir: String, name_: String) -> String:
	if dir == "":
		return ""
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(name_)
	if DirAccess.dir_exists_absolute(dir) and img.save_png(path) == OK and FileAccess.file_exists(path):
		return path
	return ""


static func _export_image(img: Image, source_path: String, name_: String, dir: String) -> Dictionary:
	if OS.get_name() == "Android" and dir == pictures_dir():
		var media := _save_android_mediastore(source_path, img, name_)
		if bool(media.ok):
			return media
	var written := _write_png(img, dir, name_)
	if written != "":
		return {"ok": true, "path": written}
	return {"ok": false, "path": ""}


## Android 10+ (API 29+) Scoped Storage save to Pictures/DriftLine via MediaStore + ContentResolver (no storage permission
## needed). Uses dynamic JavaClassWrapper / AndroidRuntime singletons so desktop builds compile cleanly.
static func _save_android_mediastore(source_path: String, img: Image, name_: String) -> Dictionary:
	if not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"):
		return {"ok": false, "path": ""}
	var runtime: Object = Engine.get_singleton("AndroidRuntime")
	var jcw: Object = Engine.get_singleton("JavaClassWrapper")
	var activity: Variant = runtime.call("getActivity")
	if activity == null:
		return {"ok": false, "path": ""}
	var media_cls: Variant = jcw.call("wrap", "android.provider.MediaStore$Images$Media")
	var values_cls: Variant = jcw.call("wrap", "android.content.ContentValues")
	var env_cls: Variant = jcw.call("wrap", "android.os.Environment")
	var factory_cls: Variant = jcw.call("wrap", "android.graphics.BitmapFactory")
	var format_cls: Variant = jcw.call("wrap", "android.graphics.Bitmap$CompressFormat")
	if media_cls == null or values_cls == null or env_cls == null or factory_cls == null or format_cls == null:
		return {"ok": false, "path": ""}
	var tmp_path := ""
	var read_path := source_path
	if read_path == "" or not FileAccess.file_exists(read_path):
		tmp_path = "user://_photo_export_tmp.png"
		if img.save_png(tmp_path) != OK:
			return {"ok": false, "path": ""}
		read_path = tmp_path
	var global_path := ProjectSettings.globalize_path(read_path)
	var bitmap: Variant = factory_cls.call("decodeFile", global_path)
	if bitmap == null:
		if tmp_path != "":
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return {"ok": false, "path": ""}
	# Godot's JavaClassWrapper builds an object by calling the class name ("ContentValues"); "new" is the fallback
	var values: Variant = values_cls.call("ContentValues")
	if values == null:
		values = values_cls.call("new")
	if values == null:
		bitmap.call("recycle")
		return {"ok": false, "path": ""}
	values.call("put", "_display_name", name_)
	values.call("put", "mime_type", "image/png")
	values.call("put", "relative_path", "%s/%s" % [str(env_cls.get("DIRECTORY_PICTURES")), FOLDER_NAME])
	var resolver: Variant = activity.call("getContentResolver")
	var uri: Variant = resolver.call("insert", media_cls.get("EXTERNAL_CONTENT_URI"), values)
	var saved := false
	if uri != null:
		var stream: Variant = resolver.call("openOutputStream", uri)
		if stream != null:
			saved = bool(bitmap.call("compress", format_cls.get("PNG"), 100, stream))
			stream.call("flush")
			stream.call("close")
		if not saved:
			resolver.call("delete", uri, null, null)
	bitmap.call("recycle")
	if tmp_path != "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	return {"ok": saved, "path": "Pictures/%s/%s" % [FOLDER_NAME, name_] if saved else ""}


## Pictures in the game's own album, newest first.
static func album(dir: String = ALBUM) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		if f.ends_with(".png"):
			out.append(dir.path_join(f))
	out.sort()
	out.reverse()
	return out


static func count(dir: String = ALBUM) -> int:
	return album(dir).size()


## Removes a picture from the game's album only.
static func delete_photo(path: String, dir: String = ALBUM) -> bool:
	if not path.ends_with(".png") or not path.begins_with(dir + "/"):
		return false
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) == OK


## Where the camera goes: on the way out from the car it stops before anything it may not be in, and stays over the ground.
## ground(p) -> height, solid(p) -> bool, both on the plane.
static func camera_at(aim: Vector3, yaw: float, pitch: float, dist: float, near: float, min_up: float, ground: Callable, solid: Callable) -> Vector3:
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var free := 1.2
	var d := free
	while d <= dist + 0.001:
		var p := aim + dir * d
		if solid.call(Vector2(p.x, p.z)):
			break
		free = d
		d = minf(d + 0.4, dist) if d < dist else dist + 1.0
	if free < dist - 0.001:
		free = maxf(free - 0.4, 1.2)
	var at := aim + dir * free
	at.y = maxf(at.y, float(ground.call(Vector2(at.x, at.z))) + min_up)
	return at
