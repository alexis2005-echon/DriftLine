extends Node
## Autoload "AudioManager" (SYS-05): buses (Master, Music, SFX, UI), pooled one-shots, looped and crossfaded music,
## layered engine sound (EngineAudio, virtual gears from speed) and tyre screech (volume from slip angle).
## Every sound is a FILE looked up by name in assets/audio (ogg, mp3, then wav): drop final audio in under the same name.

const DIR := "res://assets/audio/"
const LOOPS := ["skid_loop", "turbo_loop", "nitro_loop", "wind_loop", "music_menu", "music_race", "music_garage", "music_shop", "music_quests"]
const POOL := 8

var _cache := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_i := 0
var _music: AudioStreamPlayer      # the track fading in or playing
var _music_old: AudioStreamPlayer  # the track fading out
var _music_mode := ""             # "menu", "race", "pursuit" or "results"
var _music_counts := {}           # mode -> tracks started, so each list alternates
var _fade: Tween
var _engine: EngineAudio      # player car only
var _skid: AudioStreamPlayer
var _turbo: AudioStreamPlayer      # the player's car only: whistle that follows the spool
var _nitro: AudioStreamPlayer      # hiss while a shot burns
var _wind: AudioStreamPlayer       # grows with speed
var _upshifts := 0
var _empties := 0
var _race_paused := false
var _engine_owner := 0        # instance id of the race the loops belong to


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "SFX", "UI"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_music = _music_player()
	_music_old = _music_player()
	_engine = EngineAudio.new()
	var e: Dictionary = Config.feedback.audio.engine
	_engine.base_volume_db = float(e.layers_db)
	_engine.pop_cooldown_s = float(e.pop_cooldown_s)
	add_child(_engine)
	_skid = AudioStreamPlayer.new()
	_skid.bus = "SFX"
	add_child(_skid)
	_turbo = AudioStreamPlayer.new()
	_turbo.bus = "SFX"
	add_child(_turbo)
	_nitro = AudioStreamPlayer.new()
	_nitro.bus = "SFX"
	add_child(_nitro)
	_wind = AudioStreamPlayer.new()
	_wind.bus = "SFX"
	add_child(_wind)
	Prefs.changed.connect(func(k: String) -> void:
		if k in ["music_vol", "sfx_vol"]:
			apply_volumes())
	apply_volumes()
	get_tree().node_added.connect(_on_node_added)
	preload_effects()


## AUD-01: every effect is read now, so the first crash or horn of a session does not wait for storage.
## Music stays lazy: it is large and starts between screens.
func preload_effects() -> void:
	for file: String in ResourceLoader.list_directory(DIR):
		if file.get_extension() in ["wav", "ogg", "mp3"] and not file.begins_with("music_"):
			load_sound(file.get_basename())


func _music_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	add_child(p)
	return p


func apply_volumes() -> void:
	_set_bus("Music", float(Prefs.get_s("music_vol")))
	_set_bus("SFX", float(Prefs.get_s("sfx_vol")))
	_set_bus("UI", float(Prefs.get_s("sfx_vol")))


func _set_bus(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(i, linear <= 0.001)


## Replaceable by file name: assets/audio/<name>.ogg, .mp3 or .wav (generated placeholder).
func load_sound(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	var s: AudioStream = null
	for ext in [".ogg", ".mp3", ".wav"]:
		if ResourceLoader.exists(DIR + sound + ext):
			s = load(DIR + sound + ext)
			break
	if s != null and (sound in LOOPS or sound.begins_with("music/")):
		if s is AudioStreamWAV:
			var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV   # never touch the shared imported resource
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)   # right for compressed imports too
			s = w
		elif s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
			(s as AudioStreamOggVorbis).loop_offset = float(Config.feedback.audio.music_loop_from_s.get(sound, 0.0))   # the intro plays once
		elif s is AudioStreamMP3:
			(s as AudioStreamMP3).loop = true
	_cache[sound] = s
	return s


func sfx(sound: String, pitch: float = 1.0, bus: String = "SFX") -> void:
	var s := load_sound(sound)
	if s == null:
		return
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % POOL
	p.stream = s
	p.bus = bus
	p.pitch_scale = pitch
	p.volume_db = float(Config.feedback.audio.level_db.get(sound, 0.0))
	p.play()


func ui(sound: String) -> void:
	sfx(sound, 1.0, "UI")


## Every non-race screen: the menu songs. Moving between screens keeps the song going.
func music_for(_screen: String) -> void:
	_play_music("menu")


## Called at the start of every race (and retry): the next race song, or the pursuit song in Police Pursuit.
func race_music(pursuit: bool = false) -> void:
	_play_music("pursuit" if pursuit else "race")


## GDM-28: a film with a song of its own stops the game's music where it is, and lets it go on afterwards.
func hold_music(on: bool) -> void:
	_music.stream_paused = on
	_music_old.stream_paused = on


## The Results screen, until the player leaves it or retries.
func results_music() -> void:
	_play_music("results")


## Track lists are data/feedback.json -> audio.music_tracks. Switching crossfades over music_fade_s.
func _play_music(mode: String) -> void:
	var a: Dictionary = Config.feedback.audio
	var track_name := AudioMap.next_track(mode, _music_mode, _music_counts, a)
	_music_mode = mode
	var s: AudioStream = load_sound(track_name) if track_name != "" else null
	if s == null:
		return
	if _fade:
		_fade.kill()
	var old := _music
	_music = _music_old
	_music_old = old
	var fade := float(a.get("music_fade_s", 1.2))
	_music.stream = s
	_music.volume_db = -40.0
	_music.play()
	_fade = create_tween().set_parallel(true)
	_fade.set_ignore_time_scale(true)
	_fade.tween_property(_music, "volume_db", float(a.music_db), fade)
	if _music_old.playing:
		_fade.tween_property(_music_old, "volume_db", -60.0, fade)
		_fade.chain().tween_callback(_music_old.stop)


# --- race loops ------------------------------------------------------------------------

## The engine folder comes from the car's category, the level from its installed "engine" part.
## `owner` is the race that starts it: a race that is freed later cannot silence the next one.
func engine_start(car_id: int, owner: Object = null) -> void:
	_engine_owner = owner.get_instance_id() if owner != null else 0
	var c := Config.car(car_id)
	_race_paused = false
	_engine.set_engine(AudioMap.engine_folder(c.category, c.key),
		AudioMap.engine_level(GameState.profile.installed.get(str(car_id), {}), c.special))
	_engine.rpm = float(EngineAudio.LAYER_RPM[_engine.category][0])
	_engine.start()
	var s := load_sound("skid_loop")
	if s:
		_skid.stream = s
		_skid.volume_db = -80.0
		_skid.play()
	_upshifts = 0
	_empties = 0
	for pair: Array in [[_turbo, "turbo_loop"], [_nitro, "nitro_loop"], [_wind, "wind_loop"]]:
		var p: AudioStreamPlayer = pair[0]
		p.stream = load_sound(str(pair[1]))
		p.volume_db = -80.0
		if p.stream != null:
			p.play()


## With an `owner`, only stops the loops that owner started; without one, always.
func engine_stop(owner: Object = null) -> void:
	if owner != null and owner.get_instance_id() != _engine_owner:
		return
	_engine.stop()
	_skid.stop()
	_turbo.stop()
	_nitro.stop()
	_wind.stop()


func is_race_paused() -> bool:
	return _race_paused


func set_race_paused(paused: bool) -> void:
	_race_paused = paused
	_engine.set_paused(paused)
	if paused:
		_skid.volume_db = -80.0
		_turbo.volume_db = -80.0
		_nitro.volume_db = -80.0
		_wind.volume_db = -80.0


## Called every physics tick by the race director with the player's car.
func drive_update(car: CarController) -> void:
	if _race_paused or not _engine.running:
		return
	var m := car.model
	var a: Dictionary = Config.feedback.audio
	_engine.rpm = AudioMap.engine_rpm(m.gearbox.revs, _engine.category)
	_engine.throttle = 0.15 if car.sim.braking else 1.0
	_drive_sounds(car, a.drive)
	var sense: Dictionary = Config.feedback.speed_sense
	var wind := Juice.speed_amount(m.speed() * 3.6, float(sense.wind_from_kmh), float(sense.wind_full_kmh))
	_wind.volume_db = lerpf(float(sense.wind_min_db), float(sense.wind_max_db), wind) if wind > 0.0 else -80.0
	_skid.volume_db = AudioMap.skid_volume_db(m.slip_deg(), a) if m.speed() > 3.0 else -80.0
	_skid.pitch_scale = AudioMap.skid_pitch(m.slip_deg(), a) * float(RoadTypes.info(car.sim.road_type).skid_pitch)


## Shift clunk and blow-off at an upshift (never on an electric car: it has one gear), the turbo whistle, the nitrous
## hiss and the click of an empty tank.
func _drive_sounds(car: CarController, d: Dictionary) -> void:
	var box := car.model.gearbox
	if box.upshifts > _upshifts:
		sfx(str(d.shift[box.tier]))
		if box.push > 0.0:
			sfx("blowoff")
	_upshifts = box.upshifts
	var whistle := box.push > 0.0 and box.spool > 0.02
	_turbo.volume_db = lerpf(float(d.turbo_min_db), float(d.turbo_max_db), box.spool) if whistle else -80.0
	_turbo.pitch_scale = lerpf(float(d.turbo_pitch[0]), float(d.turbo_pitch[1]), box.revs)
	_nitro.volume_db = float(d.nitro_db) if car.sim.nitrous.is_active() else -80.0
	if car.sim.nitrous.empties > _empties:
		sfx("nitro_empty")
	_empties = car.sim.nitrous.empties


# --- every button clicks (no per-screen wiring) ------------------------------------------

func _on_node_added(n: Node) -> void:
	if n is BaseButton and not (n as BaseButton).pressed.is_connected(_on_button):
		(n as BaseButton).pressed.connect(_on_button.bind(n))


func _on_button(b: BaseButton) -> void:
	var primary := b is Button and (b as Button).theme_type_variation == &"PrimaryButton"
	var fb := UiFeedback.for_button((b as Button).text if b is Button else "", primary)   # UI-07: every press gets a sound and a haptic
	ui(fb.sound)
	Haptics.pulse(fb.haptic)
