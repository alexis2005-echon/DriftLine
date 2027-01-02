"""Builds every assets/models/traffic/traf_*.glb. Run: python build_traffic_models.py [kind ...]   (pip install bpy)

traffic_body.py is the builder, traffic_specs.py the measured shapes, this file the trucks' loads, wheels and export.
Nodes: Body (7 damage blend shapes), Glass, WheelFL/FR/RL/RR, HeadLamp_L/R, TailLamp_L/R, and MountedSedan (truckB),
Load (container_truck, forklift), MastForks (forklift). Materials: Traf_Paint, Traf_Glass, Traf_Trim, Traf_Metal; Traf_Wood on the
forklift's crates. -X is left.
"""
import json
import os
import sys
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from traffic_body import *
from traffic_specs import SPECS, LC

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.environ.get("TRAF_OUT", os.path.join(ROOT, "assets", "models", "traffic"))
META = os.environ.get("TRAF_META", os.path.join(HERE, "_traffic_build_meta.json"))
WOOD = 6
SHAPES = ["dent_front", "dent_rear", "dent_left", "dent_right", "dent_roof", "crumple_front", "crumple_rear"]


def rgba(h):
    f = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(f(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (1.0,)


def materials():
    out = []
    for name, hx, met, rough in (("Traf_Paint", "DCE0E6", 0.25, 0.34), ("Traf_Glass", "1B2B3A", 0.12, 0.10),
                                 ("Traf_Trim", "1D2025", 0.04, 0.72), ("Traf_Metal", "C8CDD4", 0.55, 0.34), ("Traf_Wood", "C2925A", 0.0, 0.85)):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = rgba(hx)
        b.inputs["Metallic"].default_value = met
        b.inputs["Roughness"].default_value = rough
        out.append(m)
    return out[:4] + [None, None, out[4]]                   # HEAD and TAIL faces are exported as Traf_Metal


def dent(shape, co, hw, y0, y1, h):
    """Offset of one body point in a damage shape: at most about 10 percent of the half width."""
    L, D = y1 - y0, hw * 0.10
    r = 0.86 + 0.14 * math.sin(co.x * 13 + co.y * 9.1 + co.z * 14.3)
    x, y, z = co
    ramp = lambda v: min(max(v, 0.0), 1.0)
    if shape in ("dent_front", "dent_rear"):
        s = 1 if shape == "dent_front" else -1
        t = ramp(1 - ((y1 - y) if s > 0 else (y - y0)) / (L * 0.22))
        w = t * t * ramp(1 - abs(z - h * 0.43) / (h * 0.46)) * r
        return Vector((0, -s * D * w, -0.15 * D * w))
    if shape in ("dent_left", "dent_right"):
        s = -1 if shape == "dent_left" else 1
        t = ramp((s * x - hw * 0.35) / (hw * 0.65))
        w = t * t * ramp(1 - abs(y - (y0 + y1) / 2) / (L * 0.42)) * ramp(1 - abs(z - h * 0.45) / (h * 0.48)) * r
        return Vector((-s * D * w, 0, 0))
    if shape == "dent_roof":
        w = ramp((z - h * 0.72) / (h * 0.28)) * ramp(1 - abs(y - (y0 + y1) / 2) / (L * 0.4)) * (0.4 + 0.6 * ramp(1 - abs(x) / hw)) * r
        return Vector((0, 0, -D * w))
    s = 1 if shape == "crumple_front" else -1
    t = ramp(1 - ((y1 - y) if s > 0 else (y - y0)) / (L * 0.30)) ** 1.5 * r * 1.15
    up = 0.25 * ramp(1 - abs(z - h * 0.55) / (h * 0.25)) * ramp(1 - abs(x) / hw)
    return Vector((-0.2 * D * t * x / hw, -s * 1.05 * D * t, D * t * up))


def to_object(name, faces, mats, origin=None):
    """Soup faces -> mesh object with the stored normals. Double corners are merged, n-gons triangulated here."""
    from mathutils.geometry import tessellate_polygon
    o = origin or Vector()
    used = sorted({m for _, _, m in faces})
    idx = {m: i for i, m in enumerate(used)}
    vid, verts, tris, norms, mi, seen = {}, [], [], [], [], set()
    for pts, nrm, m in faces:
        ids = []
        for p in pts:
            k = (round(p.x, 4), round(p.y, 4), round(p.z, 4))
            if k not in vid:
                vid[k] = len(verts)
                verts.append(Vector(k) - o)
            ids.append(vid[k])
        ts = tessellate_polygon([pts]) if len(pts) > 3 else [(0, 1, 2)]
        fn = poly_normal(pts) if len(pts) > 2 else Vector((0, 0, 1))
        for a, b, c in ts:
            key = frozenset((ids[a], ids[b], ids[c]))
            if len(key) < 3 or key in seen:
                continue
            n = (pts[b] - pts[a]).cross(pts[c] - pts[a])
            if n.length < 2e-7:
                continue
            if n.dot(fn) < 0:
                b, c = c, b
            seen.add(key)
            tris.append((ids[a], ids[b], ids[c]))
            norms += [nrm[a], nrm[b], nrm[c]]
            mi.append(idx[m])
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], tris)
    for m in used:
        me.materials.append(mats[m])
    me.polygons.foreach_set("material_index", mi)
    me.polygons.foreach_set("use_smooth", [True] * len(tris))
    me.normals_split_custom_set([n.normalized() if n.length > 0 else Vector((0, 0, 1)) for n in norms])
    me.update()
    ob = bpy.data.objects.new(name, me)
    ob.location = o
    bpy.context.collection.objects.link(ob)
    return ob


def add_wheels(soup, s, wheel_at):
    hw = s["W"] / 2
    w = s.get("tyre_w", 0.20)
    for tag, d in (("F", s["wheels"][0]), ("R", s["wheels"][1])):
        r = s["R_rear"] if tag == "R" and "R_rear" in s else s["R"]
        rim = s["rim"] * r / s["R"]
        for sd, sx in (("L", -1), ("R", 1)):
            nm = "Wheel" + tag + sd
            wheel(soup, nm, r, rim, w, sx, s.get("wheel", "spoke"), s.get("spokes", 5), dual=s.get("dual", 0.0) if tag == "R" else 0.0)
            wheel_at[nm] = Vector((sx * (s.get("track", hw - 0.035) - w / 2), (s["wheels"][0] + s["wheels"][1]) / 2 - d, r))


def common(soup, s, b):
    for d, z in s.get("handles", []):
        x = max((v.co.x for v in b.bm.verts if abs(v.co.y - d) < 0.35 and abs(v.co.z - z) < 0.14), default=s["W"] / 2)
        w, h = s.get("handle_size", (0.095, 0.014))
        box(soup, s, (x - 0.03, x + 0.014), (d - w, d + w), (z - h, z + h), s.get("handle_mat", PAINT), mirror=True, skip=("left",))
    if "rails" in s:
        tube(soup, s, s["rails"], 0.018, TRIM)
    if "spoiler" in s:
        x, d0, d1, z = s["spoiler"]
        prism(soup, s, [(d0, z - 0.02), (d1, z - 0.05), (d1 + 0.01, z - 0.03), (d0, z + 0.022)], x, PAINT)
    m = s.get("mirror")
    if m:
        mirror_part(soup, s, m["x"][0], m["x"][1], m["d"], m["z"][0], m["z"][1], m.get("mat", PAINT), m.get("depth", 0.14), m.get("foot"))


# --- trucks' frames and loads, bus extras, forklift ----------------------------------------------------------------------

def lamp_box(soup, s, x, d, z):
    for sgn, sd in ((1, "R"), (-1, "L")):
        a, b = sorted((x[0] * sgn, x[1] * sgn))
        box(soup, s, (a, b), d, z, METAL, node="TailLamp_" + sd)


def frame(soup, s, d0, d1, z0, z1, tail_z, hw, flap=True):
    """Ladder frame, tank, rear under-run bar, lamps and mud flaps."""
    box(soup, s, (0.28, 0.42), (d0, d1), (z0, z1), TRIM, mirror=True)
    w0, w1 = s["wheels"]
    r = s["R"]
    box(soup, s, (-0.28, 0.28), (w0 - 0.1, w0 + 0.1), (r - 0.05, z0 + 0.05), TRIM)
    tube(soup, s, [(-hw + 0.3, w1, r), (hw - 0.3, w1, r)], 0.07, TRIM, mirror=False, sides=6)
    box(soup, s, (0.44, hw - 0.12), (w0 + 0.72, w0 + 1.30), (r - 0.02, z1 - 0.03), TRIM, bevel=0.04)
    box(soup, s, (-hw + 0.12, -0.44), (w0 + 0.72, w0 + 1.05), (r + 0.02, z1 - 0.03), METAL, bevel=0.02)
    box(soup, s, (-hw + 0.1, hw - 0.1), (d1 - 0.10, d1 - 0.02), (tail_z - 0.28, tail_z - 0.17), TRIM)
    box(soup, s, (hw - 0.50, hw - 0.04), (d1 - 0.06, d1 - 0.01), (tail_z - 0.09, tail_z + 0.09), TRIM, mirror=True)
    lamp_box(soup, s, (hw - 0.47, hw - 0.07), (d1 - 0.01, d1 + 0.012), (tail_z - 0.065, tail_z + 0.065))
    box(soup, s, (-0.19, 0.19), (d1 - 0.05, d1 - 0.005), (tail_z - 0.10, tail_z + 0.05), METAL)
    if flap:
        box(soup, s, (hw - 0.42, hw - 0.03), (w1 + r + 0.13, w1 + r + 0.15), (0.16, z0 + 0.1), TRIM, mirror=True)


def rear_doors(soup, s, hw, d, z0, z1):
    """Two doors with lock bars and hinges on a flat rear wall."""
    box(soup, s, (-0.008, 0.008), (d, d + 0.006), (z0, z1), TRIM, skip=("front",))
    for z in (z0, z1):
        box(soup, s, (-hw + 0.07, hw - 0.07), (d, d + 0.006), (z - 0.008, z + 0.008), TRIM, skip=("front",))
    tube(soup, s, [(0.13, d + 0.03, z0 - 0.02), (0.13, d + 0.03, z1 + 0.02)], 0.013, METAL)
    h = lerp(z0, z1, 0.26)
    box(soup, s, (0.12, 0.42), (d + 0.02, d + 0.045), (h - 0.018, h + 0.018), METAL, mirror=True)
    for k in (0.1, 0.5, 0.9):
        z = lerp(z0, z1, k)
        box(soup, s, (hw - 0.24, hw - 0.0), (d, d + 0.025), (z - 0.03, z + 0.03), METAL, mirror=True, skip=("front",))


def cargo_box(soup, s, hw, d0, d1, z0, z1, ribs, door_z):
    box(soup, s, (-hw, hw), (d0, d1), (z0, z1), PAINT, bevel=0.03)
    for z in (z0 + 0.005, z1 - 0.10):                   # alloy rails along the foot and the roof edge
        box(soup, s, (hw - 0.01, hw + 0.012), (d0 + 0.05, d1 - 0.02), (z, z + 0.085), METAL, mirror=True, skip=("left",))
    for d in ribs:
        box(soup, s, (hw - 0.01, hw + 0.006), (d - 0.012, d + 0.012), (z0 + 0.10, z1 - 0.11), TRIM, mirror=True, skip=("left", "top", "bottom"))
    rear_doors(soup, s, hw, d1, *door_z)


def extra_cargo(soup, s):
    hw = s["W"] / 2
    cargo_box(soup, s, hw, 1.78, 4.39, 0.64, 2.19, [], (0.72, 2.07))
    for a, b in (((1.78, 0.37), (2.92, 0.37)), ((3.72, 0.37), (4.38, 0.46))):     # painted skirt with the wheel cut-out
        q = [a, b, (b[0] + (0.17 if b[0] < 3 else 0), 0.65), (a[0] - (0.17 if a[0] > 3 else 0), 0.65)]
        prism(soup, s, q, hw - 0.005, PAINT, x0=hw - 0.06, mirror=True)
    box(soup, s, (-hw + 0.3, hw - 0.3), (1.6, 4.36), (0.34, 0.64), TRIM)
    box(soup, s, (-hw + 0.02, hw - 0.02), (4.34, 4.385), (0.46, 0.64), PAINT)
    lamp_box(soup, s, (0.46, 0.79), (4.385, 4.40), (0.50, 0.59))
    box(soup, s, (-0.20, 0.20), (4.36, 4.40), (0.36, 0.48), METAL)


def extra_truck_a(soup, s):
    frame(soup, s, 1.9, 5.84, 0.58, 0.80, 0.70, 1.08)
    cargo_box(soup, s, 1.09, 2.17, 5.90, 0.81, 2.89, [2.88, 3.48, 4.08, 4.68, 5.28], (0.92, 2.73))


def extra_container(soup, s):
    frame(soup, s, 1.9, 6.38, 0.58, 0.80, 0.70, 1.08)
    box(soup, s, (-1.10, 1.10), (2.18, 6.36), (0.80, 0.87), TRIM)
    hw, d0, d1, z0, z1, n = 1.22, 2.22, 6.34, 0.88, 2.95, "Load"
    for d in (d0, d1 - 0.12):                           # corner posts, then the ribbed walls set in between them
        box(soup, s, (hw - 0.12, hw), (d, d + 0.12), (z0, z1), PAINT, node=n, mirror=True)
    for z in (z0, z1 - 0.10):
        box(soup, s, (hw - 0.08, hw), (d0 + 0.12, d1 - 0.12), (z, z + 0.10), PAINT, node=n, mirror=True, skip=("front", "back"))
        box(soup, s, (-hw + 0.12, hw - 0.12), (d0, d0 + 0.08), (z, z + 0.10), PAINT, node=n, skip=("left", "right"))
        box(soup, s, (-hw + 0.12, hw - 0.12), (d1 - 0.08, d1), (z, z + 0.10), PAINT, node=n, skip=("left", "right"))
    bm = bmesh.new()
    mid = sum(s["wheels"]) / 2
    N = 13
    st = (d1 - d0 - 0.24) / N
    line = []
    for i in range(N):
        a = d0 + 0.12 + i * st
        line += [(hw - 0.055, a), (hw - 0.055, a + st * .34), (hw - 0.012, a + st * .5), (hw - 0.012, a + st * .84)]
    line.append((hw - 0.055, d1 - 0.12))
    vs = [(bm.verts.new((x, mid - d, z0 + 0.09)), bm.verts.new((x, mid - d, z1 - 0.09))) for x, d in line]
    for (a, b), (c, e) in zip(vs, vs[1:]):
        bm.faces.new((a, b, e, c))
    bm.normal_update()
    if sum(f.normal.x for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    soup.add_bm(n, bm, PAINT, True, 15)
    bm.free()
    box(soup, s, (-hw + 0.06, hw - 0.06), (d0 + 0.05, d1 - 0.04), (z0 + 0.03, z1 - 0.015), PAINT, node=n, skip=("left", "right", "bottom"))
    hold = Soup()
    rear_doors(hold, s, hw - 0.03, d1 - 0.03, z0 + 0.12, z1 - 0.12)
    soup.nodes[n] += hold.nodes["Body"]


def extra_truck_b(soup, s):
    frame(soup, s, 1.7, 5.84, 0.52, 0.72, 0.62, 1.06)
    hw, d0, d1 = 1.08, 1.98, 5.92
    box(soup, s, (-hw + 0.02, hw - 0.02), (1.92, d1 - 0.03), (0.72, 0.82), TRIM)
    for a in ((hw - 0.045, hw),):
        box(soup, s, a, (d0, d1), (0.77, 1.17), PAINT, mirror=True)
        box(soup, s, (hw - 0.005, hw + 0.01), (d0 + 0.10, d1 - 0.12), (0.86, 1.08), METAL, mirror=True, skip=("left",))
    box(soup, s, (-hw + 0.045, hw - 0.045), (d1 - 0.045, d1), (0.77, 1.17), PAINT, skip=("left", "right"))
    box(soup, s, (-hw + 0.14, hw - 0.14), (d1 - 0.005, d1 + 0.01), (0.86, 1.08), METAL, skip=("front",))
    box(soup, s, (-hw, hw), (1.90, 1.97), (0.77, 1.20), PAINT)
    for x in (0.0, 0.52, 1.0):                          # head board
        box(soup, s, (x - 0.018, x + 0.018), (1.92, 1.95), (1.18, 1.89), PAINT, mirror=x > 0)
    for z in (1.55, 1.90):
        box(soup, s, (-1.02, 1.02), (1.915, 1.955), (z - 0.02, z + 0.02), PAINT)
    # the sedan on the bed: an older four-door, one piece
    c = dict(SPECS["traf_sedanC"], gaps=[], marks=[], cols=3, flare=0.0)
    c["marks"] = [m for m in SPECS["traf_sedanC"]["marks"] if m[2] in (HEAD, TAIL) or m[0] == "side"][:3]
    c["marks"] += [("front", [(0, 0.60), (0.36, 0.60), (0.33, 0.69), (0, 0.69)], TRIM, {}), ("front", [(0, 0.28), (0.5, 0.28), (0.46, 0.40), (0, 0.40)], TRIM, {}),
                   ("rear", [(0.50, 0.80), (0.82, 0.78), (0.82, 1.0), (0.60, 1.01)], GLASS, dict(regs=LC, rim=0.012, rim_mat=TRIM))]
    c["marks"] = [m for m in c["marks"] if m[2] != TAIL]
    t = Soup()
    b = Body(c, t, node="MountedSedan")
    b.dress()
    b.finish()
    for sx in (-1, 1):
        for d in c["wheels"]:
            w = Soup()
            wheel(w, "w", c["R"], c["rim"], 0.19, sx, "spoke", 5, sides=10)
            at = Vector((sx * 0.76, sum(c["wheels"]) / 2 - d, c["R"]))
            t.nodes["MountedSedan"] += [([p + at for p in pts], n, m) for pts, n, m in w.nodes["w"]]
    k = 0.845
    off = Vector((0, sum(s["wheels"]) / 2 - 3.98, 0.825))
    soup.nodes["MountedSedan"] = [([p * k + off for p in pts], n, m) for pts, n, m in t.nodes["MountedSedan"]]


def extra_bus(soup, s):
    hw = s["W"] / 2
    for d0, d1 in ((2.9, 3.85), (7.6, 8.55)):
        box(soup, s, (-0.55, 0.55), (d0, d1), (2.92, 3.05), PAINT, bevel=0.05)
    # folding door on the kerb side (+X), proud of the wall by a finger
    x = hw + 0.012
    box(soup, s, (hw - 0.05, x), (0.82, 1.92), (0.40, 2.38), TRIM, skip=("left",))
    for a in (0.88, 1.42):
        box(soup, s, (x - 0.01, x + 0.006), (a, a + 0.44), (0.52, 2.28), GLASS, skip=("left",))
    for sx in (-1, 1):
        tube(soup, s, [(sx * 1.10, 0.85, 2.66), (sx * 1.30, 0.45, 2.58), (sx * 1.38, 0.12, 2.42)], 0.03, TRIM, mirror=False)
    mirror_part(soup, s, 1.26, 1.50, 0.16, 1.98, 2.42, TRIM, 0.10)
    box(soup, s, (-hw + 0.64, hw - 0.64), (1.9, 9.6), (0.30, 0.40), TRIM)


def build_forklift(soup, s, wheel_at):
    hw = s["W"] / 2
    # chassis tub, step, hood under the seat, counterweight
    prism(soup, s, [(1.30, 0.28), (2.95, 0.20), (2.95, 0.62), (2.10, 0.47), (1.85, 0.47), (1.72, 0.66), (1.30, 0.72)], 0.33, TRIM)
    prism(soup, s, [(1.86, 0.18), (2.70, 0.18), (2.74, 0.42), (2.92, 0.62), (2.95, 0.98), (2.84, 1.02), (2.15, 0.46), (1.86, 0.44)], hw - 0.035, PAINT, x0=hw - 0.13, mirror=True, bevel=0.015)
    prism(soup, s, [(2.12, 0.46), (2.95, 0.46), (2.95, 1.06), (2.72, 1.0), (2.22, 0.975), (2.12, 0.90)], hw - 0.13, PAINT, bevel=0.03)
    box(soup, s, (-0.40, 0.40), (1.72, 2.13), (0.60, 0.685), TRIM)
    prism(soup, s, [(2.93, 0.60), (3.47, 0.60), (3.47, 0.76), (3.40, 0.80), (3.38, 0.95), (3.46, 0.98), (3.42, 1.09), (3.30, 1.12), (2.93, 1.12)], hw - 0.025, PAINT, bevel=0.035)
    prism(soup, s, [(2.90, 0.22), (3.44, 0.18), (3.45, 0.60), (2.90, 0.60)], 0.32, TRIM)
    box(soup, s, (-0.30, 0.30), (3.36, 3.415), (0.82, 0.93), TRIM)
    for d, r in ((1.45, 0.38), (3.04, 0.315)):          # mud guards
        zc = 0.33 if d < 2 else 0.265
        pts = [(d + r * math.cos(a), zc + r * math.sin(a)) for a in (math.radians(v) for v in (25, 55, 90, 125, 155))]
        prof = pts + [(d + (r - 0.025) * (p[0] - d) / r, zc + (r - 0.025) * (p[1] - zc) / r) for p in reversed(pts)]
        prism(soup, s, prof, hw - 0.01, PAINT if d < 2 else TRIM, x0=hw - 0.25, mirror=True)
    # seat, column, wheel
    prism(soup, s, [(2.18, 0.97), (2.64, 0.97), (2.66, 1.06), (2.20, 1.10)], 0.23, TRIM, bevel=0.025)
    prism(soup, s, [(2.56, 1.05), (2.68, 1.05), (2.76, 1.44), (2.68, 1.49), (2.62, 1.44)], 0.23, TRIM, bevel=0.03)
    prism(soup, s, [(1.60, 0.66), (1.78, 0.66), (1.84, 0.95), (1.94, 1.28), (1.86, 1.32), (1.64, 1.10)], 0.10, TRIM, bevel=0.02)
    ring = []
    for i in range(11):
        a = math.tau * i / 10
        ring.append((0.16 * math.cos(a), 1.93 + 0.13 * math.sin(a), 1.385 - 0.09 * math.sin(a)))
    tube(soup, s, ring, 0.012, TRIM, mirror=False)
    # overhead guard
    g = 0.47
    tube(soup, s, [(g, 1.50, 0.70), (g, 1.72, 1.55), (g, 1.84, 1.92), (g, 2.02, 2.08), (g, 2.86, 2.11), (g, 2.95, 1.45), (g, 2.90, 0.98)], 0.033, TRIM)
    for d in (1.95, 2.13, 2.31, 2.49, 2.67, 2.85):
        box(soup, s, (-g, g), (d - 0.018, d + 0.018), (2.055, 2.10), TRIM, skip=("left", "right"))
    for sgn, sd in ((1, "R"), (-1, "L")):
        a, b = sorted((sgn * 0.46, sgn * 0.60))
        box(soup, s, (a, b), (1.66, 1.74), (1.76, 1.90), TRIM, bevel=0.015)
        box(soup, s, (a + 0.018, b - 0.018), (1.645, 1.66), (1.778, 1.882), METAL, node="HeadLamp_" + sd)
        a, b = sorted((sgn * 0.27, sgn * 0.44))
        box(soup, s, (a, b), (2.90, 2.925), (2.06, 2.12), METAL, node="TailLamp_" + sd)
    # mast: two channels a side, cylinder, cross beams, carriage, backrest, forks
    M = "MastForks"
    box(soup, s, (0.27, 0.40), (1.09, 1.25), (0.14, 2.14), TRIM, node=M, mirror=True)
    box(soup, s, (0.20, 0.27), (1.12, 1.22), (0.16, 2.08), METAL, node=M, mirror=True)
    for z in (0.22, 1.76, 2.06):
        box(soup, s, (-0.40, 0.40), (1.14, 1.28), (z, z + 0.07), TRIM, node=M)
    tube(soup, s, [(0.14, 1.30, 0.30), (0.14, 1.30, 1.70)], 0.032, METAL, node=M, sides=6)
    tube(soup, s, [(0.33, 1.26, 0.82), (0.33, 1.56, 0.78)], 0.035, TRIM, node=M)
    for z in (0.22, 0.52):
        box(soup, s, (-0.54, 0.54), (1.01, 1.09), (z, z + 0.09), TRIM, node=M)
    for x in (-0.54, -0.36, -0.18, 0.0, 0.18, 0.36, 0.54):
        box(soup, s, (x - 0.014, x + 0.014), (1.02, 1.05), (0.60, 1.20), TRIM, node=M)
    box(soup, s, (-0.555, 0.555), (1.015, 1.055), (1.18, 1.215), TRIM, node=M)
    prism(soup, s, [(0.0, 0.135), (0.25, 0.10), (1.00, 0.085), (1.01, 0.62), (0.965, 0.62), (0.955, 0.15), (0.0, 0.15)], 0.40, METAL, node=M, x0=0.27, mirror=True)
    # pallet with five crates: node Load, so a hit can hide it and burst the crates
    for x in (-0.46, 0.0, 0.46):
        box(soup, s, (x - 0.05, x + 0.05), (0.03, 0.97), (0.155, 0.235), WOOD, node="Load")
    box(soup, s, (-0.54, 0.54), (0.02, 0.98), (0.235, 0.265), WOOD, node="Load")
    for x in (-0.36, 0.0, 0.36):
        box(soup, s, (x - 0.165, x + 0.165), (0.14, 0.86), (0.265, 0.685), WOOD, bevel=0.018, node="Load")
    for x in (-0.19, 0.19):
        box(soup, s, (x - 0.165, x + 0.165), (0.20, 0.82), (0.685, 1.06), WOOD, bevel=0.018, node="Load")


SPECS["traf_cargoVan"]["extra"] = extra_cargo
SPECS["traf_truckA"]["extra"] = extra_truck_a
SPECS["traf_truckB"]["extra"] = extra_truck_b
SPECS["traf_container_truck"]["extra"] = extra_container
SPECS["traf_bus"]["extra"] = extra_bus
SPECS["traf_forklift"]["build"] = build_forklift


def build(kind, mats):
    s = SPECS[kind]
    soup = Soup()
    wheel_at = {}
    if "build" in s:
        s["build"](soup, s, wheel_at)
    else:
        b = Body(s, soup)
        b.dress()
        common(soup, s, b)
        b.finish()
    if "extra" in s:
        s["extra"](soup, s)
    add_wheels(soup, s, wheel_at)
    objs = []
    for name, faces in soup.nodes.items():
        o = wheel_at.get(name)
        if o is None and "Lamp_" in name:
            ps = [p for f in faces for p in f[0]]
            o = sum(ps, Vector()) / len(ps)
        if name in wheel_at:
            ob = to_object(name, faces, mats)
            ob.location = o
        else:
            ob = to_object(name, faces, mats, o)
        objs.append(ob)
    body = bpy.data.objects["Body"]
    co = [v.co.copy() for v in body.data.vertices]
    allp = [o.matrix_basis @ v.co for o in objs if not o.name.startswith("Wheel") for v in o.data.vertices]
    core = [p for p in allp if abs(p.x) < s["W"] * 0.42]
    y0, y1 = min(p.y for p in core), max(p.y for p in core)
    h, hw = max(p.z for p in allp), s["W"] / 2
    by0, by1, bh = min(p.y for p in co), max(p.y for p in co), max(p.z for p in co)
    body.shape_key_add(name="Basis", from_mix=False)
    for sh in SHAPES:
        k = body.shape_key_add(name=sh, from_mix=False)
        k.value = 0.0
        for i, p in enumerate(co):
            k.data[i].co = p + dent(sh, p, hw, by0, by1, bh)
    if os.environ.get("DBG"):
        print({o.name: len(o.data.polygons) for o in objs}, {o.name: [round(v, 2) for v in o.location] for o in objs if "Lamp" in o.name})
    tris = sum(len(o.data.polygons) for o in objs)
    return objs, dict(length=round(y1 - y0, 3), width=round(max(s["W"], s.get("wide", 0)), 3), height=round(h, 3), wheel_r=s["R"], y_min=round(y0, 3), y_max=round(y1, 3),
                      z_max=round(h, 3), tris=tris, materials=sorted({m.name for o in objs for m in o.data.materials}),
                      nodes=sorted(o.name for o in objs), blend_shapes=SHAPES)


def main():
    want = sys.argv[1:] or list(SPECS)
    meta = {}
    if os.path.exists(META):
        meta = json.load(open(META, encoding="utf-8"))
    for kind in want:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        objs, info = build(kind, materials())
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, kind + ".glb"), export_format="GLB", export_yup=True, export_apply=False,
                                  export_morph=True, export_morph_normal=False, export_texcoords=False, export_animations=False, export_skins=False)
        meta[kind] = info
        print("BUILT %s tris=%d  %.2f x %.2f x %.2f" % (kind, info["tris"], info["length"], info["width"], info["height"]))
    with open(META, "w", encoding="utf-8") as f:
        json.dump(meta, f, indent=2)


if __name__ == "__main__":
    main()
