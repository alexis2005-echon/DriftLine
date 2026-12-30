class_name PopupPool
extends RefCounted
## UI-03 popups: tiers, styling and the pool rules. Pure logic; the HUD draws what this returns.
##  - drift tiers OK / GREAT / PERFECT by the points of the drift that was just banked;
##  - penalties SLOWED (wall contact), BUMP (car contact) and HIT (control lost), all warn red;
##  - each popup lives life_s (0.8 s): pops in (scale 0.6 to 1 over pop_in_s), floats up, fades out;
##  - at most max_visible (3) at once, a new popup replaces the oldest; never allocated per frame (fixed slots);
##  - Reduced motion: no pop-in scale and no float, the text still shows and fades.
## Config: data/feedback.json "popups".

const KINDS := ["OK", "GREAT", "PERFECT", "SLOWED", "BUMP", "LEAVES", "SMACK", "GUTTER", "HIT", "RUB", "CRASH"]

var cfg: Dictionary = {}
var slots: Array[Dictionary] = []     # fixed size max_visible: {active, kind, text, age}
var _next := 0


func configure(popup_cfg: Dictionary) -> void:
	cfg = popup_cfg
	slots.clear()
	for i in int(cfg.get("max_visible", 3)):
		slots.append({"active": false, "kind": "", "text": "", "age": 0.0})
	_next = 0


## Drift tier for the points banked by one drift chain.
static func drift_tier(points: float, popup_cfg: Dictionary) -> String:
	if points >= float(popup_cfg.get("perfect_pts", 800.0)):
		return "PERFECT"
	if points >= float(popup_cfg.get("great_pts", 300.0)):
		return "GREAT"
	return "OK"


## Style of a kind: {size (type-scale px), color (a UiTheme token), penalty}.
static func style(kind: String, colorblind: bool = false) -> Dictionary:
	if colorblind:
		var cb: Dictionary = UiTheme.cb_palette()
		match kind:
			"PERFECT":
				return {"size": 56, "color": cb.perfect, "penalty": false}
			"GREAT":
				return {"size": 34, "color": cb.great, "penalty": false}
			"RUB":
				return {"size": 30, "color": cb.penalty, "penalty": true}
			"CRASH":
				return {"size": 56, "color": cb.penalty, "penalty": true}
			"SLOWED", "BUMP", "LEAVES", "HIT":
				return {"size": 34, "color": cb.penalty, "penalty": true}
	match kind:
		"PERFECT", "NEAR MISS":
			return {"size": 56, "color": UiTheme.YELLOW, "penalty": false}
		"GREAT":
			return {"size": 34, "color": UiTheme.BOOST_TEXT, "penalty": false}
		"SMACK":
			return {"size": 34, "color": UiTheme.YELLOW, "penalty": false}
		"GUTTER":
			return {"size": 34, "color": UiTheme.BOOST_TEXT, "penalty": false}
		"RUB":
			return {"size": 30, "color": UiTheme.RED_TEXT, "penalty": true}
		"CRASH":
			return {"size": 56, "color": UiTheme.RED_TEXT, "penalty": true}
		"SLOWED", "BUMP", "LEAVES", "HIT":
			return {"size": 34, "color": UiTheme.RED_TEXT, "penalty": true}
	return {"size": 30, "color": UiTheme.WHITE, "penalty": false}


## The shape that comes with a popup kind (colour is never the only carrier): burst, diamond or a triangle with "!".
static func shape(kind: String) -> String:
	match kind:
		"PERFECT", "NEAR MISS":
			return "burst"
		"SLOWED", "BUMP", "LEAVES", "HIT", "RUB", "CRASH":
			return "tri"
	return "diamond"


func visible_count() -> int:
	var n := 0
	for s in slots:
		if s.active:
			n += 1
	return n


## Starts a popup. Reuses a free slot, else replaces the oldest. Returns the slot index. A penalty that is still showing is
## held at full size instead of being shown a second time.
func push(kind: String, text: String) -> int:
	if bool(style(kind).penalty):
		for i in slots.size():
			if slots[i].active and slots[i].kind == kind:
				slots[i].age = minf(float(slots[i].age), float(cfg.get("pop_in_s", 0.12)))
				return i
	var pick := -1
	for i in slots.size():
		if not slots[i].active:
			pick = i
			break
	if pick < 0:   # all busy: replace the oldest
		var oldest := -1.0
		for i in slots.size():
			if slots[i].age > oldest:
				oldest = slots[i].age
				pick = i
	slots[pick] = {"active": true, "kind": kind, "text": text, "age": 0.0}
	return pick


func tick(dt: float) -> void:
	var life := float(cfg.get("life_s", 0.8))
	for s in slots:
		if s.active:
			s.age += dt
			if s.age >= life:
				s.active = false


## Draw state of a slot: {scale, rise (0..1 of the float distance), alpha}.
func pose(i: int, reduced_motion: bool) -> Dictionary:
	var s: Dictionary = slots[i]
	var life := float(cfg.get("life_s", 0.8))
	var pop := float(cfg.get("pop_in_s", 0.12))
	var t := clampf(float(s.age) / life, 0.0, 1.0)
	var sc := 1.0
	var rise := t
	if reduced_motion:
		sc = 1.0
		rise = 0.0
	elif float(s.age) < pop:
		sc = lerpf(float(cfg.get("pop_from", 0.6)), 1.0, float(s.age) / pop)
	var alpha := 1.0 - smoothstep(0.55, 1.0, t)
	return {"scale": sc, "rise": rise, "alpha": alpha}
