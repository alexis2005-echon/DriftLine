extends GutTest
## Every map's preview picture loads and has the size the overlays expect: image_px times minimap_scale.


func test_all_twelve_previews_load_at_the_expected_size() -> void:
	assert_eq(MapPack.MAP_IDS.size(), 12)
	for id: String in MapPack.MAP_IDS:
		var def := MapPack.definition(id)
		var tex := MapPack.minimap_texture(def)
		assert_not_null(tex, id)
		if tex == null:
			continue
		var sc := float(def.minimap_scale)
		assert_almost_eq(float(tex.get_width()), float(def.image_px[0]) * sc, 1.0, "%s width" % id)
		assert_almost_eq(float(tex.get_height()), float(def.image_px[1]) * sc, 1.0, "%s height" % id)
