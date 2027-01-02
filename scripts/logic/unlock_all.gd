class_name UnlockAll
extends RefCounted
## The test build "DriftLine Unlocked" (export preset with the feature unlock_all, its own package name and save): every
## car, tier, story event, look and part is open, and the story is complete with every star. Records are not filled in.
## The normal build never has the feature, and a release export ignores it.

const LEVEL := 50
const DD := 99000000
const GOLD := 999000
const SPARES := 30          # of every part at every tier
const EXTRAS := 99          # packages, roulette tickets, kit tokens

static var forced := false   # tests only


static func on() -> bool:
	return forced or (OS.has_feature("unlock_all") and OS.is_debug_build())   # never in a release export


## Fills the profile up. Safe to run at every start: nothing is added twice.
static func apply(p: Profile) -> void:
	p.level = mini(LEVEL, int(Config.economy.xp.level_cap))
	p.xp = 0
	p.wallet.grant(DD - p.wallet.dd, GOLD - p.wallet.gold, "unlock all")
	for c: CarStats in Config.roster:
		if not p.owned.has(c.id):
			p.owned.append(c.id)
	for t: String in Config.tiers.order:
		if not p.licences.has(t):
			p.licences.append(t)
	for s: CarStats in Config.specials:
		if not p.unlocked_vehicles.has(s.key):
			p.unlocked_vehicles.append(s.key)
	for k: String in Config.kits_by_id:
		if not p.owned_kits.has(k):
			p.owned_kits.append(k)
	for d: Dictionary in CarDecals.data().decals:
		if int(d.price) > 0 and not p.owned_decals.has(str(d.id)):
			p.owned_decals.append(str(d.id))
	for u: Dictionary in Underglow.items():
		var uid := str(u.get("id", ""))
		if uid != "" and not p.owned_underglows.has(uid):
			p.owned_underglows.append(uid)
	for id: String in JsonData.load_file("res://data/paint.json").liveries:
		if not p.liveries.has(id):
			p.liveries.append(id)
	for t: Dictionary in Trophies.config().trophies:   # the looks that open with Driver Rank
		if not p.trophies.has(str(t.id)):
			p.trophies[str(t.id)] = int(Time.get_unix_time_from_system())
	_parts(p)
	p.parts_packages = maxi(p.parts_packages, EXTRAS)
	p.roulette_tickets = maxi(p.roulette_tickets, EXTRAS)
	p.kit_tokens = maxi(p.kit_tokens, EXTRAS)
	p.tutorial_done = true
	for id: String in LessonRule.ids():
		Story.mark(p, Ftue.lesson_mark(id))
	for mark: String in [Ftue.COURSE, Ftue.COURSE_PAID, Ftue.COURSE_OFFERED, ShopTour.DONE]:
		Story.mark(p, mark)
	for page: Dictionary in Campaign.pages():
		for e: Dictionary in page.events:
			p.campaign.stars[e.id] = Campaign.ALL
	for id: String in Story.config().scenes:
		Story.mark(p, id)


static func _parts(p: Profile) -> void:
	var have := {}
	for t: Dictionary in p.part_tokens:
		var key := "%s|%s" % [t.part, t.tier]
		have[key] = int(have.get(key, 0)) + 1
	for part: String in Config.parts.slots:
		for tier: String in Config.parts.tiers:
			for i in SPARES - int(have.get("%s|%s" % [part, tier], 0)):
				p.part_tokens.append({"part": part, "tier": tier})
