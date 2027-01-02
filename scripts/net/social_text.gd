class_name SocialText
extends RefCounted
## Pure helpers for DriftLine in-game emojis (data/emojis.json), BBCode-safe chat formatting,
## customizable racing taunt wheels (data/taunts.json), and ping status buckets.

static var _emojis_cfg: Dictionary = {}
static var _taunts_cfg: Dictionary = {}
static var _avatars_cfg: Dictionary = {}


static func emojis_cfg() -> Dictionary:
	if _emojis_cfg.is_empty():
		_emojis_cfg = JsonData.load_file("res://data/emojis.json")
	return _emojis_cfg


static func taunts_cfg() -> Dictionary:
	if _taunts_cfg.is_empty():
		_taunts_cfg = JsonData.load_file("res://data/taunts.json")
	return _taunts_cfg


static func avatars_cfg() -> Dictionary:
	if _avatars_cfg.is_empty():
		_avatars_cfg = JsonData.load_file("res://data/avatars.json")
	return _avatars_cfg


static func emoji_list() -> Array:
	return emojis_cfg().get("emojis", [])


static func emoji_glyph(code: String) -> String:
	for e: Dictionary in emoji_list():
		if str(e.get("code", "")) == code:
			return str(e.get("glyph", ""))
	return code


## Escapes BBCode brackets first so players can never inject BBCode, then renders whitelisted :emoji: codes.
static func to_bbcode(raw: String) -> String:
	var safe := raw.replace("[", "[lb]")
	for e: Dictionary in emoji_list():
		var code := str(e.get("code", ""))
		var glyph := str(e.get("glyph", ""))
		if code != "" and safe.contains(code):
			safe = safe.replace(code, "[b]%s[/b]" % glyph)
	return safe


static func taunt_presets() -> Array:
	return taunts_cfg().get("presets", [])


static func preset_by_id(id: String) -> Dictionary:
	for p: Dictionary in taunt_presets():
		if str(p.get("id", "")) == id:
			return p
	return {}


## Returns the player's 6-slot taunt wheel, filling missing slots from data/taunts.json defaults.
static func wheel_of(profile: Profile) -> Array[Dictionary]:
	var defaults: Array = taunts_cfg().get("default_wheel", [])
	var saved: Variant = profile.online.get("taunt_wheel", [])
	var out: Array[Dictionary] = []
	var count := int(taunts_cfg().get("wheel_slots", 6))
	for i in count:
		var slot: Dictionary = {}
		if saved is Array and i < (saved as Array).size() and (saved as Array)[i] is Dictionary:
			slot = ((saved as Array)[i] as Dictionary).duplicate()
		elif i < defaults.size():
			slot = (defaults[i] as Dictionary).duplicate()
		else:
			slot = {"kind": "preset", "id": "catch_me"}
		out.append(slot)
	return out


## Resolves a wheel slot to {id, emoji, glyph, text, sfx}.
static func resolve_slot(slot: Dictionary) -> Dictionary:
	if str(slot.get("kind", "preset")) == "custom":
		var emj := str(slot.get("emoji", ":fire:"))
		return {
			"id": "",
			"emoji": emj,
			"glyph": emoji_glyph(emj),
			"text": str(slot.get("text", "Catch me!")).strip_edges().left(int(taunts_cfg().get("max_custom_len", 24))),
			"sfx": "roulette_tick",
		}
	var p := preset_by_id(str(slot.get("id", "catch_me")))
	if p.is_empty():
		p = taunt_presets()[0] if not taunt_presets().is_empty() else {"id": "catch_me", "emoji": ":fire:", "glyph": "🔥", "text": "Catch me!", "sfx": "roulette_tick"}
	return {
		"id": str(p.get("id", "")),
		"emoji": str(p.get("emoji", ":fire:")),
		"glyph": str(p.get("glyph", "🔥")),
		"text": str(p.get("text", "Catch me!")),
		"sfx": str(p.get("sfx", "roulette_tick")),
	}


## Resolves an incoming T.TAUNT payload into display text + sfx.
static func resolve_taunt_packet(d: Dictionary) -> Dictionary:
	var pid := str(d.get("id", ""))
	if pid != "":
		var p := preset_by_id(pid)
		if not p.is_empty():
			return {"glyph": str(p.get("glyph", "🔥")), "text": str(p.get("text", "")), "sfx": str(p.get("sfx", "roulette_tick"))}
	var emj := str(d.get("emoji", ":fire:"))
	return {"glyph": emoji_glyph(emj), "text": str(d.get("text", "")), "sfx": "roulette_tick"}


static func ping_tier(rtt_ms: float) -> String:
	if rtt_ms < 80.0:
		return "good"
	if rtt_ms <= 160.0:
		return "fair"
	return "bad"


static func ping_bars(rtt_ms: float) -> int:
	if rtt_ms < 80.0:
		return 3
	if rtt_ms <= 160.0:
		return 2
	return 1


static func preset_avatar(id: String) -> Dictionary:
	for p: Dictionary in avatars_cfg().get("presets", []):
		if str(p.get("id", "")) == id:
			return p
	var list: Array = avatars_cfg().get("presets", [])
	return list[0] if not list.is_empty() else {"id": "helmet_green", "label": "Touge Helmet", "glyph": "🪖", "icon": "helmet", "tone": "green"}
