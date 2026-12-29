class_name SuspectMark
extends Control
## Big Rework page 2: the health bar over a hunted car, and a red arrow with the distance when it is off the screen.

const BAR := Vector2(150, 16)
const MARGIN := 110.0

var target: CarController   # null: nothing to mark
var from: CarController     # the police car, for the distance
var at_override := Vector2.INF   # where it was last seen, when it is lost


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if target == null or from == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var lost := at_override != Vector2.INF
	var pos := target.tag_point()
	if lost:
		pos = Vector3(at_override.x, pos.y, at_override.y)
	var screen := cam.unproject_position(pos)
	var behind := cam.is_position_behind(pos)
	var room := Rect2(Vector2.ONE * MARGIN, size - Vector2.ONE * MARGIN * 2.0)
	var font := UiTheme.bold_font()
	var fs := UiTheme.fs(32)
	if not behind and not lost and room.has_point(screen):
		var hp := 0.0 if target.sim.health == null else target.sim.health.health
		var share := 0.0 if target.sim.health == null else clampf(hp / maxf(target.health_max, 1.0), 0.0, 1.0)
		var bar := Rect2(screen - Vector2(BAR.x * 0.5, BAR.y + 56.0), BAR)
		draw_rect(bar.grow(4.0), UiTheme.INK)
		draw_rect(Rect2(bar.position, Vector2(BAR.x * share, BAR.y)), UiTheme.RED)
		draw_string_outline(font, bar.position + Vector2(BAR.x + 14.0, BAR.y), str(ceili(hp)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.OUTLINE * 3, UiTheme.INK)
		draw_string(font, bar.position + Vector2(BAR.x + 14.0, BAR.y), str(ceili(hp)), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.WHITE)
		return
	var mid := size * 0.5
	var way := screen - mid
	if behind:
		way = -way
	if way.length() < 1.0:
		way = Vector2.DOWN
	way = way.normalized()
	var k := minf((room.size.x * 0.5) / maxf(absf(way.x), 0.001), (room.size.y * 0.5) / maxf(absf(way.y), 0.001))
	var at := mid + way * k
	var side := Vector2(-way.y, way.x)
	draw_colored_polygon(PackedVector2Array([at + way * 34.0, at - way * 14.0 + side * 26.0, at - way * 14.0 - side * 26.0]), UiTheme.RED)
	var flat := Vector2(pos.x, pos.z)
	var text := "%d m" % int(from.model.pos.distance_to(flat))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var under := at - way * 56.0 + Vector2(-w * 0.5, fs * 0.35)
	draw_string_outline(font, under, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.OUTLINE * 3, UiTheme.INK)
	draw_string(font, under, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiTheme.WHITE)
