class_name StoryCard
extends CanvasLayer
## GDM-16: one story scene, a card per line: who speaks, their portrait and the words. A tap anywhere shows the next card,
## SKIP ends the scene. Portraits are drawn: a flat bust in the speaker's colour until there is art.

signal done

var _lines: Array = []
var _at := 0
var _art: Bust
var _who: Label
var _role: Label
var _text: Label
var _count: Label
var _panel: PanelContainer
var _ended := false
var _id := ""


func _init(scene_id: String) -> void:
	layer = 45
	_id = scene_id
	_lines = Story.scene(scene_id)


func _enter_tree() -> void:
	GameDialog.hold(true)   # no window over the story


func _exit_tree() -> void:
	GameDialog.hold(false)


func _ready() -> void:
	_art = Bust.new()
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_art)
	var tap := Button.new()
	tap.name = "Next"
	tap.tooltip_text = "Next"
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_preset(Control.PRESET_FULL_RECT)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		tap.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	tap.pressed.connect(next)
	add_child(tap)
	var inset := SafeArea.insets(get_viewport())
	_art.left = inset.x
	var beside := Bust.unit(get_viewport().get_visible_rect().size) * 300.0   # the words stand to the right of the portrait
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(beside + inset.x))
	margin.add_theme_constant_override("margin_right", 48 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 40 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 56 + int(inset.w))
	margin.theme = UiTheme.get_theme()
	add_child(margin)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 28)
	margin.add_child(col)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	var tag := UiWidgets.chip(title_of(_id), UiTheme.INK, UiTheme.WHITE, 34)
	tag.name = "Scene"
	tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(tag)
	var room := Control.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(room)
	var skip := UiWidgets.button("Skip", "secondary", UiTheme.BTN_SECONDARY, 36)
	skip.name = "Skip"
	skip.custom_minimum_size.x = 220
	skip.pressed.connect(end)
	top.add_child(skip)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(sp)
	_panel = UiWidgets.sign_panel("brown")
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.custom_minimum_size = Vector2(0, 440)
	col.add_child(_panel)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 28)
	_panel.add_child(box)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 18)
	box.add_child(head)
	_who = UiWidgets.label("", 56, &"Heading")
	head.add_child(_who)
	var role := UiWidgets.chip("Mechanic", UiTheme.INK, UiTheme.WHITE, 30)
	role.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_role = role.find_children("*", "Label", true, false)[0] as Label
	head.add_child(role)
	_count = UiWidgets.label("", 34, &"Bold")
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_count)
	_text = UiWidgets.label("", 48, &"Bold")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(_text)
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.alignment = BoxContainer.ALIGNMENT_END
	box.add_child(foot)
	var more := UiWidgets.button("Next", "primary", UiTheme.BTN_SECONDARY, 36, "next")
	more.name = "NextLine"
	more.custom_minimum_size.x = 260
	more.pressed.connect(next)
	foot.add_child(more)
	UiTheme.finalize(margin)
	_show()


## The tag over a scene: what part of the story it is.
static func title_of(scene_id: String) -> String:
	if scene_id.begins_with("prologue"):
		return "Prologue"
	if scene_id.begins_with("ch"):
		return "Chapter %d" % int(scene_id.substr(2))
	var e: Dictionary = Campaign.event(scene_id.get_slice("_", 0)) if scene_id.contains("-") else {}
	return "%s %s" % [e.id, e.title] if not e.is_empty() else "Story"


func next() -> void:
	_at += 1
	if _at >= _lines.size():
		end()
	else:
		_show()


func end() -> void:
	if _ended:
		return
	_ended = true
	done.emit()


func _show() -> void:
	var who := str(_lines[_at][0])
	var sp := Story.speaker(who)
	_count.text = "%d of %d" % [_at + 1, _lines.size()] if _lines.size() > 1 else ""
	var same := _who.text == str(sp.name)
	_who.text = str(sp.name)
	_role.text = str(sp.role)
	_text.text = str(_lines[_at][1])
	_art.show_speaker(who, Color.html(str(sp.color)))
	if not UiTheme.reduced_motion and not same:
		_art.slide = 1.0
		create_tween().tween_property(_art, "slide", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Head and shoulders from flat shapes. hair: 0 short, 1 long, 2 bun, 3 cap, 4 bald with a beard, 5 swept back.
class Bust:
	extends Control

	const LOOKS := {   # skin, hair colour, hair, jacket collar, glasses
		"nita": ["#C98B5E", "#2B1E18", 2, false, false], "jace": ["#E2B089", "#3B2A20", 5, true, false], "dex": ["#A96D45", "#1E1713", 3, false, false],
		"mara": ["#D9A47A", "#7A3E22", 1, false, false], "silas": ["#D8B094", "#D9DDE2", 4, true, false], "ada": ["#8A5A3B", "#14202E", 2, true, true],
		"ines": ["#E6BC9A", "#5B5F6B", 1, true, false], "orin": ["#CFA482", "#8B929C", 5, true, false]}

	var who := "nita"
	var tint := Color.WHITE
	var left := 0.0   # the safe area on the left
	var slide := 0.0:
		set(v):
			slide = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_speaker(id: String, color: Color) -> void:
		who = id
		tint = color
		queue_redraw()

	## Pixels per drawing unit on a landscape screen: most of the height, never more than a third of the width.
	static func unit(screen: Vector2) -> float:
		return minf(screen.y * 0.85 / 420.0, screen.x / 3.0 / 300.0)

	## Where the bust is drawn, bun to the foot of the jacket: standing on the bottom left. Drawn in units 300 wide and 420 tall.
	func figure() -> Rect2:
		var u := unit(size)
		var o := Vector2(left, size.y - 420.0 * u)
		return Rect2(o + Vector2(10, -2) * u, Vector2(280, 422) * u)

	func _draw() -> void:
		var look: Array = LOOKS.get(who, LOOKS.nita)
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.BROWN)
		draw_colored_polygon(PackedVector2Array([Vector2(0, size.y * 0.62), Vector2(size.x, size.y * 0.2), Vector2(size.x, size.y), Vector2(0, size.y)]), UiTheme.BROWN.darkened(0.35))
		var u := unit(size)
		var o := Vector2(left - slide * (left + 300.0 * u), size.y - 420.0 * u)   # comes in from the left edge
		var skin := Color.html(look[0])
		var hair := Color.html(look[1])
		var shape := func(pts: Array, c: Color) -> void:
			var a := PackedVector2Array()
			for i in range(0, pts.size(), 2):
				a.append(o + Vector2(pts[i], pts[i + 1]) * u)
			draw_colored_polygon(a, c)
		if look[2] == 1:   # long hair falls behind the shoulders
			shape.call([92, 70, 150, 30, 208, 70, 222, 236, 186, 250, 114, 250, 78, 236], hair.darkened(0.2))
		if look[2] == 2:
			draw_circle(o + Vector2(150, 24) * u, 26 * u, hair.darkened(0.12))
		shape.call([124, 160, 176, 160, 184, 214, 150, 258, 116, 214], skin.darkened(0.22))
		shape.call([10, 420, 40, 240, 116, 208, 150, 262, 184, 208, 260, 240, 290, 420], tint)
		shape.call([150, 262, 184, 208, 260, 240, 290, 420, 150, 420], tint.darkened(0.14))
		if look[3]:
			shape.call([112, 204, 150, 262, 122, 284, 92, 214], tint.darkened(0.4))
			shape.call([188, 204, 150, 262, 178, 284, 208, 214], tint.darkened(0.4))
		shape.call([103, 92, 150, 72, 197, 92, 199, 142, 178, 184, 150, 200, 122, 184, 101, 142], skin)
		shape.call([150, 72, 197, 92, 199, 142, 178, 184, 150, 200], skin.darkened(0.08))
		match int(look[2]):
			0, 1, 2:
				shape.call([98, 118, 96, 78, 118, 46, 150, 36, 184, 46, 204, 78, 202, 118, 190, 88, 150, 78, 112, 90], hair)
			3:
				shape.call([98, 100, 104, 58, 150, 36, 196, 58, 202, 100], tint.lightened(0.15))
				shape.call([80, 114, 150, 90, 220, 114, 150, 102], tint.darkened(0.3))
			4:
				shape.call([101, 132, 122, 150, 150, 158, 178, 150, 199, 132, 196, 184, 150, 236, 104, 184], hair)
				shape.call([98, 112, 100, 84, 114, 64, 108, 108], hair)
				shape.call([202, 112, 200, 84, 186, 64, 192, 108], hair)
			5:
				shape.call([98, 112, 94, 70, 130, 34, 196, 40, 212, 78, 202, 112, 192, 84, 118, 80], hair)
		var ink := UiTheme.STORY_INK
		if look[4]:
			for x: float in [128.0, 172.0]:
				draw_arc(o + Vector2(x, 122) * u, 15 * u, 0, TAU, 24, ink, 4 * u, true)
			draw_line(o + Vector2(143, 122) * u, o + Vector2(157, 122) * u, ink, 4 * u)
		for x: float in [128.0, 172.0]:
			draw_circle(o + Vector2(x, 122) * u, 5.5 * u, ink)
			draw_line(o + Vector2(x - 12, 105) * u, o + Vector2(x + 12, 104) * u, hair.darkened(0.15), 5 * u)
		draw_line(o + Vector2(136, 170) * u, o + Vector2(164, 170) * u, skin.darkened(0.45) if look[2] != 4 else skin.darkened(0.6), 5 * u)
