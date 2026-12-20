extends Node
## Autoload "GameState": the player's Profile + autosave after every reward / purchase (SYS-01).

signal changed
signal loaded

const SAVE_PATH := "user://save.json"

var profile: Profile
var save_path := SAVE_PATH
var load_source := "new"
var daily_msg := ""


func _ready() -> void:
	load_or_new()


func load_or_new() -> void:
	var r := SaveSystem.load_profile(save_path, int(Config.economy.get("starter_car_id", 1)))
	profile = r.profile
	load_source = r.source
	if load_source != "main":
		print("GameState: save source = %s" % load_source)
	loaded.emit()
	var me := Economy.claim_daily(profile, daily_day(), Config.economy)
	if me.claimed:
		daily_msg = "Daily reward (day %d): +%d DD%s" % [me.streak, me.dd, (" +%d Gold" % me.gold) if me.gold > 0 else ""]
		save()


static func daily_day() -> int:
	return int(Time.get_unix_time_from_system() / 86400.0)


func save() -> void:
	SaveSystem.save(profile, save_path)
	changed.emit()


func active_car() -> CarStats:
	return Config.car(profile.active_car)


func buy(car_id: int, cur: String) -> Dictionary:
	var r := Economy.buy(profile, Config.car(car_id), cur, Config.economy)
	if r.ok:
		save()
		Telemetry.event("purchase", {"kind": "car", "id": car_id, "cur": cur})
	return r


func set_active(car_id: int) -> bool:
	if not Economy.set_active(profile, car_id):
		return false
	save()
	return true


## Applies a finished race to the profile and autosaves. See Economy.race_award.
func award_race(ev: Dictionary) -> Dictionary:
	ev["style_mult"] = style_multiplier(profile.active_car, bool(ev.get("night", false)))
	var r := Economy.race_award(profile, ev, Config.economy)
	save()
	return r


func reset_progress() -> void:
	profile = Profile.new_game(int(Config.economy.get("starter_car_id", 1)))
	loaded.emit()
	save()


# --- Phase 5: parts, shop, roulette (PCU-01..04) ---------------------------------

## Roster car with this profile's installed parts applied.
func effective_car(car_id: int) -> CarStats:
	return PartsShop.effective_car(profile, Config.car(car_id), Config.parts)


func shop_buy(car_id: int, slot: String, tier: String, cur: String) -> Dictionary:
	var r := PartsShop.buy_and_install(profile, Config.car(car_id), slot, tier, cur, Config.parts)
	if r.ok:
		save()
		Telemetry.event("purchase", {"kind": "part", "slot": slot, "tier": tier, "cur": cur})
	return r


func install_token(car_id: int, index: int) -> Dictionary:
	var r := PartsShop.install_token(profile, car_id, index, Config.parts)
	if r.ok:
		save()
	return r


func uninstall(car_id: int, slot: String) -> bool:
	var ok := PartsShop.uninstall(profile, car_id, slot)
	if ok:
		save()
	return ok


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = profile.roulette_seed + profile.spins * 7919   # seeded per spin: the audit log is reproducible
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

## {slot: kit dict} equipped on a car (empty for unowned cars).
func equipped_kits(car_id: int) -> Dictionary:
	var out := {}
	var eq := KitShop.equipped_on(profile, car_id)
	for slot: String in eq:
		if Config.kits_by_id.has(eq[slot]):
			out[slot] = Config.kits_by_id[eq[slot]]
	return out


func style_score(car_id: int, night: bool = false) -> float:
	return Style.score(KitShop.equipped_on(profile, car_id), Config.kits_by_id, Config.style, night)


func style_multiplier(car_id: int, night: bool = false) -> float:
	return Style.xp_multiplier(style_score(car_id, night), Config.style)


func buy_kit(kit_id: String, cur: String) -> Dictionary:
	var r := KitShop.buy(profile, Config.kits_by_id[kit_id], active_car_tier_for_kits(), cur, Config.style, Config.tiers)
	if r.ok:
		save()
		Telemetry.event("purchase", {"kind": "kit", "id": kit_id, "cur": cur})
	return r


func active_car_tier_for_kits() -> String:
	return active_car().tier


func equip_kit(car_id: int, kit_id: String) -> bool:
	var ok := KitShop.equip(profile, car_id, Config.kits_by_id[kit_id])
	if ok:
		save()
	return ok


func unequip_kit(car_id: int, slot: String) -> bool:
	var ok := KitShop.unequip(profile, car_id, slot)
	if ok:
		save()
	return ok


func open_kit_token() -> Dictionary:
	var r := KitShop.open_token(profile, Config.kits, _rng())
	if r.ok:
		save()
	return r


# --- Phase 8: side quests (GDM-10) -------------------------------------------------

func complete_quest(q: Dictionary, success: bool, medal: String, bonus_dd: int) -> Dictionary:
	var r := Quests.complete(profile, q, success, medal, Config.quests, Config.kits, _rng())
	if bonus_dd > 0:
		profile.wallet.add("dd", bonus_dd, "quest tips")
	save()
	return r


# --- Phase 9: onboarding ---------------------------------------------------------------

func complete_tutorial(skipped: bool) -> Dictionary:
	var r := Ftue.complete_tutorial(profile, Config.tutorial, skipped)
	save()
	return r
