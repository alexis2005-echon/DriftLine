class_name ViewRanges
extends RefCounted
## REWORK Part 2: every object of a map has a view distance. Anything the builders left without one gets the preset's
## scenery distance, plus half its own size because Godot measures to the middle of the object.


static func apply(root: Node, far_m: float) -> int:
	var done := 0
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g.visibility_range_end > 0.0:
			continue
		var box := g.custom_aabb if g.custom_aabb.has_volume() else g.get_aabb()
		g.visibility_range_end = far_m + box.size.length() * 0.5
		done += 1
	return done
