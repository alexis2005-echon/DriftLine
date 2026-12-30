class_name CampaignMap
extends CanvasLayer
## UI-09 the story map: one chapter per page. The map of the picked event with its route lit and a pin on the spot where each
## of the chapter's events on that map starts; under it all eight events in a row. Beside it the picked one's goals, the PR it
## asks for, the car and GO. Swipe or tap the arrows for another chapter.

signal back
signal go(event_id: String, choice: Dictionary)
signal replay_scene(ids: Array)

const SWIPE := 120.0
const SIDE_W := 720.0

var start_event := ""       # set before add_child; "" = the next one to drive
var chapter := 1
var picked := ""

var _body: VBoxContainer
var _title: Label
var _stars: Label
var _shield: HBoxContainer    # the chapter's tier shield in the header
var _road: Road
var _stops: HBoxContainer
var _panel: VBoxContainer
var _choice := 0
var _choices: Array[Dictionary] = []


func _ready() -> void:
	layer = 20
	var chip := UiWidgets.chip("0 of 24 stars", UiTheme.INK, UiTheme.WHITE, 30, "star")
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_shield = HBoxContainer.new()
	_body = UiWidgets.shell(self, "Story", func() -> void: back.emit(), [_shield, chip])
	_body.add_theme_constant_override("separation", 20)
	var cols := UiWidgets.columns(_body, SIDE_W)
	_title = _body.get_child(0).find_children("*", "Label", false, false)[0] as Label
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stars = chip.find_children("*", "Label", true, false)[0] as Label
	_road = Road.new()
	_road.name = "Road"
	_road.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_road.picked.connect(pick)
	_road.swiped.connect(func(step: int) -> void: show_chapter(chapter + step))
	cols[0].add_theme_constant_override("separation", 16)
	cols[0].add_child(_road)
	_stops = HBoxContainer.new()
	_stops.name = "Stops"
	_stops.add_theme_constant_override("separation", 8)
	cols[0].add_child(_stops)
	_panel = cols[1]   # the picked stop stands beside the road
	var p := GameState.profile
	var at := start_event if start_event != "" else Campaign.next_event(p)
	if at == "" and Campaign.encore_open(p):
		at = Campaign.next_encore(p)
	if at == "":
		at = Campaign.king_id((Campaign.config().chapters as Array).size())
	chapter = Campaign.chapter_no(at)
	picked = at
	show_chapter(chapter)


func show_chapter(no: int) -> void:
	var n: int = Campaign.pages().size()
	chapter = clampi(no, 1, n)
	var p := GameState.profile
	var ch: Dictionary = Campaign.pages()[chapter - 1]
	_title.text = str(ch.name)
	_stars.text = "%d of %d stars" % [Campaign.chapter_stars(p, chapter), (ch.events as Array).size() * 3]
	for c in _shield.get_children():
		_shield.remove_child(c)
		c.queue_free()
	if ch.has("tier"):
		var badge := UiWidgets.tier_badge(str(ch.tier), 72)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_shield.add_child(badge)
	if Campaign.chapter_no(picked) != chapter:
		picked = str(ch.events[0].id)
		for e: Dictionary in ch.events:
			if Campaign.locked(p, e.id) == "" and not Campaign.cleared(p, e.id):
				picked = str(e.id)
				break
	_road.show_chapter(ch, picked)
	_fill_stops(ch, n)
	_fill()


func pick(id: String) -> void:
	picked = id
	_road.select(id)
	for c in _stops.get_children():
		if c is Stop:
			(c as Stop).on = (c as Stop).id == id
	_fill()


## The chapter's events in a row between the two chapter arrows.
func _fill_stops(ch: Dictionary, count: int) -> void:
	for c in _stops.get_children():
		_stops.remove_child(c)   # at once, so the new buttons can take the same names
		c.queue_free()
	_stops.add_child(_arrow(-1, count))
	for i in (ch.events as Array).size():
		var e: Dictionary = ch.events[i]
		var b := Stop.new()
		b.name = "Stop_%s" % e.id
		b.tooltip_text = "%s %s" % [e.id, e.title]
		b.setup(e, i + 1, Color.html(str(ch.color)), e.id == picked)
		b.pressed.connect(pick.bind(str(e.id)))
		_stops.add_child(b)
	_stops.add_child(_arrow(1, count))


## A chapter arrow, or its empty place on the first and last page so the row does not shift.
func _arrow(step: int, count: int) -> Control:
	if chapter + step < 1 or chapter + step > count:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(96, Stop.H)
		return gap
	var b := UiWidgets.icon_btn("arrow_left" if step < 0 else "arrow_right")
	b.name = "Chapter_%s" % ("previous" if step < 0 else "next")
	b.tooltip_text = "Chapter %d" % (chapter + step) if chapter + step <= (Campaign.config().chapters as Array).size() else "Rematches"
	b.custom_minimum_size = Vector2(96, Stop.H)
	b.set_meta("step", step)
	b.pressed.connect(func() -> void: show_chapter(chapter + step))
	return b


## The chosen car first resets with every other event.
func _fill() -> void:
	_choice = 0
	_choices = Campaign.choices(GameState.profile, Campaign.event(picked))
	_render()


static func kind_text(e: Dictionary) -> String:
	const NAMES := {"race": "Race", "duel": "1 against 1", "touge": "1 against 1, two runs", "zones": "Drift zones", "pursuit": "Pursuit", "time": "Against the clock", "delivery": "Delivery", "gymkhana": "Gymkhana", "taxi": "Taxi"}
	var out: String = NAMES[e.type]
	var map := MapPack.definition(str(e.route).get_slice(":", 0))
	var route := MapPack.route_def(map, str(e.route).get_slice(":", 1))
	out += ", %s" % (str(route.name) if not route.is_empty() else str(map.name))
	if e.has("laps"):
		out += ", %d lap%s" % [int(e.laps), "" if int(e.laps) == 1 else "s"]
	if e.get("night", false):
		out += ", at night"
	if e.has("police"):
		out += ", police"
	return out


## The picked event on a brown sign: its kind and stars, goals, car and pay; they scroll, Go stays.
func _render() -> void:
	for ch in _panel.get_children():
		_panel.remove_child(ch)
		ch.queue_free()
	var p := GameState.profile
	var e := Campaign.event(picked)
	var lock := Campaign.locked(p, picked)
	var sign := UiWidgets.sign_panel("brown")
	sign.name = "Sign"
	sign.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(sign)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 10)
	sign.add_child(all)
	var scroll := ScrollContainer.new()
	scroll.name = "Details"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	all.add_child(scroll)
	UiWidgets.prepare_scroll(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	scroll.add_child(col)

	var have := Campaign.bits(p, picked)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	var type := "King" if e.get("king", false) else str({"pursuit": "Pursuit", "time": "Time", "zones": "Drift"}.get(e.type, "Race"))
	var type_icon := "crown" if e.get("king", false) else str({"pursuit": "cop", "time": "clock"}.get(e.type, "flag"))
	head.add_child(UiWidgets.chip(type, UiTheme.INK, UiTheme.WHITE, 30, type_icon))
	if e.get("king", false) and lock != "":
		var rem := Campaign.king_remaining(p, picked)
		head.add_child(UiWidgets.chip("Locked · %d left" % rem, UiTheme.CARD2, UiTheme.WHITE, 26, "lock"))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	for i in (e.goals as Array).size():
		head.add_child(UiWidgets.icon_rect("star", UiTheme.YELLOW if have & (1 << i) else UiTheme.INK, 48))

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 16)
	col.add_child(name_row)
	var t := UiWidgets.label("%s %s" % [e.id, e.title], 48, &"Heading")
	t.name = "EventTitle"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_row.add_child(t)
	var scenes := seen_scenes(p, picked)
	if not scenes.is_empty():
		var sb := UiWidgets.button("Scenes", "secondary", UiTheme.BTN_SECONDARY, 30, "play")
		sb.name = "Scenes"
		sb.tooltip_text = "Watch the scene again"
		sb.pressed.connect(func() -> void: replay_scene.emit(scenes))
		name_row.add_child(sb)
	var kind := UiWidgets.label(kind_text(e), 30)
	kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(kind)

	for i in (e.goals as Array).size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		col.add_child(row)
		var done := have & (1 << i) != 0
		row.add_child(UiWidgets.icon_rect("check" if done else "star", UiTheme.WHITE, 40))
		var goal := UiWidgets.label(Objectives.text(e.goals[i]), 34, &"Bold")
		goal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(goal)

	var spring := Control.new()
	spring.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spring)
	col.add_child(_car_row(e))
	var pay := pay_of(p, e)
	if not pay.is_empty():
		var row := HBoxContainer.new()
		row.name = "Pays"
		all.add_child(row)   # with Go, not in the scrolling part
		var what := UiWidgets.label(str(pay[0]), 34)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(what)
		row.add_child(UiWidgets.pill(UiWidgets._num(int(pay[1])), "dd"))

	var b := UiWidgets.button("Go" if lock == "" else lock, "primary", UiTheme.BTN_PRIMARY, 48, "up" if lock == "" else "lock")
	b.name = "Go"
	b.disabled = lock != ""
	if lock != "":
		b.add_theme_font_size_override("font_size", UiTheme.fs(32))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(func() -> void: go.emit(picked, _choices[_choice]))
	all.add_child(b)
	UiTheme.finalize(_panel)


## The story money still to win on an event: ["First win pays", DD] before it is cleared, then each new star's pay, then nothing.
static func pay_of(p: Profile, e: Dictionary) -> Array:
	var have := Campaign.bits(p, e.id)
	if have == Campaign.ALL:
		return []
	var tier := str((Campaign.pages()[Campaign.chapter_no(e.id) - 1] as Dictionary).tier)
	var purse := float(Config.economy.purse_dd[tier])
	var rewards: Dictionary = Campaign.config().rewards
	var star := roundi(purse * float(rewards.star_purse))
	if have & Campaign.CLEARED:
		return ["Each new star pays", star]
	return ["First win pays", star + (roundi(purse * float(rewards.king_purse)) if e.get("king", false) else 0)]


## The car, what it has against what is asked, and Change when there is a choice.
func _car_row(e: Dictionary) -> Control:
	var c: Dictionary = _choices[_choice]
	var stats: CarStats = c.stats
	var card := UiWidgets.panel()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var pic := ArtCard.car_picture(stats)
	pic.custom_minimum_size = Vector2(160, 100)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	var name_l := UiWidgets.label(stats.display_name, 36, &"Heading")
	name_l.name = "CarName"
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(name_l)
	var text := "Lent for this event"
	if not e.has("vehicle"):
		text = "PR %d, needs %d%s" % [stats.total_rating(), Campaign.need_pr(e, int(c.car)), ". Free loaner" if c.loaner else ""]
	var pr := UiWidgets.label(text, 30, &"Bold", UiTheme.BOOST_TEXT if c.loaner else UiTheme.WHITE)
	pr.name = "PrLine"
	pr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(pr)
	if _choices.size() > 1:
		var ch := UiWidgets.button("Change", "secondary", UiTheme.BTN_SECONDARY, 30)
		ch.name = "ChangeCar"
		ch.pressed.connect(func() -> void:
			_choice = (_choice + 1) % _choices.size()
			_render())
		row.add_child(ch)
	return card


## Scenes of this event the player has met, in story order.
static func seen_scenes(p: Profile, id: String) -> Array:
	var no := Campaign.chapter_no(id)
	var ids: Array = [id + "_before", id + "_after"]
	if id.ends_with("-1"):
		ids.push_front("ch%d_open" % no)
	if id == "1-1":
		ids.push_front("prologue_garage")
		ids.push_front("prologue")
	if id.ends_with(Campaign.KING):
		ids.append("ch%d_close" % no)
	return ids.filter(func(s: String) -> bool: return Story.seen(p, s) and not Story.scene(s).is_empty())


## Where an event starts, in map pixels; INF when its map has no line for it.
static func start_of(spec: String) -> Vector2:
	var def := MapPack.definition(spec.get_slice(":", 0))
	for r: Dictionary in EventSelect.routes_of(def):
		if str(r.id) == spec.get_slice(":", 1) and not (r.points_px as Array).is_empty():
			return Vector2(float(r.points_px[0][0]), float(r.points_px[0][1]))
	return Vector2.INF


## The mark of an event, centred on `at`: its number, a lock, or the King's crown.
static func paint_mark(on: CanvasItem, at: Vector2, e: Dictionary, number: int, ink: Color, k: float = 1.0) -> void:
	if Campaign.locked(GameState.profile, e.id) != "":
		on.draw_texture_rect(UiTheme.icon("lock"), Rect2(at - Vector2(24, 26) * k, Vector2(48, 48) * k), false, ink)
	elif e.get("king", false):
		on.draw_texture_rect(UiTheme.icon("crown"), Rect2(at - Vector2(34, 36) * k, Vector2(68, 68) * k), false, ink)
	else:
		var head := UiTheme.head_font()
		var t := str(number)
		var fs := UiTheme.fs(roundi(40 * k))
		var w := head.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		on.draw_string(head, at + Vector2(-w * 0.5, fs * 0.34), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


## The three stars of an event in a row centred on `at`.
static func paint_stars(on: CanvasItem, at: Vector2, bits: int, r: float) -> void:
	for i in 3:
		var c := at + Vector2((i - 1) * r * 2.1, 4.0 if i == 1 else 0.0)
		for pass_i in 2:
			var a := PackedVector2Array()
			for k in 10:
				var t := -PI * 0.5 + PI * k / 5.0
				a.append(c + Vector2(cos(t), sin(t)) * (r + (5.0 if pass_i == 0 else 0.0)) * (1.0 if k % 2 == 0 else 0.48))
			on.draw_colored_polygon(a, UiTheme.INK if pass_i == 0 else (UiTheme.YELLOW if bits & (1 << i) else UiTheme.CARD))


static func fill_of(e: Dictionary, colour: Color, on: bool) -> Color:
	if on:
		return UiTheme.YELLOW
	return colour if Campaign.locked(GameState.profile, e.id) == "" else UiTheme.CARD2


static func ink_of(e: Dictionary, on: bool) -> Color:
	return UiTheme.INK if on or Campaign.locked(GameState.profile, e.id) == "" else UiTheme.MUTED


## One event in the row under the map.
class Stop:
	extends Button

	const H := 144.0

	var id := ""
	var on := false:
		set(v):
			on = v
			queue_redraw()
	var _e: Dictionary = {}
	var _number := 1
	var _colour := Color.WHITE

	func setup(e: Dictionary, number: int, colour: Color, selected: bool) -> void:
		_e = e
		id = str(e.id)
		_number = number
		_colour = colour
		on = selected
		focus_mode = Control.FOCUS_NONE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, H)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func _draw() -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = CampaignMap.fill_of(_e, _colour, on)
		box.set_corner_radius_all(UiTheme.RADIUS)
		if on:
			box.border_color = UiTheme.WHITE
			box.set_border_width_all(6)
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		CampaignMap.paint_mark(self, Vector2(size.x * 0.5, size.y * 0.38), _e, _number, CampaignMap.ink_of(_e, on))
		# Eleven stops share the row: on a narrow screen the stars shrink to stay inside their own.
		CampaignMap.paint_stars(self, Vector2(size.x * 0.5, size.y - 34.0), Campaign.bits(GameState.profile, id), minf(14.0, size.x / 7.4))


## The picked event's map with a pin at the start of each of the chapter's events on it.
class Road:
	extends Control

	signal picked(id: String)
	signal swiped(step: int)

	const R := 46.0
	const CELL := Vector2(116.0, 136.0)   # room a pin takes with its stars
	const EDGE := Vector2(62.0, 58.0)

	var selected := ""
	var pins: Array[Dictionary] = []   # {e, number, start (map px), anchor (view), at (view)}
	var _ch: Dictionary = {}
	var _map: LocationMap
	var _over: Control
	var _down := Vector2.INF
	var _buttons: Array[Button] = []

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		_map = LocationMap.new()
		_map.name = "StoryMap"
		_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map.margin = 80.0
		_map.turn_tall = true
		add_child(_map)
		_over = Control.new()
		_over.name = "Pins"
		_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_over.draw.connect(_paint)
		add_child(_over)

	func show_chapter(ch: Dictionary, sel: String) -> void:
		_ch = ch
		select(sel)

	func map_id() -> String:
		return str(Campaign.event(selected).route).get_slice(":", 0)

	func select(id: String) -> void:
		selected = id
		var def := MapPack.definition(map_id())
		_map.show_map(def)
		var keep := PackedVector2Array()
		pins.clear()
		for i in (_ch.events as Array).size():
			var e: Dictionary = _ch.events[i]
			if str(e.route).get_slice(":", 0) != map_id():
				continue
			var at := CampaignMap.start_of(str(e.route))
			if at == Vector2.INF:
				continue
			keep.append(at)
			pins.append({"e": e, "number": i + 1, "start": at})
		_map.keep = keep
		var route_id := str(Campaign.event(id).route).get_slice(":", 1)
		var route := MapPack.route_def(def, route_id)
		if route.is_empty():
			_map.show_route([], false)   # a chase uses every road
		else:
			_map.show_route(route.points_px, bool(route.closed))
		for b in _buttons:
			remove_child(b)
			b.queue_free()
		_buttons.clear()
		for pin in pins:
			var e: Dictionary = pin.e
			var b := Button.new()
			b.name = "Pin_%s" % e.id
			b.tooltip_text = "%s %s" % [e.id, e.title]
			b.focus_mode = Control.FOCUS_NONE
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
				b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			b.pressed.connect(func() -> void: picked.emit(str(e.id)))
			add_child(b)
			_buttons.append(b)
		_layout()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			_layout()

	## Pins stand above their start; events that share one fan out in rows, then pins are pushed off each other.
	func _layout() -> void:
		if _ch.is_empty() or size.x < 1.0 or size.y < 1.0:
			return
		_map.size = size
		_over.size = size
		var groups: Array = []
		for pin in pins:
			pin.anchor = _map.to_view(pin.start)
			var home: Array = []
			for g: Array in groups:
				if (g[0].anchor as Vector2).distance_to(pin.anchor) < 90.0:
					home = g
					break
			if home.is_empty():
				groups.append([pin])
			else:
				home.append(pin)
		for g: Array in groups:
			var a: Vector2 = g[0].anchor
			var cols := mini(g.size(), 3)
			var rows := ceili(g.size() / float(cols))
			var below := a.y - 100.0 - (rows - 1) * CELL.y < EDGE.y
			for i in g.size():
				var row := i / cols
				var in_row := mini(g.size() - row * cols, cols)
				var x := a.x + (i % cols - (in_row - 1) * 0.5) * CELL.x
				var y := a.y + 100.0 + row * CELL.y if below else a.y - 100.0 - (rows - 1 - row) * CELL.y
				g[i].at = _inside(Vector2(x, y))
		for _n in 80:
			var moved := false
			for i in pins.size():
				for j in range(i + 1, pins.size()):
					var d: Vector2 = (pins[j].at as Vector2) - (pins[i].at as Vector2)
					var over := CELL - d.abs()
					if over.x <= 0.5 or over.y <= 0.5:
						continue
					moved = true
					var push := Vector2(over.x * (1.0 if d.x >= 0.0 else -1.0), 0.0) if over.x < over.y else Vector2(0.0, over.y * (1.0 if d.y >= 0.0 else -1.0))
					pins[i].at = _inside((pins[i].at as Vector2) - push * 0.5)
					pins[j].at = _inside((pins[j].at as Vector2) + push * 0.5)
			if not moved:
				break
		for i in _buttons.size():
			_buttons[i].size = CELL
			_buttons[i].position = (pins[i].at as Vector2) - Vector2(CELL.x * 0.5, R + 6.0)
		_over.queue_redraw()

	func _inside(p: Vector2) -> Vector2:
		return p.clamp(EDGE, (size - Vector2(EDGE.x, 86.0)).max(EDGE))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var at := (event as InputEventMouseButton).position
			if (event as InputEventMouseButton).pressed:
				_down = at
			elif _down != Vector2.INF:
				var dx := at.x - _down.x
				_down = Vector2.INF
				if absf(dx) > SWIPE:
					swiped.emit(-1 if dx > 0.0 else 1)

	func _draw() -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = UiTheme.PANEL_DARK
		box.set_corner_radius_all(UiTheme.RADIUS_CARD)
		draw_style_box(box, Rect2(Vector2.ZERO, size))

	func _paint() -> void:
		if _ch.is_empty():
			return
		var colour := Color.html(str(_ch.color))
		for pin in pins:   # the lines and start dots first, so no line crosses a pin
			_over.draw_line(pin.anchor, pin.at, UiTheme.INK, 12.0, true)
			_over.draw_line(pin.anchor, pin.at, UiTheme.WHITE, 4.0, true)
		for pin in pins:
			_over.draw_circle(pin.anchor, 16.0, UiTheme.INK, true, -1.0, true)
			_over.draw_circle(pin.anchor, 10.0, UiTheme.YELLOW if str(pin.e.id) == selected else UiTheme.WHITE, true, -1.0, true)
		var order := pins.duplicate()
		order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(b.e.id) == selected and str(a.e.id) != selected)
		for pin: Dictionary in order:
			var e: Dictionary = pin.e
			var on := str(e.id) == selected
			var at: Vector2 = pin.at
			_over.draw_circle(at, R + 8.0, UiTheme.WHITE if on else UiTheme.INK, true, -1.0, true)
			_over.draw_circle(at, R, CampaignMap.fill_of(e, colour, on), true, -1.0, true)
			CampaignMap.paint_mark(_over, at, e, pin.number, CampaignMap.ink_of(e, on))
			CampaignMap.paint_stars(_over, at + Vector2(0.0, R + 14.0), Campaign.bits(GameState.profile, e.id), 14.0)
		var head := UiTheme.head_font()   # which map this is: a chapter can leave its home map
		var text := str(MapPack.definition(map_id()).name)
		var fs := UiTheme.fs(32)
		var w := head.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var plate := StyleBoxFlat.new()
		plate.bg_color = UiTheme.INK
		plate.set_corner_radius_all(UiTheme.RADIUS)
		_over.draw_style_box(plate, Rect2(16.0, 16.0, w + 40.0, fs + 28.0))
		_over.draw_string(head, Vector2(36.0, 16.0 + fs + 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.WHITE)
