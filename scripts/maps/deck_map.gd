class_name DeckMap
extends RefCounted
## MAP-10: the road heights of a map whose roads all stand on a viaduct (map JSON key "deck": {file, range_m}). One value
## per terrain cell, 16 bit like the heightmap. Only meant to be read on and just beside the road.

const REACH_M := 4.0           # the deck reaches this far past the edge of the road
const WALL_M := 2.36           # past the edge of the road to the face of the drawn parapet rail (2.5 m out, 0.28 m wide)

var _data: PackedByteArray
var _cols := 0
var _rows := 0
var _cell := 1.0
var _lo := 0.0
var _k := 0.0


## null when the roads of the map lie on the ground.
static func load_map(def: Dictionary) -> DeckMap:
	if not def.has("deck"):
		return null
	var d := DeckMap.new()
	var img := MapPack._image(MapPack.DIR + str(def.deck.file))
	img.convert(Image.FORMAT_RGB8)
	d._data = img.get_data()
	d._cols = img.get_width()
	d._rows = img.get_height()
	d._cell = float(def.grid.cell_px) * MapPack.mpp(def)
	d._lo = float(def.deck.range_m[0])
	d._k = (float(def.deck.range_m[1]) - d._lo) / 65535.0
	return d


func _at(c: int, r: int) -> float:
	var i := (clampi(r, 0, _rows - 1) * _cols + clampi(c, 0, _cols - 1)) * 3
	return _lo + (_data[i] * 256 + _data[i + 1]) * _k


func height(p: Vector2) -> float:
	var fx := p.x / _cell - 0.5
	var fz := p.y / _cell - 0.5
	var c := floori(fx)
	var r := floori(fz)
	return lerpf(lerpf(_at(c, r), _at(c + 1, r), fx - c), lerpf(_at(c, r + 1), _at(c + 1, r + 1), fx - c), fz - r)
