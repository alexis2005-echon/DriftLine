"""Helpers for the Tier S cars that skin_builder.py lacks (first part copied from the other tiers' extra files).
Distances along the car count from the front axle, as in shape()."""
from skin_builder import VIEWS, Vector, cross2, cut, mix, oval, tidy


def flush_tail(k, housing, *lenses, wrap=None, wrap_lenses=()):
    """Rear lights level with the body. housing, lenses: outlines seen from the rear.
    wrap, wrap_lenses: the part on the side, as (distance behind the front axle, height)."""
    n = len(k.tris)
    k.patch(housing, "rear", "Trim", off=0.003, cone=0.25)
    for l in lenses:
        k.patch(l, "rear", "Tail_Lamp", off=0.006, cone=0.25)
    side = lambda poly: [(k.yf + y, z) for y, z in poly]
    if wrap:
        k.patch(side(wrap), "side", "Trim", off=0.003, cone=0.25)
    for l in wrap_lenses:
        k.patch(side(l), "side", "Tail_Lamp", off=0.006, cone=0.25)
    k.solid += [[list(t), m, True] for t, m in k.tris[n:]]      # loose pieces: merged into one flat face they would sink into the curved corner
    del k.tris[n:]


def fix_side_window_spike(k, min_cone=0.04, max_cone=0.22):
    """Cover the twisted front-lower side-window triangle (near the mirror) that Skin.glass() skips when n.x < 0.22."""
    i, j, out = VIEWS["side"]
    for w in k.s["side_glass"]:
        poly = k.window(*w)
        for idx, t in enumerate(k.shell):
            if idx in k.gone or idx in k.covered:
                continue
            n = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
            d = n.dot(out)
            if d < min_cone or d >= max_cone:
                continue
            tri = [(v[i], v[j]) for v in t]
            area = cross2(tri[0], tri[1], tri[2])
            if abs(area) < 1e-9:
                continue
            clip = tri if area > 0 else tri[::-1]
            piece = [tuple(p) for p in poly]
            for e in range(3):
                piece = cut(piece, clip[e], clip[(e + 1) % 3])
                if len(piece) < 3:
                    break
            piece = tidy(piece)
            if len(piece) < 3:
                continue
            got = abs(sum(piece[e][0] * piece[e - 1][1] - piece[e - 1][0] * piece[e][1] for e in range(len(piece))))
            if got < 2e-6:
                continue
            if got > abs(area) * 0.999:
                k.covered.add(idx)
            ns = [k.vn[tuple(round(c, 4) for c in v)] for v in t]
            pts = []
            for p in piece:
                wa = cross2(p, tri[1], tri[2]) / area
                wb = cross2(tri[0], p, tri[2]) / area
                wc = 1.0 - wa - wb
                pts.append(t[0] * wa + t[1] * wb + t[2] * wc + (ns[0] * wa + ns[1] * wb + ns[2] * wc).normalized() * 0.008)
            for e in range(1, len(pts) - 1):
                k.quad(pts[0], pts[e], pts[e + 1], pts[e + 1], "Car_Glass", n)


def seam(k, pts, view="rear", width=0.007):
    """A panel gap (trunk lid, bumper edge) through points of the rear, front or top view; top and side views count along the
    car from the front axle."""
    i, j = VIEWS[view][:2]
    at = lambda p: (p[0], k.yf + p[1]) if view == "top" else ((k.yf + p[0], p[1]) if view == "side" else p)
    for p, q in zip(pts, pts[1:]):
        p, q = at(p), at(q)
        d = Vector((q[0] - p[0], q[1] - p[1]))
        n = Vector((-d.y, d.x)).normalized() * width * 0.5
        k.patch([(p[0] - n.x, p[1] - n.y), (q[0] - n.x, q[1] - n.y), (q[0] + n.x, q[1] + n.y), (p[0] + n.x, p[1] + n.y)], view, "Trim", off=0.002, cone=0.1, cover=False)


def uprights(k, x, foot, head, z, mat, thick=0.030, lean=0.0):
    """Wedge-shaped wing supports that grow out of the trunk lid. foot, head: (front, rear) distances at the lid and under
    the blade; z: height of the blade's underside; lean: how far the head stands inwards."""
    h = thick * 0.5
    a, b = (k.at("top", x, k.yf + y)[0].z - 0.02 for y in foot)
    low = [(x - h, k.yf + foot[0], a), (x + h, k.yf + foot[0], a), (x + h, k.yf + foot[1], b), (x - h, k.yf + foot[1], b)]
    up = [(x - h - lean, k.yf + head[0], z), (x + h - lean, k.yf + head[0], z), (x + h - lean, k.yf + head[1], z), (x - h - lean, k.yf + head[1], z)]
    k.block(low, up, mat)


def flat_handles(k):
    """Door handles as slim dark recesses in the door, 4 triangles instead of 24. Call before Skin.side."""
    k.handle = lambda y, drop=0.10, mat=None, length=0.15: k.patch([(y - length / 2, k.belt(y) - drop - 0.011), (y + length / 2, k.belt(y) - drop - 0.011),
                (y + length / 2, k.belt(y) - drop + 0.011), (y - length / 2, k.belt(y) - drop + 0.011)], "side", mat or "Trim", off=0.004, cone=0.1, cover=False)


def front_lamp(k, poly, *panes, rim="Trim", inset=0.012):
    """A headlamp level with the body: dark housing, and either the given lit panes or one pane that fills it."""
    k.patch(poly, "front", rim, off=0.004, cone=0.10)
    if not panes:
        x0, x1, z0, z1 = min(p[0] for p in poly), max(p[0] for p in poly), min(p[1] for p in poly), max(p[1] for p in poly)
        cx, cz, kx, kz = (x0 + x1) / 2, (z0 + z1) / 2, 1 - 2 * inset / (x1 - x0), 1 - 2 * inset / (z1 - z0)
        panes = ([(cx + (x - cx) * kx, cz + (z - cz) * kz) for x, z in poly],)
    for p in panes:
        k.patch(p, "front", "Head_Lamp", off=0.009, cone=0.10)


def pipes(k, xs, z, r, **kw):
    """Skin.tips with the dark inside of each pipe turned to face the viewer (the builder leaves it facing forwards, so one
    looks through the pipe)."""
    n = len(k.solid)
    k.tips(xs, z, r, **kw)
    for p in k.solid[n:]:
        if p[1] == "Grille_Dark":
            p[0] = p[0][::-1]


def bar(k, x0, x1, z0, z1, mat, n=2, out=0.003):
    """A grille bar across an opening cut with scoop(), following the curve of the nose (patches find no skin there)."""
    xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    for a, b in zip(xs, xs[1:]):
        k.solid.append([[Vector((x, k.face_front(x, z) - out, z)) for x, z in ((a, z0), (b, z0), (b, z1), (a, z1))], mat, True])


def floor_strips(k):
    """Closes the floor beside the wheels on cars with an extra ring between the wheel arch and the bumper: there the
    builder's own floor ends at the middle strip. Nothing happens on cars without such a ring. (From extra_D.py)"""
    s = k.s
    xi, floor = s["track_f"] * 0.5 - s["tire_w"] * 0.5 - 0.03, s["sill_z"] + 0.01
    for edge, sg in ((k.yf - s["arch_r"], -1), (k.yr + s["arch_r"], 1)):
        out = sorted((r[0] for r in k.rings[2:-2] if (r[0].y - edge) * sg > -1e-3), key=lambda p: p.y * sg)
        for p, q in zip(out, out[1:]):
            z = lambda v: floor if v is out[-1] else v.z
            k.quad(Vector((xi, p.y, floor)), Vector((p.x, p.y, z(p))), Vector((q.x, q.y, z(q))), Vector((xi, q.y, floor)), "Grille_Dark", Vector((0, 0, -1)))


def plate(k, poly, view, mat, off=0.008, cone=0.10):
    """A wide patch on a curved nose or tail. Kept as loose pieces, like band(): merged into one flat face it would sink
    behind the patches round it."""
    n = len(k.tris)
    k.patch(poly, view, mat, off=off, cone=cone, cover=False)
    k.solid += [[list(t), m, True] for t, m in k.tris[n:]]
    del k.tris[n:]


def well(k, poly, floor, mat="Trim", wall=None, front=None):
    """Cuts convex polygon `poly` (x, y seen from above; x >= 0, y in model space) out of the skin and sinks it to a floor
    of its own: a pickup bed, or an engine cover between buttresses. floor: height, or a function of y. wall: material of
    the walls; front: material of the wall at the front end (a cab's rear window)."""
    level = floor if callable(floor) else (lambda y: floor)
    if sum(cross2((0, 0), poly[i - 1], poly[i]) for i in range(len(poly))) < 0:
        poly = poly[::-1]
    y_front = min(p[1] for p in poly)
    sink = lambda v: Vector((v.x, v.y, min(v.z, level(v.y))))
    on_edge = lambda p, q: any(abs(cross2(a, b, p)) < 2e-5 and abs(cross2(a, b, q)) < 2e-5 for a, b in zip(poly, poly[1:] + poly[:1]))
    mid = Vector((sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly), 0))
    up = Vector((0, 0, 1))
    for idx in range(len(k.shell)):
        t = k.shell[idx]
        n = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
        if idx in k.gone or n.z < 0.05:
            continue
        tri = [(v.x, v.y) for v in t]
        area = cross2(*tri)
        if abs(area) < 1e-9:
            continue
        rest, keep = (tri if area > 0 else tri[::-1]), []
        for a, b in zip(poly, poly[1:] + poly[:1]):
            keep.append(tidy(cut(rest, b, a)))
            rest = cut(rest, a, b)
            if len(rest) < 3:
                break
        rest = tidy(rest) if len(rest) > 2 else []
        if len(rest) < 3:
            continue
        ns = [k.vn[tuple(round(c, 4) for c in v)] for v in t]

        def lift(p):
            wa, wb = cross2(p, tri[1], tri[2]) / area, cross2(tri[0], p, tri[2]) / area
            v = t[0] * wa + t[1] * wb + t[2] * (1 - wa - wb)
            k.vn.setdefault(tuple(round(c, 4) for c in v), (ns[0] * wa + ns[1] * wb + ns[2] * (1 - wa - wb)).normalized())
            return v
        k.gone.add(idx)
        for piece in keep:
            if len(piece) < 3:
                continue
            q = [lift(p) for p in piece]
            for i in range(1, len(q) - 1):
                f = [q[0], q[i], q[i + 1]]
                m = (f[1] - f[0]).cross(f[2] - f[0])
                if m.length < 1e-7:
                    continue
                f = f if m.dot(n) > 0 else [f[0], f[2], f[1]]
                k.shell.append(f)
                k.tris.append([f, k.paint])
        q = [lift(p) for p in rest]
        for i in range(1, len(q) - 1):
            k.quad(sink(q[0]), sink(q[i]), sink(q[i + 1]), sink(q[i + 1]), mat, up)
        for i in range(len(rest)):
            p0, p1 = rest[i], rest[(i + 1) % len(rest)]
            if on_edge(p0, p1) and not (abs(p0[0]) < 1e-4 and abs(p1[0]) < 1e-4):
                v0, v1 = q[i], q[(i + 1) % len(q)]
                inward = mid - Vector(((p0[0] + p1[0]) / 2, (p0[1] + p1[1]) / 2, 0))
                m = front if front and abs(p0[1] - y_front) < 2e-3 and abs(p1[1] - y_front) < 2e-3 else wall or mat
                k.quad(v0, v1, sink(v1), sink(v0), m, inward)


def projector(k, poly, eyes, n=7):
    """A headlamp behind clear glass: dark edge, unlit silver bowl, and only the projectors shine. eyes: (x, z, radius)."""
    k.patch(poly, "front", "Trim", off=0.003, cone=0.10, cover=False)
    x0, x1, z0, z1 = min(p[0] for p in poly), max(p[0] for p in poly), min(p[1] for p in poly), max(p[1] for p in poly)
    cx, cz, kx, kz = (x0 + x1) / 2, (z0 + z1) / 2, 1 - 0.028 / (x1 - x0), 1 - 0.028 / (z1 - z0)
    k.patch([(cx + (x - cx) * kx, cz + (z - cz) * kz) for x, z in poly], "front", "Rim", off=0.006, cone=0.10, cover=False)
    for x, z, r in eyes:
        k.patch(oval(x, z, r * 1.35, r * 1.35, n), "front", "Trim", off=0.009, cone=0.05, cover=False)
        k.patch(oval(x, z, r, r, n), "front", "Head_Lamp", off=0.012, cone=0.05, cover=False)


def rounds(k, view, spots, r, mat, ring=None, n=8):
    """Round lamps, optionally in a ring: spots (x, z)."""
    from skin_builder import oval
    for x, z in spots:
        if ring:
            k.patch(oval(x, z, r * 1.28, r * 1.28, n), view, ring, off=0.011, cone=-0.05)
        k.patch(oval(x, z, r, r, n), view, mat, off=0.017, cone=-0.05)


def strip(k, path, view, width, mat, off=0.007, cone=0.10):
    """A thin line of light (or trim) through these points of a view, mitred at the bends, level with the body."""
    pts = [Vector(p) for p in path]
    side = []
    for i, p in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        d = ((p - a).normalized() if i else Vector((0, 0))) + ((b - p).normalized() if i < len(pts) - 1 else Vector((0, 0)))
        d.normalize()
        ref = (b - p if i < len(pts) - 1 else p - a).normalized()
        side.append(Vector((-d.y, d.x)) * width * 0.5 / max(0.5, d.dot(ref)))
    for p, q, m, n in zip(pts, pts[1:], side, side[1:]):
        plate(k, [tuple(p - m), tuple(q - n), tuple(q + n), tuple(p + m)], view, mat, off=off, cone=cone)


def sunk(k, poly, view, depth, off, **kw):
    """scoop() for an opening with a patch all round it: the walls start at the patch's height (off: the patch's own), not at
    the paint's below it, so no slit is left between the two that one could look through."""
    n = len(k.tris)
    k.scoop(poly, view, depth, **kw)
    for p in k.tris[n:]:
        if p[1] != k.paint:
            p[0] = tuple(v + k.vn[key] * off if (key := tuple(round(c, 4) for c in v)) in k.vn else v for v in p[0])


def deck_lip(k, half, mat, rise=0.022, run=0.14, n=4, back=0.02, gap=0.010):
    """Skin.lip for a deck that is curved across: its front edge floats `gap` above the paint, so that the deck never pokes through."""
    def at(x):
        y = k.face_rear(x, k.rings[-1][4].z) - back
        row = [k.at("top", min(x, half - 0.01), y - run * (1 - j / 6))[0] for j in range(7)]
        f, r = row[0], row[-1]
        h = rise * (0.5 if x == half else 1.0)
        up = gap + max(0.0, *(p.z - mix(f.z, r.z + h, j / 6) for j, p in enumerate(row)))
        return f + Vector((0, 0, up)), r + Vector((0, 0.012, h + up)), r + Vector((0, 0.016, -0.006)), f + Vector((0, 0, -0.006))
    pts = [at(half * i / n) for i in range(n + 1)]
    for a, b in zip(pts, pts[1:]):
        k.solid += [[[a[0], b[0], b[1], a[1]], mat, True], [[a[1], b[1], b[2], a[2]], mat, True], [[a[3], b[3], b[0], a[0]], mat, True]]
    e = pts[-1]
    k.solid.append([[e[3], e[2], e[1], e[0]], mat, True])


def arch_lips(k, r0, r1, out, n=7, a0=-10, a1=190):
    """Bolted-on wheel arch extensions in body colour: a band from radius r0 to r1 round each wheel that stands `out` off the
    side at the opening and runs out into the body at r1."""
    from math import cos, radians, sin
    for y in (k.yf, k.yr):
        rim = []
        for i in range(n + 1):
            a = radians(a0 + (a1 - a0) * i / n)
            p = []
            for r in (r0, r1):
                q = (y - r * cos(a), max(k.s["arch_z"] + r * sin(a), k.s["sill_z"] + 0.03))
                try:
                    p.append(k.at("side", *q)[0])
                except AssertionError:      # nothing there: below the sill or inside the opening
                    p.append(None)
            if None not in p:
                lo, hi = p
                rim.append((lo + Vector((-0.02, 0, 0)), Vector((max(lo.x, hi.x) + out, lo.y, lo.z)), lo * 0.35 + hi * 0.65 + Vector((out, 0, 0)), hi + Vector((-0.004, 0, 0))))
        for a, b in zip(rim, rim[1:]):
            for i in range(3):
                face = [a[i], b[i], b[i + 1], a[i + 1]]
                m = (face[1] - face[0]).cross(face[2] - face[0])
                axis = Vector((0, y, k.s["arch_z"]))
                want = (axis - face[0]) if i == 0 else Vector((1, 0, 0))
                want.x = 1e-3 if i == 0 else 1
                if m.dot(want) < 0:
                    face = face[::-1]
                k.solid += [[face, k.paint, True], [[Vector((-v.x, v.y, v.z)) for v in face[::-1]], k.paint, True]]


class _Ops:
    """bmesh.ops, except that dissolve_limit joins the splinters that scoop(), well() and patches leave behind: two
    neighbours of one colour become one face where that moves the surface by less than `slack` metres."""
    slack, dark = 0.002, -1        # dark: material number of the floor

    def __getattr__(self, name):
        import bmesh
        return getattr(bmesh.ops, name)

    def dissolve_limit(self, bm, **kw):
        """In place of the builder's own pass, which goes by angle and lets wide panes sink into the body. Faces grow
        together only while every corner of the whole joined face stays within `slack` of one plane."""
        import bmesh
        import math
        bm.normal_update()
        bm.faces.index_update()
        home = list(range(len(bm.faces)))
        part = [([v.co.copy() for v in f.verts], f.normal * f.calc_area()) for f in bm.faces]

        def find(a):
            while home[a] != a:
                home[a] = home[home[a]]
                a = home[a]
            return a

        def spread(pts, n):
            n = n.normalized()
            d = [p.dot(n) for p in pts]
            return max(d) - min(d)
        pairs = []
        for e in bm.edges:
            if len(e.link_faces) == 2:
                f, g = e.link_faces
                if f.material_index == g.material_index and f.normal.dot(g.normal) > 0.94:
                    a, b = part[f.index], part[g.index]
                    pairs.append((spread(a[0] + b[0], a[1] + b[1]), e, f.index, g.index, f.material_index == self.dark and f.normal.z < -0.8))
        pairs.sort(key=lambda p: p[0])
        for d, e, f, g, m in pairs:
            limit = self.slack * (4 if m else 1)
            if d >= limit:
                continue
            a, b = find(f), find(g)
            if a != b:
                pts, n = part[a][0] + part[b][0], part[a][1] + part[b][1]
                if spread(pts, n) < limit:
                    home[b] = a
                    part[a] = (pts, n)
        edges = [e for _, e, f, g, _ in pairs if find(f) == find(g)]
        verts = list({v for e in edges for v in e.verts})
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(25), verts=verts, edges=edges, delimit={"MATERIAL"})


class _Mesh:
    def __init__(self, slack, dark):
        self.ops = _Ops()
        self.ops.slack, self.ops.dark = slack, dark

    def __getattr__(self, name):
        import bmesh
        return getattr(bmesh, name)


def run(nn, name, spec, dress, path, slack=0.002):
    """run_skin_car for this tier, with splinters joined (see _Ops)."""
    import skin_builder
    skin_builder.bmesh = _Mesh(slack, 4 if spec.get("accent_hex") else 3)
    skin_builder.run_skin_car(nn, name, "Tier_S", spec, dress, path)


if __name__ == "__main__":
    # python extra_S.py holes 74     looks for slits in the built car from six sides (needs cv2): size in pixels and place in metres
    #                               in the picture; the gap under a mirror or a wing is listed too
    # python extra_S.py grid 74     every blueprint view of the car under a grid in metres (y from the front axle), to read
    #                               lamps and openings from; python extra_S.py corners 74   close renders of the built car
    import glob
    import json
    import os
    import sys
    import numpy as np
    from PIL import Image, ImageDraw
    import compare_views as cv
    what, cid = sys.argv[1:3]
    os.makedirs("/tmp/tier_s", exist_ok=True)
    if what == "grid":
        car = json.load(open(os.path.join(cv.REF, "views_S.json"), encoding="utf8"))[cid]
        L, P = car["length"], 300
        car["_yf"] = -L / 2 + car["front_overhang"]
        for name, v in car["views"].items():
            box = {"side": (-L / 2 - 0.1, -0.03, L / 2 + 0.15, 1.3), "top": (-L / 2 - 0.1, -0.06, L / 2 + 0.15, 1.12)}.get(name, (-0.06, -0.03, 1.2, 1.3))
            im = cv.place(name, v, car["sheet"], car, box, P)[0].convert("RGB")
            d, off = ImageDraw.Draw(im, "RGBA"), car["_yf"] if name in ("side", "top") else 0.0
            for n in range(int(np.ceil((box[0] - off) * 10)), int((box[2] - off) * 10) + 1):
                x = (n / 10 + off - box[0]) * P
                d.line([x, 0, x, im.height], fill=(255, 0, 0, 110 if n % 5 == 0 else 45))
                d.text((x + 1, 0), "%.1f" % (n / 10), fill=(200, 0, 0, 255))
            for n in range(int(np.ceil(box[1] * 10)), int(box[3] * 10) + 1):
                y = (box[3] - n / 10) * P
                d.line([0, y, im.width, y], fill=(0, 140, 0, 110 if n % 5 == 0 else 45))
                d.text((1, y), "%.1f" % (n / 10), fill=(0, 110, 0, 255))
            im.save(f"/tmp/tier_s/{cid}_grid_{name}.png")
    elif what == "holes":
        import cv2
        tris, cols, _, who = cv.load_glb(glob.glob(os.path.join(cv.ROOT, "assets", "cars", "Tier_S", cid + "_*.glb"))[0])
        two = np.array([w.startswith("Wheel") for w in who])
        for d in ((0.75, 0.62, 0.3), (0.75, -0.62, 0.3), (1, 0.05, 0.15), (0.3, -1, 0.3), (0.3, 1, 0.3), (0.2, 0.1, 1)):
            o = np.array(d) / np.linalg.norm(d)
            r = np.cross([0, 0, 1], o) / np.linalg.norm(np.cross([0, 0, 1], o))
            mask = cv.raster(tris, cols, r, np.cross(o, r), o, (-2.6, -1.0, 2.6, 1.9), 350, two)[1]
            n, _, st, mid = cv2.connectedComponentsWithStats((~mask).astype(np.uint8), connectivity=4)
            print(d, [(int(st[i, 4]), round(float(mid[i][0]) / 350 - 2.6, 2), round(1.9 - float(mid[i][1]) / 350, 2)) for i in range(1, n) if 12 < st[i, 4] < 3000])
    else:
        tris, cols, _, who = cv.load_glb(glob.glob(os.path.join(cv.ROOT, "assets", "cars", "Tier_S", cid + "_*.glb"))[0])
        two = np.array([w.startswith("Wheel") for w in who])
        end = np.abs(tris[..., 1]).max() - 0.55
        for name, d, at, w, h in (("front", (0.62, -0.95, 0.34), (0.35, -end, 0.5), 1.15, 0.8), ("rear", (0.62, 0.95, 0.34), (0.35, end, 0.5), 1.15, 0.8),
                                  ("below", (0.55, -0.8, -0.55), (0, 0, 0.3), 2.5, 1.2), ("whole", (0.75, 0.62, 0.30), (0, 0, 0.6), 2.5, 1.0)):
            o = np.array(d) / np.linalg.norm(d)
            r = np.cross([0, 0, 1], o) / np.linalg.norm(np.cross([0, 0, 1], o))
            u = np.cross(o, r)
            a, b = np.array(at) @ r, np.array(at) @ u
            Image.fromarray(cv.raster(tris, cols, r, u, o, (a - w, b - h, a + w, b + h), 1000 / (2 * w), two)[0]).save(f"/tmp/tier_s/{cid}_{name}.png")
