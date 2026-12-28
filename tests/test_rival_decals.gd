extends GutTest
## The AI racers' decal sets: every King and story rival has a valid one, and the same racer always looks the same.

const KINGS := ["dex", "mara", "silas", "ada", "ines", "orin"]


func _valid(name: String, raw: Array) -> void:
	assert_eq(DecalSet.clean(raw).size(), raw.size(), name + ": known ids, within the limits")


func test_every_king_and_rival_has_a_valid_set() -> void:
	var cfg := RivalDecals.config()
	assert_eq(cfg.kings.keys(), KINGS)
	var seen := {}
	for who: String in KINGS:
		var set_: Array = cfg.kings[who]
		_valid(who, set_)
		assert_between(set_.size(), 6, 9, who)
		assert_true(set_.any(func(d: Dictionary) -> bool: return d.zone == "windshield"), who + " windshield strip")
		assert_eq(set_.map(func(d: Dictionary) -> String: return d.colour).reduce(func(a: Array, c: String) -> Array:
			if not a.has(c):
				a.append(c)
			return a, []).size(), 1, who + " one colour theme")
		var ids: Array = set_.map(func(d: Dictionary) -> String: return d.id)
		ids.sort()
		assert_false(seen.has(str(ids)), who + " shares a set")
		seen[str(ids)] = true
	for who: String in cfg.rivals:
		_valid(who, cfg.rivals[who])
		assert_between((cfg.rivals[who] as Array).size(), 3, 5, who)
	assert_eq((cfg.shared as Array).size(), 8)
	for i in cfg.shared.size():
		_valid("shared %d" % i, cfg.shared[i])
		assert_between((cfg.shared[i] as Array).size(), 1, 3, "shared %d" % i)


func test_the_same_racer_gets_the_same_readable_set() -> void:
	var a := RivalDecals.set_for("Rafi Cruz", 1, Color.RED)
	assert_eq(a, RivalDecals.set_for("Rafi Cruz", 1, Color.RED))
	assert_false(a.is_empty())
	assert_eq(RivalDecals.set_for("", 9, Color.RED), RivalDecals.set_for("", 9, Color.RED))
	assert_eq(RivalDecals.set_for("Dex Domingo", 1, Color("#EDBB2A"))[0].id, "dking")
	for d: Dictionary in RivalDecals.set_for("Dex", 1, Color.BLACK):
		assert_eq(d.colour, "white", "no black on dark paint")
	for d: Dictionary in RivalDecals.set_for("Silas", 1, Color.WHITE):
		assert_eq(d.colour, "black", "no white on light paint")


func test_every_king_car_carries_the_whole_set() -> void:
	for no in range(1, 7):
		var who := str(Campaign.config().chapters[no - 1].king)
		var id := Cutscenes.king_car(no)
		var set_ := RivalDecals.set_for(who, id, Color("#888888"))
		assert_true(set_.size() >= 6, "%s in car %d keeps %d" % [who, id, set_.size()])
		var mesh := CarDecals.mesh_for(id, set_, Cutscenes.look_kit(who, id))
		assert_lt(mesh.surface_get_array_len(0) / 3, 3000)


func test_a_rival_model_wears_it() -> void:
	var node: Node3D = autofree(CarModels.instance_for(1, Config.car_models, null, {}, Color.TRANSPARENT, RivalDecals.set_for("Dex", 1, RivalDecals.stock_paint(1))))
	assert_eq(node.find_children("Decals", "MeshInstance3D", true, false).size(), 1)


func test_decals_stay_out_of_the_flash_overlay_and_hide_with_the_body() -> void:
	var c := CarController.new()
	c.car_id = 1
	c.decals = RivalDecals.set_for("Dex", 1, RivalDecals.stock_paint(1))
	add_child_autofree(c)
	c.setup(autofree(Track.new()), 1, false)
	var decals := c.find_children("Decals", "MeshInstance3D", true, false)[0] as MeshInstance3D
	assert_false(c._body_meshes.has(decals))
	assert_true(c._extras.has(decals))
	c.hide_body(true)
	assert_false(decals.visible)
