"""Cargo hauler: long-nose sleeper tractor + skeletal log trailer with a removable "Load" — Blender 5.x bpy.

-Y is the front. The game (VehicleModels._glb_special) bakes everything but "Load" into one mesh, flat colours only,
so detail is colour and shape, never overlapping decal faces (they flicker on phones).
The load lives strictly between HEADBOARD_Y and TAIL_Y; build_semi() refuses to export if it does not.
"""
import math
import os
import sys
import bpy

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "cars"))
from car_builder import MeshBuilder, hex_to_rgba, make_materials, tri_count

HEADBOARD_Y = -1.94     # rear face of the trailer's headboard: no log may pass it
TAIL_Y = 6.29           # rear end of the truck
DECK_Z = 1.40           # top of the bunks, where the logs lie
STAKE_X = 1.09          # inner face of the stakes
WHEEL_R = 0.49
WHEEL_SIDES = 11
STEER_Y = -5.35
DRIVE_YS = (-1.95, -0.88)
TRAILER_YS = (4.32, 5.39)
BUNK_YS = (-1.35, 0.90, 3.15, 5.60)

EXTRA_MATS = {          # name: (hex, roughness)
    "Cream": ("E9DFC6", 0.45),
    "Bark": ("6B452A", 0.95),
    "Bark_Light": ("80553A", 0.95),
    "Cut_Wood": ("D9AE72", 0.90),
    "Heart_Wood": ("B9824A", 0.90),
    "Strap": ("F0A818", 0.70),
    "Frame": ("3A4049", 0.70),
    "Amber": ("FFA51E", 0.40),
}


def lerp3(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def cylinder(mb, p0, p1, r0, r1, sides, mat, cap0, cap1, heart=None, turn=0.0):
    """A cylinder from p0 to p1 (both ends given, so nothing can run past them); cap None = an end nobody sees. heart: centre colour of the p1 cap."""
    ax = [p1[i] - p0[i] for i in range(3)]
    along_z = abs(ax[2]) > abs(ax[1])

    def ring(c, r):
        out = []
        for i in range(sides):
            a = turn + 2.0 * math.pi * i / sides
            u, v = math.cos(a) * r, math.sin(a) * r
            out.append((c[0] + u, c[1] + v, c[2]) if along_z else (c[0] + u, c[1], c[2] + v))
        return out

    a, b = ring(p0, r0), ring(p1, r1)
    for i in range(sides):
        j = (i + 1) % sides
        mb.add_quad(a[i], a[j], b[j], b[i], mat, mirror_x=False)
    if cap0 is not None:
        mb.add_face([mb.add_vert(p) for p in reversed(a)], cap0, mirror_x=False)
    if heart is None and cap1 is None:
        return
    if heart is None:
        mb.add_face([mb.add_vert(p) for p in b], cap1, mirror_x=False)
        return
    h = ring(p1, r1 * 0.45)
    for i in range(sides):
        j = (i + 1) % sides
        mb.add_quad(b[i], b[j], h[j], h[i], cap1, mirror_x=False)
    mb.add_face([mb.add_vert(p) for p in h], heart, mirror_x=False)


def window(mb, q, m, frame, glass):
    """Quad q (a b c d: bottom pair, then top pair back) as a frame with a pane set in it. m: left, right, bottom, top shares."""
    a, b, c, d = q
    le, ri, bo, to = m

    def at(u, v):
        return lerp3(lerp3(a, b, u), lerp3(d, c, u), v)

    i = (at(le, bo), at(1 - ri, bo), at(1 - ri, 1 - to), at(le, 1 - to))
    for k in range(4):
        n = (k + 1) % 4
        mb.add_quad(q[k], q[n], i[n], i[k], frame)
    mb.add_quad(i[0], i[1], i[2], i[3], glass)


def truck_wheel(mb, x_in, x_out, y, k):
    """One wheel (or a dual pair, when wide) on side k."""
    cz = WHEEL_R * math.cos(math.pi / WHEEL_SIDES)

    def ring(x, r, n=WHEEL_SIDES):
        turn = math.pi / n - math.pi * 0.5      # a flat on the ground
        return [(k * x, y + math.cos(turn + math.tau * i / n) * r, cz + math.sin(turn + math.tau * i / n) * r) for i in range(n)]

    def band(a, b, mat):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            mb.add_quad(a[i], a[j], b[j], b[i], mat, mirror_x=False)

    def cap(a, mat):
        mb.add_face([mb.add_vert(p) for p in a], mat, mirror_x=False)

    inner, outer = ring(x_in, WHEEL_R), ring(x_out - 0.02, WHEEL_R)
    lip, hub = ring(x_out, 0.30), ring(x_out - 0.08, 0.12)
    band(inner, outer, "Tire")      # the inner side stays open: it faces the chassis
    band(outer, lip, "Tire")
    band(lip, hub, "Rim")
    cap(hub, "Frame")


def build_cab(mb, paint):
    # --- hood: a loft from grille to cowl ---
    def hood_ring(y, w, zt):
        return [(0.0, y, zt + 0.05), (w * 0.68, y, zt), (w, y, zt - 0.17), (w, y, 0.80)]

    rings = [hood_ring(-6.10, 0.66, 1.60), hood_ring(-5.35, 0.76, 1.80), hood_ring(-4.50, 0.86, 1.93)]
    for a, b in zip(rings, rings[1:]):
        for i in range(3):
            mb.add_quad(a[i], a[i + 1], b[i + 1], b[i], paint)
    f = rings[0]
    mb.add_quad(f[0], f[1], f[2], (0.0, -6.10, 1.43), paint)
    window(mb, [(-0.66, -6.10, 0.80), (0.66, -6.10, 0.80), (0.66, -6.10, 1.43), (-0.66, -6.10, 1.43)],
           (0.07, 0.07, 0.06, 0.12), "Rim", "Grille_Dark")
    for x in (0.14, 0.40):
        mb.add_box((x, -6.13, 1.10), (0.06, 0.06, 0.52), "Rim")
    mb.add_box((0.0, -5.96, 1.70), (0.05, 0.16, 0.10), "Rim", mirror_x=False)

    # --- front fenders: an arch over the steer wheels, with the lamp pods on their noses ---
    cz, seg = 0.47, 6
    def arch(r, x):
        return [(x, STEER_Y - math.cos(math.pi * i / seg) * r, cz + math.sin(math.pi * i / seg) * r * 1.02) for i in range(seg + 1)]
    oi, oo, io, ii = arch(0.70, 0.62), arch(0.70, 1.20), arch(0.58, 1.20), arch(0.58, 0.62)
    for i in range(seg):
        mb.add_quad(oi[i], oi[i + 1], oo[i + 1], oo[i], paint)
        mb.add_quad(oo[i], oo[i + 1], io[i + 1], io[i], paint)
        mb.add_quad(io[i], io[i + 1], ii[i + 1], ii[i], "Trim")
    for e in (0, seg):
        mb.add_quad(oi[e], oo[e], io[e], ii[e], paint)
    mb.add_box((0.92, -6.02, 0.98), (0.54, 0.34, 0.38), paint)
    mb.add_box((0.88, -6.20, 0.99), (0.34, 0.05, 0.24), "Head_Lamp")
    # bumper: chrome, swept back at its ends
    mb.add_tapered_box([(-1.22, -6.12, 0.38), (1.22, -6.12, 0.38), (1.22, -6.12, 0.76), (-1.22, -6.12, 0.76)],
                       [(-1.02, -6.38, 0.40), (1.02, -6.38, 0.40), (1.02, -6.38, 0.74), (-1.02, -6.38, 0.74)], "Rim", mirror_x=False)

    # --- cab and sleeper: one shell, each window set into its own wall ---
    def foot(z):
        return [(0.0, -4.50, z), (0.92, -4.50, z), (1.10, -4.26, z), (1.10, -3.40, z), (1.10, -2.50, z), (0.0, -2.50, z)]

    levels = [foot(z) for z in (0.80, 1.34, 1.52, 1.96)]
    for lv, mat in zip(range(3), (paint, "Cream", paint)):
        a, b = levels[lv], levels[lv + 1]
        for i in range(5):
            mb.add_quad(a[i], a[i + 1], b[i + 1], b[i], mat)
    mb.add_face([mb.add_vert(p) for p in levels[0]], "Trim")
    belt = levels[3]
    top = [(0.0, -4.16, 2.80), (0.84, -4.16, 2.80), (1.03, -3.98, 2.80), (1.05, -3.40, 2.80), (1.05, -2.50, 2.80), (0.0, -2.50, 2.80)]
    window(mb, [belt[0], belt[1], top[1], top[0]], (0.03, 0.05, 0.10, 0.08), paint, "Car_Glass")
    mb.add_quad(belt[1], belt[2], top[2], top[1], paint)
    window(mb, [belt[2], belt[3], top[3], top[2]], (0.08, 0.14, 0.06, 0.14), paint, "Car_Glass")
    window(mb, [belt[3], belt[4], top[4], top[3]], (0.30, 0.30, 0.34, 0.26), paint, "Car_Glass")
    mb.add_quad(belt[4], belt[5], top[5], top[4], paint)
    # roof fairing, rising over the sleeper
    r0, r1, r2, r3 = (0.0, -3.20, 3.46), (0.80, -3.20, 3.42), (0.80, -2.50, 3.42), (0.0, -2.50, 3.46)
    s1, s2 = (0.99, -3.10, 3.28), (0.99, -2.50, 3.28)
    mb.add_quad(top[0], top[1], r1, r0, paint)
    mb.add_quad(top[1], top[2], s1, r1, paint)
    mb.add_tri(top[2], top[3], s1, paint)
    mb.add_quad(top[3], top[4], s2, s1, paint)
    mb.add_quad(r1, s1, s2, r2, paint)
    mb.add_quad(r0, r1, r2, r3, paint)
    mb.add_face([mb.add_vert(p) for p in (top[5], r3, r2, s2, top[4])], paint)
    # sun visor, three roof marker lamps, mirrors, door handle
    mb.add_box((0.0, -4.27, 2.79), (1.76, 0.30, 0.06), "Trim", rot_euler=(0.30, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, -3.95, 2.95), (0.14, 0.12, 0.10), "Amber", mirror_x=False)
    mb.add_box((0.58, -3.95, 2.95), (0.14, 0.12, 0.10), "Amber")
    mb.add_box((1.20, -4.30, 2.30), (0.10, 0.08, 0.56), "Rim")
    mb.add_box((1.12, -3.56, 1.72), (0.05, 0.16, 0.05), "Rim")


def build_chassis(mb, paint):
    # tractor: frame rails, fuel tanks with a step, upright exhaust stacks, drive-wheel mudguards
    mb.add_box((0.0, -2.45, 0.80), (0.86, 4.10, 0.24), "Frame", mirror_x=False)
    for k in (-1.0, 1.0):
        cylinder(mb, (k * 0.86, -4.30, 0.58), (k * 0.86, -2.86, 0.58), 0.29, 0.29, 8, "Rim", "Rim", None, turn=math.pi / 8)
        cylinder(mb, (k * 0.94, -2.34, 0.92), (k * 0.94, -2.34, 2.10), 0.11, 0.11, 6, "Frame", None, "Frame")
        cylinder(mb, (k * 0.94, -2.34, 2.10), (k * 0.94, -2.34, 3.58), 0.07, 0.07, 6, "Rim", None, "Grille_Dark")
    mb.add_box((0.0, -1.40, 0.97), (0.90, 0.90, 0.10), "Trim", mirror_x=False)     # the fifth wheel
    mb.add_box((0.94, -0.28, 0.60), (0.50, 0.04, 0.62), "Trim")                    # mud flaps
    # trailer: spine, headboard, landing legs, bunks with stakes, tail
    mb.add_box((0.42, 2.11, 1.14), (0.16, 8.22, 0.26), "Frame")
    mb.add_box((0.0, HEADBOARD_Y - 0.04, 2.14), (2.28, 0.08, 1.80), "Frame", mirror_x=False)
    for x in (0.38, 1.10):
        mb.add_box((x, HEADBOARD_Y - 0.11, 2.14), (0.10, 0.08, 1.88), "Cream" if x > 1.0 else "Trim")
    mb.add_box((0.52, 0.55, 0.66), (0.12, 0.12, 0.74), "Frame")
    for y in BUNK_YS:
        mb.add_box((0.0, y, DECK_Z - 0.07), (2.44, 0.18, 0.14), paint, mirror_x=False)
        mb.add_box((STAKE_X + 0.055, y, DECK_Z + 0.84), (0.11, 0.12, 1.68), paint)
    for y in (1.30, 2.70):
        mb.add_box((1.10, y, 1.14), (0.06, 0.16, 0.10), "Amber")
    mb.add_box((0.0, 6.16, 0.98), (2.40, 0.14, 0.30), "Frame", mirror_x=False)
    mb.add_box((0.0, 6.16, 0.58), (2.20, 0.12, 0.14), "Cream", mirror_x=False)     # under-run bar
    mb.add_box((0.60, 6.16, 0.74), (0.10, 0.10, 0.22), "Frame")
    mb.add_box((0.80, 6.255, 0.99), (0.40, 0.07, 0.18), "Tail_Lamp")
    mb.add_box((0.94, 6.00, 0.55), (0.50, 0.04, 0.58), "Trim")
    for k in (-1.0, 1.0):
        truck_wheel(mb, 0.90, 1.19, STEER_Y, k)
        for y in DRIVE_YS + TRAILER_YS:
            truck_wheel(mb, 0.68, 1.19, y, k)


def build_load(mb):
    """Fourteen logs in nested rows between the stakes, sawn ends to the rear, under three straps."""
    r = 0.262
    step = r * math.sqrt(3.0)
    rows = [(4, 0), (3, 1), (4, 2), (3, 3)]
    n = 0
    for count, row in rows:
        for c in range(count):
            x = (c - (count - 1) * 0.5) * (2.0 * r + 0.006)
            z = DECK_Z + r + row * step
            front = HEADBOARD_Y + 0.10 + 0.05 * ((n * 5) % 4)
            back = 5.98 - 0.09 * ((n * 7) % 5)
            r0, r1 = (r, r * 0.90) if n % 2 == 0 else (r * 0.90, r)
            cylinder(mb, (x, front, z), (x, back, z), r0, r1, 8, "Bark" if (n * 3) % 5 < 3 else "Bark_Light",
                     None, "Cut_Wood", heart="Heart_Wood", turn=math.pi / 8 + n * 0.3)
            n += 1
    z_top, z_side = DECK_Z + r + 3 * step + r, DECK_Z + r + 2 * step
    hull = [(1.065, DECK_Z), (1.065, z_side + 0.06), (0.76, z_top - 0.07), (0.56, z_top + 0.015)]
    hull = hull + [(-x, z) for x, z in reversed(hull)]
    for y in (-0.30, 2.05, 4.40):
        for a, b in zip(hull, hull[1:]):
            mb.add_quad((a[0], y - 0.05, a[1]), (b[0], y - 0.05, b[1]), (b[0], y + 0.05, b[1]), (a[0], y + 0.05, a[1]), "Strap", mirror_x=False)


def build_semi():
    repo_root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
    glb_path = os.path.join(repo_root, "assets", "models", "vehicles", "Semi_Truck.glb")
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = make_materials("Semi", {
        "paint_hex": "B5301F", "paint_metallic": 0.45, "paint_roughness": 0.28, "trim_hex": "1A1D22",
        "rim_hex": "C8CDD4", "rim_metallic": 0.85, "rim_roughness": 0.24, "coat_weight": 0.78,
    })
    for name, (hex_, rough) in EXTRA_MATS.items():
        m = bpy.data.materials.new(name)
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_)
        bsdf.inputs["Roughness"].default_value = rough
        mats[name] = m
    order = ["Paint_Semi", "Car_Glass", "Trim", "Grille_Dark", "Tire", "Rim", "Head_Lamp", "Tail_Lamp"] + list(EXTRA_MATS)

    mb = MeshBuilder(order)
    build_cab(mb, "Paint_Semi")
    build_chassis(mb, "Paint_Semi")
    body = mb.to_object("Body", mats)
    load_mb = MeshBuilder(order)
    build_load(load_mb)
    load_obj = load_mb.to_object("Load", mats)

    ys = [v.co.y for v in load_obj.data.vertices]
    xs = [abs(v.co.x) for v in load_obj.data.vertices]
    assert min(ys) > HEADBOARD_Y and max(ys) < TAIL_Y, f"load runs off the trailer: {min(ys):.2f}..{max(ys):.2f}"
    assert max(xs) < STAKE_X, f"load goes through the stakes: {max(xs):.3f}"

    print(f"SEMI: body={tri_count(body)} load={tri_count(load_obj)} total={tri_count(body) + tri_count(load_obj)}")
    bpy.ops.object.select_all(action="DESELECT")
    for o in (body, load_obj):
        for i in reversed(range(len(o.material_slots))):    # drop the slots this mesh does not use
            if not any(p.material_index == i for p in o.data.polygons):
                o.data.materials.pop(index=i)
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=glb_path, export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_materials="EXPORT",
    )


if __name__ == "__main__":
    build_semi()
