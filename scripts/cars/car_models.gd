class_name CarModels
extends RefCounted
## Loads a car's 3D model by car id (CAR-03). A hand-made scene at res://assets/cars/<id>.tscn
## wins, then the roster GLB (CarGlb); otherwise (the specials) the placeholder kit is generated from
## data/car_models.json. `models` is Config.car_models. Result meta: tail_mat (optional), length, width.
## kit = the whole-car kit worn (PCU-05, data/kits.json), {} = Stock. A kit only goes on the GLB of its own car.

static var _sizes: Dictionary = {}   # car id -> Vector2(width, length)
static var _size_data: Dictionary = {}


## The drawn car's (width, length) in metres, for the walls (VehicleSim). No nodes are made.
static func body_size(car_id: int) -> Vector2:
	if _sizes.has(car_id):
		return _sizes[car_id]
	if _size_data.is_empty():
		_size_data = JsonData.load_file("res://data/car_models.json")
		for e: Dictionary in JsonData.load_file("res://data/special_vehicles.json").get("vehicles", []):
			_size_data["cars"][str(int(e.id))] = e.get("model", {})
	var entry: Dictionary = _size_data.cars.get(str(car_id), {})
	var fit: Dictionary = _size_data.bases.get(str(entry.get("body", "sedan")), _size_data.bases.sedan)
	if str(entry.get("body", "")) != "pickup" and CarGlb.path_for(car_id) != "":
		fit = CarGlb.fit_for(car_id)
	var out := Vector2(float(fit.width), float(fit.length)) * float(_size_data.get("visual_scale", 1.0))
	_sizes[car_id] = out
	return out


static func instance_for(car_id: int, models: Dictionary, color_override: Variant = null, kit: Dictionary = {}, stripe: Color = Color(0, 0, 0, 0), decals: Array = []) -> Node3D:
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
	var glb := CarGlb.path_for(car_id)
	var root: Node3D
	if str(entry.get("body", "")) == "pickup":   # Big Rework page 10: the Hauler is a real pickup
		root = VehicleModels.instance("hauler", color_override if color_override is Color else col)
		root.scale = Vector3.ONE * vis
		root.set_meta("length", float(root.get_meta("length")) * vis)
		if root.has_meta("head_lamps"):
			var scaled: Array[Vector3] = []
			for p: Vector3 in root.get_meta("head_lamps"):
				scaled.append(p * vis)
			root.set_meta("head_lamps", scaled)
	elif glb != "":
		root = CarGlb.build(car_id, glb, color_override, vis, stripe)
		if int(kit.get("car", 0)) == car_id:
			CarGlb.wear(root, car_id, kit)
	else:
		if color_override is Color:
			col = color_override
		root = CarKit.build(base, col, vis, stripe)
	CarBadge.fit(root, car_id, str(kit.get("id", "")) if int(kit.get("car", 0)) == car_id else "")
	CarDecals.fit(root, car_id, decals, kit)
	root.set_meta("tris", CarKit.triangle_count(root))
	return root
