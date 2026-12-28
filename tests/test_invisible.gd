extends GutTest
## Nothing on the event road is solid unless it is drawn there (tools/scan_invisible.gd does this for every map).

const Scan := preload("res://tools/invisible_scan.gd")


func test_the_bayline_has_no_unseen_solid_on_its_road() -> void:
	var t := Track.new()
	add_child_autofree(t)
	await t.load_from(Config.track_data("midnight_bayline:" + str(MapPack.definition("midnight_bayline").routes[0].id)), true)
	var found := Scan.scan(t)
	assert_gt(t.smacks.size(), 0, "the map was built")
	for key: String in found:
		assert_false(key.ends_with("NOT DRAWN"), "%s at %s" % [key, found[key].at])
