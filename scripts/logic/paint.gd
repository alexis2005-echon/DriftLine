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


## Next stripe choice for a car (cycles through cfg.stripes). Returns the new index.
static func cycle_stripe(p: Profile, car_id: int, cfg: Dictionary) -> int:
	var d: Dictionary = p.paint.get_or_add(str(car_id), {})
	var n := (cfg.stripes as Array).size()
	var i := (int(d.get("stripe", 0)) + 1) % n
	while not rank_ok(p, cfg.stripes[i].get("rank")):
		i = (i + 1) % n
	d["stripe"] = i
	return i


## Picks a stripe directly (the Shop shows them all as choices).
static func set_stripe(p: Profile, car_id: int, i: int, cfg: Dictionary) -> void:
	p.paint.get_or_add(str(car_id), {})["stripe"] = clampi(i, 0, (cfg.stripes as Array).size() - 1)


## Big Rework page 8: the rim design and its colour, looks only. `design` 0 = the car's own wheel.
static func set_rim(p: Profile, car_id: int, design: int, color: int) -> void:
	var d: Dictionary = p.paint.get_or_add(str(car_id), {})
	d["rim"] = maxi(design, 0)
	d["rim_color"] = maxi(color, 0)


## What a car's wheels look like: the rim picked for it and the type of the tyres it stands on.
static func wheels_of(p: Profile, car_id: int) -> Dictionary:
	var d: Dictionary = p.paint.get(str(car_id), {})
	return {"rim": int(d.get("rim", 0)), "color": int(d.get("rim_color", 0)), "tyre": str(Tyres.on(p, car_id).type)}
