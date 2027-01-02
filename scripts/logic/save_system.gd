class_name SaveSystem
extends RefCounted
## SYS-01 local save: versioned JSON, atomic write, backup fallback, migration stub. SYS-09: since version 8 the data is one
## signed string, checked exactly as it was written.

const VERSION := 16


## Write path.tmp and read it back, keep the old file as path.bak (only if it reads), then move the temp file into place.
## A main file that does not read (a newer game's save, a damaged file) is kept as path.unreadable, never copied over the
## good backup and never overwritten. Returns false when the new save could not be written.
static func save(profile: Profile, path: String) -> bool:
	if profile.player_uid == "":
		profile.player_uid = SaveSeal.new_uid()
	var text := JSON.stringify(profile.to_dict())
	var written := JSON.stringify({"version": VERSION, "saved_at": Time.get_unix_time_from_system(), "data": text, "sig": SaveSeal.make(text, profile.player_uid)})
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: cannot write %s" % tmp)
		return false
	var stored := f.store_string(written)
	f.close()
	if not stored or FileAccess.get_file_as_string(tmp) != written:   # a full disk cuts the file short without an error
		push_error("SaveSystem: %s was not written whole" % tmp)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		return false
	var abs_main := ProjectSettings.globalize_path(path)
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	if FileAccess.file_exists(path):
		if _read(path).has("profile"):
			DirAccess.copy_absolute(abs_main, ProjectSettings.globalize_path(path + ".bak"))
		else:
			DirAccess.rename_absolute(abs_main, ProjectSettings.globalize_path(path + ".unreadable"))
	return DirAccess.rename_absolute(abs_tmp, abs_main) == OK


## Returns {"profile": Profile, "source": "main" | "backup" | "new"}.
static func load_profile(path: String, starter_id: int) -> Dictionary:
	var main := _read(path)
	if main.has("profile") and main.sealed:
		return {"profile": main.profile, "source": "main"}
	var bak := _read(path + ".bak")
	if bak.has("profile") and (bak.sealed or not main.has("profile")):
		(bak.profile as Profile).edited = (bak.profile as Profile).edited or not bak.sealed
		return {"profile": bak.profile, "source": "backup"}
	if main.has("profile"):   # somebody changed it and there is no good copy: keep everything, but remember
		(main.profile as Profile).edited = true
		return {"profile": main.profile, "source": "main"}
	return {"profile": Profile.new_game(starter_id), "source": "new"}


## {profile, sealed}, or {} for a file that is missing or broken. sealed: the signature fits, or the save is older than
## signatures.
static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var js := JSON.new()
	if js.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}   # corrupt: caller falls back to the backup
	var parsed: Variant = js.data
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed.get("version") is float or parsed.get("version") is int):
		return {}
	var data: Variant = parsed.get("data")
	var sealed := true
	if data is String:
		var body := JSON.new()
		if body.parse(data) != OK or typeof(body.data) != TYPE_DICTIONARY:
			return {}
		sealed = SaveSeal.valid(data, str(body.data.get("player_uid", "")), str(parsed.get("sig", "")))
		data = body.data
	elif int(parsed.version) >= 8:
		sealed = false   # the signature was taken out
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var version := int(parsed.version)
	if version > VERSION:
		return {}   # written by a newer game: do not guess
	var p := Profile.from_dict(migrate(data, version))
	return {"profile": clean(p), "sealed": sealed} if p != null else {}


## SYS-09: takes out what cannot be real: cars, parts and kits that do not exist. Never money or progress.
static func clean(p: Profile) -> Profile:
	p.owned.assign(p.owned.filter(func(id: int) -> bool: return Config.has_car(id) and not Config.car(id).special))
	if p.owned.is_empty():
		p.owned.append(int(Config.economy.get("starter_car_id", 1)))
	if not p.owned.has(p.active_car):
		p.active_car = p.owned[0]
	for id: String in p.installed.keys():
		if not p.installed[id] is Dictionary:
			p.installed.erase(id)
			continue
		var fitted: Dictionary = p.installed[id]
		for slot: String in fitted.keys():
			if not Config.parts.slot_info.has(slot) or not Config.parts.tier_info.has(str(fitted[slot])):
				fitted.erase(slot)
	p.part_tokens.assign(p.part_tokens.filter(func(t: Dictionary) -> bool: return Config.parts.slot_info.has(t.part) and Config.parts.tier_info.has(t.tier)))
	p.spare_tyres.assign(p.spare_tyres.filter(_real_tyres))
	for id: String in p.tyres.keys():
		var e: Dictionary = p.tyres[id]
		var on: Variant = e.sets[e.on]
		e.sets = (e.sets as Array).filter(_real_tyres)
		if (e.sets as Array).is_empty():
			p.tyres.erase(id)
		else:
			e.on = maxi((e.sets as Array).find(on), 0)
	p.owned_kits.assign(p.owned_kits.filter(func(k: String) -> bool: return Config.kits_by_id.has(k)))
	p.owned_underglows.assign(p.owned_underglows.filter(func(u: String) -> bool: return not Underglow.by_id(u).is_empty()))
	for id: String in p.paint.keys():
		if p.paint[id] is Dictionary and (p.paint[id] as Dictionary).has("underglow"):
			var ug := str((p.paint[id] as Dictionary).get("underglow", ""))
			if ug == "" or not p.owned_underglows.has(ug):
				(p.paint[id] as Dictionary).erase("underglow")
	return p


static func _real_tyres(s: Dictionary) -> bool:
	var cfg := Tyres.config()
	return (cfg.types as Array).has(s.type) and (cfg.qualities as Array).has(s.quality)


## Upgrades `data` one version at a time: add new `if from_version < N:` steps at the end, in ascending order.
static func migrate(data: Dictionary, from_version: int) -> Dictionary:
	var d := data
	if from_version < 1:
		pass   # pre-release saves: nothing to convert yet
	if from_version < 2:
		# v1 -> v2 (Phase 5): parts, roulette and kit fields. Profile.from_dict defaults them,
		# so the data only needs to exist; nothing is converted.
		for k in ["part_tokens", "installed", "kit_tokens", "pity", "spins", "xp_boost_races", "roulette_log"]:
			if not d.has(k):
				d[k] = [] if k in ["part_tokens", "roulette_log"] else ({} if k == "installed" else 0)
	if from_version < 3:
		# v2 -> v3 (Phase 6): kits. Profile.from_dict defaults them.
		if not d.has("owned_kits"):
			d["owned_kits"] = []
		if not d.has("equipped"):
			d["equipped"] = {}
	if from_version < 4:
		# v3 -> v4 (Phase 8): quests, unlocked vehicles, liveries. Profile.from_dict defaults them.
		for k in ["quests", "unlocked_vehicles", "liveries"]:
			if not d.has(k):
				d[k] = {} if k == "quests" else []
	if from_version < 5:
		# v4 -> v5 (Phase 9): tutorial flags and settings. Profile.from_dict defaults them.
		for k in ["tutorial_done", "tutorial_skipped", "first_run_measured"]:
			if not d.has(k):
				d[k] = false
	if from_version < 6:
		# v5 -> v6 (PCU-05): whole-car kits. Each old part kit becomes a kit token and every car is Stock again.
		# Needs the fields v2 and v3 add.
		d["kit_tokens"] = int(d.get("kit_tokens", 0)) + (d.get("owned_kits", []) as Array).size()
		d["owned_kits"] = []
		d["equipped"] = {}
	if from_version < 7:
		# v6 -> v7 (SYS-07): stats, licences, campaign, trophies and time trial. Only what the save can prove is filled in.
		var fw: Variant = d.get("first_wins")
		d["stats"] = Stats.backfill(fw if fw is Dictionary else {})
		var tiers: Dictionary = JsonData.load_file("res://data/cars.json").tiers
		d["licences"] = (tiers.order as Array).filter(func(t: String) -> bool: return Economy.tier_unlocked(int(d.get("level", 1)), t, tiers))
	if from_version < 9:
		_tires_to_tyres(d)
		_clear_times(d)
	if from_version < 10:
		d["grudges"] = {}   # v9 -> v10: rivals start to remember, tandem keeps best scores, the daily challenge
		d["tandem"] = {}
		d["daily"] = {}
	if from_version < 11:
		_six_slots(d)
		_clear_times(d)
	if from_version < 12:
		_badge_texts_to_decals(d)
	if from_version < 13:
		_clear_times(d)   # v12 -> v13: gutter runs make every lap faster
	if from_version < 14:
		_clear_times(d)   # v13 -> v14: new top speeds, gears and walls
	if from_version < 15:
		_clear_times(d)   # v14 -> v15: cars speed up at the rate the speedometer shows
	if from_version < 16:
		d["opened"] = Unlocks.owned_keys(d)   # v15 -> v16: the level and story gate keeps what was already had
		_split_liveries(d)                    # ... and a worn livery is no longer a colour
	return d


static func _split_liveries(d: Dictionary) -> void:
	var paint: Variant = d.get("paint")
	if not paint is Dictionary:
		return
	for id: Variant in paint:
		var look: Variant = paint[id]
		if look is Dictionary and str(look.get("color", "")).begins_with("livery:"):
			look["livery"] = str(look.color).substr(7)
			look["color"] = "stock"


## v11 -> v12: decals. A badge text on a car becomes the matching crew tag on its rear window (the bumper on a car
## without one). Paint colour, stripe and livery stay.
static func _badge_texts_to_decals(d: Dictionary) -> void:
	var paint: Variant = d.get("paint")
	if not paint is Dictionary:
		return
	var texts: Array = JsonData.load_file("res://data/paint.json").badge_tags
	var on_cars := {}
	for id: Variant in paint:
		var look: Variant = paint[id]
		if not look is Dictionary:
			continue
		var i := int(look.get("badge", 0))
		look.erase("badge")
		if i > 0 and i < texts.size():
			var zone := "rear_window" if CarDecals.zones(int(str(id))).has("rear_window") else "rear_bumper"
			on_cars[str(id)] = [DecalSet.entry(zone, str(texts[i]))]
	d["decals"] = on_cars


## v10 -> v11: the Drivetrain is a Transmission now, and every Turbo brings a Nitrous of the same quality, fitted when the
## Turbo was, so nobody loses nitro.
static func _six_slots(d: Dictionary) -> void:
	var inst: Variant = d.get("installed")
	if inst is Dictionary:
		for id: Variant in inst:
			var fitted: Variant = inst[id]
			if not fitted is Dictionary:
				continue
			if fitted.has("drivetrain"):
				fitted["transmission"] = fitted.drivetrain
				fitted.erase("drivetrain")
			if fitted.has("turbo"):
				fitted["nitrous"] = fitted.turbo
	var loose: Array = []
	for t: Variant in _array(d.get("part_tokens")):
		if t is Dictionary and str(t.get("part", "")) == "drivetrain":
			t["part"] = "transmission"
		loose.append(t)
		if t is Dictionary and str(t.get("part", "")) == "turbo":
			loose.append({"part": "nitrous", "tier": t.get("tier", "")})
	d["part_tokens"] = loose
	var ps: Variant = d.get("pink_slip")
	if ps is Dictionary:
		for o: Variant in _array(ps.get("options")):
			if o is Dictionary and str(o.get("slot", "")) == "drivetrain":
				o["slot"] = "transmission"


## v8 -> v9: the Tires part is gone. A fitted one becomes a new Sport tyre set of the same quality on that car (the
## Street set it came with stays beside it), a loose one a spare set.
static func _tires_to_tyres(d: Dictionary) -> void:
	var tyres := {}
	var inst: Variant = d.get("installed")
	if inst is Dictionary:
		for id: Variant in inst:
			var fitted: Variant = inst[id]
			if fitted is Dictionary and fitted.has("tires"):
				tyres[str(id)] = {"on": 1, "sets": [Tyres.default_set(), {"type": "sport", "quality": str(fitted.tires), "wear": 0.0}]}
				fitted.erase("tires")
	var spare: Array = []
	var loose: Array = []
	for t: Variant in _array(d.get("part_tokens")):
		if t is Dictionary and str(t.get("part", "")) == "tires":
			spare.append({"type": "sport", "quality": str(t.get("tier", "")), "wear": 0.0})
		else:
			loose.append(t)
	var ps: Variant = d.get("pink_slip")
	if ps is Dictionary:
		for o: Variant in _array(ps.get("options")):
			if o is Dictionary and str(o.get("slot", "")) == "tires":
				o["slot"] = "brakes"   # a slip still face down
	d["tyres"] = tyres
	d["spare_tyres"] = spare
	d["part_tokens"] = loose


## v8 -> v9: the driving changed, so the player's own best times go. Medals stay. GameState takes the ghosts with them.
static func _clear_times(d: Dictionary) -> void:
	var boards: Variant = d.get("tt")
	if not boards is Dictionary:
		return
	for b: Variant in boards:
		var entry: Variant = boards[b]
		if entry is Dictionary and entry.has("time"):
			boards[b] = {"time": 0.0, "hash": "", "medal": int(entry.get("medal", 0))}
			d["notice"] = "tt_cleared"


static func _array(v: Variant) -> Array:
	return v if v is Array else []
