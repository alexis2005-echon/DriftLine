class_name LoadingScreen
extends CanvasLayer
## UI-20: covers the screen while a race is built (LoadPacer): the event name, what is being built, a moving bar and a
## short tip. It takes every touch, so nothing underneath can be pressed.

const TIPS: Array[String] = [
	"Wider drift angles score more points.",
	"Every wall hit slows you down and breaks the combo.",
	"Stay close behind another car to pick up a slipstream.",
	"Finish without a wall hit or a bump for a clean race bonus.",
	"In a pursuit, stay right behind the suspect to fill the bust bar.",
	"Drifts fill the nitro ring. Tap it when it turns gold, once a Turbo part is fitted.",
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
	margin.add_theme_constant_override("margin_bottom", 200 + int(inset.w))
	_root.add_child(margin)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 28)
	margin.add_child(col)
	var t := UiWidgets.label(title, 72, &"Hero")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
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


func _process(dt: float) -> void:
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
