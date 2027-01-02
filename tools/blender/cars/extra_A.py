"""Helpers of the Tier A car scripts that skin_builder.py lacks. Distances along the car count from the front axle, as in shape()."""
import math

from skin_builder import VIEWS, Vector, cross2, cut, mix, oval, tidy


def round_lamp(k, x, z, r, y, lean=0.25, back=0.30, sides=10, rim="Rim"):
    """An upright round lamp that stands out of a sloping fender: glass, a bright ring, and a painted barrel that runs back
    into the skin. y: its middle; lean: how far the glass lies back (metres of y per metre of z)."""
    def ring(rr, dy):
        return [Vector((x + math.cos(math.tau * (n + 0.5) / sides) * rr, y + math.sin(math.tau * (n + 0.5) / sides) * rr * lean + dy,
                        z + math.sin(math.tau * (n + 0.5) / sides) * rr)) for n in range(sides)]
    glass, edge, far = ring(r * 0.84, -0.012), ring(r, 0.0), ring(r * 0.94, back)
    k.solid.append([glass, "Head_Lamp", True])
    for n in range(sides):
        m = (n + 1) % sides
        k.solid.append([[edge[n], edge[m], glass[m], glass[n]], rim, True])
        k.solid.append([[far[n], far[m], edge[m], edge[n]], k.paint, True])


def flush_tail(k, housing, *lenses, wrap=None, wrap_lenses=(), cone=0.25):
    """Rear lights level with the body. housing, lenses: outlines seen from the rear.
    wrap, wrap_lenses: the part on the side, as (distance behind the front axle, height)."""
    n = len(k.tris)
    k.patch(housing, "rear", "Trim", off=0.003, cone=cone)
    for l in lenses:
        k.patch(l, "rear", "Tail_Lamp", off=0.006, cone=cone)
    side = lambda poly: [(k.yf + y, z) for y, z in poly]
    if wrap:
        k.patch(side(wrap), "side", "Trim", off=0.003, cone=cone)
    for l in wrap_lenses:
        k.patch(side(l), "side", "Tail_Lamp", off=0.006, cone=cone)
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
    bar(k, low, up, mat, (False, False))


def front_lamp(k, poly, *panes, rim="Trim", inset=0.012):
    """A headlamp level with the body: dark housing, and either the given lit panes or one pane that fills it."""
    k.patch(poly, "front", rim, off=0.004, cone=0.10)
    if not panes:
        x0, x1, z0, z1 = min(p[0] for p in poly), max(p[0] for p in poly), min(p[1] for p in poly), max(p[1] for p in poly)
        cx, cz, kx, kz = (x0 + x1) / 2, (z0 + z1) / 2, 1 - 2 * inset / (x1 - x0), 1 - 2 * inset / (z1 - z0)
        panes = ([(cx + (x - cx) * kx, cz + (z - cz) * kz) for x, z in poly],)
    for p in panes:
        k.patch(p, "front", "Head_Lamp", off=0.009, cone=0.10)


def pipes(k, xs, z, r, y=None, sides=6, mat="Rim", mouth=True):
    """Exhaust pipes: a bright barrel with a dark mouth, 20 triangles each instead of 28."""
    for x in xs:
        yy = y if y is not None else k.face_rear(x, z) + 0.03
        ring = lambda rr, dy: [Vector((x + math.cos(math.tau * n / sides) * rr, yy + dy, z + math.sin(math.tau * n / sides) * rr)) for n in range(sides)]
        out, back, dark = ring(r, 0.0), ring(r, -0.09), ring(r * 0.76, 0.004)
        for n in range(sides):
            m = (n + 1) % sides
            k.solid.append([[back[n], back[m], out[m], out[n]][::-1], mat, x > 0.001])
        k.solid.append([out[::-1], mat, x > 0.001])
        if mouth:
            k.solid.append([dark[::-1], "Grille_Dark", x > 0.001])


def bar(k, lo, hi, mat, caps=(False, True), mirror=True, hide=()):
    """Skin.block() without the end faces nobody sees. caps: which of the ends lo and hi to close;
    hide: the sides to leave out, by the corner they start from."""
    n = len(k.solid)
    k.block(lo, hi, mat, mirror)
    drop = [n + i for i in (0, 1) if not caps[i]] + [n + 2 + i for i in hide]
    k.solid = [q for i, q in enumerate(k.solid) if i not in drop]


def projector(k, poly, eyes, n=7):
    """A headlamp behind clear glass: dark edge, unlit silver bowl, and only the projectors shine. eyes: (x, z, radius)."""
    k.patch(poly, "front", "Trim", off=0.003, cone=0.10, cover=False)
    x0, x1, z0, z1 = min(p[0] for p in poly), max(p[0] for p in poly), min(p[1] for p in poly), max(p[1] for p in poly)
    cx, cz, kx, kz = (x0 + x1) / 2, (z0 + z1) / 2, 1 - 0.028 / (x1 - x0), 1 - 0.028 / (z1 - z0)
    k.patch([(cx + (x - cx) * kx, cz + (z - cz) * kz) for x, z in poly], "front", "Rim", off=0.006, cone=0.10, cover=False)
    for x, z, r in eyes:
        k.patch(oval(x, z, r * 1.35, r * 1.35, n), "front", "Trim", off=0.009, cone=0.05, cover=False)
        k.patch(oval(x, z, r, r, n), "front", "Head_Lamp", off=0.012, cone=0.05, cover=False)


def popup_rounds(k, x0, x1, y0, y1, rise=0.11, n=9):
    """Pop-up lamps with two round lights side by side in a dark face, each in a bright ring."""
    k.popup(x0, x1, y0, y1, rise, "square")
    parts = k.pods["parts"]
    i = next(i for i, p in enumerate(parts) if p[1] == "Head_Lamp")
    pts = parts.pop(i)[0]
    y, lo, hi = pts[0].y, min(p.z for p in pts), max(p.z for p in pts)
    r = min((hi - lo) * 0.62, (x1 - x0) * 0.225)
    for u in (0.27, 0.73):
        cx = mix(x0, x1, u)
        for rr, mat, dy in ((r, "Rim", 0.002), (r * 0.80, "Head_Lamp", -0.003)):
            parts.append([[Vector((x, y + dy, z)) for x, z in oval(cx, (lo + hi) / 2, rr, rr, n)], mat, True])


def rounds(k, view, spots, r, mat, ring=None, n=8):
    """Round lamps, optionally in a ring: spots (x, z)."""
    for x, z in spots:
        if ring:
            k.patch(oval(x, z, r * 1.28, r * 1.28, n), view, ring, off=0.011, cone=-0.05)
        k.patch(oval(x, z, r, r, n), view, mat, off=0.017, cone=-0.05)


def flat_handles(k):
    """Door handles as slim dark recesses in the door, 4 triangles instead of 24. Call before Skin.side."""
    k.handle = lambda y, drop=0.10, mat=None, length=0.15: k.patch([(y - length / 2, k.belt(y) - drop - 0.011), (y + length / 2, k.belt(y) - drop - 0.011),
                (y + length / 2, k.belt(y) - drop + 0.011), (y - length / 2, k.belt(y) - drop + 0.011)], "side", mat or "Trim", off=0.004, cone=0.1, cover=False)


def lamp(k, poly, *parts, view="front", mat="Trim", cone=0.10):
    """A lamp level with the body, built in layers. poly: its outline, in the housing's material. parts: (material, outline), each
    a hair above the last."""
    k.patch(poly, view, mat, off=0.003, cone=cone, cover=False)
    for i, (m, q) in enumerate(parts):
        k.patch(q, view, m, off=0.006 + 0.0025 * min(i, 3), cone=cone, cover=False)


def shrink(poly, d):
    """The outline moved in by about d on every side."""
    x0, x1, z0, z1 = min(p[0] for p in poly), max(p[0] for p in poly), min(p[1] for p in poly), max(p[1] for p in poly)
    cx, cz, kx, kz = (x0 + x1) / 2, (z0 + z1) / 2, 1 - 2 * d / (x1 - x0), 1 - 2 * d / (z1 - z0)
    return [(cx + (x - cx) * kx, cz + (z - cz) * kz) for x, z in poly]


def ring_lamp(k, x, z, radii, view="rear", n=10, cone=0.30, off=0.003):
    """Round lamp of rings, outermost first. radii: (radius, material)."""
    for i, (r, m) in enumerate(radii):
        k.patch(oval(x, z, r, r, n if i < 2 else max(6, n - 3)), view, m, off=off + 0.0035 * i, cone=cone, cover=False)


def disc(k, x, y, z, r, mat, n=7, rear=False, lean=0.0):
    """A flat round face that stands free, for lamps inside a scoop. lean: how far it lies back (y per z)."""
    q = [Vector((a, y + (b - z) * lean, b)) for a, b in oval(x, z, r, r, n)]
    if ((q[1] - q[0]).cross(q[2] - q[0]).y > 0) != rear:
        q = q[::-1]
    k.solid.append([q, mat, x > 0.001])


def slim(k):
    """Cheap door furniture, to be called before Skin.side: handles as dark recesses, mirror arms without their hidden ends."""
    flat_handles(k)
    full = k.mirror

    def mirror(*a, **kw):
        n = len(k.solid)
        full(*a, **kw)
        k.solid = [q for i, q in enumerate(k.solid) if i - n not in (3, 5)]
    k.mirror = mirror


def blade(k, *a, **kw):
    """Skin.wing() without its two end faces, for a blade that ends in end plates or fins."""
    n = len(k.solid)
    k.wing(*a, **kw)
    x = max(v.x for v in k.solid[n][0])
    k.solid[n:n + 6] = [q for q in k.solid[n:n + 6] if not all(abs(abs(v.x) - x) < 1e-6 and v.x * q[0][0].x > 0 for v in q[0])]


def floor_strips(k):
    """Closes the floor beside the wheels on cars with an extra ring between the wheel arch and the bumper: there the
    builder's own floor ends at the middle strip. Nothing happens on cars without such a ring."""
    s = k.s
    xi, floor = s["track_f"] * 0.5 - s["tire_w"] * 0.5 - 0.03, s["sill_z"] + 0.01
    for edge, sg in ((k.yf - s["arch_r"], -1), (k.yr + s["arch_r"], 1)):
        out = sorted((r[0] for r in k.rings[2:-2] if (r[0].y - edge) * sg > -1e-3), key=lambda p: p.y * sg)
        for p, q in zip(out, out[1:]):
            z = lambda v: floor if v is out[-1] else v.z
            k.quad(Vector((xi, p.y, floor)), Vector((p.x, p.y, z(p))), Vector((q.x, q.y, z(q))), Vector((xi, q.y, floor)), "Grille_Dark", Vector((0, 0, -1)))


def floor_pads(k):
    """Closes the small gap between the floor and the inside of each wheel."""
    s, z = k.s, k.s["sill_z"] + 0.012
    for y, track in ((k.yf, s["track_f"]), (k.yr, s["track_r"])):
        x, r = track * 0.5 - s["tire_w"] * 0.5 - 0.002, s["arch_r"] + 0.09
        k.solid.append([[Vector(p) for p in ((x - 0.10, y - r, z), (x - 0.10, y + r, z), (x, y + r, z), (x, y - r, z))], "Trim", True])


def side_floor(k):
    """Closes the slit between floor and sill where the flank bulges between the wheels."""
    s = k.s
    a, b, floor = k.yf + s["arch_r"], k.yr - s["arch_r"], s["sill_z"] + 0.01
    x = min(k.w(a), k.w(b)) - s.get("tuck", 0.05) - 0.01
    low = [r[0] for r in k.rings if a - 1e-3 < r[0].y < b + 1e-3]
    for p, q in zip(low, low[1:]):
        if max(p.x, q.x) - x > 0.013:
            k.solid.append([[Vector((x, p.y, floor)), Vector((x, q.y, floor)), q.copy(), p.copy()], "Grille_Dark", True])


# --- checks: python extra_A.py close 44 | cost 44 ---------------------------------------------------------------------
def _script(cid):
    import glob
    import os
    return glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), cid + "_*.py"))[0]


def close_views(cid):
    """Front corner, rear corner, front, rear and two views from below, to docs/car_references/compare/<id>_close.png."""
    import glob
    import os
    import numpy as np
    from PIL import Image
    import compare_views as c
    tris, cols, names, who = c.load_glb(glob.glob(os.path.join(c.ROOT, "assets", "cars", "Tier_*", cid + "_*.glb"))[0])
    two = np.array([w.startswith("Wheel") for w in who])
    y0, y1 = tris[..., 1].min(), tris[..., 1].max()

    def shot(d, at, w, h, px):
        o = np.array(d, float); o /= np.linalg.norm(o)
        r = np.cross([0, 0, 1], o); r /= np.linalg.norm(r)
        u = np.cross(o, r)
        cx, cy = np.dot(at, r), np.dot(at, u)
        im = c.raster(tris, cols, r, u, o, (cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2), px * 2, two)[0]
        return Image.fromarray(im).resize((int(w * px), int(h * px)), Image.LANCZOS)
    rows = [(shot((.55, -.8, .22), (.55, y0 + .25, .62), 1.75, 1.15, 430), shot((.55, .8, .22), (.55, y1 - .25, .70), 1.75, 1.15, 430)),
            (shot((0, -1, .05), (0, 0, .67), 2.1, 1.35, 360), shot((0, 1, .05), (0, 0, .67), 2.1, 1.35, 360)),
            (shot((.5, -.6, -.6), (0, 0, .4), 4.6, 2.4, 165), shot((.5, .6, -.6), (0, 0, .4), 4.6, 2.4, 165))]
    sheet, y = Image.new("RGB", (1530, sum(r[0].height + 6 for r in rows)), "white"), 0
    for a, b in rows:
        sheet.paste(a, (0, y)); sheet.paste(b, (a.width + 10, y)); y += a.height + 6
    out = os.path.join(c.REF, "compare", cid + "_close.png")
    sheet.save(out)
    print(out)


def cost(cid):
    """Roughly how many triangles each line of a car's dress() costs, dearest first."""
    import sys
    from skin_builder import Skin
    f = _script(cid)
    src = open(f, encoding="utf8").read()
    ns = {"__name__": "x", "__file__": f}
    exec(compile(src, f, "exec"), ns)
    k = Skin(ns["SPEC"], "Paint", "Accent")
    k.glass()
    count = lambda: 2 * (len(k.tris) - len(k.covered) - len(k.gone)) + sum((len(p[0]) - 2) * (2 if p[2] else 1) for p in k.solid)
    last, out = [None, count()], {}

    def step(frame, event, arg):
        n = count()
        if last[0]:
            out[last[0]] = out.get(last[0], 0) + n - last[1]
        last[:] = [frame.f_lineno, n]
        return step
    sys.settrace(lambda frame, event, arg: step if frame.f_code.co_name == "dress" else None)
    ns["dress"](k)
    sys.settrace(None)
    for n, c in sorted(out.items(), key=lambda t: -t[1])[:20]:
        print(c, src.split("\n")[n - 1].strip()[:110])


if __name__ == "__main__":
    import sys
    {"close": close_views, "cost": cost}[sys.argv[1]](sys.argv[2])
