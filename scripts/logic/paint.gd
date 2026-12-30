class_name Paint
extends RefCounted
## GDM-13 garage paint: per-car body colour and stripe, plus quest-reward liveries (extra colours).
## Pure. `cfg` = data/paint.json. The choice is stored in profile.paint[car id] = {color: swatch id, stripe: int}.

## Is a stripe, smoke or decal open at this Driver Rank (GDM-17)?
static func rank_ok(p: Profile, need: Variant) -> bool:
	return need == null or Trophies.rank(p) >= int(need)


## Tyre smoke colour of a car, or null for the normal grey.
static func smoke_for(p: Profile, car_id: int, cfg: Dictionary) -> Variant:
	var list: Array = cfg.get("smokes", [])
	var i := int(p.paint.get(str(car_id), {}).get("smoke", 0))
	if i <= 0 or i >= list.size() or not rank_ok(p, list[i].get("rank")):
		return null
	return Color.html(str(list[i].color))


static func set_smoke(p: Profile, car_id: int, i: int, cfg: Dictionary) -> void:
	p.paint.get_or_add(str(car_id), {})["smoke"] = clampi(i, 0, (cfg.smokes as Array).size() - 1)


## [{id, name, color}] the player can pick: the base swatches, then every livery they own.
static func swatches(p: Profile, cfg: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in cfg.swatches:
		out.append({"id": str(s.id), "name": str(s.name), "color": str(s.color)})
	for id: String in p.liveries:
		if cfg.liveries.has(id):
			out.append({"id": "livery:" + id, "name": str(cfg.liveries[id].name), "color": str(cfg.liveries[id].color)})
	return out


## Picks a colour swatch for a car. False if the id is unknown or a livery the player does not own.
static func set_color(p: Profile, car_id: int, swatch_id: String, cfg: Dictionary) -> bool:
	for s in swatches(p, cfg):
		if s.id == swatch_id:
			p.paint.get_or_add(str(car_id), {})["color"] = swatch_id
			return true
	return false


## Colour override for a car, or null for the stock colour.
static func color_for(p: Profile, car_id: int, cfg: Dictionary) -> Variant:
	var id := str(p.paint.get(str(car_id), {}).get("color", "stock"))
	for s in swatches(p, cfg):
		if s.id == id and s.color != "":
			return Color.html(s.color)
	return null


## Shader finish & multi-color livery parameters for `car_paint.gdshader`.
static func finish_for(p: Profile, car_id: int, cfg: Dictionary) -> Dictionary:
	var id := str(p.paint.get(str(car_id), {}).get("color", "stock"))
	var row: Dictionary = {}
	if id.begins_with("livery:") and p.liveries.has(id.substr(7)):
		row = cfg.get("liveries", {}).get(id.substr(7), {})
	else:
		for s: Dictionary in cfg.get("swatches", []):
			if str(s.id) == id:
				row = s
				break
	return {
		"metallic": float(row.get("metallic", 0.35)),
		"roughness": float(row.get("roughness", 0.24)),
		"clearcoat": float(row.get("clearcoat", 0.85)),
		"flake": float(row.get("flake", 0.15)),
		"pearl": str(row.get("pearl", "")),
		"livery_id": int(row.get("livery_id", 0)),
	}


## Stripe colour for a car (a centre stripe over hood and roof), or null for none. A quest livery brings its own
## stripe unless the player picked one.
static func stripe_for(p: Profile, car_id: int, cfg: Dictionary) -> Variant:
	var d: Dictionary = p.paint.get(str(car_id), {})
	var i := int(d.get("stripe", 0))
	var stripes: Array = cfg.stripes
	var s: Dictionary = stripes[clampi(i, 0, stripes.size() - 1)]
	if str(s.color) != "":
		return Color.html(str(s.color))
	var cid := str(d.get("color", "stock"))
	if cid.begins_with("livery:") and p.liveries.has(cid.substr(7)):
		var lv: Dictionary = cfg.liveries.get(cid.substr(7), {})
		if lv.has("stripe"):
			return Color.html(str(lv.stripe))
	return null


## "" when the choice may be worn, else what is missing (Unlocks). Index 0 (no stripe, factory rim, silver) is open.
static func stripe_lock(p: Profile, i: int, cfg: Dictionary) -> String:
	var stripes: Array = cfg.stripes
	return "" if i <= 0 or i >= stripes.size() else Unlocks.lock(p, "stripe", str(stripes[i].id))


static func rim_lock(p: Profile, design: int) -> String:
	var rims: Array = WheelStyle.config().rims
	return "" if design <= 0 or design >= rims.size() else Unlocks.lock(p, "rim", str(rims[design].name))


static func rim_color_lock(p: Profile, color: int) -> String:
	var colors: Array = WheelStyle.config().colors
	return "" if color <= 0 or color >= colors.size() else Unlocks.lock(p, "rim_color", str(colors[color].name))


## Next stripe choice for a car (cycles through cfg.stripes). Returns the new index.
static func cycle_stripe(p: Profile, car_id: int, cfg: Dictionary) -> int:
	var d: Dictionary = p.paint.get_or_add(str(car_id), {})
	var n := (cfg.stripes as Array).size()
	var i := (int(d.get("stripe", 0)) + 1) % n
	while not rank_ok(p, cfg.stripes[i].get("rank")) or stripe_lock(p, i, cfg) != "":
		i = (i + 1) % n
	d["stripe"] = i
	return i


## Picks a stripe directly (the Shop shows them all as choices).
## False when it is still locked and not the one already on the car.
static func set_stripe(p: Profile, car_id: int, i: int, cfg: Dictionary) -> bool:
	var at := clampi(i, 0, (cfg.stripes as Array).size() - 1)
	if at != int(p.paint.get(str(car_id), {}).get("stripe", 0)) and stripe_lock(p, at, cfg) != "":
		return false
	p.paint.get_or_add(str(car_id), {})["stripe"] = at
	return true


## Big Rework page 8: the rim design and its colour, looks only. `design` 0 = the car's own wheel.
## False when a newly picked design or colour is still locked: nothing changes then.
static func set_rim(p: Profile, car_id: int, design: int, color: int) -> bool:
	var was := wheels_of(p, car_id)
	if (design != was.rim and rim_lock(p, design) != "") or (color != was.color and rim_color_lock(p, color) != ""):
		return false
	var d: Dictionary = p.paint.get_or_add(str(car_id), {})
	d["rim"] = maxi(design, 0)
	d["rim_color"] = maxi(color, 0)
	return true


## What a car's wheels look like: the rim picked for it and the type of the tyres it stands on.
static func wheels_of(p: Profile, car_id: int) -> Dictionary:
	var d: Dictionary = p.paint.get(str(car_id), {})
	return {"rim": int(d.get("rim", 0)), "color": int(d.get("rim_color", 0)), "tyre": str(Tyres.on(p, car_id).type)}
