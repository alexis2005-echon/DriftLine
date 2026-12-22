extends GutTest
## Both car previews use the same set: backdrop, turntable and a root at deck height.


func test_set_has_backdrop_turntable_and_a_deck_height_root() -> void:
	var vp: SubViewport = add_child_autofree(SubViewport.new())
	var root := Showroom.add(vp)
	assert_eq(vp.get_child_count(), 2)
	assert_almost_eq(root.position.y, 0.2, 0.001)
	assert_eq(root.get_child_count(), 1, "the turntable spins with the car")
	assert_eq(vp.find_children("*", "Light3D", true, false).size(), 0, "no new lights")
