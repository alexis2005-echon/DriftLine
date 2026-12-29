extends Node
class_name EngineAudio
## Layered engine sound for DriftLine.
## AudioManager owns one (player car only): set_engine(), then start(), and each tick set `rpm` and `throttle`.
## Files: res://assets/audio/engines/<category>/<level>/{idle,low,mid,high}.ogg  (+ _shared/decel_pops_N.ogg)

const LAYERS := ["idle", "low", "mid", "high"]
const LEVELS := ["stock", "budget", "sport", "pro", "drift_wizard"]
const LAYER_RPM := {
	"import":     [950.0, 3000.0, 5600.0, 8600.0],
	"powerhouse": [750.0, 2300.0, 4200.0, 6400.0],
	"touring":    [800.0, 2600.0, 4800.0, 7200.0],
	"electric":   [1000.0, 4000.0, 9000.0, 15000.0],
}

@export_enum("import", "powerhouse", "touring", "electric") var category: String = "import":
	set(v):
		category = v
		if is_node_ready():
			_load_layers()
## 0 Stock, 1 Budget, 2 Sport, 3 Pro, 4 Drift Wizard
@export_range(0, 4) var engine_level: int = 0:
	set(v):
		engine_level = clampi(v, 0, 4)
		if is_node_ready():
			_load_layers()
@export var base_volume_db := -4.0
@export var bus := &"SFX"
@export var rpm_smoothing := 12.0
@export var pop_cooldown_s := 2.5   # rivals lift the throttle at every corner

var running := false
var _pop_cd := 0.0

var rpm := 900.0
var throttle := 1.0
var _rpm_smooth := 900.0
var _players: Array[AudioStreamPlayer] = []
var _pops: AudioStreamPlayer
var _was_on_throttle := true

func _ready() -> void:
	for i in LAYERS.size():
		var p := AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		_players.append(p)
	_pops = AudioStreamPlayer.new()
	_pops.bus = bus
	add_child(_pops)
	_load_layers()
	set_process(false)

## Silent until start().
func start() -> void:
	running = true
	_rpm_smooth = rpm
	_was_on_throttle = true
	_pop_cd = 0.0
	for p in _players:
		p.stream_paused = false
		p.volume_db = -80.0
		p.play()
	set_process(true)

func stop() -> void:
	running = false
	for p in _players:
		p.stop()
	_pops.stop()
	set_process(false)

func set_paused(paused: bool) -> void:
	for p in _players:
		p.stream_paused = paused
	_pops.stream_paused = paused
	set_process(running and not paused)

func _load_layers() -> void:
	var lvl: String = LEVELS[engine_level]
	for i in LAYERS.size():
		var path := "res://assets/audio/engines/%s/%s/%s.ogg" % [category, lvl, LAYERS[i]]
		var s := load(path) as AudioStreamOggVorbis
		if s == null:
			push_warning("EngineAudio: missing " + path)
			continue
		s.loop = true
		_players[i].stream = s
		_players[i].volume_db = -80.0
		if running:
			_players[i].play()

## Call when the car's engine level changes (garage upgrade).
func set_engine(cat: String, level: int) -> void:
	category = cat
	engine_level = level

## Exhaust bang/pop right after an upshift on Sport+ combustion builds.
func play_shift_pop() -> void:
	if not running or engine_level < 2 or category == "electric":
		return
	var path := "res://assets/audio/engines/_shared/shift_pop_%d.ogg" % (randi() % 3 + 1)
	var s := load(path) as AudioStream
	if s != null:
		_pops.stream = s
		_pops.volume_db = base_volume_db - 4.5 + 1.8 * (engine_level - 2)
		_pops.play()

func _process(delta: float) -> void:
	_rpm_smooth = lerpf(_rpm_smooth, rpm, 1.0 - exp(-rpm_smoothing * delta))
	var lr: Array = LAYER_RPM[category]
	var w := _weights(_rpm_smooth, lr)
	var load_db := lerpf(-5.0, 0.0, clampf(throttle, 0.0, 1.0))  # off-throttle is quieter
	for i in _players.size():
		var p := _players[i]
		p.pitch_scale = clampf(_rpm_smooth / float(lr[i]), 0.5, 2.0)
		p.volume_db = base_volume_db + load_db + (linear_to_db(w[i]) if w[i] > 0.001 else -80.0)
	# exhaust crackle on lift-off at high rpm, Sport level and above, combustion engines only
	var on := throttle > 0.3
	_pop_cd = maxf(_pop_cd - delta, 0.0)
	if _was_on_throttle and not on and _pop_cd <= 0.0 and engine_level >= 2 and category != "electric" and _rpm_smooth > float(lr[2]) * 0.8:
		_pop_cd = pop_cooldown_s
		var s := load("res://assets/audio/engines/_shared/decel_pops_%d.ogg" % (randi() % 3 + 1)) as AudioStream
		if s != null:
			_pops.stream = s
			_pops.volume_db = base_volume_db - 6.0 + 2.0 * (engine_level - 2)
			_pops.play()
	_was_on_throttle = on

func _weights(r: float, lr: Array) -> PackedFloat32Array:
	var w := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	if r <= lr[0]:
		w[0] = 1.0
		return w
	if r >= lr[3]:
		w[3] = 1.0
		return w
	for i in 3:
		if r >= lr[i] and r <= lr[i + 1]:
			var t: float = (r - float(lr[i])) / (float(lr[i + 1]) - float(lr[i]))
			w[i] = cos(t * PI * 0.5)       # equal-power crossfade
			w[i + 1] = sin(t * PI * 0.5)
			break
	return w
