"""Helpers for the Tier D cars that skin_builder.py lacks. Distances along the car count from the front axle, as in shape()."""
from skin_builder import Vector, cross2, cut, mix, oval, tidy


def along(k, pts):
    """(distance from the front axle, height) points to the side view's own (y, z)."""
    return [(k.yf + y, z) for y, z in pts]


def panes(k, polys, dlo=None, doors=None):
    """Side windows by their drawn outlines. dlo: one dark outline under them all (black pillars and seals).
    doors: [(front edge, rear edge)] of the panes the doors follow, for Skin.side; default: the panes' own ends."""
    if dlo:
        k.patch(along(k, dlo), "side", "Trim", off=0.005, cone=0.34, cover=False)
    for p in polys:
        k.patch(along(k, p), "side", "Car_Glass", off=0.010, cone=0.34)
    ends = doors or [(min(q[0] for q in p), max(q[0] for q in p)) for p in polys]
    k.s["side_glass"] = [(k.yf + a, k.yf + b) for a, b in ends]


def band(k, a, b, z0, z1, mat="Trim", off=0.006, slope=0.0):
    """A rub strip, sill or colour band along the side from a to b. slope: how much higher its rear end lies."""
    n = len(k.tris)
    k.patch(along(k, [(a, z0), (b, z0 + slope), (b, z1 + slope), (a, z1)]), "side", mat, off=off, cone=0.1, cover=False)
    k.solid += [[list(t), m, True] for t, m in k.tris[n:]]      # as loose pieces: welded, the strip would be flattened into the curve of the door
    del k.tris[n:]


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


def slats(k, half, ys, z, mat="Grille_Dark", depth=0.05, rise=0.0):
    """Louvres across the car at heights z(y), each a flat strip `depth` long."""
    for y in ys:
        a, b = k.yf + y, k.yf + y + depth
        k.solid.append([[Vector((-half, a, z(y))), Vector((half, a, z(y))), Vector((half, b, z(y + depth) + rise)), Vector((-half, b, z(y + depth) + rise))], mat, False])


def round_lamp(k, x, z, r, rear=False, rim="Rim", n=8):
    """A round lamp with a bright ring."""
    v = "rear" if rear else "front"
    k.patch(oval(x, z, r, r, n), v, rim, off=0.010, cone=0.10, cover=False)
    k.patch(oval(x, z, r * 0.84, r * 0.84, n), v, "Tail_Lamp" if rear else "Head_Lamp", off=0.018, cone=0.10, cover=False)


def lens(k, poly, split=(), rear=False, inset=0.012, rim="Trim", cone=0.10):
    """Skin.eye for a lamp that runs on over the edge of the hood or round the corner: only onto skin that faces the viewer."""
    v, x0, x1 = "rear" if rear else "front", min(p[0] for p in poly), max(p[0] for p in poly)
    z0, z1 = min(p[1] for p in poly), max(p[1] for p in poly)
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    pane = [(cx + (p[0] - cx) * (1 - 2 * inset / (x1 - x0)), cz + (p[1] - cz) * (1 - 2 * inset / (z1 - z0))) for p in poly]
    if rim:
        k.patch(poly, v, rim, cone=cone, cover=False)
    edges = [x0 - 1] + list(split) + [x1 + 1]
    for a, b in zip(edges, edges[1:]):
        q = cut(cut(pane, (b - 0.006, 0.0), (b - 0.006, 9.0)), (a + 0.006, 9.0), (a + 0.006, 0.0))
        if len(q) > 2:
            k.patch(q, v, "Tail_Lamp" if rear else "Head_Lamp", off=0.016, cone=cone, cover=False)


def doors(k, shuts, mirror, handles=(), handle_mat=None, mirror_mat=None, mirror_z=0.06):
    """Door gaps through drawn points, mirror and handles where the sheet has them. handles: (distance, height)."""
    for line in shuts:
        k.shut(along(k, line))
    for y, z in handles:
        p = k.at("side", k.yf + y, z)[0]
        k.box((p.x + 0.006, k.yf + y, z), (0.022, 0.15, 0.026), handle_mat or k.paint)
    k.mirror(k.yf + mirror, mirror_mat, mirror_z)


def lamps(k, *polys, rear=False, cone=0.10):
    """Plain lamp panes, only on skin that faces the viewer and never in place of it: no splinters round a corner."""
    for p in polys:
        k.patch(p, "rear" if rear else "front", "Tail_Lamp" if rear else "Head_Lamp", off=0.016, cone=cone, cover=False)


def tails(k, *polys):
    lamps(k, *polys, rear=True)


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


def flush_tail(k, housing, *lenses, wrap=None, wrap_lenses=()):
    """Rear lights level with the body. housing, lenses: outlines seen from the rear.
    wrap, wrap_lenses: the part on the side, as (distance behind the front axle, height)."""
    k.patch(housing, "rear", "Trim", off=0.003, cone=0.25)
    for l in lenses:
        k.patch(l, "rear", "Tail_Lamp", off=0.006, cone=0.25)
    side = lambda poly: [(k.yf + y, z) for y, z in poly]
    if wrap:
        k.patch(side(wrap), "side", "Trim", off=0.003, cone=0.25)
    for l in wrap_lenses:
        k.patch(side(l), "side", "Tail_Lamp", off=0.006, cone=0.25)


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


def hood_bulge(k, outline, rise=0.022, inner=0.80):
    """A raised panel on the hood. outline: (x, distance) points of its edge from the front tip on the centre line to the
    windscreen end, x >= 0; the middle rises by `rise`."""
    y1 = outline[-1][1]
    on = lambda x, y, h: k.at("top", x, k.yf + y)[0] + Vector((0, 0, h))
    low = [on(x, y, 0.002) for x, y in outline]
    top = [on(x * inner, y1 + (y - y1) * (0.5 + inner / 2), rise) for x, y in outline]
    for a, b, c, d in zip(low, low[1:], top[1:], top):
        q = [a, b, c, d]
        n = (b - a).cross(c - a)
        k.solid.append([q if n.z > 0 else q[::-1], k.paint, True])
    end = on(0, y1, rise)
    for a, b in zip(top, top[1:]):
        n = (a - end).cross(b - end)
        if n.length > 1e-7:
            k.solid.append([[end, a, b] if n.z > 0 else [end, b, a], k.paint, True])
