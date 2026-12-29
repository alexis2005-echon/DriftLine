class_name Gantry
extends HBoxContainer
## The menu bar as an overhead sign gantry: one sign per place, white where the player is, a yellow count on a sign with
## something waiting, two grey beams behind.

const BEAM := 16.0
const BEAM_AT: Array[float] = [20.0, 76.0]

var buttons := {}   # id -> Button


func _init(tabs: Array, on: String, cb: Callable, right: Array = []) -> void:
	name = "Gantry"
	add_theme_constant_override("separation", 16)
	custom_minimum_size.y = UiTheme.GANTRY_H
	for tab: Array in tabs:
		var here: bool = str(tab[0]) == on
		var b := UiWidgets.sign_button(str(tab[1]), "white" if here else str(tab[3]), str(tab[2]))
		b.name = "Sign_" + str(tab[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(cb.bind(str(tab[0])))
		add_child(b)
		buttons[str(tab[0])] = b
		var n := int(tab[4]) if tab.size() > 4 else 0
		if n > 0 and not here:
			var count := UiWidgets.chip(str(n), UiTheme.INK, UiTheme.YELLOW, 30)
			count.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			count.position.y = -8.0
			b.add_child(count)
	for w: Control in right:
		add_child(w)


func _draw() -> void:
	for y in BEAM_AT:
		draw_rect(Rect2(-400.0, y, size.x + 800.0, BEAM), UiTheme.LINE.lightened(0.2))
