class_name MiniMap
extends Control
## HUD mini-map: the track's road network (main loop/path and alleys) scaled into the control,
## the player car as a marker with heading, rivals / suspects as dots. North-up.
## When the map pack minimap images exist (Phase 7) they replace the drawn lines; until then it is
## drawn from the road splines, so it always matches the racing line.

var player: CarController
var rivals: Array[CarController] = []
var suspect_color := UiTheme.SUSPECT
var pin_color := UiTheme.GOLD       # the player's pin: the map's accent colour (ENV-01 rule 6), set by bind()

var _roads: Array[PackedVector2Array] = []
var _scale := 1.0
var _origin := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(track: Track, p_player: CarController, p_rivals: Array[CarController]) -> void:
	player = p_player
	rivals = p_rivals
	if track.map_id != "":   # the pin wears the map's accent colour
		pin_color = EnvPreset.get_preset(EnvPreset.load_config(), track.map_id, false).get("accent", UiTheme.GOLD)
	_roads.clear()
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
	if fit_main_only:   # MAP-06: the whole map, dimmed, with the event road bright on top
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
	_scale = minf((sz.x - 16.0) / size_m.x, (sz.y - 16.0) / size_m.y)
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


func _draw() -> void:
	if _tex != null and _whole.has_area():
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.MAP_BG, true)
		draw_texture_rect_region(_tex, Rect2(_to_local_pt(_whole.position), _whole.size * _scale), _region, UiTheme.MAP_DIM)
	elif _tex != null:
		draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, size), _region)
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.SHADE_SOFT, true)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.MAP_BG, true)
	draw_rect(Rect2(Vector2.ZERO, size), UiTheme.CYAN.darkened(0.5), false, 2.0)
	if not _prepared:
		_prepare_lines()
	if _side_lines.size() >= 2:
		draw_multiline(_side_lines, UiTheme.CYAN.darkened(0.45), 3.0)   # every other road in ONE draw call
	if _main_line.size() > 1:
		draw_polyline(_main_line, UiTheme.CYAN, 4.0, true)
	for r in rivals:
		draw_circle(_to_local_pt(r.model.pos), 5.0, suspect_color)
	if player:
		var c := _to_local_pt(player.model.pos)
		var h := player.model.heading
		var fwd := Vector2(sin(h), -cos(h))
		var right := Vector2(cos(h), sin(h))
		draw_colored_polygon(PackedVector2Array([c + fwd * 11.0, c - fwd * 7.0 + right * 6.0, c - fwd * 7.0 - right * 6.0]), pin_color)
