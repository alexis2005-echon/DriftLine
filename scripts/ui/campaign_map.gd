class_name CampaignMap
extends CanvasLayer
## UI-09 the story map: one chapter per page over its home map. Eight stops on a road with their stars; the picked one shows
## its goals, the PR it asks for, the car and GO underneath. Swipe or tap the arrows for another chapter.

signal back
signal go(event_id: String, choice: Dictionary)
signal replay_scene(ids: Array)

const SWIPE := 120.0
const SIDE_W := 960.0

var start_event := ""       # set before add_child; "" = the next one to drive
var chapter := 1
var picked := ""

var _body: VBoxContainer
var _title: Label
var _stars: Label
var _road: Road
var _panel: VBoxContainer
var _choice := 0
var _choices: Array[Dictionary] = []


func _ready() -> void:
	layer = 20
	var chip := UiWidgets.chip("0 / 24", UiTheme.GOLD, UiTheme.PANEL_LIGHT, 32, "star")
	_body = UiWidgets.shell(self, "Story", func() -> void: back.emit(), [chip])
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
	cols[0].add_child(_road)
	_panel = cols[1]   # the picked stop stands beside the road
	_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_theme_constant_override("separation", 24)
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
	_title.text = "%d %s" % [chapter, ch.name] if ch.has("king") else str(ch.name)
	_stars.text = "%d / %d" % [Campaign.chapter_stars(p, chapter), (ch.events as Array).size() * 3]
	if Campaign.chapter_no(picked) != chapter:
		picked = str(ch.events[0].id)
		for e: Dictionary in ch.events:
			if Campaign.locked(p, e.id) == "" and not Campaign.cleared(p, e.id):
				picked = str(e.id)
				break
	_road.show_chapter(ch, chapter, n, picked)
	_fill()


func pick(id: String) -> void:
	picked = id
	_road.selected = id
	_road.queue_redraw()
	_fill()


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


func _render() -> void:
	for ch in _panel.get_children():
		_panel.remove_child(ch)
		ch.queue_free()
	var p := GameState.profile
	var e := Campaign.event(picked)
	var lock := Campaign.locked(p, picked)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_panel.add_child(head)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	var t := UiWidgets.label("%s %s" % [e.id, e.title], 48, &"Heading")
	t.name = "EventTitle"
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(t)
	var kind := UiWidgets.label(kind_text(e), 28, &"Muted")
	kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(kind)
	var scenes := seen_scenes(p, picked)
	if not scenes.is_empty():
		var sb := UiWidgets.button("SCENE", "secondary", UiTheme.BTN_SECONDARY, 28, "play")
		sb.name = "Scenes"
		sb.tooltip_text = "Watch the scene again"
		sb.pressed.connect(func() -> void: replay_scene.emit(scenes))
		head.add_child(sb)
	var goals := PanelContainer.new()
	var gcol := VBoxContainer.new()
	gcol.add_theme_constant_override("separation", 8)
	goals.add_child(gcol)
	_panel.add_child(goals)
	var have := Campaign.bits(p, picked)
	for i in (e.goals as Array).size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 20)
		gcol.add_child(row)
		var ic := TextureRect.new()
		ic.texture = UiTheme.icon("star")
		ic.modulate = UiTheme.GOLD if have & (1 << i) else UiTheme.LINE
		ic.custom_minimum_size = Vector2(44, 44)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(ic)
		row.add_child(UiWidgets.label(Objectives.text(e.goals[i]), 32, &"Bold"))
	_panel.add_child(_car_row(e))
	var b := UiWidgets.button("GO" if lock == "" else lock.to_upper(), "primary", UiTheme.BTN_PRIMARY, 48)
	b.name = "Go"
	b.disabled = lock != ""
	if lock != "":
		b.add_theme_font_size_override("font_size", UiTheme.fs(32))
	b.pressed.connect(func() -> void: go.emit(picked, _choices[_choice]))
	_panel.add_child(b)
	UiTheme.finalize(_panel)


## The car, what it has against what is asked, and CHANGE when there is a choice.
func _car_row(e: Dictionary) -> Control:
	var c: Dictionary = _choices[_choice]
	var stats: CarStats = c.stats
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var pic := ArtCard.car_picture(stats)
	pic.custom_minimum_size = Vector2(320, 200)
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	var name_l := UiWidgets.label(stats.display_name, 32, &"Heading")
	name_l.name = "CarName"
	col.add_child(name_l)
	var text := "Lent for this event"
	if not e.has("vehicle"):
		text = "PR %d, needs %d%s" % [stats.total_rating(), Campaign.need_pr(e, int(c.car)), ". Free loaner" if c.loaner else ""]
	var pr := UiWidgets.label(text, 28, &"Bold", UiTheme.CYAN_TEXT if c.loaner else UiTheme.TEXT)
	pr.name = "PrLine"
	pr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(pr)
	if _choices.size() > 1:
		var ch := UiWidgets.button("CHANGE", "secondary", UiTheme.BTN_SECONDARY, 28)
		ch.name = "ChangeCar"
		ch.pressed.connect(func() -> void:
			_choice = (_choice + 1) % _choices.size()
			_render())
		row.add_child(ch)
	return row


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


## The chapter's road with its eight stops, drawn over the home map.
class Road:
	extends Control

	signal picked(id: String)
	signal swiped(step: int)

	const R := 62.0
	const SPOTS: Array[Vector2] = [Vector2(0.17, 0.17), Vector2(0.5, 0.13), Vector2(0.83, 0.2), Vector2(0.8, 0.5), Vector2(0.48, 0.46), Vector2(0.17, 0.52), Vector2(0.24, 0.83), Vector2(0.7, 0.82)]

	var selected := ""
	var _ch: Dictionary = {}
	var _no := 1
	var _count := 6
	var _tex: Texture2D
	var _down := Vector2.INF
	var _buttons: Array[Button] = []

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP

	func show_chapter(ch: Dictionary, no: int, count: int, sel: String) -> void:
		_ch = ch
		_no = no
		_count = count
		selected = sel
		_tex = MapPack.minimap_texture(MapPack.definition(str(ch.map)))
		for b in _buttons:
			remove_child(b)
			b.queue_free()
		_buttons.clear()
		for e: Dictionary in ch.events:
			var b := _blank("Stop_%s" % e.id, "%s %s" % [e.id, e.title])
			b.pressed.connect(func() -> void: picked.emit(str(e.id)))
			_buttons.append(b)
		for step: int in [-1, 1]:
			if no + step < 1 or no + step > count:
				continue
			var b := UiWidgets.icon_btn("arrow_left" if step < 0 else "arrow_right")
			b.name = "Chapter_%s" % ("previous" if step < 0 else "next")
			b.tooltip_text = "Chapter %d" % (no + step) if no + step <= (Campaign.config().chapters as Array).size() else "Rematches"
			b.set_meta("step", step)
			b.pressed.connect(func() -> void: swiped.emit(step))
			add_child(b)
			_buttons.append(b)
		_place()
		queue_redraw()

	func _blank(node_name: String, tip: String) -> Button:
		var b := Button.new()
		b.name = node_name
		b.tooltip_text = tip
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		add_child(b)
		return b

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			_place()

	func _spot(i: int) -> Vector2:
		return SPOTS[i] * size

	func _place() -> void:
		var i := 0
		for b in _buttons:
			if b.has_meta("step"):
				b.size = Vector2(96, 96)
				b.custom_minimum_size = Vector2(96, 96)
				b.position = Vector2(8.0 if int(b.get_meta("step")) < 0 else size.x - 104.0, size.y - 104.0)
			else:
				b.size = Vector2(R * 2.6, R * 2.9)
				b.position = _spot(i) - Vector2(R * 1.3, R * 1.15)
				i += 1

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
		if _ch.is_empty():
			return
		var box := StyleBoxFlat.new()
		box.bg_color = UiTheme.PANEL_DARK
		box.set_corner_radius_all(UiTheme.RADIUS_CARD)
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		if _tex != null:   # the map fills the page and stays in the background
			var ts := _tex.get_size()
			var k := maxf(size.x / ts.x, size.y / ts.y)
			draw_texture_rect(_tex, Rect2((size - ts * k) * 0.5, ts * k), false, UiTheme.STORY_MAP)
			draw_rect(Rect2(Vector2.ZERO, size), UiTheme.faded(UiTheme.BG, 0.45))
		var p := GameState.profile
		var pts := PackedVector2Array()
		for i in (_ch.events as Array).size():
			pts.append(_spot(i))
		var curve := Curve2D.new()
		for i in pts.size():
			var prev := pts[maxi(i - 1, 0)]
			var next := pts[mini(i + 1, pts.size() - 1)]
			var tan := (next - prev) * 0.2
			curve.add_point(pts[i], -tan, tan)
		var line := curve.tessellate(4)
		draw_polyline(line, UiTheme.INK, 34.0, true)
		draw_polyline(line, UiTheme.STAGE_ASPHALT.lightened(0.18), 24.0, true)
		draw_polyline(line, UiTheme.TEXT, 3.0, true)
		var head := UiTheme.head_font()
		for i in (_ch.events as Array).size():
			var e: Dictionary = _ch.events[i]
			var at := pts[i]
			var open := Campaign.locked(p, e.id) == ""
			var king: bool = e.get("king", false)
			var on: bool = e.id == selected
			var fill := UiTheme.ORANGE if on else (Color.html(str(_ch.color)) if open else UiTheme.PANEL_LIGHT)
			var r := R * (1.18 if king else 1.0)
			draw_circle(at, r + 10.0, UiTheme.TEXT if on else UiTheme.INK, true, -1.0, true)
			draw_circle(at, r, fill, true, -1.0, true)
			var ink := UiTheme.INK if open or on else UiTheme.MUTED
			if king:
				draw_texture_rect(UiTheme.icon("crown"), Rect2(at - Vector2(44, 48), Vector2(88, 88)), false, ink)
			elif not open:
				draw_texture_rect(UiTheme.icon("lock"), Rect2(at - Vector2(30, 34), Vector2(60, 60)), false, ink)
			else:
				var t := str(i + 1)
				var fs := UiTheme.fs(48)
				var w := head.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(head, at + Vector2(-w * 0.5, fs * 0.34), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
			var b := Campaign.bits(p, e.id)
			for k in 3:
				var c := at + Vector2((k - 1) * 42.0, r + (18.0 if k == 1 else 12.0))
				_star(c, 20.0, UiTheme.GOLD if b & (1 << k) else UiTheme.PANEL)

	func _star(c: Vector2, r: float, col: Color) -> void:
		for pass_i in 2:
			var a := PackedVector2Array()
			for k in 10:
				var t := -PI * 0.5 + PI * k / 5.0
				a.append(c + Vector2(cos(t), sin(t)) * (r + (6.0 if pass_i == 0 else 0.0)) * (1.0 if k % 2 == 0 else 0.48))
			draw_colored_polygon(a, UiTheme.INK if pass_i == 0 else col)
