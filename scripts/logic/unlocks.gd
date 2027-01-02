class_name Unlocks
extends RefCounted
## One gate for looks and parts: player level AND story progress. Pure over a Profile; rules in data/unlocks.json.
## A rule is {level, story}: story is "" (none), an event id, or "king:<tier>". Both parts must be met. An item with no
## rule is always open. Gold never skips a rule here (cars keep their own rules, Economy.can_buy). profile.opened holds
## what a save already owned or wore before this gate (save v16): those stay open.
##
## Kinds and keys: part (budget, sport, pro), kit (minimal, sport, widebody, with the car's tier), rim and rim_color
## (the name in data/wheels.json), stripe (the id in data/paint.json), decal (the id in data/decals.json).

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/unlocks.json")
	return _cfg


## {level: int, story: String} of one item, {} when it has none. `tier` is the car's tier, for kits.
static func rule(kind: String, key: String, tier: String = "") -> Dictionary:
	var table: Dictionary = config().get(kind, {})
	if not table.has(key):
		return {}
	var r: Dictionary = table[key]
	var level := int(r.get("level", 1))
	if r.has("over_tier_level"):
		level = Config.tier_unlock_level(tier) + int(r.over_tier_level)
	var story := str(r.get("story", ""))
	if story == "king":
		story = "king:" + tier
	elif story.begins_with("chapter:"):
		story = "%d-%s" % [chapter_of(tier), story.get_slice(":", 1)]
	return {"level": level, "story": story}


static func chapter_of(tier: String) -> int:
	return (Config.tiers.order as Array).find(tier) + 1


## The event a rule's story part asks to have cleared.
static func event_of(story: String) -> String:
	return Campaign.king_id(chapter_of(story.get_slice(":", 1))) if story.begins_with("king:") else story


## {open, text}: the text names what is missing ("Reach Lv 14 and clear 3-5"), "" when open.
static func judge(p: Profile, r: Dictionary) -> Dictionary:
	var need: PackedStringArray = []
	if not r.is_empty():
		if p.level < int(r.level):
			need.append("reach Lv %d" % int(r.level))
		var story := str(r.story)
		if story != "" and not Campaign.cleared(p, event_of(story)):
			need.append("beat the Tier %s King" % story.get_slice(":", 1) if story.begins_with("king:") else "clear %s" % story)
	var text := " and ".join(need)
	return {"open": need.is_empty(), "text": text.left(1).to_upper() + text.substr(1)}


## The name under which profile.opened keeps an item. `item` narrows it to one thing: a part slot or a kit id.
static func opened_key(kind: String, key: String, item: String = "") -> String:
	return "%s:%s" % [kind, key] if item == "" else "%s:%s:%s" % [kind, key, item]


## {open, text} for this player: judge() plus the unlock-all build and what the save already had.
static func state(p: Profile, kind: String, key: String, tier: String = "", item: String = "") -> Dictionary:
	if UnlockAll.on() or p.opened.has(opened_key(kind, key, item)):
		return {"open": true, "text": ""}
	return judge(p, rule(kind, key, tier))


## "" when open, else the player text.
static func lock(p: Profile, kind: String, key: String, tier: String = "", item: String = "") -> String:
	return str(state(p, kind, key, tier, item).text)


# --- what a race just opened ----------------------------------------------------------------------------------

## Every rule the player meets now, as "kind|key|tier".
static func snapshot(p: Profile) -> Dictionary:
	var out := {}
	for kind: String in ["part", "kit", "rim", "rim_color", "stripe", "decal"]:
		for key: String in config().get(kind, {}):
			for tier: String in (Config.tiers.order if kind == "kit" else [""]):
				if judge(p, rule(kind, key, tier)).open:
					out["%s|%s|%s" % [kind, key, tier]] = true
	for car_id: int in p.owned:   # the signature liveries of the player's cars (data/liveries.json)
		var row := Liveries.signature(car_id)
		if not row.is_empty() and judge(p, row.unlock).open:
			out["livery|%d|" % car_id] = true
	return out


## One "New: ..." line per type for what is open now and was not in `before`.
static func news(before: Dictionary, p: Profile) -> Array[String]:
	var out: Array[String] = []
	if UnlockAll.on():
		return out
	var groups := {}   # type -> names, in the order of the data file
	for id: String in snapshot(p):
		if before.has(id):
			continue
		var kind := id.get_slice("|", 0)
		var key := id.get_slice("|", 1)
		var type := "%s|%s" % [kind, key] if kind in ["part", "kit"] else kind
		(groups.get_or_add(type, []) as Array).append(id.get_slice("|", 2) if kind == "kit" else key)
	for type: String in groups:
		var names: Array = groups[type]
		var key := type.get_slice("|", 1)
		match type.get_slice("|", 0):
			"part":
				out.append("New: %s parts and tyres" % str(Config.parts.tier_info[key].name))
			"kit":
				out.append("New: %s kits for Tier %s" % [str(Config.style.level_names[key]), ", ".join(names)])
			"rim":
				out.append("New: %s rims" % ", ".join(names))
			"rim_color":
				out.append("New: %s rim colour" % ", ".join(names))
			"stripe":
				out.append("New: %s stripes" % ", ".join(names.map(func(n: String) -> String: return n.capitalize())))
			"decal":
				out.append("New: %d decal%s" % [names.size(), "" if names.size() == 1 else "s"])
			"livery":
				var cars: Array = names.map(func(id: String) -> String: return Config.car(int(id)).display_name)
				out.append("New: livery for %s" % ", ".join(cars) if cars.size() <= 3 else "New: liveries for %d of your cars" % cars.size())
	return out


# --- save v16 -------------------------------------------------------------------------------------------------

## What a save from before the gate owns, wears or has stored, as opened keys. `d` is the raw save dictionary.
static func owned_keys(d: Dictionary) -> Array:
	var out := {}
	var part := func(tier: Variant, slot: String) -> void:
		if config().part.has(str(tier)):
			out[opened_key("part", str(tier), slot)] = true
	var installed: Variant = d.get("installed")
	if installed is Dictionary:
		for id: Variant in installed:
			if installed[id] is Dictionary:
				for slot: Variant in installed[id]:
					part.call(installed[id][slot], str(slot))
	for t: Variant in _array(d.get("part_tokens")):
		if t is Dictionary:
			part.call(t.get("tier"), str(t.get("part", "")))
	var tyres: Variant = d.get("tyres")
	if tyres is Dictionary:
		for id: Variant in tyres:
			if tyres[id] is Dictionary:
				for s: Variant in _array(tyres[id].get("sets")):
					if s is Dictionary:
						part.call(s.get("quality"), "tyres")
	for s: Variant in _array(d.get("spare_tyres")):
		if s is Dictionary:
			part.call(s.get("quality"), "tyres")
	for kit: Variant in _array(d.get("owned_kits")):
		out[opened_key("kit", str(kit).get_slice("_", str(kit).get_slice_count("_") - 1), str(kit))] = true
	var wheels := WheelStyle.config()
	var stripes: Array = JsonData.load_file("res://data/paint.json").stripes
	var paint: Variant = d.get("paint")
	if paint is Dictionary:
		for id: Variant in paint:
			var look: Variant = paint[id]
			if not look is Dictionary:
				continue
			for row: Array in [["rim", "rim", wheels.rims, "name"], ["rim_color", "rim_color", wheels.colors, "name"], ["stripe", "stripe", stripes, "id"]]:
				var i := int(look.get(row[0], 0))
				if i > 0 and i < (row[2] as Array).size():
					out[opened_key(row[1], str(row[2][i][row[3]]))] = true
	var sets: Array = _array(d.get("owned_decals")).duplicate()
	var on_cars: Variant = d.get("decals")
	var worn: Array = (on_cars as Dictionary).values() if on_cars is Dictionary else []
	for slot: Variant in _array(d.get("decal_sets")):
		if slot is Dictionary:
			worn.append(slot.get("set"))
	for set_: Variant in worn:
		for decal: Variant in _array(set_):
			if decal is Dictionary:
				sets.append(decal.get("id"))
	for id: Variant in sets:
		if config().decal.has(str(id)):
			out[opened_key("decal", str(id))] = true
	return out.keys()


static func _array(v: Variant) -> Array:
	return v if v is Array else []
