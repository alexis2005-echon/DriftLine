class_name Underglow
extends RefCounted
## Purchasable underglow neon variants (data/underglow.json). Pure logic over Profile — no autoloads.
## Owned ids live in Profile.owned_underglows; per-car equipped id lives in Profile.paint[str(car_id)]["underglow"].

const PATTERNS: Array[String] = ["steady", "pulse", "chase", "split", "rainbow"]
const PATTERN_NAMES := {
	"steady": "Steady",
	"pulse": "Pulse",
	"chase": "Chase",
	"split": "Two-colour split",
	"rainbow": "Rainbow cycle",
}

static var _cfg: Dictionary = {}
static var _by_id: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/underglow.json")
		_by_id.clear()
		for item: Dictionary in _cfg.get("items", []):
			_by_id[str(item.get("id", ""))] = item
	return _cfg


static func items() -> Array:
	return config().get("items", [])


static func by_id(id: String) -> Dictionary:
	if _cfg.is_empty():
		config()
	return _by_id.get(id, {})


static func is_owned(p: Profile, id: String) -> bool:
	return id != "" and p.owned_underglows.has(id)


## Equipped underglow id on `car_id`, or "" when none.
static func equipped_on(p: Profile, car_id: int) -> String:
	var id := str(p.paint.get(str(car_id), {}).get("underglow", ""))
	return id if (id != "" and not by_id(id).is_empty()) else ""


## "" when unlocked, else player-facing requirement text.
static func lock_text(p: Profile, item: Dictionary, unlocked_all: bool = false) -> String:
	if unlocked_all or item.is_empty():
		return ""
	var need := int(item.get("unlock_level", 1))
	return "" if p.level >= need else "Reach Lv %d" % need


static func price(item: Dictionary, cur: String) -> int:
	return int(item.get("price_gold", 0)) if cur == "gold" else int(item.get("price_dd", 0))


## Buys an underglow once (for any owned car). Returns {ok, id} or {ok: false, reason, ...}.
static func buy(p: Profile, id: String, cur: String, unlocked_all: bool = false) -> Dictionary:
	var item := by_id(id)
	if item.is_empty():
		return {"ok": false, "reason": "unknown"}
	if p.owned_underglows.has(id):
		return {"ok": false, "reason": "owned"}
	var locked := lock_text(p, item, unlocked_all)
	if locked != "":
		return {"ok": false, "reason": "level", "text": locked}
	var cost := price(item, cur)
	if cost <= 0:
		return {"ok": false, "reason": "currency"}
	var missing := p.wallet.shortfall(cur, cost)
	if missing > 0:
		return {"ok": false, "reason": "funds", "need": missing}
	p.wallet.spend(cur, cost, "underglow %s" % id)
	p.owned_underglows.append(id)
	return {"ok": true, "id": id}


## Equips an owned underglow on `car_id` ("" removes it).
static func equip(p: Profile, car_id: int, id: String) -> bool:
	if not p.is_owned(car_id):
		return false
	var key := str(car_id)
	if id == "":
		if p.paint.has(key) and p.paint[key] is Dictionary:
			(p.paint[key] as Dictionary).erase("underglow")
		return true
	if not p.owned_underglows.has(id) or by_id(id).is_empty():
		return false
	p.paint.get_or_add(key, {})["underglow"] = id
	return true


## Whether `quality` enables the real OmniLight3D under the car (High only; Low/Medium use emissive strip only).
static func uses_omni_light(quality: String, is_player: bool) -> bool:
	return is_player and quality == "high"


## Brightness boost at night and in fog; disabled on Low graphics.
static func env_boost(quality: String, night_amount: float, weather: String) -> float:
	if quality == "low":
		return 1.0
	var boost := 1.0 + 0.25 * clampf(night_amount, 0.0, 1.0)
	if weather.to_lower().contains("fog"):
		boost += 0.20
	return boost


## Evaluates strip and light colours for `item` at time `t`. Pure.
static func sample_colours(item: Dictionary, t: float, reduced_motion: bool = false) -> Dictionary:
	var c1 := Color.html(str(item.get("colour", "#18d4e8")))
	var sec := str(item.get("secondary_colour", ""))
	var c2 := Color.html(sec) if sec != "" else c1.lightened(0.35)
	var base_e := float(item.get("intensity", 1.6))
	var pat := str(item.get("pattern", "steady"))
	if reduced_motion and pat in ["pulse", "chase", "rainbow"]:
		return {"front": c1, "rear": c2 if pat == "split" else c1, "left": c1, "right": c2 if pat == "split" else c1, "light": c1, "energy": base_e}
	match pat:
		"pulse":
			var w := 0.5 + 0.5 * sin(t * 3.2)
			var col := c1.lerp(c2, w)
			return {"front": col, "rear": col, "left": col, "right": col, "light": col, "energy": base_e * lerpf(0.72, 1.18, w)}
		"chase":
			var ph := fmod(t * 4.2, TAU)
			var wf := 0.5 + 0.5 * sin(ph)
			var wl := 0.5 + 0.5 * sin(ph - 1.3)
			var wr := 0.5 + 0.5 * sin(ph - 1.3)
			var wb := 0.5 + 0.5 * sin(ph - 2.6)
			return {
				"front": c1.lerp(c2, wf),
				"left": c1.lerp(c2, wl),
				"right": c1.lerp(c2, wr),
				"rear": c1.lerp(c2, wb),
				"light": c1.lerp(c2, wl),
				"energy": base_e * lerpf(0.85, 1.15, wf),
			}
		"split":
			return {"front": c1, "left": c1, "right": c2, "rear": c2, "light": c1.lerp(c2, 0.5), "energy": base_e}
		"rainbow":
			var h := fposmod(t * 0.22, 1.0)
			var cf := Color.from_hsv(h, 0.92, 1.0)
			var cs := Color.from_hsv(fposmod(h + 0.16, 1.0), 0.92, 1.0)
			var cb := Color.from_hsv(fposmod(h + 0.32, 1.0), 0.92, 1.0)
			return {"front": cf, "left": cs, "right": cs, "rear": cb, "light": cs, "energy": base_e}
		_:
			return {"front": c1, "rear": c1, "left": c1, "right": c1, "light": c1, "energy": base_e}
