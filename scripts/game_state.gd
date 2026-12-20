extends Node
## Autoload "GameState": the player's Profile + autosave after every reward / purchase (SYS-01).

signal changed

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
	return r


func set_active(car_id: int) -> bool:
	if not Economy.set_active(profile, car_id):
		return false
	save()
	return true


## Applies a finished race to the profile and autosaves. See Economy.race_award.
func award_race(ev: Dictionary) -> Dictionary:
	var r := Economy.race_award(profile, ev, Config.economy)
	save()
	return r


func reset_progress() -> void:
	profile = Profile.new_game(int(Config.economy.get("starter_car_id", 1)))
	save()


# --- Phase 5: parts, shop, roulette (PCU-01..04) ---------------------------------

## Roster car with this profile's installed parts applied.
func effective_car(car_id: int) -> CarStats:
	return PartsShop.effective_car(profile, Config.car(car_id), Config.parts)


func shop_buy(car_id: int, slot: String, tier: String, cur: String) -> Dictionary:
	var r := PartsShop.buy_and_install(profile, Config.car(car_id), slot, tier, cur, Config.parts)
	if r.ok:
		save()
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
	return r


func spin_ten() -> Dictionary:
	var r := Roulette.spin_ten(profile, Config.roulette, Config.parts, Config.tiers, _rng(), active_car().tier)
	if r.ok:
		save()
	return r


func open_package() -> Dictionary:
	var r := Roulette.open_package(profile, Config.roulette, Config.parts, _rng())
	if r.ok:
		save()
	return r
