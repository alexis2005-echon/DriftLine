class_name Paint
extends RefCounted
## GDM-13 garage paint: per-car body colour and badge text, plus quest-reward liveries (extra colours).
## Pure. `cfg` = data/paint.json. The choice is stored in profile.paint[car id] = {color: swatch id, badge: int}.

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


## Next badge text for a car (cycles through cfg.badges). Returns the new index.
static func cycle_badge(p: Profile, car_id: int, cfg: Dictionary) -> int:
	var d: Dictionary = p.paint.get_or_add(str(car_id), {})
	var i := (int(d.get("badge", 0)) + 1) % (cfg.badges as Array).size()
	d["badge"] = i
	return i


## Colour override for a car, or null for the stock colour.
static func color_for(p: Profile, car_id: int, cfg: Dictionary) -> Variant:
	var id := str(p.paint.get(str(car_id), {}).get("color", "stock"))
	for s in swatches(p, cfg):
		if s.id == id and s.color != "":
			return Color.html(s.color)
	return null


## Badge text for a car: the chosen text, or the car's name when none is chosen.
static func badge_for(p: Profile, car_id: int, cfg: Dictionary, car_name: String) -> String:
	var i := int(p.paint.get(str(car_id), {}).get("badge", 0))
	var badges: Array = cfg.badges
	var t := str(badges[clampi(i, 0, badges.size() - 1)])
	return car_name if t == "" else t
