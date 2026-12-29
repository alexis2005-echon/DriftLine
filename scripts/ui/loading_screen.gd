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
	bg.color = UiTheme.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)
	var inset := SafeArea.insets(get_viewport())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 96 + int(inset.x))
	margin.add_theme_constant_override("margin_right", 96 + int(inset.z))
	margin.add_theme_constant_override("margin_bottom", 64 + int(inset.w))
	_root.add_child(margin)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 28)
	margin.add_child(col)
	var t := UiWidgets.label(title, 72, &"Hero")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	_lineup = GridContainer.new()   # two rivals beside each other on a landscape screen
	_lineup.name = "Lineup"
	_lineup.columns = 2
	_lineup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lineup.add_theme_constant_override("h_separation", 16)
	_lineup.add_theme_constant_override("v_separation", 16)
	_lineup.visible = false
	col.add_child(_lineup)
	_root.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch and ev.pressed or ev is InputEventMouseButton and ev.pressed:
			_tapped = true)
	_stage = UiWidgets.label("Loading", 32, &"Bold", UiTheme.CYAN_TEXT)
	col.add_child(_stage)
	_bar = UiWidgets.bar(0.0, UiTheme.ORANGE, 24)
	col.add_child(_bar)
	var tip := UiWidgets.label(TIPS[randi() % TIPS.size()], 32, &"Muted")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tip)
	_root.theme = UiTheme.get_theme()
	UiTheme.finalize(_root)


func show_progress(p_share: float, text: String) -> void:
	share = maxf(share, p_share)
	_stage.text = text


## GDM-27: today's rivals: face, name, car, how they drive. rows: [{who, car}] from RaceDirector.lineup_ready.
func show_lineup(rows: Array) -> void:
	_lineup.visible = true
	for r: Dictionary in rows:
		var type := Rivals.type_of(r.who.type)
		var pc := UiWidgets.panel()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lineup.add_child(pc)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 24)
		pc.add_child(row)
		var face := UiWidgets.icon_rect("", UiTheme.TEXT, 128)
		face.texture = Rivals.portrait(r.who.id)
		row.add_child(face)
		var mid := VBoxContainer.new()
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid.alignment = BoxContainer.ALIGNMENT_CENTER
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.add_theme_constant_override("separation", 2)
		row.add_child(mid)
		mid.add_child(UiWidgets.label(str(r.who.name), 48, &"Heading"))
		mid.add_child(UiWidgets.label("%s, %s" % [type.name, r.car], 32, &"Bold", UiTheme.GOLD))
		if r.who.has("grudge"):   # Big Rework page 11: what they remember
			mid.add_child(UiWidgets.label("GRUDGE %d  \"%s\"" % [r.who.grudge, r.who.grudge_line], 28, &"Bold", UiTheme.GOLD))
		else:
			mid.add_child(UiWidgets.label(str(type.line), 28, &"Muted"))
		row.add_child(UiWidgets.icon_rect(type.icon, UiTheme.GOLD, 72))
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
