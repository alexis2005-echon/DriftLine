class_name HubScreen
extends CanvasLayer
## UI-13: the hub. One layer: room background, the room's content, the top bar and the dock. A room is built when it is
## opened and freed when left. Screens that are not rooms are opened by Main on top of the hub: the hub only emits
## open(target, args).

signal open(target: String, args: Dictionary)

const TABS: Array[String] = ["shop", "garage", "race", "events"]
const ROOMS_BUILT: Array[String] = ["race", "garage"]
const FALLBACK := {"shop": "shop", "events": "quests"}   # until a room exists, its tab opens this
const PAD := 40
const BAR_TOP := 24
const RING := 112
const SLIDE_S := 0.18

static var _scrolls := {}   # room -> scroll position, for this session

var room := "race"
var _root: Control
var _bg: HubBackground
var _holder: Control
var _room_node: Control
var _dock: HubDock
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
	_root.add_child(_top_bar())
	_dock = HubDock.new()
	_dock.picked.connect(_on_tab)
	_root.add_child(_dock)
	UiTheme.setup(_root)
	show_room(room, false)


## Height the top bar takes from the top of the screen.
func top_h() -> float:
	return _insets.y + BAR_TOP + RING + 16.0


## Height the dock takes from the bottom of the screen.
func bottom_h() -> float:
	return _insets.w + UiTheme.DOCK_H + HubDock.KERB_H


func show_room(id: String, animate: bool = true) -> void:
	var from := room
	_save_scroll()
	room = id if ROOMS_BUILT.has(id) else "race"
	if _room_node:
		_holder.remove_child(_room_node)
		_room_node.queue_free()
	_bg.set_room(room)
	if room == "garage":
		var g := RoomGarage.new()
		g.pending_scroll = int(_scrolls.get(room, 0))
		_room_node = g
		_holder.add_child(g)
		g.setup(self)
	else:
		var r := RoomRace.new()
		_room_node = r
		_holder.add_child(r)
		r.setup(self)
	_dock.setup(TABS, room, badges(), _insets.w)
	UiTheme.finalize(_root)
	if animate and from != room:
		_slide(from, room)


func _exit_tree() -> void:
	_save_scroll()


func _save_scroll() -> void:
	if _room_node == null:
		return
	var s: Variant = _room_node.get("scroll")
	if s is ScrollContainer:
		var pending := int(_room_node.get("pending_scroll"))
		_scrolls[room] = pending if pending > 0 else (s as ScrollContainer).scroll_vertical


func badges() -> Dictionary:
	return {"shop": HubInfo.shop_badge(GameState.profile), "events": HubInfo.events_badge(GameState.profile, Config.quests)}


func _on_tab(id: String) -> void:
	if id == room:
		return
	if ROOMS_BUILT.has(id):
		show_room(id)
	else:
		open.emit(str(FALLBACK[id]), {})


func _slide(from: String, to: String) -> void:
	if UiTheme.reduced_motion:
		ScreenTransition.enter(self, "slide_right", true)
		return
	_room_node.position.x = HubInfo.slide_side(from, to) * _holder.size.x
	var tw := _room_node.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_room_node, "position:x", 0.0, SLIDE_S)


func _top_bar() -> Control:
	var p := GameState.profile
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = PAD + _insets.x
	row.offset_right = -(PAD + _insets.z)
	row.offset_top = _insets.y + BAR_TOP
	row.offset_bottom = _insets.y + BAR_TOP + RING
	row.add_theme_constant_override("separation", 18)
	var tight := UiTheme.text_scale > 1.0   # large text: the XP pill gives way to the wallet

	var lvl := HBoxContainer.new()
	lvl.add_theme_constant_override("separation", -56)
	row.add_child(lvl)
	var cap := p.level >= Economy.level_cap(Config.economy)
	var need := Economy.xp_to_next(p.level, Config.economy)
	var ring := LevelRing.new()
	ring.custom_minimum_size = Vector2(RING, RING)
	ring.arc_color = UiTheme.ORANGE
	ring.level = p.level
	ring.fraction = 1.0 if cap else float(p.xp) / maxf(need, 1.0)
	ring.z_index = 1
	lvl.add_child(ring)
	var pill := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UiTheme.INK
	sb.corner_radius_top_right = 44
	sb.corner_radius_bottom_right = 44
	sb.content_margin_left = 72
	sb.content_margin_right = 24
	pill.add_theme_stylebox_override("panel", sb)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lvl.add_child(pill)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	pill.add_child(col)
	col.add_child(UiWidgets.label("Level", 22, &"Muted"))
	var xp := UiWidgets.label("Max level" if cap else "%s / %s XP" % [UiWidgets._num(p.xp), UiWidgets._num(need)], 32, &"Bold")
	col.add_child(xp)
	if tight:
		lvl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		xp.clip_text = true
		xp.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)

	for w: Control in UiWidgets.wallet_pills():
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(w)
	var gear := UiWidgets.icon_btn("gear")
	gear.name = "Settings"
	gear.tooltip_text = "Settings"
	gear.custom_minimum_size = Vector2(96, 96)
	gear.add_theme_constant_override("icon_max_width", 52)
	gear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gear.pressed.connect(func() -> void: open.emit("settings", {}))
	row.add_child(gear)
	return row
