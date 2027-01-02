extends Node
## Autoload "GameState": the player's Profile + autosave after every reward / purchase (SYS-01).

signal changed
signal loaded
signal save_failed   # the phone could not store the save (full storage)
signal trophies_earned(result: Dictionary)   # GDM-17: what Trophies.grant() returned

const SAVE_PATH := "user://save.json"

var profile: Profile
var save_path := SAVE_PATH
var load_source := "new"
var daily_msg := ""
var trophy_news: Array[Dictionary] = []   # granted and not shown yet; the menus empty it (GDM-17)


func _ready() -> void:
	load_or_new()


func load_or_new() -> void:
	var r := SaveSystem.load_profile(save_path, int(Config.economy.get("starter_car_id", 1)))
	profile = r.profile
	load_source = r.source
	if load_source != "main":
		print("GameState: save source = %s" % load_source)
	if profile.notice == "tt_cleared" and save_path == SAVE_PATH:
		_delete_ghosts()
	_unlock_all()
	loaded.emit()
	var me := Economy.claim_daily(profile, daily_day(), Config.economy)
	if me.claimed:
		daily_msg = "Daily reward (day %d): +%d DD%s" % [me.streak, me.dd, (" +%d Gold" % me.gold) if me.gold > 0 else ""]
		save()
	if not _grant_trophies().ids.is_empty():   # an older save is paid for what it already earned
		save()


static func daily_day() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)


## The player's own ghosts belong to the old driving (Big Rework page 6).
func _delete_ghosts() -> void:
	var dir := DirAccess.open(GhostCodec.DIR)
	if dir == null:
		return
	for f: String in dir.get_files():
		if f.ends_with(".dlg"):
			dir.remove(f)


## The "DriftLine Unlocked" test build fills the profile at every start.
func _unlock_all() -> void:
	if UnlockAll.on():
		UnlockAll.apply(profile)
		SaveSystem.save(profile, save_path)


func save() -> void:
	if not SaveSystem.save(profile, save_path):
		save_failed.emit()
	changed.emit()


func active_car() -> CarStats:
	return Config.car(profile.active_car)


func buy(car_id: int, cur: String) -> Dictionary:
	var r := Economy.buy(profile, Config.car(car_id), cur, Config.economy)
	if r.ok:
		_save_checked()
		Telemetry.event("purchase", {"kind": "car", "id": car_id, "cur": cur})
	return r


func set_active(car_id: int) -> bool:
	if not Economy.set_active(profile, car_id):
		return false
	save()
	return true


## Applies a finished race to the profile. See Economy.race_award. save_now false: record_result() saves it all together.
func award_race(ev: Dictionary, save_now: bool = true) -> Dictionary:
	_mark_unlocks()
	ev["style_mult"] = style_multiplier(profile.active_car)
	var r := Economy.race_award(profile, ev, Config.economy)
	if save_now:
		save()
	return r


var _unlock_before := {}   # Unlocks.snapshot() from before the race's first payout
var _unlock_owner: Profile   # the profile it was taken from


func _mark_unlocks() -> void:
	if _unlock_before.is_empty() or _unlock_owner != profile:
		_unlock_before = Unlocks.snapshot(profile)
		_unlock_owner = profile


## The "New: ..." lines of what the race just opened, once.
func take_unlock_news() -> Array[String]:
	var out: Array[String] = []
	if not _unlock_before.is_empty() and _unlock_owner == profile:
		out = Unlocks.news(_unlock_before, profile)
	_unlock_before = {}
	return out


## SYS-07: every finished event of the player calls this once, after its own payout; bot runs never. Stats, then the story,
## then trophies, then one save. The result is marked, so a second call with the same one counts nothing.
## Returns {story: Campaign.finish() or {}, trophies: Trophies.grant()}.
func record_result(r: Dictionary) -> Dictionary:
	if r.get("recorded", false):
		return {"story": {}, "trophies": {}}
	r["recorded"] = true
	_mark_unlocks()
	Stats.apply(profile.stats, r)
	var story := {}
	var ev := Campaign.event(str(r.get("event_id", "")))
	if not ev.is_empty():
		story = Campaign.finish(profile, ev, r, Config.economy, Config.tiers)
		if story.king:
			_king_prizes(ev, story)
	var t := _grant_trophies()
	save()
	return {"story": story, "trophies": t}


## GDM-22 rule 8: the story win over a King also clears his quest, so its Gold, livery and pink slip are given once.
func _king_prizes(ev: Dictionary, story: Dictionary) -> void:
	var q := Quests.by_id(Config.quests, "q_king_%s" % Campaign.chapter(ev.id).tier)
	if Quests.clears(profile, q.id) <= 0:
		var got := Quests.complete(profile, q, true, "", Config.quests, Config.kits, _rng())
		story.gold += int(got.gold)
		story.items.append_array(got.items)
	_deal_pink_slip(q, story)


## GDM-17. The caller saves. Emits only when something is new.
func _grant_trophies() -> Dictionary:
	var t := Trophies.grant(profile, int(Time.get_unix_time_from_system()), Config.economy, Config.tiers)
	if not t.ids.is_empty():
		trophy_news.append(t)
		trophies_earned.emit(t)
	return t


## After a purchase or a fitted part: trophies can only come from what just changed.
func _save_checked() -> void:
	_grant_trophies()
	save()


## GDM-18: one valid lap on a board, paid and saved at once. Returns Boards.submit() plus dd and xp.
func submit_trial(board: String, time_s: float, car_id: int, splits: Array) -> Dictionary:
	var c := Boards.config()
	var tier := board.get_slice("|", 1)
	var out := Boards.submit(profile, board, time_s, car_id, splits)
	out["dd"] = 0
	for m: String in out.first_medals:
		out.dd += roundi(float(Config.economy.purse_dd[tier]) * float(c.purse.get(m, 0.0)))
	out["xp"] = roundi(float(Config.economy.xp.tier_base[tier]) * float(c.pb_xp if out.pb else c.again_xp))
	profile.wallet.grant(out.dd, 0, "time trial %s" % board)
	Economy.add_xp(profile, out.xp, Config.economy)
	save()
	return out


func submit_weekly(w: Dictionary, value: float) -> Dictionary:
	var out := Boards.submit_weekly(profile, w, value)
	save()
	return out


## The story scene was shown or skipped.
func mark_scene(id: String) -> void:
	Story.mark(profile, id)
	save()


func reset_progress() -> void:
	profile = Profile.new_game(int(Config.economy.get("starter_car_id", 1)))
	_unlock_all()
	loaded.emit()
	save()


# --- Phase 5: parts, shop, roulette (PCU-01..04) ---------------------------------

## Roster car with this profile's installed parts applied.
func effective_car(car_id: int) -> CarStats:
	return PartsShop.effective_car(profile, Config.car(car_id), Config.parts)


func shop_buy(car_id: int, slot: String, tier: String, cur: String) -> Dictionary:
	var r := PartsShop.buy_and_install(profile, Config.car(car_id), slot, tier, cur, Config.parts)
	if r.ok:
		_save_checked()
		Telemetry.event("purchase", {"kind": "part", "slot": slot, "tier": tier, "cur": cur})
	return r


func buy_tyres(car_id: int, type: String, quality: String, cur: String) -> Dictionary:
	var r := Tyres.buy(profile, Config.car(car_id), type, quality, cur, Config.economy, Config.parts)
	if r.ok:
		_save_checked()
		Telemetry.event("purchase", {"kind": "tyres", "type": type, "quality": quality, "cur": cur})
	return r


func repair_car(car_id: int) -> Dictionary:
	var r := CarHealth.repair(profile, Config.car(car_id))
	if r.ok:
		_save_checked()
		Telemetry.event("purchase", {"kind": "repair", "car": car_id, "cur": "dd"})
	return r


func swap_tyres(car_id: int, index: int) -> bool:
	var ok := Tyres.swap(profile, car_id, index)
	if ok:
		save()
	return ok


func fit_spare_tyres(car_id: int, index: int) -> bool:
	var ok := Tyres.fit_spare(profile, car_id, index)
	if ok:
		save()
	return ok


func install_token(car_id: int, index: int) -> Dictionary:
	var r := PartsShop.install_token(profile, car_id, index, Config.parts)
	if r.ok:
		_save_checked()
	return r


func uninstall(car_id: int, slot: String) -> bool:
	var ok := PartsShop.uninstall(profile, car_id, slot)
	if ok:
		save()
	return ok


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = profile.roulette_seed + profile.spins * 7919 + profile.packages_opened * 104729   # seeded per spin and package: the audit log is reproducible
	return r


func spin() -> Dictionary:
	var r := Roulette.spin(profile, Config.roulette, Config.parts, Config.tiers, _rng(), active_car().tier)
	if r.ok:
		save()
		Telemetry.event("roulette_spin", {"n": 1, "outcome": r.results[0].id, "pity": profile.pity})
	return r


func spin_ten() -> Dictionary:
	var r := Roulette.spin_ten(profile, Config.roulette, Config.parts, Config.tiers, _rng(), active_car().tier)
	if r.ok:
		save()
		Telemetry.event("roulette_spin", {"n": 10, "pity": profile.pity})
	return r


func open_package() -> Dictionary:
	var r := Roulette.open_package(profile, Config.roulette, Config.parts, _rng())
	if r.ok:
		save()
	return r


# --- Phase 6: body kits and Style Score (PCU-05/06) ----------------------------------

## The kit a car wears, {} = Stock (always for cars that are not owned and for special vehicles).
func equipped_kit(car_id: int) -> Dictionary:
	return Config.kits_by_id.get(KitShop.equipped_on(profile, car_id), {})


func style_score(car_id: int) -> float:
	return Style.score(equipped_kit(car_id), Config.style)


func style_multiplier(car_id: int) -> float:
	return Style.xp_multiplier(style_score(car_id), Config.style)


func kit_price(kit: Dictionary, cur: String) -> int:
	var tier := Config.car(int(kit.car)).tier
	return KitShop.price_dd(kit, tier, Config.style, Config.tiers) if cur == "dd" else KitShop.price_gold(kit, tier, Config.style, Config.tiers)


## Buys a kit and puts it on its car.
func buy_kit(kit_id: String, cur: String) -> Dictionary:
	var kit: Dictionary = Config.kits_by_id[kit_id]
	var r := KitShop.buy(profile, kit, Config.car(int(kit.car)).tier, cur, Config.style, Config.tiers)
	if r.ok:
		_save_checked()
		Telemetry.event("purchase", {"kind": "kit", "id": kit_id, "cur": cur})
	return r


## Buys a decal once, for every car.
func buy_decal(id: String) -> Dictionary:
	var r := DecalSet.buy(profile, id)
	if r.ok:
		_save_checked()
		Telemetry.event("purchase", {"kind": "decal", "id": id, "cur": "dd"})
	return r


## Buys an underglow neon variant once, for any owned car.
func buy_underglow(id: String, cur: String) -> Dictionary:
	var r := Underglow.buy(profile, id, cur, UnlockAll.on())
	if r.ok:
		_save_checked()
		Telemetry.event("purchase", {"kind": "underglow", "id": id, "cur": cur})
	return r


## Equips an owned underglow on a car ("" removes it).
func equip_underglow(car_id: int, id: String) -> bool:
	var ok := Underglow.equip(profile, car_id, id)
	if ok:
		save()
	return ok


func equip_kit(car_id: int, kit_id: String) -> bool:
	var ok := KitShop.equip(profile, car_id, Config.kits_by_id[kit_id])
	if ok:
		_save_checked()
	return ok


func unequip_kit(car_id: int) -> bool:
	var ok := KitShop.unequip(profile, car_id)
	if ok:
		save()
	return ok


func open_kit_token() -> Dictionary:
	var r := KitShop.open_token(profile, Config.kits, _rng())
	if r.ok:
		_save_checked()
	return r


# --- Phase 8: side quests (GDM-10) -------------------------------------------------

func complete_quest(q: Dictionary, success: bool, medal: String, bonus_dd: int, save_now: bool = true) -> Dictionary:
	var r := Quests.complete(profile, q, success, medal, Config.quests, Config.kits, _rng())
	if bonus_dd > 0:
		profile.wallet.add("dd", bonus_dd, "quest tips")
	if success and q.reward.has("pink_slip"):
		_deal_pink_slip(q, r)
	if save_now:
		save()
	return r


## GDM-24: once per King, saved together with the win. A King beaten before pink slips existed gives his on the next win.
func _deal_pink_slip(q: Dictionary, result: Dictionary) -> void:
	var rec: Dictionary = profile.quests[q.id]
	if bool(rec.get("slip", false)):
		return
	rec["slip"] = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	profile.pink_slip = PinkSlips.deal(profile, q, Config.roster, Config.tiers.order, Config.parts.slots, rng)
	if profile.pink_slip.is_empty():
		var gold := int(Config.quests.get("pink_slip_gold", 50))
		profile.wallet.grant(0, gold, "pink slip")
		result.items.append("%d Gold, you own every car he could offer" % gold)
	else:
		result.items.append("Pink slip, pick your car next")


## Turns over a waiting slip and saves. Returns {car, slot}.
func take_pink_slip(i: int) -> Dictionary:
	var got := PinkSlips.take(profile, i)
	if not got.is_empty():
		_save_checked()
		Telemetry.event("pink_slip", {"car": int(got.car)})
	return got


# --- Phase 9: onboarding ---------------------------------------------------------------

func complete_tutorial(skipped: bool) -> Dictionary:
	var r := Ftue.complete_tutorial(profile, Config.tutorial, skipped)
	save()
	return r
