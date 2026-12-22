class_name CarModels
extends RefCounted
## Loads a car's 3D model by car id (CAR-03). A hand-made scene at res://assets/cars/<id>.tscn
## wins, then the roster GLB (CarGlb); otherwise (the specials) the placeholder kit is generated from
## data/car_models.json. The equipped body kits (PCU-05) are added to both. `models` is Config.car_models. Result meta: tail_mat (optional), length, width.
## kits = {slot: kit dict {family, ...}}; not applied to hand-made scenes.

static func instance_for(car_id: int, models: Dictionary, car_name: String, color_override: Variant = null, with_badge: bool = false, kits: Dictionary = {}, stripe: Color = Color(0, 0, 0, 0)) -> Node3D:
	var scene_path := "res://assets/cars/%d.tscn" % car_id
	if ResourceLoader.exists(scene_path):
		var n := (load(scene_path) as PackedScene).instantiate() as Node3D
		if not n.has_meta("length"):
			n.set_meta("length", 5.0)
		return n
	var entry: Dictionary = models.get("cars", {}).get(str(car_id), {})
	var base: Dictionary = models.get("bases", {}).get(str(entry.get("body", "sedan")), {})
	var col := Color.html(str(entry.get("color", "#888888")))
	var vis := float(models.get("visual_scale", 1.0))
	var badge := car_name if with_badge else ""
	var glb := CarGlb.path_for(car_id)
	var root: Node3D
	if glb != "":
		root = CarGlb.build(car_id, glb, color_override, badge, vis, stripe)
		base = CarGlb.fit_for(car_id)   # body kits are sized from the GLB's own hull
		col = ((root.get_child(0) as MeshInstance3D).get_surface_override_material(CarGlb.PAINT) as StandardMaterial3D).albedo_color
	else:
		if color_override is Color:
			col = color_override
		root = CarKit.build(base, col, badge, vis, stripe)
	for slot: String in kits:
		var k := KitMesh.build(slot, str(kits[slot].family), base, col)
		k.scale = Vector3.ONE   # root carries the visual scale already: kits live in hull space
		root.add_child(k)
	root.set_meta("tris", CarKit.triangle_count(root) + _kit_tris(root))
	return root


static func _kit_tris(root: Node) -> int:
	var n := 0
	for ch in root.get_children():
		if ch is Node3D and not (ch is MeshInstance3D) and not (ch is Label3D):
			n += CarKit.triangle_count(ch)
	return n
