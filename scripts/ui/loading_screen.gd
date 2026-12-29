class_name LoadingScreen
extends CanvasLayer
## UI-20: covers the screen while a race is built (LoadPacer): the event name, what is being built, a moving bar and a
## short tip. It takes every touch, so nothing underneath can be pressed.

const TIPS: Array[String] = [
	"Wider drift angles score more points.",
	"Every wall hit slows you down and breaks the combo.",
	"Stay close behind a car to charge a slipstream, then pull out for a slingshot.",
	"Finish without a wall hit or a bump for a clean race bonus.",
	"In a pursuit, slams, spikes and roadblocks empty a suspect's health. Empty means busted.",
	"A Nitrous part gives a few shots per race. Keep one for the last straight.",
	"Steering alone never drifts. Hold the handbrake to slide.",
	"Let go of the handbrake when the car points down the road.",
	"Switch arrows while you hold the handbrake to keep the combo going.",
]
const FADE_S := 0.18

var title := ""
var sub := ""             # where and how long, under the title
var tier := ""            # the event's tier, on a shield
var tags: Array = []      # [text, icon]: what is special about this race
var share := 0.0          # where the build is
var _shown := 0.0         # where the bar is
var _bar: ProgressBar
var _stage: Label
var _root: Control
var _lineup: GridContainer
var _shown_s := 0.0        # how long the line-up has been up
var _tapped := false


func _init() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var bg := ColorRect.new()
	bg.color = UiTheme.ASPHALT
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 44 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 44 + int(inset.z))
	margin.add_theme_constant_override("margin_top", 36 + int(inset.y))
	margin.add_theme_constant_override("margin_bottom", 36 + int(inset.w))
	_root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	margin.add_child(col)
	col.add_child(_banner())
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)
	_lineup = GridContainer.new()   # one card per rival, side by side
	_lineup.name = "Lineup"
	_lineup.columns = 5
	_lineup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lineup.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lineup.add_theme_constant_override("h_separation", 18)
	_lineup.add_theme_constant_override("v_separation", 18)
	_lineup.visible = false
	col.add_child(_lineup)
	_root.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch and ev.pressed or ev is InputEventMouseButton and ev.pressed:
			_tapped = true)
	var foot := HBoxContainer.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_theme_constant_override("separation", 24)
	col.add_child(foot)
	var tip := UiWidgets.label("Tip: " + TIPS[randi() % TIPS.size()], 34, &"Bold")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(tip)
	_stage = UiWidgets.label("Loading", 34, &"Heading")
	_stage.size_flags_vertical = Control.SIZE_SHRINK_END
	foot.add_child(_stage)
	_bar = UiWidgets.bar(0.0, UiTheme.YELLOW, 22)
	col.add_child(_bar)
	_root.theme = UiTheme.get_theme()
	UiTheme.finalize(_root)


## The green sign across the top: shield, event, road, and what is special.
func _banner() -> Control:
	var sign := UiWidgets.sign_panel("green")
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 24)
	sign.add_child(row)
	if tier != "":
		var shield := UiWidgets.tier_badge(tier, 88)
		shield.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(shield)
	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(names)
	var t := UiWidgets.label(title, 56, &"Heading")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(t)
	if sub != "":
		var s := UiWidgets.label(sub, 34, &"Bold")
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		names.add_child(s)
	for tag: Array in tags:
		var chip := UiWidgets.chip(str(tag[0]), UiTheme.INK, UiTheme.WHITE, 30, str(tag[1]))
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(chip)
	return sign


func show_progress(p_share: float, text: String) -> void:
	share = maxf(share, p_share)
	_stage.text = text


## GDM-27: today's rivals: face, name, car, how they drive. rows: [{who, car}] from RaceDirector.lineup_ready.
func show_lineup(rows: Array) -> void:
	_lineup.visible = true
	_lineup.columns = clampi(rows.size(), 1, 5)
	for r: Dictionary in rows:
		var type := Rivals.type_of(r.who.type)
		var pc := UiWidgets.panel()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lineup.add_child(pc)
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 6)
		pc.add_child(col)
		var face := UiWidgets.icon_rect("", UiTheme.WHITE, 128)
		face.texture = Rivals.portrait(r.who.id)
		face.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		face.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(face)
		var who := UiWidgets.label(str(r.who.name), 42, &"Heading")
		who.clip_text = true
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(who)
		var kind := HBoxContainer.new()
		kind.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kind.add_theme_constant_override("separation", 10)
		col.add_child(kind)
		kind.add_child(UiWidgets.icon_rect(type.icon, UiTheme.YELLOW, 40))
		kind.add_child(UiWidgets.label(str(type.name), 34, &"Bold", UiTheme.YELLOW))
		var grudge: bool = r.who.has("grudge")   # Big Rework page 11: what they remember
		for line: String in [str(r.car), "\"%s\"" % r.who.grudge_line if grudge else str(type.line)]:
			var l := UiWidgets.label(line, 30, &"Muted")
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(l)
		if grudge:
			var mark := UiWidgets.chip("Grudge %d" % r.who.grudge, UiTheme.WHITE, UiTheme.RED, 30)
			mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			col.add_child(mark)
	UiTheme.finalize(_lineup)


## Returns once the line-up could be read, or at the first tap.
func linger() -> void:
	if not _lineup.visible:
		return
	_stage.text = "Tap to start"
	while _shown_s < float(Rivals.config().lineup_min_s) and not _tapped:
		await get_tree().process_frame


func _process(dt: float) -> void:
	if _lineup.visible:
		_shown_s += minf(dt, 0.1)
	_shown = lerpf(_shown, share, 1.0 - exp(-10.0 * dt))
	_bar.value = _shown


## Fades out and frees itself.
func close() -> void:
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if UiTheme.reduced_motion:
		queue_free()
		return
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, FADE_S)
	tw.tween_callback(queue_free)
