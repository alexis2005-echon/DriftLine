class_name HubScreen
extends CanvasLayer
## UI-13: the hub, the main menu. One layer: room background, the room's content and the sign gantry with the wallet and
## settings. A room is built when it is opened and freed when left. Screens that are not rooms are opened by Main on top
## of the hub: the hub only emits open(target, args).

signal open(target: String, args: Dictionary)

const PAD := 44
const TOP := 36
const BOTTOM := 36
const GAP := 22
const SLIDE_S := 0.18
const SIGNS := [["race", "Race", "flag", "green"], ["events", "Events", "cal", "green"], ["garage", "Garage", "car", "blue"],
	["shop", "Workshop", "wrench", "blue"], ["driver", "Driver", "user", "grey"]]   # id, label, icon, sign colour
static var _scrolls := {}   # room -> scroll position, for this session

var room := "race"
var guide_step := "done"   # SYS-04 next step, read when a room is shown
var _root: Control
var _bg: HubBackground
var _holder: Control
var _room_node: HubRoom
var gantry: Gantry
var _top: MarginContainer
static var _guide_seen := false   # the first menu guide was dismissed this session
var _insets := Vector4.ZERO


func _ready() -> void:
	layer = 20
	_insets = SafeArea.insets(get_viewport())
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_bg = HubBackground.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_bg)
	_holder = Control.new()
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_holder)
	_top = MarginContainer.new()
	_top.name = "Top"
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top.add_theme_constant_override("margin_left", PAD + int(_insets.x))
	_top.add_theme_constant_override("margin_right", PAD + int(_insets.z))
	_top.add_theme_constant_override("margin_top", TOP + int(_insets.y))
	_root.add_child(_top)
	_build_gantry()
	UiTheme.setup(_root)
	show_room(room, false)


## Height the gantry takes from the top of the screen.
func top_h() -> float:
	return _insets.y + TOP + UiTheme.GANTRY_H + GAP


## The margin under a room.
func bottom_h() -> float:
	return _insets.w + BOTTOM


func show_room(id: String, animate: bool = true) -> void:
	var from := room
	_save_scroll()
	room = id if HubInfo.ROOMS.has(id) else "race"
	close_guide()
	if _room_node:
		_holder.remove_child(_room_node)
		_room_node.queue_free()
	_bg.set_room(room)
	_room_node = _make_room(room)
	_room_node.pending_scroll = int(_scrolls.get(room, 0))
	guide_step = Ftue.next_step(GameState.profile, Config.parts, Config.roster, Config.economy)
	var target := Ftue.menu_target(guide_step)
	if target.get("room", "") == room:
		_room_node.guide = str(target.button)
	_holder.add_child(_room_node)
	_room_node.setup(self)
	_build_gantry()
	UiTheme.finalize(_root)
	_room_node.apply_guide()
	_show_guide()
	if animate and from != room:
		_slide(from, room)


## Rebuilds the signs after something in a room changed what the badges count.
func refresh_badges() -> void:
	_build_gantry()
	UiTheme.finalize(_top)


func _build_gantry() -> void:
	if gantry:
		_top.remove_child(gantry)
		gantry.queue_free()
	var counts := badges()
	var tabs: Array = []
	for s: Array in SIGNS:
		tabs.append(s + [int(counts.get(s[0], 0))])
	var gear := UiWidgets.icon_btn("gear")
	gear.name = "Settings"
	gear.tooltip_text = "Settings"
	gear.custom_minimum_size = Vector2(UiTheme.BTN_ICON, UiTheme.GANTRY_H)
	gear.pressed.connect(func() -> void: open.emit("settings", {}))
	gantry = UiWidgets.gantry(tabs, room, _on_tab, [_wallet(), gear])
	_top.add_child(gantry)
	var guided := str(Ftue.menu_target(guide_step).get("room", ""))
	if guided != room and gantry.buttons.has(guided):
		UiTheme.pulse(gantry.buttons[guided], false)


func _wallet() -> Control:
	var p := GameState.profile
	var pc := PanelContainer.new()
	pc.name = "Wallet"
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.SLOT
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	pc.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	pc.add_child(col)
	for text: String in ["%s DD" % UiWidgets._num(p.wallet.dd), "%d Gold" % p.wallet.gold]:
		var l := UiWidgets.label(text, 34, &"Bold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		col.add_child(l)
	return pc


## The money changed while a room stays up (a car bought in the Garage).
func refresh_wallet() -> void:
	var old := gantry.find_child("Wallet", true, false) as Control
	if old == null:
		return
	var fresh := _wallet()
	old.add_sibling(fresh)
	old.get_parent().remove_child(old)
	old.queue_free()


static func _make_room(id: String) -> HubRoom:
	match id:
		"garage":
			return RoomGarage.new()
		"events":
			return RoomEvents.new()
		"driver":
			return RoomDriver.new()
	return RoomRace.new()


func _exit_tree() -> void:
	_save_scroll()


func _save_scroll() -> void:
	if _room_node and _room_node.scroll:
		_scrolls[room] = _room_node.pending_scroll if _room_node.pending_scroll > 0 else _room_node.scroll.scroll_vertical


func badges() -> Dictionary:
	return {"shop": HubInfo.shop_badge(GameState.profile), "events": HubInfo.events_badge(GameState.profile, Config.quests)}


func _on_tab(id: String) -> void:
	if id == "shop":   # the Workshop is its own screen, not a room of the menu
		open.emit("shop", {})
	elif id != room:
		show_room(id)


func _slide(from: String, to: String) -> void:
	if UiTheme.reduced_motion:
		ScreenTransition.enter(self, "slide_right", true)
		return
	_room_node.position.x = HubInfo.slide_side(from, to) * _holder.size.x
	var tw := _room_node.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_room_node, "position:x", 0.0, SLIDE_S)


## The first menu guide: the menu dims, only the sign to tap stays lit, and a plate says why. A tap on the dim or Back
## puts it away for the session.
func _show_guide() -> void:
	close_guide()
	if _guide_seen or guide_step != "upgrade" or room != "race":
		return
	var target := str(Ftue.menu_target(guide_step).room)
	for id: String in gantry.buttons:
		(gantry.buttons[id] as Button).modulate = Color.WHITE if id == target else UiTheme.DIMMED
	var dim := ColorRect.new()
	dim.name = "MenuGuide"
	dim.color = UiTheme.faded(UiTheme.INK, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.offset_top = top_h()
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and not e.pressed:
			dismiss_guide())
	_root.add_child(dim)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_TOP_WIDE)
	mid.offset_top = 20
	mid.offset_bottom = 320
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(mid)
	var plate := UiWidgets.white_panel()
	plate.custom_minimum_size.x = 900
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(plate)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(col)
	col.add_child(UiWidgets.label("Fit your first upgrade", 56, &"Heading", UiTheme.INK))
	var sub := UiWidgets.label("You won a parts package. Open the Workshop to use it.", 34, &"Bold", UiTheme.INK)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(sub)
	UiTheme.finalize(dim)


func close_guide() -> void:
	var g := _root.get_node_or_null("MenuGuide")
	if g:
		_root.remove_child(g)
		g.queue_free()
		for id: String in gantry.buttons:
			(gantry.buttons[id] as Button).modulate = Color.WHITE


## Returns true when there was a guide to put away.
func dismiss_guide() -> bool:
	if _root.get_node_or_null("MenuGuide") == null:
		return false
	_guide_seen = true
	close_guide()
	return true
