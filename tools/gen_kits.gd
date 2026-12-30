extends SceneTree
## Dev tool (PCU-05): writes data/kits.json (69 cars x Minimal, Sport, Widebody = 207 kits) from the table below, bakes every
## kit to assets/kits/<id>.res and checks the fit: triangles, clearance to the tyres, lamps left visible, no edge off the
## metal. Exit code 1 on any problem. Run after a car GLB, a recipe or scripts/cars/kit_mesh.gd changed:
##   godot --headless --path . --script res://tools/gen_kits.gd            (add -- ids=6,46 to bake only these cars; kits.json is then left alone)

## id | body shape | names | Minimal | Sport | Widebody. One letter per part, see the maps below.
## Minimal: lip, skirts, rear, tail. Sport: bumper, skirts, fins, aero, hood. Widebody: flares, bumper, skirts, fins, aero.
const TABLE: Array[String] = [
	"1|compact sedan|Fledge/Wingbeat/Stormfront|ctp0|ts2L0|rgw4P",
	"2|small roadster, hardtop|Russet/Foxfire/Ninefold|srcd|br3Pv|tvp4D",
	"3|80s square coupe|Ante/Double Down/High Roller|flp0|sr2D0|bds4D",
	"4|full-size sedan|Night Shift/Callout/Riot Line|klp0|bs3L0|sjw5D",
	"5|boxy 70s sedan|Sunday Best/Five Year Plan/Iron Harvest|flc0|br2D0|bjs4D",
	"6|upright hatch|Loose Change/Coin Flip/Jackpot|flpr|bs3R0|bdw5T",
	"7|mid-engine wedge coupe|Plum Branch/Skybreak/Stormscroll|vkpd|wc3Pn|rtc5G",
	"8|90s hatch|Draft/Crosswind/Gale Force|fkpr|ts2R0|bgw4R",
	"9|wedge coupe, glass hatch|First Turn/Full Spin/Whirlpool|btcd|sr3Dv|tvw5G",
	"10|light 80s hatch-coupe|Downhill/Hairpin/Summit King|flnd|bs2D0|bds4D",
	"11|60s muscle coupe|Dusty Road/Quickdraw/Long Rider|klpd|sr2Dl|tjw4D",
	"12|big slab-sided sedan|Pinstripe/Boardroom/Hostile Takeover|ctn0|ts3Lv|sgw5D",
	"13|upright 80s sedan|Signet/Duel at Dawn/Coat of Arms|flp0|br2L0|bdw5P",
	"14|sport coupe|Fledgling/Stoop/Apex Hunter|ctpd|ts3Lv|rvs5S",
	"15|hatch, factory roof spoiler|Static/Live Wire/Overload|bkpw|wf2G0|bvs5U",
	"16|rally sedan, factory wing|Dipper/Night Stage/Northern Crown|klnw|sf3E0|bgp5E",
	"17|curvy coupe, low hoop spoiler|Glint/Afterimage/Flashpoint|crpw|wr3Gv|rtp6E",
	"18|rounded coupe, factory wing|Half Shade/Long Shadow/Totality|vrcw|cr3E0|tdw4U",
	"19|long-nose 70s coupe|Ribbon/Court Dance/Warrior Crown|frpd|sr2Dv|rjs4D",
	"20|short wedge, mid-engine|Cobble/Alpine Stage/Hill Climber|kkcd|sc2Dn|sjc4G",
	"21|tiny mid-engine roadster|Feather/Quill/Full Plumage|srpd|bc3Ln|rvc5D",
	"22|smooth muscle coupe, lip wing|On the Rocks/Double Pour/Last Call|crpw|tr3Gv|rgw5E",
	"23|retro muscle fastback|Halter/Canter/Breakaway|ftpd|br3Dl|sdw5D",
	"24|winged long-nose muscle|Thermal/Updraft/Andes|vlpw|sr2El|tjs4E",
	"25|luxury coupe|Protocol/State Visit/Iron Mandate|ctnd|tr3Dv|rgw5D",
	"26|estate|Still Water/Cold Front/Icebreaker|klnr|sf4Bl|sjsxR",
	"27|round-roof coupe|Halo/Low Orbit/Gravity Well|crpd|br3D0|rvw5D",
	"28|mid-engine coupe|Dusk/Evening Star/Nightfall|vkpd|wc3Ln|rtc5G",
	"29|long-nose roadster|Pennant/Tilt/Jouster|srnd|cs3Dl|tjp5P",
	"30|rally sedan, factory wing|Tide Pearl/Riptide/Sea Dragon|btpw|cf4Gl|bvw6U",
	"31|wide fastback coupe|First Cut/Open Stance/Grandmaster|vtpd|cs3Pv|rgs6G",
	"32|square coupe, factory wing|Low Rumble/Thunderclap/Storm Drum|flcw|bs4Ev|sdw5U",
	"33|hatch-coupe, factory wing|Hairline/Honed Edge/Broadblade|fkpw|bf3G0|tvs4E",
	"34|open-top roadster shape|Ember Line/Red Shift/Scarlet Tide|vknd|wr4Lv|rvs5S",
	"35|rally hatch, roof spoiler|Curfew/Back Alley/Riot Act|bknw|cf3Ev|sgp6U",
	"36|broad modern muscle|Jab/Uppercut/Haymaker|btnd|cs4Ll|rgp6G",
	"37|muscle sedan|Good Cop/Shakedown/Heavy Hand|klnd|ts3Dl|bjw5D",
	"38|V8 sport coupe, factory wing|Overcast/Squall/Supercell|btpw|ts4Ev|svw6U",
	"39|grand tourer|Cufflink/Black Tie/Coronation|vrpd|tr4D0|rds5D",
	"40|mid-engine fastback|Waterline/Snapjaw/Death Roll|srpd|bc3Dn|tvc5P",
	"41|fast estate|First Snow/Slab Break/Whiteout|btpr|ts4Rv|bgw6T",
	"42|race coupe|Lone Wolf/Pack Hunt/Alpha Howl|kkp0|cf4Pl|bvp7S",
	"43|tall electric SUV|Lightwing/Six Wings/Archlight|ctpd|ts3D0|rdwxD",
	"44|heavy coupe, factory wing|Half Mask/Iron Club/Red Ogre|klcw|cs5Gl|sgs7U",
	"45|hot hatch, factory wing|Open Road/Lone Blade/Masterless|stnw|wr5Ev|bgw6U",
	"46|mid-engine, hoop spoiler|Visor/Crest/War Helm|vkcw|wc5En|rtc7U",
	"47|race coupe, high wing|Riveted/Gun Deck/Dreadnought|kknw|cf5El|svp7E",
	"48|retro muscle coupe|Raised Brow/Stand Ground/No Surrender|flnd|sr3Dl|bdw5D",
	"49|short grand tourer|Kid Glove/En Garde/Final Pace|vtpd|cr4Dl|rvp6D",
	"50|rear-engine coupe, high wing|Nock/Fletching/Broadhead|ckpw|cf4Gn|rvs6U",
	"51|mid-engine wedge|Cape/Lance Point/Arena|skcd|wf4Ln|btc6G",
	"52|long-nose grand tourer|Polish/Quicksilver/Silver Bullet|crnd|sr4Dl|tjs6D",
	"53|hybrid mid-engine coupe|Quiet Spirit/Spirit Gate/Great Bear|bkpd|tc5Ln|rvc7S",
	"54|heavy track coupe, factory wing|Calm Before/War Path/Battle Realm|bkcw|cs5El|bvp7E",
	"55|front-engine supercar|Whisper/Resonance/Old Forest|vkcd|tr5Pv|tts7S",
	"56|long-nose race coupe, wing|Warning Shake/Strike/Fangs Out|skpw|cf5Gl|rgp7U",
	"57|low mid-engine supercar|Anvil Cloud/Downburst/Storm Wall|vkpd|wc5Dn|tvc7D",
	"58|long-tail mid-engine supercar|Bandanna/High Noon/Last Stand|skcd|tc4Pn|rtc7S",
	"59|modern muscle fastback, lip wing|Trot/Gallop/Herd Breaker|btpw|ts4Gv|sds6E",
	"60|supercharged muscle coupe|Leash/Off Leash/Three Heads|bkpd|cs4Dl|btw6G",
	"61|faceted supercar, high wing|Raw Weave/Hex Core/Diamond Press|fkpw|cf5En|bvc7E",
	"62|heavy round supercar|Pedestal/Titan Step/World Bearer|crcd|tc4Dn|rgc6D",
	"63|low wedge supercar, factory wing|Soft Pedal/Minor Key/Grand Finale|vkpw|wc5Gn|stc7U",
	"64|hybrid supercar|Prologue/Podium Lap/Final Word|vkcd|wc5Dn|tvc7S",
	"65|mid-engine coupe, side blade|Warm-up Lap/Night Stint/Dawn Finish|ckcd|bf5Pn|sgp7G",
	"66|teardrop supercar, active wing|Balance Point/Leverage/Tipping Point|skpw|wc5En|tgc7E",
	"67|open-top hybrid supercar|Silk Thread/Web Trap/Orb Weaver|skpd|bc5Sn|tvp7S",
	"68|cab-forward supercar, wing|Faint Glow/Solar Wind/Polar Night|bkpw|tc5En|rvc7U",
	"69|electric supercar, tall wing|Ash/Rebirth/Sunfeather|vkpw|wf5Gn|rtp7E",
	"70|SUV patrol interceptor|Watchdog/Beat Duty/Task Force|klp0|bs3L0|sjw5D",
	"71|highway muscle sedan|Badge Check/Speed Trap/Highway Boss|supd|sf3Dv|bds5D",
	"72|autobahn pursuit coupe|Blue Flash/Autobahn Unit/Zero Pursuit|cupd|ts4Pv|rvs6S",
	"73|mid-engine pursuit supercar|Code Three/High Alert/Lockdown|vucd|wf5Pn|rtc7S",
	"74|aero hyper-interceptor|Siren Song/Red Line/Apex Authority|skpw|cf5En|tvp7E",
]
const LIP := {"f": "flat", "c": "curled", "s": "split", "k": "chin", "b": "corner", "v": "vee"}
const SLIM := {"t": "tapered", "k": "knife", "r": "rounded", "l": "level", "u": "upswept"}
const VALANCE := {"p": "plain", "n": "notched", "c": "corners"}
const SPLITTER := {"b": "blade", "t": "twin", "s": "shovel", "w": "winglet", "c": "canard"}
const SKIRT := {"s": "stepped", "r": "raked", "f": "finned", "c": "scooped", "w": "flat", "p": "sideblade"}
const FLARE := {"r": "round", "s": "square", "t": "swept", "b": "angular"}
const BUMPER := {"d": "deep", "g": "wide", "j": "chin", "t": "triple", "v": "vented"}
const VENT := {"v": "twin", "l": "louvred", "n": "nose"}
const LEVELS := ["minimal", "sport", "widebody"]
const RARITY := ["common", "rare", "epic"]

## Bonus bespoke kits beyond the three standard kits per car.
const EXTRA_KITS: Array[Dictionary] = [
	{
		"id": "42_gtr_widebody", "car": 42, "level": "widebody", "rarity": "epic", "name": "Wolfpack GT",
		"front": {"type": "vented", "height": 0.31, "out": 0.065, "blade": 0.088},
		"skirts": {"type": "flat", "height": 0.175, "out": 0.068, "rise": 0.015, "plank": 0.075},
		"rear": {"type": "diffuser", "height": 0.32, "out": 0.058, "fins": 5, "fin": 0.072},
		"aero": {"type": "gt", "lift": 0.33, "chord": 0.30, "span": 1.02},
		"vents": {"type": "louvred"},
		"flares": {"type": "square", "out": 0.112, "band": 0.130},
		"race_gt": true,
	},
]


func _init() -> void:
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("ids="):
			only = Array(a.substr(4).split(",")).map(func(s: String) -> int: return int(s))
	var kits: Array[Dictionary] = []
	for line in TABLE:
		kits.append_array(recipes(line))
	for ex in EXTRA_KITS:
		kits.append(ex.duplicate(true))
	var write := func() -> void:
		var text := "{\n  \"_comment\": \"PCU-05: three whole-car kits per roster car. Lengths in metres, hull space. Generated by tools/gen_kits.gd.\",\n  \"kits\": [\n"
		text += ",\n".join(kits.map(func(k: Dictionary) -> String: return "    " + JSON.stringify(k, "", false)))
		var f := FileAccess.open("res://data/kits.json", FileAccess.WRITE)
		f.store_string(text + "\n  ]\n}\n")
		f.close()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/kits"))
	var bad := 0
	var most := [0, 0, 0]
	var hull: KitHull
	var hull_id := 0
	for k in kits:
		var id := int(k.car)
		if not only.is_empty() and not only.has(id):
			continue
		if hull_id != id:
			hull = KitHull.for_car(id)
			hull_id = id
		var b := KitMesh.build(k, hull)
		if k.vents != null and not b.has_vents:
			k.vents = null   # this hood has scoops or stripes of its own
		var err := ResourceSaver.save(b.commit(), KitMesh.DIR % k.id, ResourceSaver.FLAG_COMPRESS)
		var lv := LEVELS.find(k.level)
		most[lv] = maxi(most[lv], b.tri_count())
		var notes := KitCheck.problems(b, hull)
		if err != OK:
			notes.append(error_string(err))
		bad += 1 if not notes.is_empty() else 0
		if not notes.is_empty() or not only.is_empty():
			print("%-12s %4d tris  %s" % [k.id, b.tri_count(), "; ".join(notes) if not notes.is_empty() else "ok"])
	if only.is_empty():
		write.call()
	print("%d recipes%s; most triangles %s; %d kits with problems" % [kits.size(), " written" if only.is_empty() else "", str(most), bad])
	quit(1 if bad > 0 else 0)


## The three recipes of one table line.
static func recipes(line: String) -> Array[Dictionary]:
	var col := line.split("|")
	var id := int(col[0])
	var shape := col[1]
	var names := col[2].split("/")
	var a := col[3]
	var b := col[4]
	var c := col[5]
	var low := shape.contains("mid-engine") or shape.contains("supercar") or shape.contains("roadster") or shape.contains("wedge")
	var tall := shape.contains("SUV")
	var big := shape.contains("muscle") or shape.contains("big ") or shape.contains("full-size") or shape.contains("heavy")
	var hk := 1.25 if tall else (0.9 if low else 1.0)
	var ok := 1.15 if big or tall else 1.0
	var m := {"id": "%d_minimal" % id, "car": id, "level": "minimal", "rarity": "common", "name": names[0],
		"front": {"type": LIP[a[0]], "height": _r(0.075 * hk), "out": _r(0.032 * ok)},
		"skirts": {"type": SLIM[a[1]], "height": _r(0.08 * hk), "out": _r(0.022 * ok)},
		"rear": {"type": VALANCE[a[2]], "height": _r(0.08 * hk), "out": _r(0.026 * ok)},
		"aero": null, "vents": null, "flares": null}
	if a[3] == "d":
		m.aero = {"type": "ducktail", "lift": _r(0.035 * ok), "length": 0.015, "run": 0.2}
	elif a[3] == "r":
		m.aero = {"type": "roof_lip", "lift": 0.012, "length": 0.06, "run": 0.14}
	var s := {"id": "%d_sport" % id, "car": id, "level": "sport", "rarity": "rare", "name": names[1],
		"front": {"type": SPLITTER[b[0]], "height": _r(0.2 * hk), "out": _r(0.035 * ok), "blade": {"b": 0.07, "t": 0.06, "s": 0.075, "w": 0.075, "c": 0.055}[b[0]]},
		"skirts": _skirt(b[1], 0.13 * hk, 0.035 * ok, 0.03),
		"rear": {"type": "diffuser", "height": _r(0.23 * hk), "out": _r(0.035 * ok), "fins": int(b[2]), "fin": 0.035},
		"aero": _aero(b[3], false, ok), "vents": null if b[4] == "0" else {"type": VENT[b[4]]}, "flares": null}
	var fo: float = {"r": 0.095, "s": 0.09, "t": 0.095, "b": 0.1}[c[0]] * (1.0 if ok == 1.0 else 1.08)
	var w := {"id": "%d_widebody" % id, "car": id, "level": "widebody", "rarity": "epic", "name": names[2],
		"front": {"type": BUMPER[c[1]], "height": _r(0.3 * hk), "out": _r(0.055 * ok), "blade": {"d": 0.07, "g": 0.08, "j": 0.06, "t": 0.07, "v": 0.075}[c[1]]},
		"skirts": _skirt(c[2], 0.17 * hk, 0.06 * ok, 0.05 if c[2] != "w" else 0.08),
		"rear": {"type": "diffuser", "height": _r(0.32 * hk), "out": _r(0.055 * ok), "fins": 3 if c[3] == "x" else int(c[3]), "fin": 0.07},
		"aero": _aero(c[4], true, ok), "vents": null,
		"flares": {"type": FLARE[c[0]], "out": _r(fo), "band": _r({"r": 0.12, "s": 0.115, "t": 0.115, "b": 0.115}[c[0]])}}
	if c[3] == "x":
		w.rear["keel"] = true
	return [m, s, w]


static func _skirt(code: String, height: float, out: float, plank: float) -> Dictionary:
	return {"type": SKIRT[code], "height": _r(height), "out": _r(out), "rise": {"r": 0.07, "s": 0.0, "c": 0.02}.get(code, 0.015), "plank": plank}


static func _aero(code: String, wide: bool, k: float) -> Variant:
	match code:
		"D":
			return {"type": "ducktail", "lift": _r((0.13 if wide else 0.08) * k), "length": 0.05 if wide else 0.03, "run": 0.34 if wide else 0.26}
		"L":
			return {"type": "low", "lift": 0.11, "chord": 0.2, "span": 0.8}
		"P":
			return {"type": "pedestal", "lift": 0.24 if wide else 0.18, "chord": 0.26 if wide else 0.22, "span": 0.94 if wide else 0.86}
		"S":
			return {"type": "swan", "lift": 0.27 if wide else 0.2, "chord": 0.27 if wide else 0.22, "span": 0.98 if wide else 0.88}
		"G":
			return {"type": "gt", "lift": 0.3, "chord": 0.29, "span": 1.0} if wide else {"type": "factory_lip", "lift": 0.035}
		"E":
			return {"type": "factory_plates"}
		"U":
			return {"type": "factory_second"}
		"R":
			return {"type": "roof", "lift": 0.03 if wide else 0.02, "length": 0.24 if wide else 0.15, "run": 0.2, "plates": true}
		"B":
			return {"type": "roof_split", "lift": 0.03, "length": 0.14, "run": 0.26}
		"T":
			return {"type": "roof_double", "lift": 0.02, "length": 0.16, "run": 0.2}
	return null


static func _r(v: float) -> float:
	return snappedf(v, 0.001)
