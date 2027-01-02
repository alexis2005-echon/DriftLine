"""Tier F helpers that skin_builder.py lacks (never edit skin_builder.py from a tier session)."""
from skin_builder import VIEWS, cross2, cut, tidy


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


def soft_top(k, mat, a0, a1, off=0.003):
    """Fabric roof: from the windscreen's top edge to the foot of the rear window, the frame round that window, and the sides
    above the belt behind the door window. a0, a1: where that side panel begins at the belt and at the roof (y)."""
    s = k.s
    h, r, g = s["header"] - 0.01, s["rear_header"] + 0.05, s["glass_end"]
    edge = [(k.rail(h + (r - h) * n / 3) + 0.01, h + (r - h) * n / 3) for n in range(4)]
    k.patch([(0, h)] + edge + [(0, r)], "top", mat, off=off, cone=0.15)
    pil = s.get("rear_pillar", 0.05) + 0.09
    k.patch([(k.rail(r) - pil, r), (k.rail(r) + 0.05, r), (k.rail(g) + 0.05, g), (k.rail(g) - pil, g)], "top", mat, off=off, cone=0.1)
    k.patch([(0, g - 0.05), (k.rail(g) + 0.05, g - 0.05), (k.rail(g) + 0.05, g), (0, g)], "top", mat, off=off, cone=0.1)
    lo = lambda y: k.sill_line(y) - 0.016
    hi = lambda y: k.ring(y)[6].z + 0.02
    ys, yt = [a0 + (g - a0) * n / 4 for n in range(5)], [a1 + (g - a1) * n / 4 for n in range(5)]
    k.patch([(y, lo(y)) for y in ys] + [(y, max(hi(y), lo(y) + 0.004)) for y in reversed(yt)], "side", mat, off=off, cone=0.12, cover=False)


def roof_spoiler(k, y0, y1, half, mat, lift=0.004, thick=0.030):
    """Spoiler that carries the roof on over the rear window: grows out of the roof at y0 and keeps its curve across the car
    to the free edge at y1. Never thinner than 21 mm (see Skin.wing)."""
    xs = [0.0, half * 0.45, half * 0.8, half]
    front = [k.at("top", x, y0)[0] for x in xs]
    for (xa, a), (xb, b) in zip(zip(xs, front), list(zip(xs, front))[1:]):
        quad = lambda y, top: [(xa, y, a.z + top - thick), (xb, y, b.z + top - thick), (xb, y, b.z + top), (xa, y, a.z + top)]
        k.block(quad(y0, lift), quad(y1, lift - 0.004), mat)


def rounds(k, view, spots, r, mat, ring=None, n=8):
    """Round lamps, optionally in a ring: spots (x, z)."""
    from skin_builder import oval
    for x, z in spots:
        if ring:
            k.patch(oval(x, z, r * 1.28, r * 1.28, n), view, ring, off=0.011, cone=-0.05)
        k.patch(oval(x, z, r, r, n), view, mat, off=0.017, cone=-0.05)


def side_cover(k, mat, a, b, off=0.003):
    """The whole side of the cabin above the belt in another colour, window frames included, from y = a to y = b at the belt."""
    lo = lambda y: k.sill_line(y) - 0.014
    hi = lambda y: k.ring(y)[6].z + 0.02
    ys = [a + (b - a) * n / 8 for n in range(9)]
    k.patch([(y, lo(y)) for y in ys] + [(y, max(hi(y), lo(y) + 0.004)) for y in reversed(ys)], "side", mat, off=off, cone=0.1, cover=False)


def close_floor(k):
    """Floor beside the wheel well where a body section lies between the arch and the overhang: Skin.skin() leaves a hole there."""
    from mathutils import Vector
    s, down = k.s, Vector((0, 0, -1))
    xi, R = s["track_f"] * 0.5 - s["tire_w"] * 0.5 - 0.03, s["arch_r"]
    for a, b in zip(k.rings[2:-2], k.rings[3:-2]):
        p, q = a[0], b[0]
        if p.y > k.yr + R - 0.002 or q.y < k.yf - R + 0.002:
            z = s["sill_z"] + 0.01
            k.quad(Vector((xi, p.y, z)), Vector((p.x, p.y, p.z)), Vector((q.x, q.y, q.z)), Vector((xi, q.y, z)), "Grille_Dark", down)


def bumper(k, z0, z1, mat="Rim", rear=False, out=0.035, half=0.99):
    """Skin.bumper() with an underside, for bars that stand well clear of the body."""
    from mathutils import Vector
    k.bumper(z0, z1, mat=mat, rear=rear, out=out, half=half)
    n = len(k.solid)
    for front, _, mirrored in [q for q in k.solid[n - 8:n:2]]:      # the four outer faces: their lower edge, run back to the body
        lo = [v for v in front if abs(v.z - z0) < 1e-6]
        back = [Vector((v.x, v.y - (1 if rear else -1) * (out + 0.03), z0)) for v in lo]
        q = [lo[0], lo[1], back[1], back[0]]
        if (q[1] - q[0]).cross(q[2] - q[0]).z > 0:
            q = q[::-1]
        k.solid.append([q, mat, mirrored])
