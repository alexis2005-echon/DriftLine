extends SceneTree
## ENV detail textures: bakes four small tileable RGBA masks into assets/textures/env/ (all procedural, no photos).
## Run:  godot --headless --path . -s tools/bake_env_textures.gd
## Then re-import (godot --headless --path . --import); tools/set_env_import.gd-style settings live in the .import files
## (VRAM compressed, mipmaps on). Channel layout, as read by the shaders in assets/shaders/:
##   road_detail.png   512  R aggregate grain   G sealed cracks   B wear / chipping   A macro blotches (patches where high)
##   ground_detail.png 512  R grass mottling    G dirt grain      B sand ripples      A rock striation
##   water_detail.png  512  R normal x          G normal y        B foam noise        A ripple height
##   prop_detail.png   256  R wood / straw streaks   G horizontal bands   B speckle   A leaf clumps
## Every channel is seamless (FastNoiseLite seamless images, wrap-around filters), so the textures tile.

const OUT := "res://assets/textures/env/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_road()
	_ground()
	_water()
	_prop()
	print("env textures baked to ", OUT)
	quit(0)


# --- helpers ------------------------------------------------------------------------------------

## Seamless noise as a flat float array (0..1), size x size.
func _noise(size: int, kind: int, freq: float, octaves: int, seed_: int, ret: int = -1) -> PackedFloat32Array:
	var n := FastNoiseLite.new()
	n.noise_type = kind
	n.frequency = freq
	n.seed = seed_
	n.fractal_octaves = octaves
	if kind == FastNoiseLite.TYPE_CELLULAR and ret >= 0:
		n.cellular_return_type = ret
	var img := n.get_seamless_image(size, size, false, false, 0.15, true)
	var out := PackedFloat32Array()
	out.resize(size * size)
	for y in size:
		for x in size:
			out[y * size + x] = img.get_pixel(x, y).r
	return out


func _white(size: int, seed_: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out := PackedFloat32Array()
	out.resize(size * size)
	for i in out.size():
		out[i] = rng.randf()
	return out


## Box blur along y with wrap-around (streaks). taps is odd.
func _streak(src: PackedFloat32Array, size: int, taps: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(src.size())
	var half := taps / 2
	for x in size:
		for y in size:
			var s := 0.0
			for k in range(-half, half + 1):
				s += src[((y + k + size) % size) * size + x]
			out[y * size + x] = s / taps
	return out


## Stretch the value range to 0..1 (1st to 99th percentile, so one stray pixel cannot squash everything).
func _norm(a: PackedFloat32Array) -> PackedFloat32Array:
	var sorted := a.duplicate()
	sorted.sort()
	var lo := sorted[int(sorted.size() * 0.005)]
	var hi := sorted[int(sorted.size() * 0.995)]
	var out := PackedFloat32Array()
	out.resize(a.size())
	var span := maxf(hi - lo, 0.0001)
	for i in a.size():
		out[i] = clampf((a[i] - lo) / span, 0.0, 1.0)
	return out


func _save(name: String, size: int, r: PackedFloat32Array, g: PackedFloat32Array, b: PackedFloat32Array, a: PackedFloat32Array) -> void:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var i := y * size + x
			img.set_pixel(x, y, Color(clampf(r[i], 0.0, 1.0), clampf(g[i], 0.0, 1.0), clampf(b[i], 0.0, 1.0), clampf(a[i], 0.0, 1.0)))
	var path := OUT + name
	img.save_png(ProjectSettings.globalize_path(path))
	var cov := 0.0
	for v in g:
		cov += 1.0 if v > 0.5 else 0.0
	print("  %s %dx%d  (G above 0.5: %.1f%%)" % [name, size, size, 100.0 * cov / g.size()])


# --- textures -----------------------------------------------------------------------------------

func _road() -> void:
	var s := 512
	var white := _white(s, 11)
	var blot := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX, 0.12, 2, 12))
	var grain := PackedFloat32Array()
	grain.resize(s * s)
	for i in grain.size():
		grain[i] = 0.55 * white[i] + 0.45 * blot[i]
	# cracks: thin lines on the cell edges of a cellular noise, only inside sparse low-frequency zones
	var cell := _norm(_noise(s, FastNoiseLite.TYPE_CELLULAR, 0.014, 1, 13, FastNoiseLite.RETURN_DISTANCE2_SUB))
	var zones := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX, 0.006, 3, 14))
	var cracks := PackedFloat32Array()
	cracks.resize(s * s)
	for i in cracks.size():
		var line := 1.0 - smoothstep(0.0, 0.045, cell[i])
		cracks[i] = line * smoothstep(0.5, 0.68, zones[i])
	var wear := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.035, 4, 15))
	var wear_fine := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX, 0.2, 2, 16))
	for i in wear.size():
		wear[i] = 0.7 * wear[i] + 0.3 * wear_fine[i]
	var macro := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.005, 3, 17))
	_save("road_detail.png", s, grain, cracks, wear, macro)


func _ground() -> void:
	var s := 512
	var mott := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.035, 4, 21))
	var white := _white(s, 22)
	var grass := PackedFloat32Array()
	grass.resize(s * s)
	for i in grass.size():
		grass[i] = 0.75 * mott[i] + 0.25 * white[i]
	var dirt_n := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX, 0.16, 3, 23))
	var dirt := PackedFloat32Array()
	dirt.resize(s * s)
	for i in dirt.size():
		dirt[i] = 0.5 * dirt_n[i] + 0.5 * white[(i * 7 + 3) % white.size()]
	var warp := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.012, 2, 24))
	var sand := PackedFloat32Array()
	sand.resize(s * s)
	var rock := PackedFloat32Array()
	rock.resize(s * s)
	var fine := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX, 0.22, 2, 25))
	for y in s:
		for x in s:
			var i := y * s + x
			# ripples: integer number of waves over the tile so it wraps; warped by low-frequency noise
			var ph := (float(y) / s + (warp[i] - 0.5) * 0.07) * 22.0 * TAU
			sand[i] = 0.5 + 0.5 * sin(ph)
			var ph2 := (float(y) / s + (warp[i] - 0.5) * 0.04) * 9.0 * TAU
			rock[i] = clampf(0.5 + 0.26 * sin(ph2) + 0.45 * (fine[i] - 0.5), 0.0, 1.0)
	_save("ground_detail.png", s, grass, dirt, sand, rock)


func _water() -> void:
	var s := 512
	var h := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.018, 4, 31))
	var nx := PackedFloat32Array()
	nx.resize(s * s)
	var ny := PackedFloat32Array()
	ny.resize(s * s)
	var strength := 5.0
	for y in s:
		for x in s:
			var dx := h[y * s + (x + 1) % s] - h[y * s + (x - 1 + s) % s]
			var dy := h[((y + 1) % s) * s + x] - h[((y - 1 + s) % s) * s + x]
			nx[y * s + x] = 0.5 - dx * strength
			ny[y * s + x] = 0.5 - dy * strength
	var cell := _norm(_noise(s, FastNoiseLite.TYPE_CELLULAR, 0.03, 1, 32, FastNoiseLite.RETURN_DISTANCE))
	var fbm := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX, 0.05, 3, 33))
	var foam := PackedFloat32Array()
	foam.resize(s * s)
	for i in foam.size():
		foam[i] = clampf(0.55 * (1.0 - cell[i]) + 0.45 * fbm[i], 0.0, 1.0)
	_save("water_detail.png", s, nx, ny, _norm(foam), h)


func _prop() -> void:
	var s := 256
	var white := _white(s, 41)
	var base := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX, 0.09, 2, 42))
	var streak := _norm(_streak(base, s, 31))
	var streak_fine := _streak(white, s, 9)
	for i in streak.size():
		streak[i] = clampf(0.65 * streak[i] + 0.35 * _norm_pt(streak_fine[i]), 0.0, 1.0)
	var warp := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.02, 2, 43))
	var bands := PackedFloat32Array()
	bands.resize(s * s)
	for y in s:
		for x in s:
			var i := y * s + x
			bands[i] = 0.5 + 0.5 * sin((float(y) / s + (warp[i] - 0.5) * 0.08) * 6.0 * TAU)
	var speck := PackedFloat32Array()
	speck.resize(s * s)
	var sn := _norm(_noise(s, FastNoiseLite.TYPE_SIMPLEX, 0.3, 1, 44))
	for i in speck.size():
		speck[i] = clampf(0.5 * white[i] + 0.5 * sn[i], 0.0, 1.0)
	var clumps := _norm(_noise(s, FastNoiseLite.TYPE_CELLULAR, 0.045, 1, 45, FastNoiseLite.RETURN_DISTANCE))
	for i in clumps.size():
		clumps[i] = 1.0 - clumps[i]
	_save("prop_detail.png", s, streak, bands, speck, clumps)


## The box-blurred white noise clusters around 0.5 (narrow); widen it around the middle.
func _norm_pt(v: float) -> float:
	return clampf((v - 0.5) * 3.0 + 0.5, 0.0, 1.0)
