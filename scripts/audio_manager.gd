extends Node
## Autoload "AudioManager" (SYS-05): buses (Master, Music, SFX, UI, Radio), pooled one-shots, looped and crossfaded music,
## layered engine sound (EngineAudio, virtual gears from speed), tyre screech, surface loops, rain ambience, turbo stututu,
## pass-by whooshes and police radio ducking.
## Every sound is a FILE looked up by name in assets/audio (ogg, mp3, then wav): drop final audio in under the same name.

const DIR := "res://assets/audio/"
const LOOPS := [
	"skid_loop", "turbo_loop", "nitro_loop", "wind_loop",
	"siren_loop", "siren_yelp_loop", "rain_loop",
	"surface_wet_loop", "surface_gravel_loop", "surface_dirt_loop", "surface_grass_loop",
	"traffic_car_loop", "traffic_truck_loop",
	"music_menu", "music_race", "music_garage", "music_shop", "music_quests",
]
const POOL := 10
const STUTUTU_LEVELS := ["stock", "budget", "sport", "pro", "drift_wizard"]

var _cache := {}
var _rival_cache := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_i := 0
var _music: AudioStreamPlayer      # the track fading in or playing
var _music_old: AudioStreamPlayer  # the track fading out
var _music_mode := ""              # "menu", "race", "pursuit" or "results"
var _music_counts := {}            # mode -> tracks started, so each list alternates
var _music_duck_db := 0.0          # offset applied by police radio ducking
var _music_target_db := -4.5
var _fade: Tween
var _duck_tween: Tween
var _sfx_duck_db := 0.0             # the replay commentator turns engines and tyres down
var _sfx_duck_tween: Tween
var _engine: EngineAudio           # player car only
var _skid: AudioStreamPlayer
var _turbo: AudioStreamPlayer      # the player's car only: whistle that follows the spool
var _nitro: AudioStreamPlayer      # hiss while a shot burns
var _wind: AudioStreamPlayer       # grows with speed
var _surface: AudioStreamPlayer    # wet / gravel / dirt / grass tyre-road bed
var _surface_kind := ""
var _rain: AudioStreamPlayer       # rain ambience loop
var _rain_target_db := -80.0
var _upshifts := 0
var _empties := 0
var _race_paused := false
var _engine_owner := 0             # instance id of the race the loops belong to


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "SFX", "UI", "Radio"]:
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
	_surface = AudioStreamPlayer.new()
	_surface.bus = "SFX"
	add_child(_surface)
	_rain = AudioStreamPlayer.new()
	_rain.bus = "SFX"
	add_child(_rain)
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
	_apply_sfx_duck_db(_sfx_duck_db)
	_set_bus("UI", float(Prefs.get_s("sfx_vol")))
	_set_bus("Radio", float(Prefs.get_s("sfx_vol")))


func _set_bus(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(i, linear <= 0.001)


## Replaceable by file name: assets/audio/<name>.ogg, .mp3 or .wav.
func load_sound(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]
	var s: AudioStream = null
	for ext in [".ogg", ".mp3", ".wav"]:
		if ResourceLoader.exists(DIR + sound + ext):
			s = load(DIR + sound + ext)
			break
	if s != null and (sound in LOOPS or sound.begins_with("music/")):
		s = _enable_loop(s, sound)
	_cache[sound] = s
	return s


## Loads a lightweight looping rival engine sound from assets/audio/engines/rival/.
func load_rival_engine(profile: String) -> AudioStream:
	var profiles: Dictionary = Config.engine_sounds.get("profiles", {})
	var key := profile
	if not profiles.is_empty() and not profiles.has(key):
		EngineAudio._warn_once("rival_prof:" + key, "AudioManager: unknown rival engine profile '%s', falling back to %s" % [key, EngineAudio.FALLBACK_PROFILE])
		key = EngineAudio.FALLBACK_PROFILE
	if _rival_cache.has(key):
		return _rival_cache[key]
	var path := DIR + "engines/rival/rival_%s_loop.ogg" % key
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s == null:
		var fb := EngineAudio.FALLBACK_ELECTRIC if EngineAudio.is_profile_electric(key) else EngineAudio.FALLBACK_PROFILE
		EngineAudio._warn_once("rival_file:" + path, "AudioManager: missing %s, falling back to %s" % [path, fb])
		var fb_path := DIR + "engines/rival/rival_%s_loop.ogg" % fb
		s = load(fb_path) if ResourceLoader.exists(fb_path) else null
	if s != null:
		s = _enable_loop(s, "rival_%s_loop" % key)
	_rival_cache[key] = s
	return s


## A WAV is copied before it loops (the loaded one is shared), so the stream to use is returned.
func _enable_loop(s: AudioStream, sound: String) -> AudioStream:
	if s is AudioStreamWAV:
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		s = w
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
		(s as AudioStreamOggVorbis).loop_offset = float(Config.feedback.audio.music_loop_from_s.get(sound, 0.0))
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	return s


func sfx(sound: String, pitch: float = 1.0, bus: String = "SFX", vol_offset_db: float = 0.0) -> void:
	var s := load_sound(sound)
	if s == null:
		return
	var p := _pool[_pool_i]
	_pool_i = (_pool_i + 1) % POOL
	p.stream = s
	p.bus = bus
	p.pitch_scale = pitch
	p.volume_db = float(Config.feedback.audio.level_db.get(sound, 0.0)) + vol_offset_db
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


## Smoothly ducks the music bus player without touching engines or tyres (used by police radio).
func duck_music(db_offset: float, duration_s: float) -> void:
	if _duck_tween:
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.set_ignore_time_scale(true)
	_duck_tween.tween_method(_apply_duck_db, _music_duck_db, db_offset, maxf(duration_s, 0.01))


func _apply_duck_db(db_offset: float) -> void:
	_music_duck_db = db_offset
	if _music != null and (_fade == null or not _fade.is_running()):
		_music.volume_db = _music_target_db + _music_duck_db


## Turns the SFX bus (engines, tyres, effects) down by db_offset; 0 gives it back.
func duck_sfx(db_offset: float, duration_s: float) -> void:
	if _sfx_duck_tween:
		_sfx_duck_tween.kill()
	_sfx_duck_tween = create_tween()
	_sfx_duck_tween.set_ignore_time_scale(true)
	_sfx_duck_tween.tween_method(_apply_sfx_duck_db, _sfx_duck_db, db_offset, maxf(duration_s, 0.01))


func _apply_sfx_duck_db(db_offset: float) -> void:
	_sfx_duck_db = db_offset
	var i := AudioServer.get_bus_index("SFX")
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(float(Prefs.get_s("sfx_vol")), 0.0001)) + db_offset)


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
	_music_target_db = float(a.music_db)
	_music.stream = s
	_music.volume_db = -40.0
	_music.play()
	_fade = create_tween().set_parallel(true)
	_fade.set_ignore_time_scale(true)
	_fade.tween_property(_music, "volume_db", _music_target_db + _music_duck_db, fade)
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
	_engine.set_engine(AudioMap.engine_profile(car_id),
		AudioMap.engine_level(GameState.profile.installed.get(str(car_id), {}), c.special),
		AudioMap.engine_tune(car_id))
	_engine.rpm = float(EngineAudio.layer_rpm_for(_engine.profile)[0])
	_engine.start()
	var s := load_sound("skid_loop")
	if s:
		_skid.stream = s
		_skid.volume_db = -80.0
		_skid.play()
	_upshifts = 0
	_empties = 0
	_surface_kind = ""
	_surface.stop()
	for pair: Array in [[_turbo, "turbo_loop"], [_nitro, "nitro_loop"], [_wind, "wind_loop"]]:
		var p: AudioStreamPlayer = pair[0]
		p.stream = load_sound(str(pair[1]))
		p.volume_db = -80.0
		if p.stream != null:
			p.play()


## Rain ambience bed for wet races (intensity 0..1; 0 stops it).
func set_rain(intensity: float) -> void:
	if intensity <= 0.01:
		_rain_target_db = -80.0
		_rain.stop()
		return
	var base_db := float(Config.feedback.audio.drive.get("rain_db", -13.0))
	_rain_target_db = lerpf(base_db - 10.0, base_db, clampf(intensity, 0.0, 1.0))
	var s := load_sound("rain_loop")
	if s != null:
		if _rain.stream != s:
			_rain.stream = s
		_rain.volume_db = -80.0 if _race_paused else _rain_target_db
		if not _rain.playing:
			_rain.play()


## With an `owner`, only stops the loops that owner started; without one, always.
func engine_stop(owner: Object = null) -> void:
	if owner != null and owner.get_instance_id() != _engine_owner:
		return
	set_slowmo(0.0)
	_engine.stop()
	_skid.stop()
	_turbo.stop()
	_nitro.stop()
	_wind.stop()
	_surface.stop()
	_surface_kind = ""
	_rain.stop()
	_rain_target_db = -80.0


func is_race_paused() -> bool:
	return _race_paused


var _slow := 0.0
var _slow_fx: AudioEffectLowPassFilter


## Speedbreaker: 0..1 eased. Muffles the SFX bus with a low-pass filter and swells the wind, so slow-motion sounds like
## time stretching. Cheap: one effect on the bus, enabled only while the amount is above 0.
func set_slowmo(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if is_equal_approx(amount, _slow):
		return
	var was := _slow
	_slow = amount
	var bus := AudioServer.get_bus_index("SFX")
	if bus < 0:
		return
	if _slow_fx == null:
		if amount <= 0.0:
			return
		_slow_fx = AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(bus, _slow_fx)
	var fx_i := _slow_fx_index(bus)
	if fx_i >= 0:
		AudioServer.set_bus_effect_enabled(bus, fx_i, amount > 0.001)
	_slow_fx.cutoff_hz = lerpf(20000.0, 2600.0, amount)
	if was <= 0.001 and amount > 0.001 and not _race_paused:
		sfx("passby_vehicle", 0.55)   # the whoosh as time slows


func _slow_fx_index(bus: int) -> int:
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) == _slow_fx:
			return i
	return -1


func set_race_paused(paused: bool) -> void:
	_race_paused = paused
	_engine.set_paused(paused)
	if paused:
		_skid.volume_db = -80.0
		_turbo.volume_db = -80.0
		_nitro.volume_db = -80.0
		_wind.volume_db = -80.0
		_surface.volume_db = -80.0
		_rain.volume_db = -80.0
	elif _rain.playing:
		_rain.volume_db = _rain_target_db


## Called every physics tick by the race director with the player's car.
func drive_update(car: CarController) -> void:
	if _race_paused or not _engine.running:
		return
	var m := car.model
	var a: Dictionary = Config.feedback.audio
	_engine.rpm = AudioMap.engine_rpm(m.gearbox.revs, _engine.profile)
	_engine.throttle = 0.15 if car.sim.braking else 1.0
	_drive_sounds(car, a.drive)
	var sense: Dictionary = Config.feedback.speed_sense
	var wind := Juice.speed_amount(m.speed() * 3.6, float(sense.wind_from_kmh), float(sense.wind_full_kmh))
	_wind.volume_db = (lerpf(float(sense.wind_min_db), float(sense.wind_max_db), wind) if wind > 0.0 else -80.0) + (5.0 * _slow if wind > 0.0 else 0.0)
	_skid.volume_db = AudioMap.skid_volume_db(m.slip_deg(), a) + float(a.skid.get("warn_db", 4.0)) * m.oversteer_warn if m.speed() > 3.0 else -80.0
	_skid.pitch_scale = AudioMap.skid_pitch(m.slip_deg(), a) * float(RoadTypes.info(car.sim.road_type).skid_pitch) * (1.0 - float(a.skid.get("scrub_pitch", 0.12)) * m.understeering)
	_update_surface(car, a.drive)


func _update_surface(car: CarController, d: Dictionary) -> void:
	var spd := car.model.speed()
	var want := ""
	if spd > 3.0 and not car.sim.air.airborne:
		var wet := float(car.sim.weather_cfg.get("wet", 0.0)) > 0.0
		var rtype := car.sim.road_type
		var half_w := car.sim.track.road_width * 0.5 if car.sim.track != null else 7.0
		if rtype == "gravel":
			want = "gravel"
		elif rtype == "dirt":
			want = "dirt"
		elif car.sim.road_lat > half_w + 3.0 and car.sim.surface_name != "dirt":
			want = "grass"
		elif wet:
			want = "wet"
	if want == "":
		_surface.volume_db = move_toward(_surface.volume_db, -80.0, 2.5)
		return
	if want != _surface_kind:
		_surface_kind = want
		var s := load_sound("surface_%s_loop" % want)
		if s != null:
			_surface.stream = s
			_surface.volume_db = -80.0
			_surface.play()
	if _surface.stream != null:
		var speed_frac := clampf((spd - 3.0) / 32.0, 0.0, 1.0)
		var max_db := float(d.get("surface_db", -12.0))
		_surface.volume_db = lerpf(max_db - 18.0, max_db, speed_frac)
		_surface.pitch_scale = lerpf(0.75, 1.25, speed_frac)


## Shift clunk, stututu turbo flutter (by upgrade level) + exhaust shift pop at an upshift (never on electric cars),
## turbo whistle, nitrous hiss and empty click.
func _drive_sounds(car: CarController, d: Dictionary) -> void:
	var box := car.model.gearbox
	if box.upshifts > _upshifts:
		sfx(str(d.shift[box.tier]))
		_engine.play_shift_pop()
		if box.push > 0.0:
			var lv_idx := clampi(_engine.engine_level, 0, STUTUTU_LEVELS.size() - 1)
			var stut_name := "blowoff_stututu_%s" % STUTUTU_LEVELS[lv_idx]
			if load_sound(stut_name) != null:
				sfx(stut_name)
			else:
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
