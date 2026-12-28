class_name SmackIndex
extends RefCounted
## Every roadside thing a car can hit (data/smackables.json), in a grid. Pure: the map builder fills it with what it
## draws, VehicleSim asks it what a car touches. A query allocates nothing.

const SOFT := 0
const LIGHT := 1
const HEAVY := 2
const SOLID := 3
const NONE := -1

signal knocked(id: int, vel: Vector2)   # a thing left its place: the effects and the recording listen
signal struck(id: int)                  # a car ran into one that does not give way
signal restored                         # everything is back in its place

static var _config: Dictionary = {}
static var _kinds: Dictionary = {}

var normal := Vector2.ZERO   # of the last contact: from the thing towards the circle
var depth := 0.0             # of the last contact: how far the circle is inside
var drawn := {}              # id -> Array of [MultiMesh, instance, material, transform]: where it is on screen

var _pos := PackedVector2Array()
var _y := PackedFloat32Array()
var _radius := PackedFloat32Array()     # circle; 0 = a turned box
var _half := PackedVector2Array()
var _axis := PackedVector2Array()       # the box's x axis
var _kind := PackedByteArray()
var _down := PackedByteArray()
var _name := PackedStringArray()
var _cells := {}                        # Vector2i -> Array of ids
var _cell := 8.0
var _window := 2.5


static func config() -> Dictionary:
	if _config.is_empty():
		_config = JsonData.load_file("res://data/smackables.json")
		var k: Dictionary = _config.kinds
		for pair: Array in [["soft", SOFT], ["light", LIGHT], ["heavy", HEAVY], ["solid", SOLID]]:
			for id: String in k[pair[0]]:
				_kinds[id] = pair[1]
	return _config


## SOFT, LIGHT, HEAVY, SOLID, or NONE: not something a car hits here (buildings and walls keep their own rules).
static func kind_of(kit: String) -> int:
	config()
	return int(_kinds.get(kit, NONE))


## Speed share a thing takes from the car that hits it (soft, light and heavy).
static func speed_loss(kit: String) -> float:
	var kind := kind_of(kit)
	var row: Dictionary = config().hits[["soft", "light", "heavy"][kind]]
	var exception: Dictionary = row.get("exceptions", {}).get(kit, {})
	return float(exception.get("speed_loss", row.speed_loss))


func _init() -> void:
	var shape: Dictionary = config().hit_shape
	_cell = float(shape.grid_m)
	_window = float(shape.height_window_m)


func size() -> int:
	return _pos.size()


func name_of(id: int) -> String:
	return _name[id]


func kind(id: int) -> int:
	return _kind[id]


func position_of(id: int) -> Vector2:
	return _pos[id]


func height_of(id: int) -> float:
	return _y[id]


func is_down(id: int) -> bool:
	return _down[id] == 1


## A thing of kit `kit` standing at `pos`, height y. `box` = the kit mesh's bounds before `scale`; `yaw` as the node's
## rotation.y. Returns its id, or NONE for a kit that cannot be hit.
func add_kit(kit: String, pos: Vector2, y: float, yaw: float, scale: float, box: AABB) -> int:
	var k := kind_of(kit)
	if k == NONE:
		return NONE
	var shape: Dictionary = config().hit_shape
	if kit == "tree" or kit.begins_with("tree_"):
		return _add(kit, k, pos, y, float(shape.tree_radius_m) * scale, Vector2.ZERO, Vector2.RIGHT)
	var axis := Vector2(cos(yaw), -sin(yaw))
	if kit == "billboard":
		return _add(kit, k, pos, y, 0.0, Vector2.ONE * float(shape.billboard_post_m) * 0.5, axis)
	var half := Vector2(box.size.x, box.size.z) * scale * 0.5
	var mid := box.get_center() * scale
	var at := pos + axis * mid.x + Vector2(sin(yaw), cos(yaw)) * mid.z
	if maxf(half.x, half.y) <= minf(half.x, half.y) * float(shape.square_ratio):
		return _add(kit, k, at, y, (half.x + half.y) * 0.5, Vector2.ZERO, axis)
	return _add(kit, k, at, y, 0.0, half, axis)


func _add(kit: String, k: int, pos: Vector2, y: float, radius: float, half: Vector2, axis: Vector2) -> int:
	var id := _pos.size()
	_pos.append(pos)
	_y.append(y)
	_radius.append(radius)
	_half.append(half)
	_axis.append(axis)
	_kind.append(k)
	_down.append(0)
	_name.append(kit)
	var reach := radius if radius > 0.0 else half.length()
	for cx in range(floori((pos.x - reach) / _cell), floori((pos.x + reach) / _cell) + 1):
		for cz in range(floori((pos.y - reach) / _cell), floori((pos.y + reach) / _cell) + 1):
			var key := Vector2i(cx, cz)
			if not _cells.has(key):
				_cells[key] = []
			(_cells[key] as Array).append(id)
	return id


## The first standing thing that the circle (centre c, radius r, at height y) overlaps, other than `skip`; NONE when
## there is none. Fills `normal` and `depth`.
func contact(c: Vector2, r: float, y: float, skip: int = NONE) -> int:
	for cx in range(floori((c.x - r) / _cell), floori((c.x + r) / _cell) + 1):
		for cz in range(floori((c.y - r) / _cell), floori((c.y + r) / _cell) + 1):
			var key := Vector2i(cx, cz)
			if not _cells.has(key):
				continue
			for id: int in _cells[key]:
				if id != skip and _down[id] == 0 and absf(_y[id] - y) <= _window and _overlaps(id, c, r):
					return id
	return NONE


func _overlaps(id: int, c: Vector2, r: float) -> bool:
	var d := c - _pos[id]
	var radius := _radius[id]
	if radius > 0.0:
		var dist := d.length()
		if dist >= r + radius:
			return false
		normal = d / dist if dist > 0.0001 else Vector2.RIGHT
		depth = r + radius - dist
		return true
	var ax := _axis[id]
	var az := Vector2(-ax.y, ax.x)
	var local := Vector2(d.dot(ax), d.dot(az))
	var half := _half[id]
	var near := local.clamp(-half, half)
	var out := local - near
	var gap := out.length()
	if gap > 0.0001:
		if gap >= r:
			return false
		normal = (ax * out.x + az * out.y) / gap
		depth = r - gap
		return true
	# the centre is inside the box: leave by the nearest side
	var to_x := half.x - absf(local.x)
	var to_z := half.y - absf(local.y)
	if to_x < to_z:
		normal = ax * (1.0 if local.x >= 0.0 else -1.0)
		depth = to_x + r
	else:
		normal = az * (1.0 if local.y >= 0.0 else -1.0)
		depth = to_z + r
	return true


## It is hit and leaves its place. `vel`: of the car, for the effect.
func knock(id: int, vel: Vector2) -> void:
	_down[id] = 1
	knocked.emit(id, vel)


## Everything back in its place (restart, next event, a time trial's new lap).
func reset() -> void:
	_down.fill(0)
	restored.emit()


## The builder drew thing `id` as instance `i` of `mm`.
func draws(id: int, mm: MultiMesh, i: int, mat: Material, at: Transform3D) -> void:
	if id == NONE:
		return
	if not drawn.has(id):
		drawn[id] = []
	(drawn[id] as Array).append([mm, i, mat, at])
