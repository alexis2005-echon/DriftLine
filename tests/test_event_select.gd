extends GutTest
## UI-19: choose event on the location map.

const VIEW := Vector2(984, 700)


func _screen(map: String = "", route: String = "") -> EventSelect:
	var s := EventSelect.new()
	s.start_map = map
	s.start_route = route
	s.start_tier = "F"
	add_child_autofree(s)
	return s


func _map(s: EventSelect) -> LocationMap:
	return s.find_child("LocationMap", true, false) as LocationMap


func _rows(s: EventSelect) -> Array:
	return s.find_children("Route_*", "Button", true, false)


func test_every_route_is_framed_inside_the_map_area() -> void:
	var bad: Array[String] = []
	var m := LocationMap.new()
	add_child_autofree(m)
	m.size = VIEW
	for id in MapPack.MAP_IDS:
		var def := MapPack.definition(id)
		m.show_map(def)
		for r: Dictionary in def.routes:
			m.show_route(r.points_px, bool(r.closed))
			for p in r.points_px:
				if not Rect2(Vector2.ZERO, VIEW).has_point(m.to_view(Vector2(float(p[0]), float(p[1])))):
					bad.append("%s:%s" % [id, r.id])
					break
	assert_eq(bad, [] as Array[String])


func test_markers_are_s_for_a_circuit_and_a_b_for_a_sprint() -> void:
	var m := LocationMap.new()
	add_child_autofree(m)
	var def := MapPack.definition("city")
	m.show_map(def)
	m.show_route(def.routes[0].points_px, true)
	assert_eq(m.marker_texts(), ["S"] as Array[String])
	m.show_route(def.routes[2].points_px, false)
	assert_eq(m.marker_texts(), ["A", "B"] as Array[String])


func _tap_map(s: EventSelect, id: String) -> void:
	(s.find_child("Map_%s" % id, true, false) as Button).pressed.emit()


func test_the_location_view_is_a_table_of_every_map() -> void:
	var s := _screen()
	await wait_frames(3)
	assert_eq(s.view, "location")
	var cards := s.find_children("Map_*", "Button", true, false)
	assert_eq(cards.size(), EventSelect._locations().size())
	var screen := Rect2(Vector2.ZERO, s.get_viewport().get_visible_rect().size)
	for c: Button in cards:
		assert_true(screen.grow(1.0).encloses(c.get_global_rect()), "%s on screen: %s" % [c.name, c.get_global_rect()])


func test_a_card_lists_every_event_and_back_returns_to_the_table() -> void:
	var s := _screen()
	await wait_frames(3)
	_tap_map(s, "city")
	await wait_frames(3)
	assert_eq(s.view, "event")
	assert_eq(s.map_id, "city")
	assert_eq(_rows(s).size(), EventSelect.routes_of(MapPack.definition("city")).size())
	assert_true(s.step_back(), "back stays inside the screen")
	assert_eq(s.view, "location")
	assert_false(s.step_back(), "then Main goes to the hub")


func test_a_last_event_opens_the_event_view_on_it() -> void:
	var s := _screen("city", "bridge_run")
	await wait_frames(4)
	assert_eq(s.view, "event")
	assert_eq(s.map_id, "city")
	assert_eq(s.selected_route().id, "bridge_run")
	var chosen := []
	s.chosen.connect(func(mode: String, spec: String, tier: String) -> void: chosen.append_array([mode, spec, tier]))
	(s.find_child("Start", true, false) as Button).pressed.emit()
	assert_eq(chosen, ["sprint", "city:bridge_run", "F"])


func test_the_selected_route_is_visible_beside_the_list() -> void:
	var s := _screen("coastal", "bay_circuit")
	await wait_frames(4)
	var m := _map(s)
	var list := s.find_child("EventList", true, false) as Control
	assert_lte(m.get_global_rect().end.x, list.get_global_rect().position.x)
	assert_gt(m.size.y, 400.0, "the map keeps its room")
	for p in s.selected_route().points_px:
		assert_true(Rect2(Vector2.ZERO, m.size).has_point(m.to_view(Vector2(float(p[0]), float(p[1])))))


func test_picking_a_row_keeps_the_list_where_it_was() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(2340, 800)   # short enough that two columns still scroll
	add_child_autofree(vp)
	var s := EventSelect.new()
	s.start_map = "city"
	s.start_route = "crosstown_run"
	s.start_tier = "F"
	vp.add_child(s)
	await wait_frames(4)
	await wait_process_frames(2)   # the list scrolls one process frame after it is laid out
	var before := (s.find_child("EventList", true, false) as ScrollContainer).scroll_vertical
	assert_gt(before, 0, "the list scrolled to the last event")
	var shown := (s.find_child("EventList", true, false) as Control).get_global_rect().grow(1.0)
	var picked := _rows(s).filter(func(b: Button) -> bool: return shown.encloses(b.get_global_rect()) and b.name != "Route_%d" % s._route)
	assert_gt(picked.size(), 0, "another row is in view")
	(picked[0] as Button).pressed.emit()
	await wait_frames(4)
	assert_eq((s.find_child("EventList", true, false) as ScrollContainer).scroll_vertical, before)


## UI-01: the ready screen says in a word which tyres are on the car.
func test_the_event_panel_names_the_tyres_on_the_car() -> void:
	var kept := GameState.profile
	GameState.profile = Profile.new_game(1)
	var s := _screen("suburban", "hilltop_loop")
	await wait_frames(3)
	assert_eq(_tyre_tag(s), "Street tyres")
	GameState.profile.tyres[str(GameState.profile.active_car)] = {"sets": [{"type": "offroad", "quality": "stock", "wear": 0.0}], "on": 0}
	var again := _screen("suburban", "hilltop_loop")
	await wait_frames(3)
	assert_eq(_tyre_tag(again), "Off-road tyres")
	GameState.profile = kept


func _tyre_tag(s: EventSelect) -> String:
	var tag := s.find_child("TyreTag", true, false)
	if tag == null:
		return ""
	return (tag.find_children("*", "Label", true, false)[0] as Label).text
