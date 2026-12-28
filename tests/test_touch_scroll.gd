extends GutTest
## Touch lists: a drag that starts on a button scrolls the list and presses nothing, a tap still works, the position stays
## after a purchase, and the Choose event map follows the finger. Screens run in their own 2340 x 1080 viewport, so the
## test runner's own window never takes the events.

const SAVE := "user://test_touch_scroll.json"
const SIZE := Vector2i(2340, 1080)

var _path: String
var _profile: Profile
var _vp: SubViewport


func before_each() -> void:
	_path = GameState.save_path
	_profile = GameState.profile
	GameState.save_path = SAVE
	GameState.profile = Profile.new_game(1)
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.gui_embed_subwindows = true
	add_child_autofree(_vp)


func after_each() -> void:
	GameState.save_path = _path
	GameState.profile = _profile
	DirAccess.remove_absolute(SAVE)


## Money, level and enough part tokens that the shop list is longer than the screen.
func _rich() -> void:
	GameState.profile.wallet.dd = 100000
	GameState.profile.level = 20
	for i in 8:
		GameState.profile.part_tokens.append({"part": "engine", "tier": "sport"})


func _open(screen: Node) -> Node:
	_vp.add_child(screen)
	return screen


## A phone sends each finger twice: as a touch, and as the mouse event emulated from it.
func _button(at: Vector2, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.position = at
	t.pressed = pressed
	_vp.push_input(t, true)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	e.pressed = pressed
	e.position = at
	e.global_position = at
	_vp.push_input(e, true)


func _move(from: Vector2, to: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.position = to
	d.relative = to - from
	_vp.push_input(d, true)
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = to
	e.global_position = to
	e.relative = to - from
	_vp.push_input(e, true)


## A finger dragging from `from` by `by`, in steps.
func _drag(from: Vector2, by: Vector2) -> void:
	_button(from, true)
	var last := from
	for i in range(1, 9):
		var p := from + by * (i / 8.0)
		_move(last, p)
		last = p
	_button(from + by, false)


func _tap(at: Vector2) -> void:
	_button(at, true)
	_button(at, false)


func _scroll_of(c: Control) -> ScrollContainer:
	var p := c.get_parent()
	while p != null and not p is ScrollContainer:
		p = p.get_parent()
	return p as ScrollContainer


## The first button whose centre is on screen and inside its list.
func _shown(buttons: Array) -> Button:
	for b: Button in buttons:
		var sc := _scroll_of(b)
		var c := b.get_global_rect().get_center()
		if b.is_visible_in_tree() and not b.disabled and sc != null and sc.get_global_rect().has_point(c) and Rect2(Vector2.ZERO, Vector2(SIZE)).has_point(c):
			return b
	return null


func _presses(b: Button) -> Array:
	var n := [0]
	b.pressed.connect(func() -> void: n[0] += 1)
	return n


func test_the_helper_passes_drags_on_for_controls_added_now_and_later() -> void:
	var sc := ScrollContainer.new()
	var col := VBoxContainer.new()
	sc.add_child(col)
	var early := Button.new()
	var slider := HSlider.new()
	var keeper := Control.new()
	keeper.set_meta(UiWidgets.KEEPS_DRAG, true)
	for c: Control in [early, slider, keeper]:
		col.add_child(c)
	UiWidgets.prepare_scroll(sc)
	_open(sc)
	var card := PanelContainer.new()
	var late := Button.new()
	card.add_child(late)
	col.add_child(card)
	var later := Button.new()
	card.add_child(later)
	await wait_frames(2)
	assert_eq(sc.scroll_deadzone, 16)
	for c: Control in [early, card, late, later]:
		assert_eq(c.mouse_filter, Control.MOUSE_FILTER_PASS, c.get_class())
	assert_eq(slider.mouse_filter, Control.MOUSE_FILTER_STOP, "a slider keeps its drag")
	assert_eq(keeper.mouse_filter, Control.MOUSE_FILTER_STOP, "the car preview keeps its drag")


func test_every_scroll_container_is_prepared() -> void:
	var screens: Array[Node] = [CarSelect.new(), ShopScreen.new(), QuestBoard.new(), SettingsScreen.new(), EventSelect.new()]
	(screens[4] as EventSelect).start_map = "city"
	(screens[4] as EventSelect).start_route = "bridge_run"
	for id in HubInfo.ROOMS:
		var h := HubScreen.new()
		h.room = id
		screens.append(h)
	var bad: Array[String] = []
	for s in screens:
		_open(s)
		await wait_frames(6)
		for sc: ScrollContainer in s.find_children("*", "ScrollContainer", true, false):
			if sc.scroll_deadzone != 16:
				bad.append("%s deadzone %d" % [s.get_script().get_global_name(), sc.scroll_deadzone])
			for c: Control in sc.find_children("*", "Control", true, false):
				if c.mouse_filter == Control.MOUSE_FILTER_STOP and not (c is Slider or c is ScrollBar):
					bad.append("%s: %s %s keeps drags" % [s.get_script().get_global_name(), c.get_class(), c.name])
		_vp.remove_child(s)
		s.queue_free()
	assert_eq(bad.size(), 0, "\n".join(bad.slice(0, 30)))


func test_a_drag_in_the_garage_list_scrolls_it_and_selects_nothing() -> void:
	var g := _open(CarSelect.new()) as CarSelect
	await wait_frames(4)
	var card := _shown(g._strip.get_children())
	assert_not_null(card)
	var sc := _scroll_of(card)
	var n := _presses(card)
	var at := card.get_global_rect().get_center()
	_drag(at, Vector2(0, -400))
	await wait_frames(2)
	assert_gt(sc.scroll_vertical, 100, "the list scrolled")
	assert_eq(n[0], 0, "no press")


func test_a_short_drag_across_the_list_direction_presses_nothing() -> void:
	var g := _open(CarSelect.new()) as CarSelect
	await wait_frames(4)
	var card := _shown(g._strip.get_children())
	var n := _presses(card)
	_drag(card.get_global_rect().get_center(), Vector2(-60, 0))   # still inside the card at release
	await wait_frames(2)
	assert_eq(n[0], 0)


func test_a_tap_still_presses() -> void:
	var g := _open(CarSelect.new()) as CarSelect
	await wait_frames(4)
	var card := _shown(g._strip.get_children())
	var n := _presses(card)
	_tap(card.get_global_rect().get_center())
	await wait_frames(2)
	assert_eq(n[0], 1)


func test_a_drag_in_the_quest_list_scrolls_it_and_starts_nothing() -> void:
	var q := _open(QuestBoard.new()) as QuestBoard
	await wait_frames(4)
	var go := _shown(q._list.find_children("Go_*", "Button", true, false))
	assert_not_null(go)
	var sc := _scroll_of(go)
	var n := _presses(go)
	_drag(go.get_global_rect().get_center(), Vector2(0, -500))
	await wait_frames(2)
	assert_gt(sc.scroll_vertical, 100)
	assert_eq(n[0], 0)


func test_a_drag_in_a_shop_list_scrolls_it_and_buys_nothing() -> void:
	_rich()
	var s := ShopScreen.new()
	s.start_tab = "upgrades"
	_open(s)
	await wait_frames(4)
	var buy := _shown(s.find_children("Upgrade_*", "Button", true, false))
	assert_not_null(buy, "an upgrade button on screen")
	var sc := _scroll_of(buy)
	var dd: int = GameState.profile.wallet.dd
	var n := _presses(buy)
	_drag(buy.get_global_rect().get_center(), Vector2(0, -300))
	await wait_frames(2)
	assert_gt(sc.scroll_vertical, 50)
	assert_eq(n[0], 0)
	assert_eq(GameState.profile.wallet.dd, dd)


func test_the_hub_garage_scrolls_from_a_car_card() -> void:
	var h := HubScreen.new()
	h.room = "garage"
	_open(h)
	await wait_frames(12)
	var room := h._room_node
	var card := _shown(room.find_children("Car_*", "Button", true, false) + room.find_children("ActiveCar", "Button", true, false))
	assert_not_null(card)
	var n := _presses(card)
	_drag(card.get_global_rect().get_center(), Vector2(0, -500))
	await wait_frames(2)
	assert_gt(room.scroll.scroll_vertical, 100)
	assert_eq(n[0], 0)


func test_the_shop_list_keeps_its_place_after_a_purchase() -> void:
	_rich()
	var s := ShopScreen.new()
	s.start_tab = "upgrades"
	_open(s)
	await wait_frames(4)
	var buy := _shown(s.find_children("Upgrade_*", "Button", true, false))
	var sc := _scroll_of(buy)
	sc.scroll_vertical = 120
	await wait_frames(2)
	var at := sc.scroll_vertical
	assert_gt(at, 0)
	assert_true(s._buy("engine", "budget", "dd"))
	await wait_frames(4)
	assert_eq(sc.scroll_vertical, at)


func test_the_location_map_follows_the_finger_then_snaps() -> void:
	var e := _open(EventSelect.new()) as EventSelect
	await wait_frames(4)
	var map := e.find_child("LocationMap", true, false) as LocationMap
	var first := e.map_id
	var at := map.get_global_rect().get_center()
	_button(at, true)
	_move(at, at + Vector2(-80, 0))
	assert_almost_eq(map.drag_x, -80.0, 1.0, "the map moves with the finger")
	_button(at + Vector2(-80, 0), false)
	await wait_seconds(0.4)
	assert_eq(e.map_id, first, "a short drag snaps back")
	assert_almost_eq(map.drag_x, 0.0, 0.5)
	_drag(at, Vector2(-400, 0))
	assert_ne(e.map_id, first, "a long drag goes to the next map")
	await wait_seconds(0.4)
	assert_almost_eq(map.drag_x, 0.0, 0.5)
