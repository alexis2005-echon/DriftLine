class_name MiniMap
extends Control
## HUD mini-map: the track's road network (main loop/path and alleys) scaled into the control,
## the player car as a marker with heading, rivals / suspects as dots. North-up.
## When the map pack minimap images exist (Phase 7) they replace the drawn lines; until then it is
## drawn from the road splines, so it always matches the racing line.

const AHEAD_M := 160.0              # how much of the road ahead is gold

var player: CarController
var rivals: Array[CarController] = []
var lost_at := Vector2.INF   # hunt: where the suspect was last seen; it is not shown until it is found again
var suspect_color := UiTheme.SUSPECT
var suspects := false               # Pursuit: the other cars are suspects, drawn as red diamonds
var target: CarController           # the rival the player catches next
var bare := false                   # race HUD and pause: no background, the race road white with a dark edge
var police: Array[CarController] = []   # GDM-31: blue dots with a red heart, only those on the road
var hazard: RoadHazard              # the roadblock or strip that stands now
var names := false                  # car names beside the dots (pause)
var pin_color := UiTheme.YELLOW       # the player's pin: the map's accent colour (ENV-01 rule 6), set by bind()

var _mesh := HudMesh.new()
var _roads: Array[PackedVector2Array] = []
var _scale := 1.0
var _origin := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(track: Track, p_player: CarController, p_rivals: Array[CarController]) -> void:
	player = p_player
	rivals = p_rivals
	if track.map_id != "":   # the pin wears the map's accent colour
		pin_color = EnvPreset.get_preset(EnvPreset.load_config(), track.map_id, false).get("accent", UiTheme.YELLOW)
	_roads.clear()
	_path = track.main if not track.modes.has("pursuit") else null
	_whole = Rect2()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	_tex = null
	var fit_main_only := track.map_id != "" and not track.modes.has("pursuit")
	for path in track.roads:
		var pts := PackedVector2Array()
		var step := maxi(1, int(8.0 / path.ds))
		for i in range(0, path.count, step):
			pts.append(path.points[i])
		if path.closed:
			pts.append(path.points[0])
		_roads.append(pts)
		if fit_main_only and path != track.main:
			continue
		lo = lo.min(path.bounds.position)
		hi = hi.max(path.bounds.end)
	var sz := custom_minimum_size
	if bare:
		if _path != null:   # a race: only its own road, as large as it fits
			lo = _path.bounds.position
			hi = _path.bounds.end
	elif fit_main_only:   # MAP-06: the whole map, dimmed, with the event road bright on top
		_tex = MapPack.minimap_texture(track.map_def)
		_whole = Rect2(Vector2.ZERO, Vector2(track.map_def.image_px[0], track.map_def.image_px[1]) * MapPack.mpp(track.map_def))
		_region = Rect2(Vector2.ZERO, _tex.get_size())
		lo = _whole.position
		hi = _whole.end
	elif track.map_id != "":   # pursuit: the map pack's minimap image, zoomed on the roads (square window)
		lo -= Vector2(40, 40)
		hi += Vector2(40, 40)
		var side := maxf(hi.x - lo.x, hi.y - lo.y)
		var centre := (lo + hi) * 0.5
		lo = centre - Vector2(side, side) * 0.5
		hi = centre + Vector2(side, side) * 0.5
		_tex = MapPack.minimap_texture(track.map_def)
		var k := float(track.map_def.get("minimap_scale", 0.5)) / MapPack.mpp(track.map_def)
		_region = Rect2(lo * k, (hi - lo) * k)
	var size_m := (hi - lo).max(Vector2.ONE)
	var edge := 16.0 if not bare else 40.0 * _ink()
	_scale = minf((sz.x - edge) / size_m.x, (sz.y - edge) / size_m.y)
	_origin = lo - ((sz - size_m * _scale) * 0.5) / _scale
	_side_lines.clear()
	_prepared = false
	queue_redraw()


var _side_lines := PackedVector2Array()
var _main_line := PackedVector2Array()


var _prepared := false
var _tex: Texture2D
var _region := Rect2()
var _whole := Rect2()   # world metres of the whole map; empty when the window is zoomed (pursuit, test track)


func _prepare_lines() -> void:
	_prepared = true
	_main_line.clear()
	if _roads.size() > 0:
		for p in _roads[0]:
			_main_line.append(_to_local_pt(p))
	for i in range(1, _roads.size()):
		var r: PackedVector2Array = _roads[i]
		for k in range(r.size() - 1):
			_side_lines.append(_to_local_pt(r[k]))
			_side_lines.append(_to_local_pt(r[k + 1]))


func _to_local_pt(p: Vector2) -> Vector2:
	return (p - _origin) * _scale


var _path: PathSamples     # the race road; null in Pursuit, where every road counts


## Line widths follow the map's size: 1.0 on the race HUD.
func _ink() -> float:
	return custom_minimum_size.x / 326.0


## The dark edge under everything makes it read on sky, grass, snow and at night without a backing panel.
func _rival_at(r: CarController) -> Vector2:
	return r.model.pos if lost_at == Vector2.INF else lost_at


func _draw_bare() -> void:
	if not _prepared:
		_prepare_lines()
	if _main_line.size() < 2:
		return
	var k := _ink()
	if _path == null:
		if _side_lines.size() >= 2:
			draw_multiline(_side_lines, UiTheme.faded(UiTheme.SLOT, 0.8), 15.0 * k)
			draw_polyline(_main_line, UiTheme.faded(UiTheme.SLOT, 0.8), 15.0 * k, true)
			draw_multiline(_side_lines, UiTheme.WHITE, 6.0 * k)
		draw_polyline(_main_line, UiTheme.WHITE, 6.0 * k, true)
	else:   # the race: road, road ahead and flag as one draw call
		_mesh.line(_main_line, UiTheme.faded(UiTheme.SLOT, 0.85), 25.0 * k)
		_mesh.line(_main_line, UiTheme.WHITE, 12.0 * k)
		if player:
			var ahead := PackedVector2Array()   # the road coming up
			var step := maxi(1, int(12.0 / _path.ds))
			for i in range(0, int(AHEAD_M / _path.ds), step):
				var at := player.sim.main_idx + i
				if not _path.closed and at >= _path.count:
					break
				ahead.append(_to_local_pt(_path.points[_path.wrap_i(at)]))
			if ahead.size() > 1:
				_mesh.line(ahead, UiTheme.YELLOW, 15.0 * k)
		var flag := _to_local_pt(_path.points[0 if _path.closed else _path.count - 1])
		_mesh.rect(Rect2(flag - Vector2(14, 14) * k, Vector2(28, 28) * k), UiTheme.WHITE)
		_mesh.rect(Rect2(flag - Vector2(8, 8) * k, Vector2(16, 16) * k), UiTheme.INK)
		_mesh.flush(self)
	var dots: Array[CarController] = []
	for r in rivals:
		var c := _to_local_pt(_rival_at(r))
		if suspects:
			for d: Array in [[20.0, UiTheme.INK], [14.0, suspect_color]]:
				var e: float = d[0] * k
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -e), c + Vector2(e, 0), c + Vector2(0, e), c + Vector2(-e, 0)]), d[1])
		else:
			dots.append(r)
	for pass_i in 2:   # the same picture in a row costs one draw call
		for r in dots:
			var half := (15.0 if pass_i == 0 else 10.0) * k
			var tint := UiTheme.INK if pass_i == 0 else (UiTheme.BOOST_TEXT if r == target else suspect_color)
			draw_texture_rect(UiTheme.icon("disc"), Rect2(_to_local_pt(r.model.pos) - Vector2(half, half), Vector2(half, half) * 2.0), false, tint)
	for r in police:
		if r.visible:
			for d: Array in [[15.0, UiTheme.INK], [11.0, UiTheme.POLICE_BLUE], [5.0, UiTheme.POLICE_RED]]:
				var h: float = d[0] * k
				draw_texture_rect(UiTheme.icon("disc"), Rect2(_to_local_pt(r.model.pos) - Vector2(h, h), Vector2(h, h) * 2.0), false, d[1])
	if is_instance_valid(hazard):
		var at := _to_local_pt(hazard.path.pos_at_s(hazard.s))
		if hazard.kind == RoadHazard.BLOCK:
			draw_rect(Rect2(at - Vector2(26, 13) * k, Vector2(52, 26) * k), UiTheme.WHITE, true)
			draw_rect(Rect2(at - Vector2(21, 8) * k, Vector2(42, 16) * k), UiTheme.BLOCK_RED, true)
		else:
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -24) * k, at + Vector2(24, 18) * k, at + Vector2(-24, 18) * k]), UiTheme.INK)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -15) * k, at + Vector2(16, 13) * k, at + Vector2(-16, 13) * k]), UiTheme.YELLOW)
	if player:
		draw_set_transform(_to_local_pt(player.model.pos), player.model.heading, Vector2.ONE)
		draw_texture_rect(UiTheme.icon("map_pin"), Rect2(Vector2(-30, -30) * k, Vector2(60, 60) * k), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if names:
		_draw_names(k)


func _draw_names(k: float) -> void:
	var font := UiTheme.bold_font()
	var fsz := UiTheme.fs(28)
	var taken: Array[Rect2] = []
	for r in rivals:
		var text := Config.car(r.car_id).display_name
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
		var c := _to_local_pt(_rival_at(r))
		for off: Vector2 in [Vector2(24.0 * k, -w.y * 0.5), Vector2(-w.x - 24.0 * k, -w.y * 0.5), Vector2(-w.x * 0.5, 18.0 * k), Vector2(-w.x * 0.5, -w.y - 18.0 * k)]:
			var box := Rect2(c + off, w)
			if not Rect2(Vector2.ZERO, size).encloses(box) or taken.any(func(t: Rect2) -> bool: return t.intersects(box)):
				continue
			taken.append(box)
			var at := box.position + Vector2(0.0, font.get_ascent(fsz))
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 10, UiTheme.INK)
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.WHITE)
			break


func _draw() -> void:
	if bare:
		_draw_bare()
		return
	if _tex != null and _whole.has_area():
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.MAP_BG, true)
		draw_texture_rect_region(_tex, Rect2(_to_local_pt(_whole.position), _whole.size * _scale), _region, UiTheme.MAP_DIM)
	elif _tex != null:
		draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, size), _region)
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.SHADE_SOFT, true)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.MAP_BG, true)
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.BOOST.darkened(0.5), false, 2.0)
	if not _prepared:
		_prepare_lines()
	if _side_lines.size() >= 2:
		draw_multiline(_side_lines, UiTheme.BOOST.darkened(0.45), 3.0)   # every other road in ONE draw call
	if _main_line.size() > 1:
		draw_polyline(_main_line, UiTheme.BOOST, 4.0, true)
	for r in rivals:
		draw_circle(_to_local_pt(_rival_at(r)), 5.0, suspect_color)
	if player:
		var c := _to_local_pt(player.model.pos)
		var h := player.model.heading
		var fwd := Vector2(sin(h), -cos(h))
		var right := Vector2(cos(h), sin(h))
		draw_colored_polygon(PackedVector2Array([c + fwd * 11.0, c - fwd * 7.0 + right * 6.0, c - fwd * 7.0 - right * 6.0]), pin_color)
