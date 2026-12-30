class_name Paint
extends RefCounted
## GDM-13 garage paint: per-car body colour and stripe; liveries are in Liveries.
## Pure. `cfg` = data/paint.json. The choice is stored in profile.paint[car id] = {color: swatch id, stripe: int, livery: id}.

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


## [{id, name, color}] the plain colours. Liveries are their own choice (Liveries).
static func swatches(cfg: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in cfg.swatches:
		out.append({"id": str(s.id), "name": str(s.name), "color": str(s.color)})
	return out


## Picks a colour swatch for a car and takes its livery off. False if the id is unknown.
static func set_color(p: Profile, car_id: int, swatch_id: String, cfg: Dictionary) -> bool:
	for s in swatches(cfg):
		if s.id == swatch_id:
			var d: Dictionary = p.paint.get_or_add(str(car_id), {})
			d["color"] = swatch_id
			d.erase("livery")
			return true
	return false


## Colour override for a car, or null for the stock colour. A livery brings its own.
static func color_for(p: Profile, car_id: int, cfg: Dictionary) -> Variant:
	var livery := Liveries.worn(p, car_id, cfg)
	if not livery.is_empty():
		return Color.html(str(livery.color))
	var id := str(p.paint.get(str(car_id), {}).get("color", "stock"))
	for s in swatches(cfg):
		if s.id == id and s.color != "":
			return Color.html(s.color)
	return null


## Shader finish and livery pattern for `car_paint.gdshader` (CarGlb.apply_finish).
static func finish_for(p: Profile, car_id: int, cfg: Dictionary) -> Dictionary:
	var row := Liveries.worn(p, car_id, cfg)
	if row.is_empty():
		var id := str(p.paint.get(str(car_id), {}).get("color", "stock"))
		for s: Dictionary in cfg.get("swatches", []):
			if str(s.id) == id:
				row = s
				break
	return Liveries.look(row)


## Stripe colour for a car (a centre stripe over hood and roof), or null for none. A livery with stripes of its own
## hides it.
static func stripe_for(p: Profile, car_id: int, cfg: Dictionary) -> Variant:
	if str(Liveries.worn(p, car_id, cfg).get("pattern", "")) in Liveries.STRIPE_PATTERNS:
		return null
	var stripes: Array = cfg.stripes
	var s: Dictionary = stripes[clampi(int(p.paint.get(str(car_id), {}).get("stripe", 0)), 0, stripes.size() - 1)]
	return Color.html(str(s.color)) if str(s.color) != "" else null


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
