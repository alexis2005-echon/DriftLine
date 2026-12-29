class_name TrophiesScreen
extends CanvasLayer
## UI-10 the trophies, from the Driver room: one tab for the Line Plates, one per group and one for the closest to done.

signal back

static var tab := 0       # kept for the session

var _scroll: ScrollContainer


func _ready() -> void:
	layer = 20
	var count := UiWidgets.chip("%d of %d" % [GameState.profile.trophies.size(), (Trophies.config().trophies as Array).size()], UiTheme.INK, UiTheme.WHITE, 30, "trophy")
	count.name = "Count"
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var body := UiWidgets.shell(self, "Trophies", func() -> void: back.emit(), [count])
	var names: Array = []
	for v in TrophyCabinet.views():
		names.append(TrophyCabinet.view_name(v))
	tab = clampi(tab, 0, names.size() - 1)
	var seg := UiWidgets.segmented(names, tab, pick)
	seg.name = "Tabs"
	body.add_child(seg)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	UiWidgets.prepare_scroll(_scroll)
	(get_node("Shell") as Control).theme = UiTheme.get_theme()
	_fill()
	UiTheme.finalize(self)


func pick(i: int) -> void:
	tab = i
	_scroll.scroll_vertical = 0
	_fill()
	UiTheme.finalize(_scroll)


func _fill() -> void:
	for c in _scroll.get_children():
		if c is TrophyCabinet:
			_scroll.remove_child(c)
			c.queue_free()
	_scroll.add_child(TrophyCabinet.new(TrophyCabinet.views()[tab]))
