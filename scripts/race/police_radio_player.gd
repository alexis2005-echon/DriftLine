class_name PoliceRadioPlayer
extends Node
## Plays fictional police radio chatter during active chases (hunt, chase, or chased race).
## One AudioStreamPlayer on the "Radio" bus under Master; follows sfx_vol.
## Preloads only the clips needed for the active mode during race setup.

const DIR := "res://assets/audio/police_radio/"

var logic := PoliceRadio.new()
var _player: AudioStreamPlayer
var _streams := {}               # filename -> AudioStream
var _d: RaceDirector
var _clock := 0.0
var _ducking := false
var _fade_tween: Tween
var _end_playing := false
var _time_low_sent := false
var _weak_sent := {}             # suspect index -> bool
var _prev_down := 0
var _prev_seen := true
var _prev_air := false
var _started := false
var _log := false


func setup(d: RaceDirector, mode: String, seed_value: int) -> void:
	_d = d
	_log = d.bot_enabled
	logic.setup(mode, PoliceRadio.load_config(), seed_value)
	_player = AudioStreamPlayer.new()
	_player.bus = "Radio"
	add_child(_player)
	_player.finished.connect(_on_finished)
	_preload_mode_clips(mode)
	_connect_signals()
	process_mode = Node.PROCESS_MODE_ALWAYS


func _preload_mode_clips(mode: String) -> void:
	_streams.clear()
	var events: Dictionary = logic.cfg.get("events", {})
	for ev: String in logic.events_for_mode(mode):
		for clip: Dictionary in events.get(ev, []):
			var fn := str(clip.get("file", ""))
			if fn == "" or _streams.has(fn):
				continue
			var path := DIR + fn
			if ResourceLoader.exists(path):
				_streams[fn] = load(path)


func _connect_signals() -> void:
	if _d.police != null:
		_d.police.heat_changed.connect(_on_heat_changed)
		_d.police.cut.connect(_on_chased_cut)
		_d.police.hazard_laid.connect(_on_chased_hazard_laid)
		_d.police.hazard_dodged.connect(_on_chased_hazard_dodged)
		_d.police.air_called.connect(func() -> void: say("c_air"))
		_d.police.player_contact.connect(func() -> void: say("c_contact"))
		_d.police.player_lost.connect(func() -> void: say("c_lost"))
	if _d.tools != null:
		_d.tools.tool_called.connect(_on_tool_called)
		_d.tools.tool_hit.connect(_on_tool_hit)
		_d.tools.tool_dodged.connect(_on_tool_dodged)
		_d.tools.suspect_slammed.connect(_on_suspect_slammed)


func say(ev: String, area_followup: String = "") -> void:
	if not bool(Prefs.get_s("police_radio")):
		return
	logic.request(ev, _clock, area_followup)


func say_end(ev: String) -> void:
	if not bool(Prefs.get_s("police_radio")):
		return
	_end_playing = true
	logic.request(ev, _clock)
	# Immediately dispatch end line so it starts right as the chase finishes
	var cmd := logic.tick(_clock, _player.playing, false, false)
	if not cmd.is_empty():
		_handle_cmd(cmd)


func _on_heat_changed(h: int) -> void:
	if h >= 1 and h <= 3:
		say("c_heat%d" % h)


func _on_chased_cut(i: int, what: String) -> void:
	if i == 0 and what == "flat":
		say("c_player_hit")


func _on_chased_hazard_laid(kind: String) -> void:
	say("c_spikes" if kind == RoadHazard.SPIKES else "c_block")


func _on_chased_hazard_dodged(_kind: String) -> void:
	say("c_dodged")


func _on_tool_called(kind: String) -> void:
	if kind == "spikes":
		say("p_spikes_called")
	elif kind == "block":
		say("p_block_called")
	elif kind == "chopper":
		say("p_air")


func _on_tool_hit(i: int, kind: String) -> void:
	say("p_spikes_hit" if kind == RoadHazard.SPIKES else "p_block_hit")
	var h := _d.rivals[i].sim.health
	if h != null and h.health / maxf(_d.rivals[i].health_max, 1.0) <= 0.35 and not _weak_sent.has(i):
		_weak_sent[i] = true
		say("p_suspect_weak")


func _on_tool_dodged(_kind: String) -> void:
	say("p_dodged")


func _on_suspect_slammed(i: int, hp_frac: float) -> void:
	if hp_frac > 0.0 and hp_frac <= 0.35 and not _weak_sent.has(i):
		_weak_sent[i] = true
		say("p_suspect_weak")
	else:
		say("p_slam")


func _process(dt: float) -> void:
	if _d == null or _player == null:
		return
	var paused := get_tree().paused or AudioManager.is_race_paused()
	if paused:
		_player.stream_paused = true
		_set_duck(false)
		return
	_player.stream_paused = false
	_clock += dt

	if not bool(Prefs.get_s("police_radio")):
		if _player.playing:
			_player.stop()
			_set_duck(false)
		return

	# Never play during countdown, loading, replays, photo mode, or results (except finishing the end line!)
	var in_race := _d.state == RaceDirector.State.RACING and _d._replay == null and not _d._picture
	if in_race:
		_poll_race_events()
	var allow_filler := in_race and (logic.mode != "chased" or (_d.police != null and _d.police.heat > 0))
	var blocked := (not in_race and not _end_playing) or (_d.hud != null and _d.hud.is_story_radio_showing())
	var cmd := logic.tick(_clock, _player.playing, blocked, allow_filler)
	if not cmd.is_empty():
		_handle_cmd(cmd)


func _poll_race_events() -> void:
	if not _started and _d.race_time >= 0.4:
		_started = true
		if logic.mode in ["hunt", "chase"]:
			say("p_start")
	if logic.mode == "hunt":
		if not _time_low_sent and _d.time_left > 0.0 and _d.time_left <= 30.0:
			_time_low_sent = true
			say("p_time_low")
		var lost_now := _d.away > 0.25 and not (_d.tools != null and _d.tools.seen())
		var seen_now := not lost_now
		if seen_now != _prev_seen:
			_prev_seen = seen_now
			if lost_now:
				var rad := float(logic.cfg.get("settings", {}).get("area_radius_px", 260.0))
				var area_ev := PoliceRadio.area_event_for(_d.track.map_id, _d.last_seen, _d.track.map_def, logic.cfg.get("events", {}), rad)
				say("p_lost", area_ev)
			else:
				say("p_found")
		var air_now := _d.tools != null and _d.tools.seen()
		if air_now and not _prev_air:
			say("p_air")
		_prev_air = air_now
	elif logic.mode == "chase":
		var down := _d._down_count()
		if down > _prev_down and down < _d.rivals.size():
			_prev_down = down
			say("p_one_down")


func _handle_cmd(cmd: Dictionary) -> void:
	var s: Dictionary = logic.cfg.get("settings", {})
	if cmd.action == "fade_filler":
		var fade_s := float(s.get("filler_fade_out_s", 0.1))
		if _fade_tween:
			_fade_tween.kill()
		_fade_tween = create_tween()
		_fade_tween.set_ignore_time_scale(true)
		_fade_tween.tween_property(_player, "volume_db", -60.0, fade_s)
		_fade_tween.tween_callback(func() -> void:
			_player.stop()
			_player.volume_db = 0.0
			_set_duck(false))
		return

	if cmd.action == "play":
		var clip: Dictionary = cmd.clip
		var fn := str(clip.get("file", ""))
		var stream: AudioStream = _streams.get(fn)
		if stream == null:
			return
		if _fade_tween:
			_fade_tween.kill()
		_player.volume_db = -1.7   # trims ~-16.3 LUFS clips right around -18 LUFS target
		_player.stream = stream
		_player.play()
		_set_duck(true)
		if _log:
			print("RADIO %.1f [%s] %s: %s" % [_d.race_time, cmd.event, clip.get("speaker", ""), clip.get("text", "")])
		if bool(Prefs.get_s("police_radio_text")) and _d.hud != null:
			var sp_key := str(clip.get("speaker", "DISPATCH"))
			var sp_cfg: Dictionary = logic.cfg.get("speakers", {}).get(sp_key, {})
			_d.hud.police_radio_line(str(sp_cfg.get("label", sp_key)), str(clip.get("text", "")), float(clip.get("duration", 2.0)) + 0.4)


func _on_finished() -> void:
	logic.on_finished(_clock)
	_set_duck(false)
	if _end_playing:
		_end_playing = false


func _set_duck(on: bool) -> void:
	if _ducking == on:
		return
	_ducking = on
	var s: Dictionary = logic.cfg.get("settings", {})
	if on:
		AudioManager.duck_music(float(s.get("music_duck_db", -5.0)), float(s.get("music_duck_down_s", 0.15)))
	else:
		AudioManager.duck_music(0.0, float(s.get("music_duck_up_s", 0.4)))


func stop() -> void:
	if _player != null and not _end_playing:
		_player.stop()
	if not _end_playing:
		_set_duck(false)


func _exit_tree() -> void:
	_set_duck(false)
