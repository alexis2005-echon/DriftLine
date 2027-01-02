"""Helpers of the Tier C cars that skin_builder.py lacks (never edit skin_builder.py from a tier session)."""
from skin_builder import VIEWS, Vector, cross2, cut, tidy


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


def places(front_axle):
    """Side- and top-view polygons whose y counts from the front axle, as on the measured sheets."""
    return (lambda pts: [(front_axle + y, z) for y, z in pts]), (lambda pts: [(x, front_axle + y) for x, y in pts])


def one_tip(k, x, z, r=0.045, twin=0.0, **kw):
    """Tail pipe on one side only (+x is the car's left, seen from behind on the left). twin: distance of a second pipe."""
    n = len(k.solid)
    kw.setdefault("y", k.face_rear(abs(x) + twin, z) + 0.055)
    k.tips([abs(x)] + ([abs(x) + twin] if twin else []), z, r, **kw)
    for part in k.solid[n:]:
        part[2] = False
        if x < 0:
            part[0] = [Vector((-v.x, v.y, v.z)) for v in reversed(part[0])]


def hood_scoop(k, y0, y1, x0, x1, rise, mouth=0.05, mat=None, dark="Grille_Dark"):
    """A raised scoop on the hood, open to the front: y0 its mouth, y1 where it runs out; x0, x1 half widths there."""
    a, b = k.at("top", x0 * 0.9, y0)[0].z, k.at("top", x1 * 0.9, y1)[0].z
    za, zb = k.at("top", 0.0, y0)[0].z, k.at("top", 0.0, y1)[0].z
    k.block([(-x0, y0, a - 0.03), (x0, y0, a - 0.03), (x1, y1, b - 0.03), (-x1, y1, b - 0.03)],
            [(-x0 * 0.94, y0 + 0.02, za + rise), (x0 * 0.94, y0 + 0.02, za + rise), (x1 * 0.94, y1, zb + 0.006), (-x1 * 0.94, y1, zb + 0.006)], mat or k.paint, mirror=False)
    k.block([(-x0 * 0.90, y0 - 0.004, za + rise - mouth - 0.008), (x0 * 0.90, y0 - 0.004, za + rise - mouth - 0.008), (x0 * 0.88, y0 + 0.02, za + rise - mouth), (-x0 * 0.88, y0 + 0.02, za + rise - mouth)],
            [(-x0 * 0.88, y0 + 0.008, za + rise - 0.008), (x0 * 0.88, y0 + 0.008, za + rise - 0.008), (x0 * 0.86, y0 + 0.03, za + rise - 0.010), (-x0 * 0.86, y0 + 0.03, za + rise - 0.010)], dark, mirror=False)


def hoop(k, y, z, half, chord, root, post_y=None, mat=None, thick=0.030, tilt=0.10, foot=0.10):
    """A wing whose ends curve down to the deck: a blade and two leaning end posts, root = half width where they stand."""
    mat = mat or k.paint
    k.wing(y, z, half, chord, mat, tilt=tilt, thick=thick)
    py = post_y if post_y is not None else y
    p = k.at("top", root, py)[0]
    k.block([(root - 0.05, py - foot, p.z - 0.02), (root + 0.01, py - foot, p.z - 0.03), (root + 0.01, py + foot, p.z - 0.03), (root - 0.05, py + foot, p.z - 0.02)],
            [(half - 0.05, y - chord * 0.45, z - 0.01), (half, y - chord * 0.45, z - 0.01), (half, y + chord * 0.45, z + chord * tilt), (half - 0.05, y + chord * 0.45, z + chord * tilt)], mat)
