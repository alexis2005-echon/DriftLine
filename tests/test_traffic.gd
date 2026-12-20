extends GutTest
## GDM-09 rule 5 traffic contact.


func test_overlap_uses_radius() -> void:
	assert_true(Traffic.overlaps(Vector2.ZERO, Vector2(2.0, 0.0), 2.4))
	assert_false(Traffic.overlaps(Vector2.ZERO, Vector2(3.0, 0.0), 2.4))
