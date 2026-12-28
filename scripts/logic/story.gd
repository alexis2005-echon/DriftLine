class_name Story
extends RefCounted
## GDM-16: who says what. Pure. Every word is in data/story.json. A scene plays once; seen scenes stay in profile.campaign.

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/story.json")
	return _cfg


static func speaker(id: String) -> Dictionary:
	return config().speakers.get(id, {"name": id.capitalize(), "role": "", "color": "#FFFFFF"})


## [[speaker, text], ...]; empty when there is no such scene.
static func scene(id: String) -> Array:
	return config().scenes.get(id, [])


static func seen(p: Profile, id: String) -> bool:
	return p.campaign.seen.has(id)


static func mark(p: Profile, id: String) -> void:
	if not seen(p, id):
		p.campaign.seen.append(id)


## Scenes to show before an event, in order, without the ones already seen.
static func before(p: Profile, event_id: String) -> Array[String]:
	var out: Array[String] = []
	var no := Campaign.chapter_no(event_id)
	for id: String in ["ch%d_open" % no, event_id + "_before"]:
		if not scene(id).is_empty() and not seen(p, id):
			out.append(id)
	return out


## Scenes after an event that was won for the first time.
static func after(p: Profile, event_id: String) -> Array[String]:
	var out: Array[String] = []
	if not Campaign.cleared(p, event_id):
		return out
	var ids: Array[String] = [event_id + "_after"]
	if event_id.ends_with(Campaign.KING):
		ids.append("ch%d_close" % Campaign.chapter_no(event_id))
	for id in ids:
		if not scene(id).is_empty() and not seen(p, id):
			out.append(id)
	return out


## The radio line of an event at a moment ("start" | "final"): [speaker, text], or [].
static func radio(event_id: String, when: String) -> Array:
	for l: Array in config().radio.get(event_id, []):
		if l[0] == when:
			return [l[1], l[2]]
	return []
