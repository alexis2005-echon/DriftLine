extends GutTest
## Decals plan part 1: the makers and the decal data.

const Roster := preload("res://tests/validate/validate_roster.gd")


func _inside(rect: Array) -> bool:
	return rect[0] >= 0 and rect[1] >= 0 and rect[0] + rect[2] <= 2048 and rect[1] + rect[3] <= 2048


func test_every_car_has_one_of_the_six_makers() -> void:
	assert_eq(Config.roster.size(), (JsonData.load_file("res://data/cars.json").cars as Array).size())
	assert_eq(Makers.ids().size(), 6)
	for c: CarStats in Config.roster + Config.specials:
		assert_true(Makers.ids().has(c.maker), c.display_name)
		assert_eq(c.full_name(), "%s %s" % [Makers.name_of(c.maker), c.display_name])


func test_every_logo_is_inside_the_atlas() -> void:
	var atlas: Texture2D = load("res://assets/decals/atlas.png")
	assert_eq(atlas.get_size(), Vector2(2048, 2048))
	for id: String in Makers.ids():
		assert_true(_inside(Makers.by_id(id).rect), id)
		assert_gt(Makers.by_id(id).outline.size(), 2)
	var decals: Array = JsonData.load_file("res://data/decals.json").decals
	assert_eq(decals.size(), 42)
	for d: Dictionary in decals:
		assert_true(_inside(d.colour) and _inside(d.one_colour), d.id)


func test_prices_one_free_brand_per_group() -> void:
	var free := {}
	var paid := 0
	for d: Dictionary in JsonData.load_file("res://data/decals.json").decals:
		if d.group == "Crew tags":
			assert_eq(int(d.price), 0)
		elif int(d.price) == 0:
			assert_false(free.has(d.group), "one free in %s" % d.group)
			free[d.group] = true
		else:
			assert_between(int(d.price), 500, 1500, d.id)
			paid += 1
	assert_eq([free.size(), paid], [12, 24])


func test_no_new_name_is_a_real_brand() -> void:
	var names: Array = []
	for id: String in Makers.ids():
		names.append(Makers.name_of(id))
	for d: Dictionary in JsonData.load_file("res://data/decals.json").decals:
		names.append(str(d.name))
	for c: CarStats in Config.roster + Config.specials:
		names.append(c.full_name())
	for n: String in names:
		for word: String in n.to_lower().split(" ", false):
			assert_false(Roster.BRANDS.has(word), n)


func test_the_car_screen_shows_the_maker_and_the_garage_filters_by_it() -> void:
	var s := CarSelect.new()
	add_child_autofree(s)
	await wait_process_frames(2)
	var row: Node = s.find_child("MakerName", true, false)
	assert_eq((row.get_child(1) as Label).text, Makers.name_of(GameState.active_car().maker))
	var h := HubScreen.new()
	h.room = "garage"
	add_child_autofree(h)
	await wait_process_frames(2)
	var g := h._room_node as RoomGarage
	(g.find_child("Maker_valtieri", true, false) as Button).pressed.emit()
	await wait_process_frames(12)
	assert_gt(g._grid.get_child_count(), 0)
	for card: Node in g._grid.get_children():
		assert_eq(Config.car(int(str(card.name).trim_prefix("Car_"))).maker, "valtieri")
	(g.find_child("Maker_valtieri", true, false) as Button).pressed.emit()
	assert_eq(g.filtered().size(), Config.roster.size())
	RoomGarage.maker = ""
