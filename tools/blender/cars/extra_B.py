"""Helpers for the Tier B cars that skin_builder.py lacks. Distances along the car count from the front axle, as in shape()."""
from skin_builder import VIEWS, Vector, cross2, cut, tidy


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


def low_rails(k, x, y0, y1, mat, h=0.032, w=0.026, n=4):
    """Roof rails that lie on the roof from y0 to y1, tapered into it at both ends. A quarter of the triangles of
    Skin.roof_rails."""
    ys = [k.yf + y0 + (y1 - y0) * i / n for i in range(n + 1)]
    a = [k.at("top", x - w / 2, y)[0] for y in ys]
    b = [k.at("top", x + w / 2, y)[0] for y in ys]
    up = lambda i: Vector((0, 0, 0.004 if i in (0, n) else h))
    for i in range(n):
        ta, tb, tc, td = a[i] + up(i), b[i] + up(i), b[i + 1] + up(i + 1), a[i + 1] + up(i + 1)
        k.solid.append([[ta, tb, tc, td], mat, True])
        k.solid.append([[b[i], b[i + 1], tc, tb], mat, True])
        k.solid.append([[a[i + 1], a[i], ta, td], mat, True])
