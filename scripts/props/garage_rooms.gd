class_name GarageRooms
extends RefCounted
## UI-23: the three garage rooms a player can choose (home, workshop, skyline) and the car shop's floor (dealer). Each room
## is closed on every side, 18 m square, with the car in the middle. One merged mesh per room plus signs and big planes.
## build() returns a Node3D with metas: lift (height of the car), mirror (the floor shows a reflection), background, ambient.

const IDS := ["home", "workshop", "skyline"]
const NAMES := {"home": "Home", "workshop": "Workshop", "skyline": "Skyline", "dealer": "Car shop"}
const H := 9.0
const INK := Color("#14202E")
const ORANGE := Color("#FF7A1A")
const CYAN := Color("#1FA7D6")
const RED := Color("#D8453A")
const GOLD := Color("#FFD23F")
const GREEN := Color("#2E9E5B")
const PALE := Color("#F4F7FB")


static func valid(id: String) -> String:
	return id if id in IDS else IDS[0]


static func build(id: String, quality: String = "high") -> Node3D:
	var g := Node3D.new()
	g.name = "Room"
	var k := LowPoly.new()
	match id:
		"workshop":
			_workshop(g, k)
		"skyline":
			_skyline(g, k)
		"dealer":
			_dealer(g, k)
		_:
			_home(g, k)
	g.set_meta("tris", k.tris())
	var mi := k.instance()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	if quality == "low":
		for l in g.find_children("*", "Light3D", true, false):
			(l as Light3D).shadow_enabled = false
		g.set_meta("mirror", false)
	return g


# --- helpers -------------------------------------------------------------------------------------------

static func _look(g: Node3D, background: Color, ambient: Color, energy: float, lift := 0.0, mirror := false) -> void:
	g.set_meta("background", background)
	g.set_meta("ambient", ambient)
	g.set_meta("ambient_energy", energy)
	g.set_meta("lift", lift)
	g.set_meta("mirror", mirror)


static func _sun(g: Node3D, col: Color, energy: float, from: Vector3) -> void:
	var l := DirectionalLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.shadow_enabled = true
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	l.directional_shadow_max_distance = 22.0
	g.add_child(l)
	l.look_at_from_position(from, Vector3.ZERO, Vector3.UP)


static func _lamp(g: Node3D, col: Color, energy: float, reach: float, at: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	g.add_child(l)


static func _plane(g: Node3D, size: Vector2, at: Vector3, rot_y: float, mat: Material) -> void:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)


static func _floor(g: Node3D, col: Color, roughness: float) -> StandardMaterial3D:
	var p := PlaneMesh.new()
	p.size = Vector2(H * 2, H * 2)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = roughness
	var mi := MeshInstance3D.new()
	mi.name = "Floor"
	mi.mesh = p
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	return m


static func _walls(k: LowPoly, wall: Color, h: float) -> void:
	k.quad(Vector3(-H, h, -H), Vector3(H, h, -H), Vector3(H, 0, -H), Vector3(-H, 0, -H), wall)
	k.quad(Vector3(H, h, H), Vector3(-H, h, H), Vector3(-H, 0, H), Vector3(H, 0, H), wall)
	k.quad(Vector3(-H, h, H), Vector3(-H, h, -H), Vector3(-H, 0, -H), Vector3(-H, 0, H), wall)
	k.quad(Vector3(H, h, -H), Vector3(H, h, H), Vector3(H, 0, H), Vector3(H, 0, -H), wall)


static func _ceiling(k: LowPoly, col: Color, h: float) -> void:
	k.quad(Vector3(-H, h, H), Vector3(H, h, H), Vector3(H, h, -H), Vector3(-H, h, -H), col)


static func _sign(g: Node3D, text: String, at: Vector3, rot_y: float, px: float, col: Color, edge: Color, edge_px: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UiTheme.head_font()
	l.font_size = 160
	l.pixel_size = px
	l.modulate = col
	l.outline_modulate = edge
	l.outline_size = edge_px
	l.shaded = false
	l.position = at
	l.rotation.y = rot_y
	g.add_child(l)


static func _tyres(k: LowPoly, x: float, z: float, n: int, rim := Color("#8b939c")) -> void:
	for i in n:
		k.cyl(0.36, 0.36, 0.24, Vector3(x, 0.13 + i * 0.25, z), Color("#17181b"), 14)
		k.cyl(0.2, 0.2, 0.25, Vector3(x, 0.13 + i * 0.25, z), rim, 10)


static func _bench(k: LowPoly, x: float, z: float, ry: float, top: Color, leg: Color) -> void:
	k.base = Transform3D(Basis(Vector3.UP, ry), Vector3(x, 0, z))
	k.box(Vector3(3.4, 0.12, 0.9), Vector3(0, 1, 0), top)
	for a: float in [-1.6, 1.6]:
		k.box(Vector3(0.12, 1, 0.8), Vector3(a, 0.5, 0), leg)
	k.box(Vector3(3, 0.08, 0.7), Vector3(0, 0.35, 0), leg)
	k.base = Transform3D.IDENTITY


static func _chest(k: LowPoly, x: float, z: float, ry: float, col: Color) -> void:
	k.base = Transform3D(Basis(Vector3.UP, ry), Vector3(x, 0, z))
	k.box(Vector3(1.3, 1.25, 0.6), Vector3(0, 0.78, 0), col)
	for i in 5:
		k.box(Vector3(1.16, 0.03, 0.02), Vector3(0, 0.36 + i * 0.22, 0.305), Color("#0f1216"))
		k.box(Vector3(0.5, 0.035, 0.04), Vector3(0, 0.44 + i * 0.22, 0.32), Color("#cfd6dd"))
	for a: float in [-0.5, 0.5]:
		k.cyl(0.08, 0.08, 0.1, Vector3(a, 0.08, 0), Color("#111111"), 10, Vector3(0, 0, PI * 0.5))
	k.base = Transform3D.IDENTITY


static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


# --- home: warm late afternoon, roller door, tools, shelves ----------------------------------------------

static func _home(g: Node3D, k: LowPoly) -> void:
	_floor(g, Color("#8d8a84"), 0.9)
	_walls(k, Color("#d9c7a6"), 4.4)
	_ceiling(k, Color("#b9a581"), 4.4)
	for i in range(-1, 2):
		k.box(Vector3(H * 2, 0.01, 0.03), Vector3(0, 0.006, i * 5), Color("#7b7872"))
	k.box(Vector3(8.2, 3.5, 0.08), Vector3(0, 1.75, -H + 0.06), Color("#efe9dc"))
	for i in range(1, 6):
		k.box(Vector3(8.2, 0.04, 0.1), Vector3(0, i * 0.58, -H + 0.08), Color("#c9bfab"))
	for i in range(-2, 3):
		k.box(Vector3(0.95, 0.42, 0.02), Vector3(i * 1.5, 2.63, -H + 0.12), Color("#bfe4ff"), Vector3.ZERO, true)
	k.box(Vector3(8.7, 0.22, 0.2), Vector3(0, 3.62, -H + 0.1), Color("#6d5232"))
	for x: float in [-4.25, 4.25]:
		k.box(Vector3(0.22, 3.6, 0.2), Vector3(x, 1.8, -H + 0.1), Color("#6d5232"))
	for i in range(-3, 4):
		k.box(Vector3(0.18, 0.3, H * 2), Vector3(i * 2.6, 4.2, 0), Color("#8a6a42"))
	# tools on the right wall
	var r := _rng(7)
	k.box(Vector3(0.06, 1.7, 5), Vector3(H - 0.05, 2.25, -2.5), Color("#b98a55"))
	var tools: Array[Color] = [RED, CYAN, GOLD, Color("#3b4350"), GREEN]
	for i in 13:
		k.box(Vector3(0.06, 0.35 + r.randf() * 0.5, 0.1 + r.randf() * 0.12), Vector3(H - 0.11, 1.85 + (i % 2) * 0.75, -4.7 + i * 0.36), tools[i % 5])
	_bench(k, H - 0.6, -2.5, -PI * 0.5, Color("#a4763f"), Color("#5a4326"))
	k.box(Vector3(0.5, 0.35, 0.7), Vector3(H - 0.6, 1.24, -3.4), RED)
	k.cyl(0.12, 0.12, 0.3, Vector3(H - 0.6, 1.2, -1.9), CYAN)
	k.cyl(0.1, 0.1, 0.24, Vector3(H - 0.7, 1.18, -1.6), GOLD)
	# shelves and a window on the left
	for y: float in [1.0, 2.0, 3.0]:
		k.box(Vector3(0.7, 0.07, 4.4), Vector3(-H + 0.4, y, -3), Color("#7a5a34"))
	for z: float in [-5.1, -0.9]:
		k.box(Vector3(0.6, 3.1, 0.08), Vector3(-H + 0.4, 1.55, z), Color("#5a4326"))
	var boxes: Array[Color] = [Color("#c79a5b"), Color("#b98a4e"), Color("#5e87a8"), Color("#c0563f")]
	for i in 9:
		var h := 0.4 + r.randf() * 0.3
		k.box(Vector3(0.5, h, 0.7 + r.randf() * 0.3), Vector3(-H + 0.42, 1.035 + floorf(i / 3.0) + h * 0.5, -4.5 + (i % 3) * 1.45), boxes[i % 4])
	k.box(Vector3(0.04, 1.5, 2.6), Vector3(-H + 0.04, 2.4, 3), Color("#cdeaff"), Vector3.ZERO, true)
	k.box(Vector3(0.1, 0.09, 2.8), Vector3(-H + 0.07, 2.4, 3), Color("#efe9dc"))
	k.box(Vector3(0.1, 1.6, 0.09), Vector3(-H + 0.07, 2.4, 3), Color("#efe9dc"))
	_tyres(k, -6.3, -7.6, 3)
	_tyres(k, -5.4, -7.9, 2)
	# fridge and banner behind the camera
	k.box(Vector3(1.1, 2.1, 0.8), Vector3(5.6, 1.05, H - 0.5), Color("#c8432f"))
	k.box(Vector3(0.06, 0.6, 0.06), Vector3(5.2, 1.4, H - 0.95), Color("#eeeeee"))
	k.box(Vector3(3.8, 1.2, 0.03), Vector3(0, 2.4, H - 0.04), ORANGE)
	_sign(g, "DriftLine", Vector3(0, 2.4, H - 0.08), PI, 0.0048, INK, INK, 0)
	# rug
	k.box(Vector3(4.4, 0.012, 6.4), Vector3(0, 0.006, 0), Color("#38566e"))
	k.box(Vector3(4.0, 0.012, 6.0), Vector3(0, 0.012, 0), Color("#47697f"))
	# lamp over the car
	k.cyl(0.02, 0.02, 1, Vector3(0, 3.9, 0), Color("#222222"), 6)
	k.cyl(0.55, 0.12, 0.35, Vector3(0, 3.3, 0), GREEN)
	k.cyl(0.3, 0.3, 0.03, Vector3(0, 3.13, 0), Color("#fff0c4"), 12, Vector3.ZERO, Vector3.ONE, true)
	_look(g, Color("#b9a581"), Color("#d8bf97"), 0.62)
	_sun(g, Color("#ffe3b5"), 0.95, Vector3(-6, 4.2, 5))
	_lamp(g, Color("#ffd793"), 1.5, 9.0, Vector3(0, 3, 0))


# --- workshop: dark brick, lift, tyre rack, neon -----------------------------------------------------------

static func _brick() -> StandardMaterial3D:
	var img := Image.create(512, 256, true, Image.FORMAT_RGB8)
	img.fill(Color("#25303c"))
	var r := _rng(3)
	for j in 16:
		for i in range(-1, 9):
			var f := 0.82 + r.randf() * 0.3
			img.fill_rect(Rect2i(i * 64 + (j % 2) * 32 + 2, j * 16 + 2, 60, 12), Color(62 * f / 255.0, 76 * f / 255.0, 92 * f / 255.0))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_scale = Vector3(3, 1.6, 1)
	m.roughness = 0.95
	return m


static func _workshop(g: Node3D, k: LowPoly) -> void:
	const TOP := 5.2
	_floor(g, Color("#5d6771"), 0.42)
	var brick := _brick()
	for w: Array in [[Vector3(0, TOP * 0.5, -H), 0.0], [Vector3(0, TOP * 0.5, H), PI], [Vector3(-H, TOP * 0.5, 0), PI * 0.5], [Vector3(H, TOP * 0.5, 0), -PI * 0.5]]:
		_plane(g, Vector2(H * 2, TOP), w[0], w[1], brick)
	_ceiling(k, Color("#1b2530"), TOP)
	# hazard lines round the bay
	for b: Array in [[Vector3(0, 0.01, -3.6), 5.0, 0.0], [Vector3(0, 0.01, 3.6), 5.0, 0.0], [Vector3(-2.4, 0.01, 0), 7.4, PI * 0.5], [Vector3(2.4, 0.01, 0), 7.4, PI * 0.5]]:
		k.base = Transform3D(Basis(Vector3.UP, float(b[2])), b[0])
		var n := int(float(b[1]) / 0.22)
		for i in n:
			var x0 := -float(b[1]) * 0.5 + i * 0.22
			k.quad(Vector3(x0 + 0.11, 0, -0.11), Vector3(x0 + 0.33, 0, -0.11), Vector3(x0 + 0.22, 0, 0.11), Vector3(x0, 0, 0.11), GOLD if i % 2 == 0 else Color("#14181d"))
	k.base = Transform3D.IDENTITY
	# two-post lift
	for x: float in [-2.75, 2.75]:
		k.box(Vector3(0.42, 4.3, 0.42), Vector3(x, 2.15, -8.2), RED)
		k.box(Vector3(0.9, 0.12, 1.1), Vector3(x, 0.06, -8.2), Color("#8f2b23"))
		k.box(Vector3(0.52, 0.5, 0.52), Vector3(x, 2.1, -8.2), Color("#14181d"))
		k.box(Vector3(2.1, 0.12, 0.2), Vector3(signf(x) * 1.5, 2.02, -7.9), GOLD, Vector3(0, -signf(x) * 0.3, 0))
	k.box(Vector3(5.9, 0.28, 0.36), Vector3(0, 4.4, -8.2), RED)
	# tyre rack
	var rims: Array[Color] = [Color("#cfd6dd"), GOLD, Color("#55C8F0")]
	for y: float in [1.0, 2.2, 3.4]:
		k.box(Vector3(5, 0.08, 0.08), Vector3(5.6, y - 0.4, -H + 0.7), Color("#aeb6bf"))
		for i in 5:
			k.cyl(0.42, 0.42, 0.3, Vector3(3.7 + i * 0.95, y, -H + 0.55), Color("#141518"), 14, Vector3(PI * 0.5, 0, 0))
			k.cyl(0.24, 0.24, 0.31, Vector3(3.7 + i * 0.95, y, -H + 0.56), rims[i % 3], 10, Vector3(PI * 0.5, 0, 0))
	_sign(g, "DriftLine", Vector3(-3.6, 3.7, -H + 0.12), 0.0, 0.0085, Color("#ffe6d0"), ORANGE, 26)
	for x: float in [-H + 0.12, H - 0.12]:
		k.box(Vector3(0.07, 0.07, H * 2 - 1), Vector3(x, 4.4, 0), Color("#4fd3ff"), Vector3.ZERO, true)
	# right wall: chests, bench, an engine on its stand
	_chest(k, H - 0.6, -4.6, -PI * 0.5, RED)
	_chest(k, H - 0.6, -3.1, -PI * 0.5, RED)
	_bench(k, H - 0.6, 0.6, -PI * 0.5, Color("#9aa3ad"), Color("#3b4350"))
	k.box(Vector3(1.2, 0.1, 0.9), Vector3(7, 0.5, 3.8), Color("#3b4350"))
	k.box(Vector3(0.8, 0.55, 0.75), Vector3(7, 0.85, 3.8), Color("#9aa3ad"))
	for z: float in [3.6, 4.0]:
		k.box(Vector3(0.86, 0.2, 0.3), Vector3(7, 1.2, z), ORANGE)
	for i in 3:
		k.cyl(0.06, 0.06, 0.3, Vector3(6.75 + i * 0.25, 1.2, 3.3), Color("#cfd6dd"), 8, Vector3(0.8, 0, 0))
	# left wall: shutter, shelves with body parts
	k.box(Vector3(0.1, 3.6, 5.6), Vector3(-H + 0.06, 1.8, -3), Color("#6d7985"))
	for i in range(1, 14):
		k.box(Vector3(0.12, 0.03, 5.6), Vector3(-H + 0.08, i * 0.26, -3), Color("#54606c"))
	for y: float in [1.0, 2.1]:
		k.box(Vector3(0.8, 0.08, 4), Vector3(-H + 0.45, y, 4), Color("#3b4350"))
	k.box(Vector3(0.5, 0.3, 1.9), Vector3(-H + 0.5, 1.25, 3.2), CYAN, Vector3(0, 0.1, 0))
	k.box(Vector3(0.5, 0.12, 1.7), Vector3(-H + 0.5, 2.4, 3.6), PALE)
	k.box(Vector3(0.5, 0.25, 1.4), Vector3(-H + 0.5, 2.35, 5.2), GOLD)
	k.box(Vector3(0.55, 0.35, 0.9), Vector3(-H + 0.5, 1.28, 5.1), RED)
	_tyres(k, -6.6, -7.4, 4, GOLD)
	_tyres(k, -5.7, -7.8, 2, Color("#cfd6dd"))
	k.cyl(0.35, 0.35, 1, Vector3(7.7, 0.5, 6.4), GREEN)
	k.cyl(0.35, 0.35, 1, Vector3(7, 0.5, 7), CYAN)
	for x: float in [-2.6, 2.6]:
		k.box(Vector3(0.5, 0.08, 6), Vector3(x, 4.75, 0), Color("#2a3542"))
		k.box(Vector3(0.34, 0.04, 5.7), Vector3(x, 4.7, 0), Color("#f3f8ff"), Vector3.ZERO, true)
	_look(g, Color("#1b2530"), Color("#8ba3c0"), 0.5)
	_sun(g, Color("#eef5ff"), 0.95, Vector3(3.5, 7, 3))
	_lamp(g, ORANGE, 3.0, 9.0, Vector3(-3.6, 3.2, -6.5))
	_lamp(g, Color("#38c6ff"), 2.4, 9.0, Vector3(-7.4, 3.6, 3))
	_lamp(g, Color("#38c6ff"), 2.0, 9.0, Vector3(7.4, 3.6, -1))


# --- skyline: glass walls over a night city, a floor like a mirror ------------------------------------------

static func _city() -> MeshInstance3D:
	var img := Image.create(128, 256, true, Image.FORMAT_RGB8)
	img.fill(Color("#0b1626"))
	var q := _rng(5)
	for j in 20:
		for i in 8:
			if q.randf() > 0.52:
				var c := Color("#8fd2ff") if q.randf() > 0.75 else Color("#ffd996")
				img.fill_rect(Rect2i(i * 16 + 4, int(j * 12.8) + 3, 9, 7), Color("#0b1626").lerp(c, 0.45 + q.randf() * 0.55))
	img.generate_mipmaps()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := _rng(11)
	for i in 70:
		var a := i / 70.0 * TAU + r.randf() * 0.05
		var d := 34.0 + r.randf() * 36.0
		var h := 12.0 + r.randf() * 30.0
		var w := (6.0 + r.randf() * 6.0) * 0.5
		var t := Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * d, -15.0, sin(a) * d))
		for side in 4:
			var b := t * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO)
			var reps := maxf(1.0, roundf(h / 16.0))
			for c: Array in [[-w, 0.0, 0.0, reps], [-w, h, 0.0, 0.0], [w, h, 1.0, 0.0], [-w, 0.0, 0.0, reps], [w, h, 1.0, 0.0], [w, 0.0, 1.0, reps]]:
				st.set_uv(Vector2(c[2], c[3]))
				st.add_vertex(b * Vector3(c[0], c[1], w))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mi := MeshInstance3D.new()
	mi.name = "City"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _skyline(g: Node3D, k: LowPoly) -> void:
	g.add_child(_city())
	for i in 24:   # the sky: warm at the horizon, dark above
		var a0 := TAU * i / 24.0
		var a1 := TAU * (i + 1) / 24.0
		var steps: Array = [[-40.0, Color("#3a1c33")], [6.0, Color("#6a2c42")], [24.0, Color("#331f45")], [55.0, Color("#0f1430")], [95.0, Color("#0a1024")]]
		for s in steps.size() - 1:
			var y0: float = steps[s][0]
			var y1: float = steps[s + 1][0]
			var e0 := Vector3(cos(a0) * 95, 0, sin(a0) * 95)
			var e1 := Vector3(cos(a1) * 95, 0, sin(a1) * 95)
			k.quad(e0 + Vector3.UP * y1, e1 + Vector3.UP * y1, e1 + Vector3.UP * y0, e0 + Vector3.UP * y0, steps[s][1], true)
	var fl := _floor(g, Color(Color("#131c28"), 0.8), 0.16)
	fl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ceiling(k, Color("#33455c"), 4.8)
	k.box(Vector3(H * 2, 0.02, H * 2), Vector3(0, -2.6, 0), Color("#0c131c"))
	for s: float in [-1.0, 1.0]:
		for i in range(-3, 4):
			k.box(Vector3(0.1, 4.8, 0.14), Vector3(i * 3, 2.4, s * H), Color("#2b3a4b"))
			k.box(Vector3(0.14, 4.8, 0.1), Vector3(s * H, 2.4, i * 3), Color("#2b3a4b"))
		for y: Array in [[0.17, 0.35], [4.65, 0.3]]:
			k.box(Vector3(H * 2, y[1], 0.3), Vector3(0, y[0], s * H), Color("#1d2937"))
			k.box(Vector3(0.3, y[1], H * 2), Vector3(s * H, y[0], 0), Color("#1d2937"))
	for b: Array in [[4.6, 0.12, 0.0, -3.6], [4.6, 0.12, 0.0, 3.6], [0.12, 7.3, -2.3, 0.0], [0.12, 7.3, 2.3, 0.0]]:
		k.box(Vector3(b[0], 0.06, b[1]), Vector3(b[2], 4.55, b[3]), Color.WHITE, Vector3.ZERO, true)
	k.turned(PackedVector2Array([Vector2(3.36, 0), Vector2(3.25, 0)]), 48, Vector3(0, 0.012, 0), ORANGE, Vector3.ZERO, Vector3.ONE, true)
	# sofa, trophies, plants
	k.base = Transform3D(Basis(Vector3.UP, 0.8), Vector3(-6.4, 0, -6.2))
	k.box(Vector3(3, 0.45, 1.1), Vector3(0, 0.35, 0), Color("#c8743a"))
	k.box(Vector3(3, 0.8, 0.3), Vector3(0, 0.75, -0.5), Color("#b5622b"))
	for x: float in [-1.4, 1.4]:
		k.box(Vector3(0.3, 0.65, 1.1), Vector3(x, 0.45, 0), Color("#b5622b"))
	k.base = Transform3D.IDENTITY
	for p: Vector2 in [Vector2(6.2, -6.4), Vector2(7.2, -4.6), Vector2(-7.2, 5.6)]:
		k.box(Vector3(0.7, 1.05, 0.7), Vector3(p.x, 0.52, p.y), Color("#26364a"))
		k.cyl(0.16, 0.16, 0.06, Vector3(p.x, 1.08, p.y), Color("#8a6a10"))
		k.cyl(0.1, 0.24, 0.34, Vector3(p.x, 1.3, p.y), GOLD)
	for p: Vector2 in [Vector2(7.4, 6.6), Vector2(-7.6, -1)]:
		k.cyl(0.3, 0.38, 0.7, Vector3(p.x, 0.35, p.y), Color("#e8e4da"))
		for i in 7:
			k.box(Vector3(0.09, 1.3, 0.22), Vector3(p.x + cos(i) * 0.2, 1.2, p.y + sin(i) * 0.2), Color("#2f7a4a"), Vector3(0, i, 0.35 * cos(i * 2.0)))
	_look(g, Color("#0a1220"), Color("#93a6c8"), 0.55, 0.0, true)
	_sun(g, Color.WHITE, 1.0, Vector3(2.5, 7, 2.5))
	_lamp(g, Color("#ff9a4d"), 1.6, 8.0, Vector3(0, 0.5, -4.6))


# --- dealer: the car shop's bright floor ---------------------------------------------------------------------

static func _dealer(g: Node3D, k: LowPoly) -> void:
	_floor(g, Color("#dfe6ec"), 0.3)
	_walls(k, Color("#33536e"), 5.0)
	_ceiling(k, Color("#24405a"), 5.0)
	for w: Array in [[Vector3(0, 3.9, -H + 0.04), 0.0], [Vector3(0, 3.9, H - 0.04), PI], [Vector3(-H + 0.04, 3.9, 0), PI * 0.5], [Vector3(H - 0.04, 3.9, 0), -PI * 0.5]]:
		k.base = Transform3D(Basis(Vector3.UP, float(w[1])), w[0])
		k.box(Vector3(H * 2, 0.9, 0.04), Vector3.ZERO, ORANGE, Vector3.ZERO, true)
		_sign(g, "Car shop", (w[0] as Vector3) + Basis(Vector3.UP, float(w[1])) * Vector3(0, 0, 0.05), w[1], 0.0045, INK, INK, 0)
	k.base = Transform3D.IDENTITY
	k.cyl(3.3, 3.2, 0.16, Vector3(0, 0.08, 0), Color("#2b3d50"), 48)
	k.turned(PackedVector2Array([Vector2(3.12, 0), Vector2(3.02, 0)]), 48, Vector3(0, 0.166, 0), Color("#55C8F0"), Vector3.ZERO, Vector3.ONE, true)
	for i in range(-1, 2):
		k.box(Vector3(3, 0.05, 3), Vector3(i * 4.4, 4.96, 0), Color.WHITE, Vector3.ZERO, true)
	for p: Vector2 in [Vector2(-7, -7), Vector2(7, -7), Vector2(7, 7), Vector2(-7, 7)]:
		k.cyl(0.35, 0.45, 0.8, Vector3(p.x, 0.4, p.y), PALE)
		k.cyl(0.75, 0.2, 1.5, Vector3(p.x, 1.5, p.y), Color("#3f8f55"), 7)
	_look(g, Color("#24405a"), Color("#dfe8f2"), 0.6, 0.16)
	_sun(g, Color("#fff6e8"), 0.85, Vector3(3.5, 7.5, 4))
