class_name PinkSlipScreen
extends CanvasLayer
## GDM-24 pink slips: three titles face down. The one the player taps turns over and is theirs at once; then the other two
## show what they were. There is no way back out of the choice, only Drive it or Keep my car for now after it.

signal done

const CARD_H := 440.0

var picked := -1
var _options: Array = []
var _title: Label
var _sub: Label
var _cards: Array[SlipCard] = []
var _foot: HBoxContainer


func _ready() -> void:
	layer = 20
	_options = GameState.profile.pink_slip.get("options", []).duplicate(true)
	var shield := UiWidgets.tier_badge(str(GameState.profile.pink_slip.get("tier", "F")), 96)
	var body := UiWidgets.shell(self, "Pick a pink slip", Callable(), [shield], UiTheme.SLIP_INK)
	body.add_theme_constant_override("separation", 28)
	_title = body.get_child(0).get_child(0) as Label
	_sub = UiWidgets.label("Each one hides a Tier %s car with a Sport part. Turn one over and it is yours." % GameState.profile.pink_slip.get("tier", ""), 34, &"Bold")
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_sub)
	var list := HBoxContainer.new()   # the three slips beside each other
	list.name = "Slips"
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.alignment = BoxContainer.ALIGNMENT_CENTER
	list.add_theme_constant_override("separation", 28)
	body.add_child(list)
	for i in _options.size():
		var c := SlipCard.new(i, _options[i])
		c.custom_minimum_size = Vector2(0, 100)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.pressed.connect(pick.bind(i))
		list.add_child(c)
		_cards.append(c)
	_foot = HBoxContainer.new()
	_foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_foot.custom_minimum_size = Vector2(0, UiTheme.BTN_PRIMARY)
	_foot.add_theme_constant_override("separation", 20)
	body.add_child(_foot)
	var must := UiWidgets.label("You have to turn one over before you can leave.", 30, &"Muted")
	must.name = "Must"
	_foot.add_child(must)
	UiTheme.finalize(body)


func pick(i: int) -> void:
	if picked >= 0:
		return
	var got := GameState.take_pink_slip(i)
	if got.is_empty():
		done.emit()
		return
	picked = i
	var car := Config.car(int(got.car))
	_title.text = "It is yours: %s" % car.full_name()
	_sub.text = "It is in your garage, and it can use Sport parts from now on."
	for k in _cards.size():
		_cards[k].turn(k == i)
	for child in _foot.get_children():
		_foot.remove_child(child)
		child.queue_free()
	var later := UiWidgets.button("Keep my car for now", "secondary", UiTheme.BTN_PRIMARY, 40)
	later.name = "Later"
	later.custom_minimum_size.x = 600.0
	later.pressed.connect(func() -> void: done.emit())
	_foot.add_child(later)
	var drive := UiWidgets.button("Drive it", "primary", UiTheme.BTN_PRIMARY, 48, "car")
	drive.name = "Drive"
	drive.custom_minimum_size.x = 600.0
	drive.pressed.connect(func() -> void:
		GameState.set_active(car.id)
		done.emit())
	_foot.add_child(drive)
	UiTheme.finalize(_foot)
	AudioManager.sfx("coin")
	Haptics.pulse("reward")


## One slip: the back with its number and a road, or the car's title.
class SlipCard:
	extends Button

	var index := 0
	var option: Dictionary
	var face_up := false
	var mine := false

	func _init(i: int, o: Dictionary) -> void:
		index = i
		option = o
		name = "Slip_%d" % i
		tooltip_text = "Pink slip %d" % (i + 1)
		focus_mode = Control.FOCUS_NONE
		clip_contents = true
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func turn(is_mine: bool) -> void:
		face_up = true
		mine = is_mine
		disabled = true
		var car := Config.car(int(option.car))
		var pic := ArtCard.car_picture(car)
		pic.anchor_left = 0.0
		pic.anchor_right = 1.0
		pic.anchor_top = 0.62
		pic.anchor_bottom = 0.96
		pic.modulate = Color.WHITE if mine else UiTheme.LOCKED_CAR
		add_child(pic)
		queue_redraw()
		if not UiTheme.reduced_motion:
			pivot_offset = size * 0.5
			scale.x = 0.0
			create_tween().tween_property(self, "scale:x", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var paper := StyleBoxFlat.new()
		paper.bg_color = UiTheme.SLIP_PAPER if mine or not face_up else UiTheme.SLIP_FADED
		paper.border_color = UiTheme.WHITE if mine else paper.bg_color
		paper.set_border_width_all(10)
		paper.set_corner_radius_all(UiTheme.RADIUS)
		draw_style_box(paper, Rect2(Vector2.ZERO, size))
		if face_up:
			_draw_title()
		else:
			_draw_back()

	func _draw_back() -> void:
		var pts := PackedVector2Array()
		for i in 25:
			var t := i / 24.0
			pts.append(Vector2(lerpf(14.0, size.x - 14.0, t), size.y * (0.5 + 0.3 * sin(t * TAU + 2.2))))
		draw_polyline(pts, UiTheme.SLIP_ROAD, 76.0, true)
		for i in range(0, 24, 2):
			draw_line(pts[i], pts[i + 1], UiTheme.SLIP_PAPER, 8.0, true)
		draw_rect(Rect2(24, 24, size.x - 48, size.y - 48), UiTheme.SLIP_INK, false, 5.0)
		var font := UiTheme.head_font()
		var fsz := UiTheme.fs_hero()
		var w := font.get_string_size(str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5 + fsz * 0.34), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, UiTheme.SLIP_INK)

	func _draw_title() -> void:
		var car := Config.car(int(option.car))
		var info: Dictionary = Config.parts.slot_info[str(option.slot)]
		var rating := Parts.apply(car, {str(option.slot): "sport"}, Config.parts).total_rating()
		var body := UiTheme.bold_font()
		var x := 36.0
		var ink := UiTheme.SLIP_INK if mine else UiTheme.INK
		var small := UiTheme.fs(28)
		draw_string(body, Vector2(x, 30 + body.get_ascent(small)), "Certificate of title", HORIZONTAL_ALIGNMENT_LEFT, -1, small, ink)
		var tier := "Tier %s" % car.tier
		draw_string(body, Vector2(size.x - x - body.get_string_size(tier, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x, 30 + body.get_ascent(small)), tier, HORIZONTAL_ALIGNMENT_LEFT, -1, small, ink)
		var y := 30.0 + body.get_height(small) + 8.0
		draw_line(Vector2(x, y), Vector2(size.x - x, y), ink, 4.0)
		var head := UiTheme.head_font()
		var big := UiTheme.fs(48)
		y += 8.0 + head.get_ascent(big)
		draw_string(head, Vector2(x, y), car.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, big, UiTheme.INK)
		y += head.get_descent(big) * 0.5
		var mid := UiTheme.fs(32)
		for line: String in ["PR %d" % rating, "Sport %s fitted" % info.name, "Yours to keep" if mine else "Gone"]:
			y += body.get_height(mid) * 1.05
			draw_string(body, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, mid, UiTheme.INK)
