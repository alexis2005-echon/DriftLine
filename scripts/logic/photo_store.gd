class_name PhotoStore
extends RefCounted
## UI-26: crops a screen picture to the chosen shape and saves it: the phone's Pictures folder, or the album inside the
## game (user://photos) where that folder cannot be written.

const ALBUM := "user://photos"


## The largest centred part of a picture with this shape.
static func crop_rect(size: Vector2i, w: float, h: float) -> Rect2i:
	var k := minf(size.x / w, size.y / h)
	var out := Vector2i(floori(w * k), floori(h * k))
	return Rect2i((size - out) / 2, out)


static func pictures_dir() -> String:
	var base := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	return base.path_join("DriftLine") if base != "" else ""


static func file_name(unix: float) -> String:
	var t := Time.get_datetime_dict_from_unix_time(int(unix) + int(Time.get_time_zone_from_system().bias) * 60)
	return "DriftLine_%04d%02d%02d_%02d%02d%02d_%02d.png" % [t.year, t.month, t.day, t.hour, t.minute, t.second, int(fposmod(unix, 1.0) * 100.0)]


## {ok, path, in_game}: in_game = the phone's folder refused it.
static func save(img: Image, dir: String = pictures_dir(), album: String = ALBUM) -> Dictionary:
	var name_ := file_name(Time.get_unix_time_from_system())
	for d: String in [dir, album]:
		if d == "":
			continue
		DirAccess.make_dir_recursive_absolute(d)
		var path := d.path_join(name_)
		if DirAccess.dir_exists_absolute(d) and img.save_png(path) == OK and FileAccess.file_exists(path):
			return {"ok": true, "path": path, "in_game": d == album}
	return {"ok": false, "path": "", "in_game": false}


## Pictures in the game's own album, newest first.
static func album(dir: String = ALBUM) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		if f.ends_with(".png"):
			out.append(dir.path_join(f))
	out.sort()
	out.reverse()
	return out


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
