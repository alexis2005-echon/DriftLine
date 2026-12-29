class_name HubBackground
extends Control
## UI-13: a room's background: a two-colour gradient with three faint road-like streaks. The Race room is plain (its
## stage covers it). The streak curves come from the hub mockup, drawn on its 1080x2280 sheet.

const SHEET := Vector2(1080, 2280)
const STREAK_W := 58.0
const BLEND_END := 0.78     # the gradient finishes here; the rest is the bottom colour
const STREAKS := [   # start, then pairs of bezier segments: (control 1, control 2, end), control 1 mirrored for the second
	[Vector2(-80, 1130), Vector2(300, 1080), Vector2(880, 880), Vector2(1170, 120)],
	[Vector2(-80, 1300), Vector2(400, 1240), Vector2(1010, 1000), Vector2(1300, 190)],
	[Vector2(-60, 2330), Vector2(80, 1830), Vector2(520, 1590), Vector2(1170, 1560)],
	[Vector2(130, 2330), Vector2(240, 1990), Vector2(600, 1770), Vector2(1170, 1740)],
]

var room := "race"


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_room(id: String) -> void:
	room = id
	queue_redraw()


static func colors(id: String) -> Array[Color]:
	match id:
		"garage":
			return UiTheme.ROOM_GARAGE
		"shop":
			return UiTheme.ROOM_SHOP
		"events":
			return UiTheme.ROOM_EVENTS
		"driver":
			return UiTheme.ROOM_DRIVER
		"settings":
			return UiTheme.ROOM_SETTINGS
	return [UiTheme.ASPHALT, UiTheme.ASPHALT]


func _draw() -> void:
	var c := colors(room)
	var mid := size.y * BLEND_END
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, mid), Vector2(0, mid)]),
		PackedColorArray([c[0], c[0], c[1], c[1]]))
	draw_rect(Rect2(0, mid, size.x, size.y - mid), c[1])
	if room == "race":
		return
	var k := size / SHEET
	for s: Array in STREAKS:
		var pts := PackedVector2Array()
		for i in 33:
			var v: Vector2 = (s[0] as Vector2).bezier_interpolate(s[1], s[2], s[3], i / 32.0)
			pts.append(v * k)
		draw_polyline(pts, UiTheme.ROOM_STREAK, STREAK_W * k.x, true)
