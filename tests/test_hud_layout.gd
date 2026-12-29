extends GutTest
## Controls and Parts page 3: the player's own HUD layout on 16:9, 19.5:9 and 21:9 screens.

const SCREENS: Array[Vector2] = [Vector2(1920, 1080), Vector2(2340, 1080), Vector2(2520, 1080)]
const INSET := Vector4(60, 0, 60, 0)
const TYPES: Array[String] = ["tap", "wheel", "tilt"]
const SAVE := "user://test_hud_layout.json"

var _path := ""
var _settings := {}


func before_each() -> void:
	_path = GameState.save_path
	GameState.save_path = SAVE   # the editor saves: never into the player's own file
	_settings = GameState.profile.settings.duplicate(true)


func after_each() -> void:
	GameState.profile.settings = _settings
	Prefs.apply_all()
	GameState.save_path = _path
	DirAccess.remove_absolute(SAVE)


func _layout(type: String, view: Vector2, custom: Dictionary = {}, mirrored: bool = false) -> ControlLayout:
	var l := ControlLayout.new()
	l.type = type
	l.nitro_shown = true
	l.lights_shown = true
	l.tools_shown = true
	l.custom = custom
	l.fit(view, INSET, Config.feedback.controls, mirrored)
	return l


func test_standard_layouts_have_no_problems() -> void:
	for view in SCREENS:
		for type in TYPES:
			for mirrored: bool in [false, true]:
				assert_eq(_layout(type, view, {}, mirrored).problems(), [] as Array[String], "%s %s mirrored %s" % [type, view, mirrored])


func test_saved_layout_comes_back_the_same() -> void:
	for view in SCREENS:
		for type in TYPES:
			var a := _layout(type, view)
			a.set_rect("handbrake", Rect2(a.handbrake.position + Vector2(-8, -8), a.handbrake.size))
			a.set_rect("map", Rect2(a.map.position + Vector2(-40, 10), a.map.size * 0.8))
			a.visibility["map"] = 0.5
			var b := _layout(type, view, a.encode())
			assert_true(b.using_custom, "%s %s" % [type, view])
			assert_true(b.handbrake.is_equal_approx(a.handbrake))
			assert_true(b.map.is_equal_approx(a.map))
			assert_eq(b.visibility.map, 0.5)


func test_places_follow_their_corner_to_another_screen() -> void:
	var a := _layout("tap", SCREENS[1])
	a.set_rect("handbrake", Rect2(a.handbrake.position + Vector2(-10, -10), a.handbrake.size))
	var b := _layout("tap", SCREENS[2], a.encode())
	assert_true(b.using_custom)
	assert_almost_eq((b.safe.end.x - b.handbrake.end.x) / b.unit, (a.safe.end.x - a.handbrake.end.x) / a.unit, 0.001, "the same distance in layout units")


func test_a_layout_that_does_not_fit_gives_the_standard_one() -> void:
	var a := _layout("tap", SCREENS[1])
	var std := a.handbrake
	a.set_rect("brake", a.handbrake)
	assert_true(a.problems().has("brake") and a.problems().has("handbrake"), "overlap")
	var b := _layout("tap", SCREENS[1], a.encode())
	assert_false(b.using_custom)
	assert_true(b.handbrake.is_equal_approx(std))
	a = _layout("tap", SCREENS[1])
	a.set_rect("gauge", Rect2(Vector2(-200, 500), a.gauge.size))
	assert_true(a.problems().has("gauge"), "outside the safe area")


func test_each_arrow_moves_and_scales_on_its_own() -> void:
	var l := _layout("tap", SCREENS[1])
	var other := l.right
	l.set_rect("steer", Rect2(l.rect_of("steer").position, l.rect_of("steer").size * 1.2))
	assert_eq(l.right, other, "they sit in opposite corners")
	l.set_rect("steer_right", Rect2(l.right.position, l.right.size * 0.8))
	assert_almost_eq(l.right.size.x, other.size.x * 0.8, 0.01)
	assert_false(_layout("wheel", SCREENS[1]).present().has("steer_right"))


func test_editor_saves_only_a_clean_layout() -> void:
	Prefs.set_s("layouts", {})
	var e := HudEditor.new()
	add_child_autofree(e)
	await wait_physics_frames(2)
	e.select("handbrake")
	e.move_item("handbrake", Vector2.ZERO)
	e.set_item_size(1.4)
	var l: ControlLayout = e._controls.layout
	e.move_item("brake", l.handbrake.position)
	assert_false(e.save())
	e.reset()
	assert_eq(l.problems(), [] as Array[String])
	assert_true(e.save())
	assert_eq(Prefs.get_s("layouts"), {}, "the standard layout is not stored")
	e.move_item("map", e._controls.layout.map.position + Vector2(-60, 20))
	assert_true(e.save())
	assert_true((Prefs.get_s("layouts") as Dictionary).has("tap"), "a moved layout is stored for its type")
