class_name DriverModel
extends Node3D
## UI-24: the player's driver, built from simple parts: legs, torso, head and two arms (one mesh each), so it breathes and
## looks around without a skeleton. 1.8 m tall, feet at the origin, facing -Z like the cars.

const DARK := Color("#14202E")
const WHITE := Color("#F4F7FB")
const MOUTH := Color("#8a3f35")

var tris := 0
var _torso: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _mats: Array[StandardMaterial3D] = []
var _t := 0.0
var _alpha := 1.0


static func make(look: Dictionary) -> DriverModel:
	var d := DriverModel.new()
	d._build(DriverLook.checked(look))
	return d


func _part(parent: Node3D, k: LowPoly) -> void:
	var mi := k.instance(0.8)
	tris += k.tris()
	_mats.append(mi.mesh.surface_get_material(0) as StandardMaterial3D)
	parent.add_child(mi)


static func _v2(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in points:
		out.append(Vector2(p[0], p[1]))
	return out


func _build(l: Dictionary) -> void:
	var skin := DriverLook.color(l, "skin")
	var hair := DriverLook.color(l, "hair")
	var top := DriverLook.color(l, "top")
	var suit := int(l.top) == DriverLook.SUIT
	_legs(l, skin, top if suit else DriverLook.color(l, "legs"), DriverLook.color(l, "shoes"), suit)
	_build_torso(l, skin, top, suit)
	_build_head(l, skin, hair, DriverLook.color(l, "head"))


func _legs(l: Dictionary, skin: Color, cloth: Color, shoe: Color, suit: bool) -> void:
	var k := LowPoly.new()
	k.turned(_v2([[0.001, -0.09], [0.13, -0.08], [0.165, 0], [0.158, 0.09], [0.001, 0.1]]), 12, Vector3(0, 0.92, 0), cloth, Vector3.ZERO, Vector3(1, 1, 0.74))
	var cargo := not suit and int(l.legs) == 1
	var shorts := not suit and int(l.legs) == 2
	var w := 1.18 if cargo else 1.0
	var boots := int(l.shoes) == 1
	for s: float in [-1.0, 1.0]:
		k.base = Transform3D(Basis(Vector3.BACK, s * 0.045), Vector3(s * 0.088, 0.9, 0))
		k.cyl(0.072 * w, 0.098 * w, 0.44, Vector3(0, -0.22, 0), cloth, 9)
		k.ball(0.071 * w, Vector3(0, -0.44, 0), skin if shorts else cloth)
		k.cyl(0.042 if shorts else 0.062 * w, 0.062 if shorts else 0.073 * w, 0.4, Vector3(0, -0.63, 0.005), skin if shorts else cloth, 9)
		if shorts:
			k.cyl(0.1, 0.1, 0.14, Vector3(0, -0.38, 0), cloth, 9)
		if cargo:
			k.box(Vector3(0.05, 0.15, 0.12), Vector3(s * 0.095, -0.36, 0), cloth)
			k.box(Vector3(0.055, 0.03, 0.125), Vector3(s * 0.097, -0.285, 0), cloth.darkened(0.3))
		if suit:
			k.box(Vector3(0.012, 0.74, 0.05), Vector3(s * 0.09, -0.4, 0), WHITE)
		k.box(Vector3(0.105, 0.03, 0.28), Vector3(0, -0.885, -0.045), DARK if boots else WHITE)
		k.ball(0.078, Vector3(0, -0.845, -0.075), shoe, Vector3(0.72, 0.62, 1.6), 8, 5, Vector3(0.06, 0, 0))
		k.cyl(0.06, 0.058, 0.2 if boots else 0.1, Vector3(0, -0.76 if boots else -0.81, 0.015), shoe, 9)
	_part(self, k)


func _build_torso(l: Dictionary, skin: Color, top: Color, suit: bool) -> void:
	_torso = Node3D.new()
	_torso.position.y = 1.0
	add_child(_torso)
	var kind := int(l.top)
	var fat: float = [1.0, 1.1, 1.07, 1.0][kind]
	var jacket := kind == 2
	var hoodie := kind == 1
	var k := LowPoly.new()
	k.turned(_v2([[0.001, -0.06], [0.158, -0.05], [0.15, 0.08], [0.172, 0.24], [0.196, 0.36], [0.178, 0.44], [0.09, 0.495], [0.001, 0.5]]), 14, Vector3.ZERO, WHITE if jacket else top, Vector3.ZERO, Vector3(fat * 1.02, 1, 0.66 * fat))
	match kind:
		0:
			k.box(Vector3(0.14, 0.09, 0.012), Vector3(0, 0.27, -0.123), WHITE if int(l.top_color) == 1 else DARK, Vector3(0.1, 0, 0))
		1:
			k.ring(0.105, 0.048, Vector3(0, 0.49, 0.035), top, 12, 7, Vector3(1.25, 0, 0))
			k.box(Vector3(0.22, 0.11, 0.03), Vector3(0, 0.06, -0.126), top.darkened(0.12))
			for s: float in [-1.0, 1.0]:
				k.cyl(0.006, 0.006, 0.15, Vector3(s * 0.035, 0.36, -0.138), WHITE, 5)
			k.turned(_v2([[0.165, -0.075], [0.17, -0.03]]), 14, Vector3.ZERO, top.darkened(0.12), Vector3.ZERO, Vector3(1.1, 1, 0.78))
		2:
			k.turned(_v2([[0.168, -0.09], [0.163, 0.08], [0.184, 0.24], [0.208, 0.36], [0.188, 0.445], [0.1, 0.5]]), 16, Vector3.ZERO, top, Vector3.ZERO, Vector3(1.08, 1, 0.74))
			k.box(Vector3(0.1, 0.5, 0.02), Vector3(0, 0.19, -0.146), WHITE)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(0.028, 0.52, 0.03), Vector3(s * 0.06, 0.18, -0.152), DARK)
				k.box(Vector3(0.09, 0.085, 0.03), Vector3(s * 0.066, 0.475, -0.088), DARK, Vector3(-0.35, s * -0.5, s * 0.35))
			k.box(Vector3(0.3, 0.07, 0.02), Vector3(0, 0.3, 0.153), DARK)
			k.box(Vector3(0.2, 0.012, 0.024), Vector3(0, 0.24, 0.15), WHITE)
		3:
			k.turned(_v2([[0.156, -0.035], [0.156, 0.015]]), 14, Vector3.ZERO, DARK, Vector3.ZERO, Vector3(1.05, 1, 0.72))
			k.box(Vector3(0.075, 0.05, 0.02), Vector3(0, -0.01, -0.113), Color("#FFD23F"))
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(0.035, 0.4, 0.014), Vector3(s * 0.095, 0.2, -0.112), WHITE, Vector3(0.12, 0, 0))
			k.turned(_v2([[0.075, 0.47], [0.07, 0.53]]), 12, Vector3.ZERO, WHITE)
	_part(_torso, k)
	var bare := kind == 0
	var sleeve := skin if bare else top
	for s: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.187 * fat, 0.385, 0)
		arm.rotation.z = s * 0.12
		_torso.add_child(arm)
		_arms.append(arm)
		var a := LowPoly.new()
		a.ball(0.058 * fat, Vector3(0, -0.004, 0), top, Vector3.ONE, 10, 6)
		a.cyl(0.05 * fat, 0.06 * fat, 0.27, Vector3(0, -0.14, 0), sleeve, 9)
		if bare:
			a.cyl(0.072, 0.066, 0.16, Vector3(0, -0.075, 0), top, 9)
		a.base = Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3(0, -0.28, 0))
		a.ball(0.05 * fat, Vector3.ZERO, sleeve)
		a.cyl(0.034 if bare else 0.046 * fat, 0.049 * fat, 0.24, Vector3(0, -0.12, 0), sleeve, 9)
		if hoodie or jacket:
			a.cyl(0.047, 0.05, 0.035, Vector3(0, -0.235, 0), DARK if jacket else top.darkened(0.12), 9)
		var hand := DARK if suit else skin
		a.ball(0.045, Vector3(0, -0.285, 0), hand, Vector3(0.75, 1.15, 1))
		a.cyl(0.012, 0.014, 0.06, Vector3(-s * 0.008, -0.27, -0.045), hand, 6, Vector3(0.5, 0, 0))
		_part(arm, a)


func _build_head(l: Dictionary, skin: Color, hair: Color, wear: Color) -> void:
	_head = Node3D.new()
	_head.position.y = 1.495
	add_child(_head)
	var k := LowPoly.new()
	k.cyl(0.055, 0.05, 0.12, Vector3(0, -0.02, 0.008), skin, 9)
	k.ball(0.115, Vector3(0, 0.135, 0), skin, Vector3(0.92, 1.16, 1), 14, 9)
	k.ball(0.075, Vector3(0, 0.05, -0.028), skin, Vector3(1, 0.72, 1), 10, 6)
	for s: float in [-1.0, 1.0]:
		k.ball(0.026, Vector3(s * 0.108, 0.125, 0.008), skin, Vector3(0.5, 1.1, 0.8), 6, 4)
		k.ball(0.017, Vector3(s * 0.04, 0.142, -0.099), WHITE, Vector3(1.15, 0.95, 0.55), 8, 5)
		k.ball(0.0105, Vector3(s * 0.039, 0.141, -0.108), DARK, Vector3(1, 1.15, 0.6), 6, 4)
		k.box(Vector3(0.04, 0.009, 0.012), Vector3(s * 0.041, 0.176, -0.106), hair, Vector3(0, s * 0.25, s * 0.1))
		k.box(Vector3(0.016, 0.007, 0.01), Vector3(s * 0.02, 0.0645, -0.097), MOUTH, Vector3(0, 0, s * 0.5))
	k.cyl(0.016, 0, 0.045, Vector3(0, 0.11, -0.116), skin, 5, Vector3(-0.12, 0, 0))
	k.box(Vector3(0.03, 0.007, 0.01), Vector3(0, 0.061, -0.099), MOUTH)
	var worn := int(l.head)
	if worn == DriverLook.HELMET:
		k.ball(0.165, Vector3(0, 0.14, 0.01), wear, Vector3(0.95, 1.05, 1.08), 16, 10)
		k.ball(0.168, Vector3(0, 0.145, 0.004), Color("#0d1622"), Vector3(0.97, 1.05, 1.12), 16, 6, Vector3.ZERO, 1.05, 1.67, 2.18, 1.93)
		k.ball(0.12, Vector3(0, 0.055, -0.062), wear, Vector3(1.05, 0.62, 0.98), 12, 8)
		k.ring(0.105, 0.016, Vector3(0, 0, 0.012), DARK, 16, 6, Vector3(1.57, 0, 0))
	else:
		_hair(k, int(l.hair), hair, worn)
		_hat(k, worn, wear, int(l.head_color) == 0)
		_face(k, int(l.face))
	_part(_head, k)


## The top of a ball, down to angle `to`.
static func _cap(k: LowPoly, r: float, to: float, at: Vector3, col: Color, scale: Vector3, tilt := 0.0) -> void:
	k.ball(r, at, col, scale, 12, 6, Vector3(tilt, 0, 0), 0.0, to)


static func _hair(k: LowPoly, style: int, col: Color, worn: int) -> void:
	var hat := worn == DriverLook.CAP or worn == DriverLook.BEANIE
	if style == 1:
		_cap(k, 0.117, 1.45, Vector3(0, 0.14, 0.008), col, Vector3(0.95, 1.15, 1.02), 0.38)
	else:
		_cap(k, 0.121, 1.5, Vector3(0, 0.145, 0.012), col, Vector3(0.97, 1.15, 1.03), 0.42)
	match style:
		0:
			if not hat:
				k.ball(0.075, Vector3(0.02, 0.262, -0.05), col, Vector3(1.25, 0.55, 0.95), 9, 5, Vector3(0, 0, -0.15))
		2:
			if not hat:
				for i in 13:
					var a := i * 2.4
					var r := 0.03 + 0.075 * sqrt(i / 13.0)
					k.cyl(0.036, 0, 0.12, Vector3(cos(a) * r, 0.27 - r * r * 5, sin(a) * r + 0.01), col, 5, Vector3(sin(a) * r * 7, 0, -cos(a) * r * 7))
		3:
			for i in 24:
				var y := 1.0 - i / 23.0 * 1.05
				var a := i * 2.4
				var r := sqrt(maxf(0.0, 1.0 - y * y))
				var z := sin(a) * r
				if (hat and y > 0.15) or (z < -0.35 and y < 0.55):
					continue
				k.ball(0.043, Vector3(cos(a) * r * 0.112, 0.15 + y * 0.128, z * 0.115 + 0.012), col, Vector3.ONE, 6, 4)
		4:
			k.turned(_v2([[0.132, -0.1], [0.122, 0.1]]), 14, Vector3(0, 0.09, 0.004), col, Vector3.ZERO, Vector3(1, 1, 1.02), false, -1.15, 2.3)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(0.024, 0.2, 0.075), Vector3(s * 0.112, 0.095, -0.03), col)
			if not hat:
				k.ball(0.06, Vector3(-0.03, 0.225, -0.082), col, Vector3(1.5, 0.5, 0.5))
		5:
			k.ball(0.055, Vector3(0, 0.12 if hat else 0.275, 0.135 if hat else 0.07), col)
			if not hat:
				k.ball(0.06, Vector3(0.02, 0.235, -0.075), col, Vector3(1.3, 0.5, 0.6))


static func _hat(k: LowPoly, worn: int, col: Color, is_white: bool) -> void:
	if worn == DriverLook.CAP:
		_cap(k, 0.131, 1.5, Vector3(0, 0.178, 0.005), col, Vector3(1, 0.98, 1.05))
		k.turned(_v2([[0, -0.006], [0.115, -0.006], [0.11, 0.006], [0, 0.006]]), 14, Vector3(0, 0.183, -0.085), col.darkened(0.1), Vector3(-0.12, 0, 0), Vector3(0.98, 1, 1.15), false, PI * 0.5, PI)
		k.ball(0.012, Vector3(0, 0.307, 0.005), col, Vector3.ONE, 6, 4)
		k.box(Vector3(0.06, 0.035, 0.01), Vector3(0, 0.226, -0.127), DARK if is_white else WHITE, Vector3(0.35, 0, 0))
	elif worn == DriverLook.BEANIE:
		_cap(k, 0.132, 1.6, Vector3(0, 0.175, 0.012), col, Vector3(1, 1.12, 1.05))
		k.cyl(0.134, 0.136, 0.05, Vector3(0, 0.182, 0.012), col.darkened(0.12), 14, Vector3.ZERO, Vector3(1, 1, 1.05))
		k.ball(0.03, Vector3(0, 0.335, 0.012), WHITE)


static func _face(k: LowPoly, kind: int) -> void:
	if kind == 3:
		k.ball(0.082, Vector3(0, 0.072, -0.042), DARK, Vector3(1.08, 0.8, 1.02), 12, 7)
		return
	if kind == 0:
		return
	for s: float in [-1.0, 1.0]:
		if kind == 1:
			k.ring(0.028, 0.0045, Vector3(s * 0.041, 0.14, -0.118), DARK, 14, 5)
		else:
			k.box(Vector3(0.066, 0.038, 0.012), Vector3(s * 0.041, 0.14, -0.119), Color("#0d1622"), Vector3(0, s * 0.12, 0))
		k.box(Vector3(0.006, 0.008, 0.12), Vector3(s * 0.103, 0.147, -0.058), DARK)
	k.box(Vector3(0.022, 0.006, 0.008), Vector3(0, 0.147, -0.121), DARK)


## The arrest's poses, each held still: "hands_up", "behind" (back) and "hold" (an arm out, to the one beside).
func pose(kind: String) -> void:
	for i in _arms.size():
		var s := -1.0 if i == 0 else 1.0
		match kind:
			"hands_up":
				_arms[i].rotation = Vector3(PI * 0.92, 0.0, s * 0.3)
			"behind":
				_arms[i].rotation = Vector3(-0.55, 0.0, -s * 0.22)
			"hold":
				_arms[i].rotation = Vector3(1.15 if i == 0 else 0.0, 0.0, s * 0.12)


## Breathing, looking about, shifting weight. Stands still with Reduced motion.
func tick(dt: float, still: bool) -> void:
	if still:
		return
	_t += dt
	var b := sin(_t * 1.7)
	_torso.scale.y = 1.0 + b * 0.006
	_torso.rotation.y = sin(_t * 0.37) * 0.05
	_head.position.y = 1.495 + b * 0.003
	_head.rotation = Vector3(sin(_t * 0.61) * 0.04, sin(_t * 0.43) * 0.22, 0)
	for i in _arms.size():
		_arms[i].rotation.x = sin(_t * 0.9 + i * 2.0) * 0.045


## 0 hidden .. 1 solid.
func set_alpha(a: float) -> void:
	if is_equal_approx(a, _alpha):
		return
	_alpha = a
	visible = a > 0.02
	for m in _mats:
		m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if a >= 0.999 else BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		m.albedo_color.a = a
