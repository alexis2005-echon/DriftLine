class_name CockpitInteriors
extends RefCounted
## GDM-34: the 12 low-poly 3D interiors built with MeshBuilder (quads, prisms, bars), matching
## docs/cockpit-rework/interiors_1.png and interiors_2.png. No maker badges or logos anywhere.

const NAMES: Array[String] = [
	"compact", "classic", "sport_import", "muscle", "saloon", "grand_tourer",
	"supercar", "racer", "hypercar", "electric", "worker", "kart",
]

const WHEEL_POS := Vector3(0.0, -0.33, -0.55)
const WHEEL_R := 0.175
const DIAL_Z := -0.72
const DIAL_Y := -0.295


static func style_of(interior: String) -> Dictionary:
	match interior:
		"compact":
			return {
				"dash": Color("#484e57"), "lower": Color("#2a2e35"), "pillar": Color("#23272e"),
				"roof": Color("#282c34"), "wheel": Color("#1b1e23"), "spoke": Color("#383e48"),
				"mirror_bg": Color("#2a2e35"), "mirror_edge": Color("#555c66"), "mirror_r": 28.0,
				"cluster_mode": 0, "status_mode": 3, "dial_bg": Color("#0a0d12"),
				"vent": "rect", "vents_n": 2, "flat_wheel": false, "wood": false, "roof_on": true,
			}
		"classic":
			return {
				"dash": Color("#7a4b25"), "lower": Color("#4e2f16"), "pillar": Color("#ddd6c8"),
				"roof": Color("#cfc6b6"), "wheel": Color("#8c5223"), "spoke": Color("#c8ccd2"),
				"mirror_bg": Color("#c8ccd2"), "mirror_edge": Color("#7c8088"), "mirror_r": 36.0,
				"cluster_mode": 0, "status_mode": 4, "dial_bg": Color("#0c0d10"),
				"vent": "round", "vents_n": 2, "flat_wheel": false, "wood": true, "roof_on": true,
			}
		"sport_import":
			return {
				"dash": Color("#262b33"), "lower": Color("#181b21"), "pillar": Color("#161920"),
				"roof": Color("#1a1d24"), "wheel": Color("#15181d"), "spoke": Color("#353b45"),
				"mirror_bg": Color("#1d2128"), "mirror_edge": Color("#454c57"), "mirror_r": 22.0,
				"cluster_mode": 1, "status_mode": 3, "dial_bg": Color("#080b10"),
				"vent": "rect", "vents_n": 2, "flat_wheel": false, "wood": false, "roof_on": true, "marker": Color("#d8382c"),
			}
		"muscle":
			return {
				"dash": Color("#2b231d"), "lower": Color("#1b1612"), "pillar": Color("#221c17"),
				"roof": Color("#1f1915"), "wheel": Color("#1a1613"), "spoke": Color("#a8adb5"),
				"mirror_bg": Color("#25201c"), "mirror_edge": Color("#8b8f96"), "mirror_r": 20.0,
				"cluster_mode": 0, "status_mode": 4, "dial_bg": Color("#0a0a0c"),
				"vent": "rect", "vents_n": 2, "flat_wheel": false, "wood": false, "roof_on": true,
			}
		"saloon":
			return {
				"dash": Color("#735c46"), "lower": Color("#4a3b2c"), "pillar": Color("#634f3d"),
				"roof": Color("#544334"), "wheel": Color("#3b2f24"), "spoke": Color("#6b5847"),
				"mirror_bg": Color("#4a3d31"), "mirror_edge": Color("#7a6856"), "mirror_r": 32.0,
				"cluster_mode": 0, "status_mode": 3, "dial_bg": Color("#0c0e12"),
				"vent": "slat", "vents_n": 2, "flat_wheel": false, "wood": false, "roof_on": true,
			}
		"grand_tourer":
			return {
				"dash": Color("#563222"), "lower": Color("#361e14"), "pillar": Color("#40251a"),
				"roof": Color("#331d14"), "wheel": Color("#281710"), "spoke": Color("#b5bcc4"),
				"mirror_bg": Color("#3b2217"), "mirror_edge": Color("#8c6b58"), "mirror_r": 34.0,
				"cluster_mode": 0, "status_mode": 3, "dial_bg": Color("#090b0f"),
				"vent": "round", "vents_n": 3, "flat_wheel": false, "wood": false, "roof_on": true,
			}
		"supercar":
			return {
				"dash": Color("#1d2128"), "lower": Color("#12151b"), "pillar": Color("#15181f"),
				"roof": Color("#14171d"), "wheel": Color("#14171d"), "spoke": Color("#2b303a"),
				"mirror_bg": Color("#181b22"), "mirror_edge": Color("#4b5260"), "mirror_r": 14.0,
				"cluster_mode": 1, "status_mode": 3, "dial_bg": Color("#07090e"),
				"vent": "blade", "vents_n": 2, "flat_wheel": true, "wood": false, "roof_on": true, "angled": true,
			}
		"racer":
			return {
				"dash": Color("#23272e"), "lower": Color("#171a20"), "pillar": Color("#cfd5de"),
				"roof": Color("#1c2026"), "wheel": Color("#16191e"), "spoke": Color("#2d323b"),
				"mirror_bg": Color("#1a1d24"), "mirror_edge": Color("#5a6270"), "mirror_r": 12.0,
				"cluster_mode": 2, "status_mode": 3, "dial_bg": Color("#080c12"),
				"vent": "none", "vents_n": 0, "flat_wheel": true, "wood": false, "roof_on": true, "rollcage": true, "marker": Color("#f0c824"),
			}
		"hypercar":
			return {
				"dash": Color("#181b22"), "lower": Color("#101218"), "pillar": Color("#12151b"),
				"roof": Color("#101218"), "wheel": Color("#151820"), "spoke": Color("#2b303c"),
				"mirror_bg": Color("#14171e"), "mirror_edge": Color("#3f4756"), "mirror_r": 12.0,
				"cluster_mode": 2, "status_mode": 3, "dial_bg": Color("#060910"),
				"vent": "blade", "vents_n": 2, "flat_wheel": true, "yoke": true, "wood": false, "roof_on": true, "angled": true,
			}
		"electric":
			return {
				"dash": Color("#e4e8ee"), "lower": Color("#c8cfd8"), "pillar": Color("#dce1e8"),
				"roof": Color("#cfd5de"), "wheel": Color("#262b34"), "spoke": Color("#9ca4b0"),
				"mirror_bg": Color("#d8dde5"), "mirror_edge": Color("#8b94a2"), "mirror_r": 28.0,
				"cluster_mode": 2, "status_mode": 3, "dial_bg": Color("#0d131d"),
				"vent": "slat", "vents_n": 1, "flat_wheel": true, "wood": false, "roof_on": true,
			}
		"worker":
			return {
				"dash": Color("#545b52"), "lower": Color("#383d36"), "pillar": Color("#484f46"),
				"roof": Color("#3e443d"), "wheel": Color("#222521"), "spoke": Color("#40463e"),
				"mirror_bg": Color("#3c423b"), "mirror_edge": Color("#6b7368"), "mirror_r": 16.0,
				"cluster_mode": 0, "status_mode": 3, "dial_bg": Color("#e4e2d8"),
				"vent": "rect", "vents_n": 2, "flat_wheel": false, "wood": false, "roof_on": true, "switches": true,
			}
		"kart":
			return {
				"dash": Color("#22262e"), "lower": Color("#171a20"), "pillar": Color("#22262e"),
				"roof": Color("#22262e"), "wheel": Color("#181b21"), "spoke": Color("#3b414c"),
				"mirror_bg": UiTheme.INK, "mirror_edge": UiTheme.HUD_LINE, "mirror_r": RearMirror.RADIUS,
				"cluster_mode": 2, "status_mode": 3, "dial_bg": Color("#0a0e14"),
				"vent": "none", "vents_n": 0, "flat_wheel": true, "wood": false, "roof_on": false,
			}
		_:
			return style_of("saloon")


## Rule 7: plain grey F/D, metal C/B, paint colour A/S; police blue for police; neon pink for Lumen.
static func trim_color(car_id: int, paint: Color, kit: String, is_police: bool) -> Color:
	if is_police or kit == "police":
		return Color("#2b6de0")
	if car_id == 106 or kit == "neon":
		return Color("#ff38a8")
	var tier := Config.car(car_id).tier if Config.has_car(car_id) else "D"
	match tier:
		"F", "D": return Color("#7b828c")
		"C", "B": return Color("#b8c0ca")
		"A", "S": return paint
		_: return Color("#7b828c")


## Builds the fixed interior mesh (dash, binnacle, vents, trim, pillars, roof, bonnet, equipment).
## Returns layout rects/positions for the shader quads and labels.
static func build_fixed(mb: MeshBuilder, interior: String, seat_x: float, car_w: float, trim: Color, paint: Color, bonnet_slices: Array, equip: Dictionary) -> Dictionary:
	var st := style_of(interior)
	var dash: Color = st.dash
	var lower: Color = st.lower
	var pillar: Color = st.pillar
	var roof: Color = st.roof
	# Shift car-centred parts by -seat_x so wheel/dials sit straight ahead of the eye (x = 0)
	var cx := -seat_x
	var hw := clampf(car_w * 0.5, 0.72, 1.15)
	var is_kart := interior == "kart"
	# Status screen goes towards the car centre; turbo pod sits on the outer side (both inside |x| <= 0.36 for tap HUD clearance)
	var inner_sgn := 1.0 if seat_x < -0.02 else -1.0
	if is_kart:
		inner_sgn = 1.0

	if is_kart:
		_build_kart_body(mb, paint, dash, trim)
	else:
		_build_dash(mb, interior, st, cx, hw, dash, lower, trim)
		_build_pillars_and_roof(mb, st, cx, hw, pillar, roof, trim)
		_build_bonnet(mb, cx, paint, bonnet_slices)
		_build_equipment(mb, cx, hw, inner_sgn, dash, trim, equip)

	var status_x := inner_sgn * 0.255
	var turbo_x := -inner_sgn * 0.255
	if is_kart:
		return {
			"cluster_pos": Vector3(0.0, 0.015, 0.022),   # mounted on the wheel hub!
			"cluster_size": Vector2(0.115, 0.068),
			"cluster_on_wheel": true,
			"status_pos": Vector3(0.24, -0.34, -0.68),
			"status_size": Vector2(0.155, 0.088),
			"turbo_pos": Vector3(-0.24, -0.34, -0.68),
			"turbo_size": Vector2(0.085, 0.085),
			"speed_pos": Vector3(-0.016, 0.008, 0.026),
			"gear_pos": Vector3(0.036, 0.008, 0.026),
			"equip_pos": Vector3.ZERO,
		}
	var c_size := Vector2(0.28, 0.118) if int(st.cluster_mode) == 2 else Vector2(0.26, 0.118)
	var s_size := Vector2(0.155, 0.084) if int(st.status_mode) == 3 else Vector2(0.135, 0.068)
	var sp_x := 0.0 if int(st.cluster_mode) != 2 else 0.032
	var gr_x := 0.0 if int(st.cluster_mode) != 2 else -0.068
	var sp_y := DIAL_Y - 0.012 if int(st.cluster_mode) != 2 else DIAL_Y - 0.004
	var gr_y := DIAL_Y + 0.022 if int(st.cluster_mode) == 0 else (DIAL_Y - 0.038 if int(st.cluster_mode) == 1 else DIAL_Y - 0.004)
	return {
		"cluster_pos": Vector3(0.0, DIAL_Y, DIAL_Z),
		"cluster_size": c_size,
		"cluster_on_wheel": false,
		"status_pos": Vector3(status_x, DIAL_Y + 0.004, DIAL_Z + 0.004),
		"status_size": s_size,
		"turbo_pos": Vector3(turbo_x, DIAL_Y + 0.006, DIAL_Z + 0.006),
		"turbo_size": Vector2(0.088, 0.088),
		"speed_pos": Vector3(sp_x, sp_y, DIAL_Z + 0.005),
		"gear_pos": Vector3(gr_x, gr_y, DIAL_Z + 0.005),
		"equip_pos": Vector3(inner_sgn * 0.24, -0.205, DIAL_Z - 0.02),
	}


static func _build_dash(mb: MeshBuilder, interior: String, st: Dictionary, cx: float, hw: float, dash: Color, lower: Color, trim: Color) -> void:
	var x_l := cx - hw * 1.06
	var x_r := cx + hw * 1.06
	var top_y := -0.232          # ~73% down the screen at z = -0.88
	var front_y := -0.255
	var lip_y := -0.268
	var bot_y := -0.56
	var z_far := -1.04
	var z_mid := -0.80
	var z_near := -0.735

	# Sculpted sloped dash top (quads, not a plain box)
	mb.quad(Vector3(x_l, front_y, z_far), Vector3(x_r, front_y, z_far), Vector3(x_r, top_y, z_mid), Vector3(x_l, top_y, z_mid), dash)
	mb.quad(Vector3(x_l, top_y, z_mid), Vector3(x_r, top_y, z_mid), Vector3(x_r, lip_y, z_near), Vector3(x_l, lip_y, z_near), dash.darkened(0.08))
	# Angled dash face & knee bolster
	mb.quad(Vector3(x_l, lip_y, z_near), Vector3(x_r, lip_y, z_near), Vector3(x_r, bot_y, z_near + 0.05), Vector3(x_l, bot_y, z_near + 0.05), lower)
	# Tier-coloured horizontal trim bar across the dash face
	mb.quad(Vector3(x_l + 0.04, -0.342, z_near + 0.012), Vector3(x_r - 0.04, -0.342, z_near + 0.012),
		Vector3(x_r - 0.04, -0.358, z_near + 0.014), Vector3(x_l + 0.04, -0.358, z_near + 0.014), trim)

	# Sculpted instrument binnacle / cowl (arched trapezoid over the dials at x = 0)
	var cw := 0.175 if int(st.cluster_mode) == 2 else 0.165
	var ch := -0.205 if interior != "electric" else -0.222
	var cowl := dash.darkened(0.14)
	mb.quad(Vector3(-cw * 0.85, ch, z_mid), Vector3(cw * 0.85, ch, z_mid), Vector3(cw * 0.90, ch + 0.008, z_near + 0.025), Vector3(-cw * 0.90, ch + 0.008, z_near + 0.025), cowl)
	mb.quad(Vector3(-cw * 1.12, top_y, z_mid), Vector3(-cw * 0.85, ch, z_mid), Vector3(-cw * 0.90, ch + 0.008, z_near + 0.025), Vector3(-cw * 1.12, lip_y, z_near), cowl.darkened(0.1))
	mb.quad(Vector3(cw * 0.85, ch, z_mid), Vector3(cw * 1.12, top_y, z_mid), Vector3(cw * 1.12, lip_y, z_near), Vector3(cw * 0.90, ch + 0.008, z_near + 0.025), cowl.darkened(0.1))

	# Interior-specific vents & accents
	var vent_type := str(st.get("vent", "rect"))
	var v_col := Color("#16191f")
	var v_xs := [cx - hw * 0.72, cx + hw * 0.72]
	if int(st.get("vents_n", 2)) == 3:
		v_xs.append(cx)
	for vx: float in v_xs:
		if absf(vx) < 0.36:
			continue   # keep clear of cluster, status & turbo readouts
		if vent_type == "round":
			mb.prism(vx, z_near + 0.008, -0.312, 0.014, 0.036, 0.032, 8, trim)
			mb.prism(vx, z_near + 0.014, -0.310, 0.008, 0.026, 0.026, 8, v_col)
		elif vent_type == "rect" or vent_type == "slat":
			var vw := 0.14 if vent_type == "slat" else 0.10
			mb.quad(Vector3(vx - vw * 0.5, -0.285, z_near + 0.010), Vector3(vx + vw * 0.5, -0.285, z_near + 0.010),
				Vector3(vx + vw * 0.5, -0.328, z_near + 0.014), Vector3(vx - vw * 0.5, -0.328, z_near + 0.014), v_col)
			mb.quad(Vector3(vx - vw * 0.46, -0.303, z_near + 0.015), Vector3(vx + vw * 0.46, -0.303, z_near + 0.015),
				Vector3(vx + vw * 0.46, -0.310, z_near + 0.016), Vector3(vx - vw * 0.46, -0.310, z_near + 0.016), trim)
		elif vent_type == "blade":
			# Angular supercar/hypercar diagonal accent blade
			var sgn := signf(vx - cx)
			mb.quad(Vector3(vx - sgn * 0.07, -0.275, z_near + 0.012), Vector3(vx + sgn * 0.07, -0.315, z_near + 0.012),
				Vector3(vx + sgn * 0.07, -0.335, z_near + 0.016), Vector3(vx - sgn * 0.07, -0.295, z_near + 0.016), trim)

	# Worker rocker switches (yellow & red toggle bank) or Racer kill switch
	if bool(st.get("switches", false)):
		var sx := cx - hw * 0.55
		for k in 3:
			var sc := Color("#e8c830") if k == 0 else (Color("#d63228") if k == 1 else Color("#282c32"))
			mb.box(Vector3(sx + k * 0.042, -0.385, z_near + 0.02), Vector3(0.026, 0.036, 0.018), sc)
	if bool(st.get("rollcage", false)):
		# Racer red kill-switch on outer dash + coloured toggle bank on inner dash
		mb.box(Vector3(cx - hw * 0.68, -0.305, z_near + 0.015), Vector3(0.055, 0.032, 0.018), Color("#d62828"))
		for k in 4:
			var tc: Color = [Color("#d62828"), Color("#e8c830"), Color("#2888e0"), Color("#28b858")][k]
			mb.box(Vector3(cx + hw * 0.55 + k * 0.034, -0.305, z_near + 0.015), Vector3(0.022, 0.028, 0.016), tc)

	# Door cards / window sills on left & right edges
	for s: float in [-1.0, 1.0]:
		var sx := cx + s * hw * 1.02
		mb.quad(Vector3(sx, -0.28, -0.95), Vector3(sx, -0.28, 0.15), Vector3(sx, -0.58, 0.15), Vector3(sx, -0.58, -0.95), lower.darkened(0.12))


static func _build_pillars_and_roof(mb: MeshBuilder, st: Dictionary, cx: float, hw: float, pillar: Color, roof: Color, trim: Color) -> void:
	var pw := 0.068
	var is_racer := bool(st.get("rollcage", false))
	for s: float in [-1.0, 1.0]:
		var b_out := Vector3(cx + s * hw * 1.02, -0.26, -0.96)
		var b_in := Vector3(cx + s * (hw * 1.02 - pw), -0.26, -0.96)
		var t_out := Vector3(cx + s * hw * 0.74, 0.56, -0.52)
		var t_in := Vector3(cx + s * (hw * 0.74 - pw * 0.9), 0.56, -0.52)
		mb.quad(b_out, b_in, t_in, t_out, pillar)
		mb.quad(b_in, Vector3(b_in.x, b_in.y, b_in.z + 0.08), Vector3(t_in.x, t_in.y, t_in.z + 0.08), t_in, pillar.darkened(0.18))
		if is_racer:
			# Inner tubular roll-cage bar alongside the A-pillar
			var rb0 := b_in + Vector3(-s * 0.055, 0.0, 0.04)
			var rb1 := t_in + Vector3(-s * 0.055, -0.02, 0.04)
			var bar_dir := (rb1 - rb0).normalized()
			var side_v := Vector3(0.022, 0.0, 0.0)
			mb.quad(rb0 - side_v, rb0 + side_v, rb1 + side_v, rb1 - side_v, trim)
	# Roof header bar
	var rx := hw * 0.80
	mb.quad(Vector3(cx - rx, 0.54, -0.56), Vector3(cx + rx, 0.54, -0.56),
		Vector3(cx + rx, 0.58, -0.22), Vector3(cx - rx, 0.58, -0.22), roof)
	mb.quad(Vector3(cx - rx, 0.50, -0.56), Vector3(cx + rx, 0.50, -0.56),
		Vector3(cx + rx, 0.54, -0.56), Vector3(cx - rx, 0.54, -0.56), roof.darkened(0.15))


## Sampled bonnet loft (from CarController mesh slices in eye space), shifted to car centre cx.
static func _build_bonnet(mb: MeshBuilder, cx: float, paint: Color, slices: Array) -> void:
	if slices.size() < 2:
		# Fallback default bonnet
		slices = [
			{"z": -1.15, "y": -0.26, "hw": 0.72},
			{"z": -1.55, "y": -0.29, "hw": 0.68},
			{"z": -1.95, "y": -0.34, "hw": 0.60},
			{"z": -2.30, "y": -0.41, "hw": 0.48},
		]
	for i in slices.size() - 1:
		var a: Dictionary = slices[i]
		var b: Dictionary = slices[i + 1]
		var col := paint.darkened(0.025 * i)
		var ha := float(a.hw)
		var hb := float(b.hw)
		# Slight centre crown for sculpted low-poly look
		var ca := Vector3(cx, float(a.y) + 0.016, float(a.z))
		var cb := Vector3(cx, float(b.y) + 0.012, float(b.z))
		var la := Vector3(cx - ha, float(a.y), float(a.z))
		var lb := Vector3(cx - hb, float(b.y), float(b.z))
		var ra := Vector3(cx + ha, float(a.y), float(a.z))
		var rb := Vector3(cx + hb, float(b.y), float(b.z))
		mb.quad(la, ca, cb, lb, col)
		mb.quad(ca, ra, rb, cb, col)


static func _build_equipment(mb: MeshBuilder, cx: float, hw: float, inner_sgn: float, dash: Color, trim: Color, equip: Dictionary) -> void:
	if bool(equip.get("police", false)):
		# Police dash radio housing + static screen graphic (0 extra draw calls) + under-roof lightbar bracket
		var ex := inner_sgn * 0.24
		var ez := DIAL_Z - 0.03
		mb.box(Vector3(ex, -0.205, ez), Vector3(0.145, 0.088, 0.028), Color("#151820"))
		mb.box(Vector3(ex, -0.255, ez), Vector3(0.032, 0.032, 0.024), Color("#1e222a"))
		mb.quad(Vector3(ex - 0.064, -0.168, ez + 0.015), Vector3(ex + 0.064, -0.168, ez + 0.015),
			Vector3(ex + 0.064, -0.240, ez + 0.015), Vector3(ex - 0.064, -0.240, ez + 0.015), Color("#0b1830"))
		mb.quad(Vector3(ex - 0.056, -0.204, ez + 0.016), Vector3(ex + 0.056, -0.194, ez + 0.016),
			Vector3(ex + 0.056, -0.202, ez + 0.016), Vector3(ex - 0.056, -0.212, ez + 0.016), Color("#38a8ff"))
		mb.quad(Vector3(ex - 0.056, -0.174, ez + 0.016), Vector3(ex - 0.004, -0.174, ez + 0.016),
			Vector3(ex - 0.004, -0.183, ez + 0.016), Vector3(ex - 0.056, -0.183, ez + 0.016), Color("#2b6de0"))
		mb.quad(Vector3(ex + 0.004, -0.174, ez + 0.016), Vector3(ex + 0.056, -0.174, ez + 0.016),
			Vector3(ex + 0.056, -0.183, ez + 0.016), Vector3(ex + 0.004, -0.183, ez + 0.016), Color("#d83028"))
		# Under-roof slim flasher bracket
		mb.box(Vector3(cx, 0.49, -0.55), Vector3(minf(hw * 1.15, 0.92), 0.024, 0.042), Color("#14171d"))
	elif bool(equip.get("taxi", false)):
		# Fare taxi meter housing on top of the dash
		var ex := inner_sgn * 0.24
		mb.box(Vector3(ex, -0.205, DIAL_Z - 0.03), Vector3(0.14, 0.072, 0.036), Color("#16181e"))
		mb.quad(Vector3(ex - 0.066, -0.172, DIAL_Z - 0.011), Vector3(ex + 0.066, -0.172, DIAL_Z - 0.011),
			Vector3(ex + 0.066, -0.184, DIAL_Z - 0.011), Vector3(ex - 0.066, -0.184, DIAL_Z - 0.011), Color("#f2c830"))


static func _build_kart_body(mb: MeshBuilder, paint: Color, dash: Color, trim: Color) -> void:
	# Open-air kart nose fairing & angled side pods (NO roof, NO pillars, NO windscreen!)
	mb.quad(Vector3(-0.24, -0.44, -0.62), Vector3(0.24, -0.44, -0.62), Vector3(0.20, -0.34, -1.25), Vector3(-0.20, -0.34, -1.25), paint)
	mb.quad(Vector3(-0.20, -0.34, -1.25), Vector3(0.20, -0.34, -1.25), Vector3(0.16, -0.44, -1.48), Vector3(-0.16, -0.44, -1.48), paint.darkened(0.1))
	for s: float in [-1.0, 1.0]:
		mb.quad(Vector3(s * 0.24, -0.44, -0.62), Vector3(s * 0.52, -0.48, -0.60), Vector3(s * 0.44, -0.38, -1.16), Vector3(s * 0.20, -0.34, -1.25), paint.darkened(0.06))
		# Steering column tie-bar
		mb.box(Vector3(s * 0.22, -0.40, -0.92), Vector3(0.28, 0.024, 0.024), trim)
	# Compact steering column strut
	mb.box(Vector3(0.0, -0.40, -0.64), Vector3(0.055, 0.055, 0.24), dash)


## Builds steering wheel + driver hands in local wheel space (origin = wheel hub, +Z towards eye).
## Spokes stay below horizontal so they NEVER hide speed or gear when straight. No maker badge on hub.
static func build_wheel(mb: MeshBuilder, interior: String, trim: Color, look: Dictionary) -> void:
	var st := style_of(interior)
	var rim_col: Color = st.wheel
	var spoke_col: Color = st.spoke
	var flat := bool(st.get("flat_wheel", false))
	var yoke := bool(st.get("yoke", false))
	var is_kart := interior == "kart"
	var r := 0.155 if is_kart else WHEEL_R
	var segs := 16
	var thick := 0.135
	var marker_col: Variant = st.get("marker", null)

	for k in segs:
		var a0 := TAU * k / segs
		var a1 := TAU * (k + 1) / segs
		# Yoke omits the very top arc (70..110 deg)
		if yoke and a0 > deg_to_rad(65.0) and a1 < deg_to_rad(115.0):
			continue
		var p0 := _rim_pt(a0, r, flat)
		var p1 := _rim_pt(a1, r, flat)
		var seg_col := rim_col
		if marker_col is Color and a0 >= deg_to_rad(78.0) and a1 <= deg_to_rad(105.0):
			seg_col = marker_col as Color
		var o := 1.0 + thick
		var i_ := 1.0 - thick * 0.55
		mb.quad(p0 * i_ + Vector3(0, 0, 0.016), p1 * i_ + Vector3(0, 0, 0.016), p1 * o + Vector3(0, 0, 0.010), p0 * o + Vector3(0, 0, 0.010), seg_col)
		mb.quad(p0 * o + Vector3(0, 0, 0.010), p1 * o + Vector3(0, 0, 0.010), p1 * o - Vector3(0, 0, 0.016), p0 * o - Vector3(0, 0, 0.016), seg_col.darkened(0.22))

	# Lower-angled spokes (below y = 0 so upper half of wheel stays 100% open for dials!)
	for s: float in [-1.0, 1.0]:
		mb.quad(Vector3(s * 0.025, -0.015, 0.008), Vector3(s * r * 0.92, -0.032, 0.008),
			Vector3(s * r * 0.92, -0.062, 0.008), Vector3(s * 0.025, -0.045, 0.008), spoke_col)
	mb.box(Vector3(0.0, -r * 0.44, 0.004), Vector3(0.042, r * 0.72, 0.018), spoke_col)
	# Plain hub cap (NO maker logo or badge!)
	mb.box(Vector3(0.0, -0.010, 0.010), Vector3(0.088, 0.072, 0.024), rim_col.lightened(0.06))
	mb.quad(Vector3(-0.034, -0.036, 0.023), Vector3(0.034, -0.036, 0.023),
		Vector3(0.034, -0.044, 0.023), Vector3(-0.034, -0.044, 0.023), trim)

	# Driver hands & sleeves at 9 & 3 o'clock (using DriverLook colours)
	var full := DriverLook.checked(look)
	var skin := DriverLook.color(full, "skin")
	var sleeve := DriverLook.color(full, "top")
	for x: float in [-1.0, 1.0]:
		mb.box(Vector3(x * r * 1.01, 0.015, 0.020), Vector3(0.056, 0.088, 0.062), skin)
		mb.box(Vector3(x * r * 0.84, 0.036, 0.038), Vector3(0.044, 0.030, 0.028), skin.darkened(0.07))
		mb.box(Vector3(x * r * 1.14, -0.072, 0.064), Vector3(0.068, 0.105, 0.088), sleeve)


static func _rim_pt(a: float, r: float, flat: bool) -> Vector3:
	var y := sin(a) * r
	if flat:
		y = maxf(y, -r * 0.74)
	return Vector3(cos(a) * r, y, 0.0)


## Low-poly steerable front wheel for the kart (centered at its own steering pivot).
static func build_kart_wheel(mb: MeshBuilder) -> void:
	var r := 0.165
	var hw := 0.085
	var sides := 12
	var tyre := Color("#191b20")
	var rim := Color("#9ca4b0")
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var c0 := Vector3(-hw, cos(a0) * r, sin(a0) * r)
		var c1 := Vector3(-hw, cos(a1) * r, sin(a1) * r)
		var d0 := Vector3(hw, cos(a0) * r, sin(a0) * r)
		var d1 := Vector3(hw, cos(a1) * r, sin(a1) * r)
		mb.quad(c0, c1, d1, d0, tyre)
		mb.tri(Vector3(-hw, 0, 0), c1, c0, rim if i % 2 == 0 else tyre.lightened(0.08))
		mb.tri(Vector3(hw, 0, 0), d0, d1, rim if i % 2 == 0 else tyre.lightened(0.08))
