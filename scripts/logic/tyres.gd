class_name Tyres
extends RefCounted
## Big Rework pages 7-8: tyre types (Street, Sport, Off-road, Drift) in the qualities Stock, Budget, Sport, Pro and Drift
## Wizard, several sets per car. profile.tyres = {car id: {on: index, sets: [{type, quality, wear}]}}; a car without an
## entry has the Stock Street set it came with. profile.spare_tyres holds sets that are not on a car yet. Pure.

static var _config: Dictionary = {}


static func config() -> Dictionary:
	if _config.is_empty():
		_config = JsonData.load_file("res://data/tyres.json")
	return _config


static func default_set() -> Dictionary:
	return {"type": "street", "quality": "stock", "wear": 0.0}


static func sets(p: Profile, car_id: int) -> Array:
	var e: Dictionary = p.tyres.get(str(car_id), {})
	return e.sets if e.has("sets") else [default_set()]


static func on_index(p: Profile, car_id: int) -> int:
	return clampi(int(p.tyres.get(str(car_id), {}).get("on", 0)), 0, sets(p, car_id).size() - 1)


## The set the car stands on.
static func on(p: Profile, car_id: int) -> Dictionary:
	return sets(p, car_id)[on_index(p, car_id)]


static func quality_index(quality: String) -> int:
	return maxi((config().qualities as Array).find(quality), 0)


static func bonus(quality: String, parts_cfg: Dictionary) -> int:
	return 0 if quality == "stock" else Parts.bonus(quality, parts_cfg)


## "Sport tyres, Pro" / "Street tyres, Standard".
static func name_of(s: Dictionary, parts_cfg: Dictionary) -> String:
	var q := "Standard" if s.quality == "stock" else str(parts_cfg.tier_info[s.quality].name)
	return "%s tyres, %s" % [config().type_info[s.type].name, q]


## "Tarmac 106% · City 104% · ...": what a new set of this type grips on each road.
static func grip_line(type: String) -> String:
	var out: PackedStringArray = []
	var g: Dictionary = config().grip[type]
	for road: String in g:
		out.append("%s %d%%" % [RoadTypes.info(road).short, roundi(float(g[road]) * 100.0)])
	return " · ".join(out)


## Share of its grip a set keeps at this wear (0..1).
static func wear_grip(wear: float) -> float:
	var w: Dictionary = config().wear
	var free := float(w.free)
	return 1.0 - (1.0 - float(w.worn_grip)) * clampf((wear - free) / (1.0 - free), 0.0, 1.0)


## Whole percent of tyre life left during a race (0..100), or -1 when wear is off (empty set). Shared by HUD & cockpit.
static func left_percent(s: Dictionary, slide_m: float, road: String) -> int:
	if s.is_empty():
		return -1
	return floori(clampf(1.0 - float(s.wear) - race_wear(s, slide_m, road), 0.0, 1.0) * 100.0)


## Extra share of road grip a set of this quality gives, in corners and in slides. Drift tyres get none.
static func road_bonus(type: String, quality: String) -> float:
	return float(config().type_info[type].grip_bonus[quality_index(quality)])


## Races a set lasts when driven on the right road without much drifting.
static func life(s: Dictionary) -> float:
	var by_quality: Array = config().type_info[s.type].get("life", [])
	if not by_quality.is_empty():   # drift tyres gain nothing but life, so their steps are longer
		return float(by_quality[quality_index(str(s.quality))])
	var step := maxi(quality_index(str(s.quality)) - 1, 0)
	return float(config().type_info[s.type].races) * (1.0 + float(config().life_step) * step)


static func wrong_road(type: String, road: String) -> bool:
	var best := 0.0
	for t: String in config().types:
		best = maxf(best, float(config().grip[t][road]))
	return float(config().grip[type][road]) < best * float(config().wear.wrong_share)


## Puts the set on a car's stats (a copy made by Parts.apply): the type's way of sliding, and the quality, which gives
## road grip (VehicleSim) and PR but no grip points. Drift tyres of any quality add no PR.
static func apply(c: CarStats, s: Dictionary, parts_cfg: Dictionary) -> CarStats:
	if str(s.type) != "drift":
		c.part_points += bonus(str(s.quality), parts_cfg)
		c.pr_bonus = roundi(c.part_points * float(parts_cfg.pr_per_point))
	c.tyre_type = str(s.type)
	c.tyre_quality = str(s.quality)
	c.tyre_wear = float(s.get("wear", 0.0))
	return c


## DD price of a new set for a car of `car_tier`; -1 when the quality is not sold.
static func price_dd(car_tier: String, type: String, quality: String, eco: Dictionary) -> int:
	var mult: Dictionary = config().price_mult
	if not mult.has(quality):
		return -1
	return roundi(float(eco.purse_dd[car_tier]) * float(config().type_info[type].price_pct) * float(mult[quality]) / 5.0) * 5


static func price_gold(car_tier: String, type: String, quality: String, eco: Dictionary, parts_cfg: Dictionary) -> int:
	var dd := price_dd(car_tier, type, quality, eco)
	return -1 if dd < 0 else maxi(5, roundi(dd / float(parts_cfg.gold_divisor) / 5.0) * 5)


## The car's own entry, made on first use.
static func _entry(p: Profile, car_id: int) -> Dictionary:
	var key := str(car_id)
	if not p.tyres.has(key):
		p.tyres[key] = {"on": 0, "sets": [default_set()]}
	return p.tyres[key]


## Adds a set to the car and puts it on. Returns its index.
static func add(p: Profile, car_id: int, type: String, quality: String) -> int:
	var e := _entry(p, car_id)
	(e.sets as Array).append({"type": type, "quality": quality, "wear": 0.0})
	e.on = (e.sets as Array).size() - 1
	return int(e.on)


## Swapping between a car's own sets is free.
static func swap(p: Profile, car_id: int, index: int) -> bool:
	if not p.is_owned(car_id) or index < 0 or index >= sets(p, car_id).size():
		return false
	_entry(p, car_id).on = index
	return true


## Moves a spare set onto the car.
static func fit_spare(p: Profile, car_id: int, index: int) -> bool:
	if not p.is_owned(car_id) or index < 0 or index >= p.spare_tyres.size() or PartsShop.part_lock(p, car_id, "tyres", str(p.spare_tyres[index].quality)) != "":
		return false
	var s: Dictionary = p.spare_tyres.pop_at(index)
	add(p, car_id, str(s.type), str(s.quality))
	return true


## {ok, reason ("", "not_owned", "roulette_only", "level", "story", "funds"), need}: a new set, paid and put on.
static func buy(p: Profile, car: CarStats, type: String, quality: String, cur: String, eco: Dictionary, parts_cfg: Dictionary) -> Dictionary:
	if not p.is_owned(car.id):
		return {"ok": false, "reason": "not_owned", "need": 0}
	if price_dd(car.tier, type, quality, eco) < 0:
		return {"ok": false, "reason": "roulette_only", "need": 0}
	var locked := PartsShop.part_lock(p, car.id, "tyres", quality)
	if locked != "":
		var gate := PartsShop.shop_level(p, car.id, quality, parts_cfg)
		return {"ok": false, "reason": "level" if p.level < gate else "story", "need": gate, "text": locked}
	var price := price_dd(car.tier, type, quality, eco) if cur == "dd" else price_gold(car.tier, type, quality, eco, parts_cfg)
	if not p.wallet.spend(cur, price, "tyres %s %s" % [type, quality]):
		return {"ok": false, "reason": "funds", "need": p.wallet.shortfall(cur, price)}
	add(p, car.id, type, quality)
	return {"ok": true, "reason": "", "need": 0}


## Wear a race puts on a set. Only drifting wears: `slide_m` is the metres slid, weighted by slip angle
## (VehicleSim.slide_m), `road` the road type. No allocation: the HUD asks every tick.
static func race_wear(s: Dictionary, slide_m: float, road: String) -> float:
	var w: Dictionary = config().wear
	var x := maxf(slide_m, 0.0) / float(w.life_slide_m) / life(s)
	return x * (float(w.wrong_mult) if wrong_road(str(s.type), road) else 1.0)


## Takes a race's wear off the set the car stands on.
static func wear_race(p: Profile, car_id: int, slide_m: float, road: String) -> void:
	var e := _entry(p, car_id)
	var s: Dictionary = e.sets[on_index(p, car_id)]
	s.wear = minf(float(s.get("wear", 0.0)) + race_wear(s, slide_m, road), 1.0)


## Gravel and dirt: the roads that throw up dust.
static func loose(road: String) -> bool:
	return str(RoadTypes.info(road).get("dust", "")) != ""


## The one line the event and time trial screens show on a loose road, "" elsewhere.
static func loose_line(p: Profile, car_id: int, road: String) -> String:
	if not loose(road):
		return ""
	var grip: Dictionary = config().grip
	var own := sets(p, car_id).any(func(s: Dictionary) -> bool: return s.type == "offroad")
	return "Street tyres grip %d%% here. %s %d%%." % [roundi(float(grip.street[road]) * 100.0),
		"Your Off-road set grips" if own else "Off-road tyres grip", roundi(float(grip.offroad[road]) * 100.0)]


## The index of the best Off-road set waiting in the car's spares, -1 when there is none or one is already on.
static func offroad_spare(p: Profile, car_id: int) -> int:
	if str(on(p, car_id).type) == "offroad":
		return -1
	var list := sets(p, car_id)
	var best := -1
	for i in list.size():
		if list[i].type == "offroad" and (best < 0 or _grip_on(list[i], "dirt") > _grip_on(list[best], "dirt")):
			best = i
	return best


## What a rival fits for this road. Elsewhere they stay on the Street tyres they were balanced on.
static func rival_type(road: String) -> String:
	return "offroad" if loose(road) else "street"


## The type of the new set a ranked run starts on: Sport, or Off-road on a loose road for a car that stands on Off-road.
static func ranked_type(p: Profile, car_id: int, road: String, weekly: bool) -> String:
	if weekly or not loose(road) or not p.is_owned(car_id):
		return "sport"
	return "offroad" if str(on(p, car_id).type) == "offroad" else "sport"


## The index of the car's own set that grips this road best, worn ones counted as they are.
static func best_for(p: Profile, car_id: int, road: String) -> int:
	var list := sets(p, car_id)
	var best := on_index(p, car_id)
	for i in list.size():
		if _grip_on(list[i], road) > _grip_on(list[best], road) + 0.005:
			best = i
	return best


## What to know about the set on a car before driving this road: nearly gone, or the wrong tyre. "" = nothing.
static func warning(p: Profile, car_id: int, road: String) -> String:
	var s := on(p, car_id)
	var out: PackedStringArray = []
	var wear := float(s.get("wear", 0.0))
	if wear >= float(config().wear.warn):
		out.append("Tyres nearly gone, %d%% worn." % roundi(wear * 100.0))
	if road != "" and wrong_road(str(s.type), road):
		out.append("%s tyres are wrong for %s." % [config().type_info[s.type].name, str(RoadTypes.info(road).name).to_lower()])
	return " ".join(out)


static func _grip_on(s: Dictionary, road: String) -> float:
	return float(config().grip[s.type][road]) * wear_grip(float(s.get("wear", 0.0))) * (1.0 + road_bonus(str(s.type), str(s.quality)))
