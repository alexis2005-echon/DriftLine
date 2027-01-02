class_name ViewRanges
extends RefCounted
## REWORK Part 2: every object of a map has a view distance. Anything the builders left without one gets the preset's
## scenery distance, plus half its own size because Godot measures to the middle of the object.

static var _rules := {}
static var _debug := {}


## Debug builds only, off by default (data/props.json debug_colours): each source gets a colour of its own, to tell them
## apart on the phone. Otherwise `normal` comes back.
static func debug_colour(source: String, normal: Color) -> Color:
	if _debug.is_empty():
		_debug = JsonData.load_file("res://data/props.json").get("debug_colours", {"on": false})
	if not OS.is_debug_build() or not bool(_debug.get("on", false)):
		return normal
	return Color.html(str(_debug[source]))


## The same for a whole MultiMesh: a flat material of that colour while the switch is on, else `normal`.
static func debug_material(source: String, normal: Material) -> Material:
	var col := debug_colour(source, Color(0, 0, 0, 0))
	if col.a == 0.0:
		return normal
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	return m


## A margin on each switch distance, so a LOD or an edge does not flip back and forth (data/props.json).
static func hysteresis(g: GeometryInstance3D) -> void:
	var rules: Dictionary = JsonData.load_file("res://data/props.json").rules if _rules.is_empty() else _rules
	_rules = rules
	if g.visibility_range_begin > 0.0:
		g.visibility_range_begin_margin = float(rules.lod_margin_m)
	if g.visibility_range_end > 0.0:
		g.visibility_range_end_margin = float(rules.lod_margin_m if g.visibility_range_end < 200.0 else rules.cull_margin_m)


static func apply(root: Node, far_m: float) -> int:
	var done := 0
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g.visibility_range_end > 0.0:
			continue
		var box := g.custom_aabb if g.custom_aabb.has_volume() else g.get_aabb()
		var half := box.size.length() * 0.5
		g.set_meta("_vr_auto", half)
		g.visibility_range_end = far_m + half
		hysteresis(g)
		done += 1
	return done


## Live draw-distance update for nodes previously tagged by apply() or in far_scenery.
static func update_far(root: Node, far_m: float) -> void:
	if root == null:
		return
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g.has_meta("_vr_auto"):
			g.visibility_range_end = far_m + float(g.get_meta("_vr_auto"))
			hysteresis(g)
		elif g.is_in_group("far_scenery"):
			g.set_meta("base_end", far_m)
			g.visibility_range_end = maxf(far_m, g.visibility_range_begin + 20.0)
			hysteresis(g)
