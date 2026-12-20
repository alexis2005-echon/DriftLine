class_name TuningPanel
extends PanelContainer
## On-screen live tuning for phone testing. Sliders edit Config in memory (all cars update
## immediately); SAVE writes user://tuning.json (layered over data/*.json on next start);
## CLEAR deletes it. The saved JSON is also shown on screen.

signal changed

# file: which Config dictionary; path: key path; link: extra key (scaled) edited together.
const ROWS := [
	{"label": "Grip in drift (low = longer slide)", "file": "physics", "path": ["drift", "grip_drift"], "min": 1.0, "max": 10.0, "step": 0.1},
	{"label": "Grip normal", "file": "physics", "path": ["drift", "grip_high"], "min": 3.0, "max": 14.0, "step": 0.1},
	{"label": "Slip entry angle, asphalt (deg; dirt x0.75)", "file": "surfaces", "path": ["surfaces", "asphalt", "drift_enter_deg"], "min": 6.0, "max": 25.0, "step": 0.5,
		"link_path": ["surfaces", "dirt", "drift_enter_deg"], "link_scale": 0.75},
	{"label": "Steer sensitivity", "file": "physics", "path": ["steering", "sensitivity"], "min": 0.6, "max": 1.6, "step": 0.05},
	{"label": "Brake look-ahead (s)", "file": "physics", "path": ["autobrake", "look_ahead_s"], "min": 0.5, "max": 3.0, "step": 0.05},
	{"label": "Boost fill cost (drift points for a full bar)", "file": "physics", "path": ["boost", "points_for_full"], "min": 1000.0, "max": 8000.0, "step": 100.0},
]

var _sliders: Array[HSlider] = []
var _labels: Array[Label] = []
var _info: Label


func _ready() -> void:
	anchor_right = 1.0
	offset_left = 24
	offset_right = -24
	offset_top = 190
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.06, 0.09, 0.88)
	bg.set_content_margin_all(18)
	bg.set_corner_radius_all(14)
	add_theme_stylebox_override("panel", bg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	for i in ROWS.size():
		var lab := Label.new()
		lab.add_theme_font_size_override("font_size", UiTheme.fs(28))
		box.add_child(lab)
		_labels.append(lab)
		var s := HSlider.new()
		s.custom_minimum_size = Vector2(0, 54)
		s.min_value = ROWS[i].min
		s.max_value = ROWS[i].max
		s.step = ROWS[i].step
		s.focus_mode = Control.FOCUS_NONE
		s.value_changed.connect(_on_slider.bind(i))
		box.add_child(s)
		_sliders.append(s)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	row.add_child(_button("SAVE", _on_save))
	row.add_child(_button("CLEAR", _on_clear))
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", UiTheme.fs(22))
	_info.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	box.add_child(_info)
	refresh()


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(200, 80)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", UiTheme.fs(32))
	b.pressed.connect(cb)
	return b


## Re-read slider positions from Config.
func refresh() -> void:
	for i in ROWS.size():
		var v := Config.get_value(ROWS[i].file, ROWS[i].path, ROWS[i].min)
		_sliders[i].set_value_no_signal(v)
		_update_label(i, v)


func _update_label(i: int, v: float) -> void:
	_labels[i].text = "%s: %.2f" % [ROWS[i].label, v]


func _on_slider(v: float, i: int) -> void:
	var row: Dictionary = ROWS[i]
	Config.set_value(row.file, row.path, v)
	if row.has("link_path"):
		Config.set_value(row.file, row.link_path, v * float(row.link_scale))
	_update_label(i, v)
	changed.emit()


func _on_save() -> void:
	var text := Config.save_tuning()
	_info.text = "Saved to %s\n%s" % [Config.tuning_path(), text.replace("\n", " ").replace("  ", "")]


func _on_clear() -> void:
	Config.clear_tuning()
	refresh()
	_info.text = "Cleared. Back to data/*.json values."
	changed.emit()
