class_name ShopTour
extends CanvasLayer
## SYS-04 part 3: the tour of the real Workshop and Garage (data/shop_tour.json). Everything is dimmed but one item, and
## only that item can be touched. There is no SKIP, and main ignores Back while it is up. Each passed step is remembered,
## so a closed game goes on where it was. A window the tour did not open (a notice, a level up) is left to be answered.

signal finished

const DONE := "tour_done"
const PAD := 10.0
const GONE_S := 0.6    # an optional item not there after this long is passed over
const LOST_S := 4.0    # a needed one too: the player is never locked in
const BOX_W := 1000.0

var steps: Array = []
var i := 0
var again := false        # taken once more: nothing is remembered
var lost: Array = []      # targets that should have been there and were not (tests read it)

var _root: Control
var _shades: Array[ColorRect] = []
var _block: ColorRect     # over the hole, on the steps that only show something
var _ring: Panel
var _box: PanelContainer
var _words: Label
var _next: Button
var _wait := 0.0
var _hooked: Array = []


func _init(p_again: bool = false) -> void:
	again = p_again
	layer = 70   # over every window, under the loading screen
	process_mode = Node.PROCESS_MODE_ALWAYS
	steps = config()


static func config() -> Array:
	return JsonData.load_file("res://data/shop_tour.json").steps


static func pending(p: Profile) -> bool:
	return Story.seen(p, Ftue.COURSE_PAID) and not Story.seen(p, DONE)


## The first step this player has not passed.
static func resume_index(p: Profile, count: int) -> int:
	for k in count:
		if not Story.seen(p, "tour_%d" % k):
			return k
	return count


## The screen to have open for step k: "hub", "garage" or "shop:<tab>". A window step belongs to the screen before it.
static func screen_of(list: Array, k: int) -> String:
	var at := clampi(k, 0, list.size() - 1)
	while at > 0 and str(list[at].at) == "dialog":
		at -= 1
	return str(list[at].at)


func _ready() -> void:
	name = "ShopTour"
	if not again:
		i = resume_index(GameState.profile, steps.size())
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	for k in 4:
		var c := ColorRect.new()
		c.color = Color(UiTheme.INK, 0.7)
		_root.add_child(c)
		_shades.append(c)
	_block = ColorRect.new()
	_block.color = Color(0, 0, 0, 0)
	_root.add_child(_block)
	_ring = Panel.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = UiTheme.YELLOW
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(14)
	_ring.add_theme_stylebox_override("panel", sb)
	_root.add_child(_ring)
	_box = UiWidgets.panel(null, true)
	_box.custom_minimum_size.x = BOX_W
	_root.add_child(_box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	_box.add_child(col)
	_words = UiWidgets.label("", 36, &"Bold")
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.custom_minimum_size.x = BOX_W - 80.0
	col.add_child(_words)
	_next = UiWidgets.button("NEXT", "primary", UiTheme.BTN_SECONDARY, 40)
	_next.name = "TourNext"
	_next.pressed.connect(advance)
	col.add_child(_next)
	_show(Rect2(), false)


func step() -> Dictionary:
	return steps[i] if i < steps.size() else {}


## The controls the current step lights, [] while they are not on screen.
func targets() -> Array[Control]:
	var out: Array[Control] = []
	var s := step()
	if s.is_empty():
		return out
	for n: Node in get_tree().root.find_children(str(s.target), "Control", true, false):
		var c := n as Control
		if is_ancestor_of(c) or not c.is_visible_in_tree() or c.size.x < 1.0 or c is BaseButton and (c as BaseButton).disabled:
			continue
		if s.has("text_is") and not (c is Button and (c as Button).text == str(s.text_is)):
			continue
		var dialog := _dialog()
		if str(s.at) == "dialog" and (dialog == null or not dialog.is_ancestor_of(c)):
			continue
		out.append(c)
		if not s.get("all", false):
			break
	return out


func _dialog() -> Node:
	if ConfirmPrompt.current != null:
		return ConfirmPrompt.current
	return GameDialog.current


func advance() -> void:
	if i >= steps.size():
		return
	_hooked.clear()
	if not again:
		Story.mark(GameState.profile, "tour_%d" % i)
	i += 1
	_wait = 0.0
	_show(Rect2(), false)
	if i >= steps.size():
		if not again:
			Story.mark(GameState.profile, DONE)
		GameState.save()
		finished.emit()
		queue_free()
	elif not again:
		GameState.save()


func _process(dt: float) -> void:
	if i >= steps.size() or _root == null:
		return
	var s := step()
	var found := targets()
	var dialog := _dialog()
	if found.is_empty():
		if dialog != null and str(s.at) != "dialog":
			_root.visible = false   # a window of the game's own: the player answers it first
			return
		_root.visible = true
		_show(Rect2(), false)
		_wait += dt
		var limit := GONE_S if s.get("optional", false) else LOST_S
		if _wait >= limit:
			if not s.get("optional", false):
				lost.append(str(s.target))
				push_warning("Tour: nothing called %s, passed over" % s.target)
			advance()
		return
	_wait = 0.0
	_root.visible = true
	_bring_into_view(found[0])
	var area := found[0].get_global_rect()
	for c in found:
		area = area.merge(c.get_global_rect())
		if s.get("tap", false) and c is BaseButton and not _hooked.has(c):
			_hooked.append(c)
			(c as BaseButton).pressed.connect(_tapped.bind(i), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	_words.text = str(s.text)
	_show(area.grow(PAD), bool(s.get("tap", false)))


func _tapped(at: int) -> void:
	if at == i:   # one tap, one step, however many items are lit
		advance()


func _bring_into_view(c: Control) -> void:
	var n := c.get_parent()
	while n != null:
		if n is ScrollContainer:
			(n as ScrollContainer).ensure_control_visible(c)
			return
		n = n.get_parent()


## Lights `hole` and puts the words on the other half of the screen. An empty rect dims everything.
func _show(hole: Rect2, tappable: bool) -> void:
	if _root == null:
		return
	var view := _root.get_viewport_rect().size
	var lit := hole.has_area()
	var h := hole.intersection(Rect2(Vector2.ZERO, view)) if lit else Rect2(view * 0.5, Vector2.ZERO)
	var rects := [Rect2(0, 0, view.x, h.position.y), Rect2(0, h.end.y, view.x, view.y - h.end.y),
		Rect2(0, h.position.y, h.position.x, h.size.y), Rect2(h.end.x, h.position.y, view.x - h.end.x, h.size.y)]
	for k in 4:
		_shades[k].position = rects[k].position
		_shades[k].size = rects[k].size.max(Vector2.ZERO)
	_block.visible = lit and not tappable
	_block.position = h.position
	_block.size = h.size
	_ring.visible = lit
	_ring.position = h.position
	_ring.size = h.size
	_box.visible = lit
	_next.visible = lit and not tappable
	if lit:
		var size := _box.get_combined_minimum_size()
		_box.size = size
		var below := view.y - h.end.y
		# In a window the words go under the button, so they do not cover what the window shows.
		var under: bool = below >= h.position.y or str(step().get("at", "")) == "dialog" and below >= size.y + 48.0
		var y := h.end.y + 24.0 if under else h.position.y - size.y - 24.0
		_box.position = Vector2(clampf(h.get_center().x - size.x * 0.5, 24.0, view.x - size.x - 24.0), clampf(y, 24.0, view.y - size.y - 24.0))
