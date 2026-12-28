extends GutTest
## Prairie Junction's set pieces: landmarks, farms, shoulder smackables, field rows, the railway.

var _def: Dictionary
var _terrain: TerrainMap
var _track: Track


func before_all() -> void:
	_def = MapPack.definition("prairie_junction")
	_track = Track.new()
	_track.load_from(Config.track_data("prairie_junction:county_road_run"), false, true)
	_terrain = _track.terrain


func after_all() -> void:
	_track.free()


func test_every_set_piece_has_a_baked_kit() -> void:
	var kits: Dictionary = PropKits.definitions().kits
	for e in SetBuilder.placed(_def):
		assert_true(kits.has(e.kit) and ResourceLoader.exists(PropKits.BAKED_DIR + str(e.kit) + ".res"), str(e.kit))
	for kit in ["corn_row", "wheat_row", "soy_row", "rail_track", "storefront_a", "storefront_b", "storefront_c"]:
		assert_true(ResourceLoader.exists(PropKits.BAKED_DIR + kit + ".res"), kit)


func test_landmarks_farms_and_poles_are_there() -> void:
	var count := {}
	for e in SetBuilder.placed(_def):
		count[e.kit] = int(count.get(e.kit, 0)) + 1
	for kit in ["courthouse", "water_tower", "grain_elevator", "depot", "white_church", "diner", "gas_station", "drive_in_screen", "wind_pump"]:
		assert_eq(int(count.get(kit, 0)), 1, kit)
	assert_eq(int(count.barn), 6)
	assert_gt(int(count.power_pole), 40)
	assert_gt(int(count.hay_bale), 40)


func test_nothing_of_the_set_stands_on_a_road() -> void:
	var roads := SetBuilder.roads_of(_def)
	var bad := 0
	for e in SetBuilder.placed(_def):
		if SetBuilder.nearest(roads, e.pos)[1] < 7.6:
			bad += 1
	assert_eq(bad, 0)


func test_field_rows_only_stand_near_roads_and_inside_fields() -> void:
	var roads := SetBuilder.roads_of(_def)
	var fields := SetBuilder.fields(_def)
	var rows := SetBuilder.rows(_def, _terrain)
	var total := 0
	var bad := 0
	for key: String in rows:
		for t: Transform3D in rows[key]:
			var p := Vector2(t.origin.x, t.origin.z)
			total += 1
			var d: float = SetBuilder.nearest(roads, p)[1]
			if d < 11.0 or d > 31.0 or SetBuilder.crop_at(fields, p) == "":
				bad += 1
	assert_gt(total, 500)
	assert_eq(bad, 0)
	assert_gt(SetBuilder.rails(_def, _terrain).size(), 0)
