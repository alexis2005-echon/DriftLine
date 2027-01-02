"""Second-generation car builder: the whole body is one smooth skin (sill, flank, fender, glasshouse, roof, tail) and every
window, lamp, grille and shut line is a patch cut to follow that skin. No roof slab, no slit rear window, no open cabin sides.

A car is described by curves along its length (y, -Y is the front), each a list of (y, value) control points:
  zc     centre line from above: nose, hood, windscreen, roof, rear window, tail
  belt   height of the fender / window-sill line        w      greatest half width
  rail   half width of the hood inner line, then of the roof rails
  crown  how far fenders and haunches stand over the belt line
  cabin  (optional) half width of the glasshouse at its foot, and foot, the height of that foot: a narrow cabin that stands
         on wide shoulders, as on mid-engined cars
Output is the same as car_builder's: Body + four wheels, same materials, axes and vertex colours.
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import bake_vertex_colors, build_wheel, make_materials, tri_count

MAX_TRIS = 2400         # tests/test_car_meshes.gd
VIEWS = {               # name: (first axis, second axis, outward direction)
    "front": (0, 2, Vector((0, -1, 0))), "rear": (0, 2, Vector((0, 1, 0))),
    "side": (1, 2, Vector((1, 0, 0))), "top": (0, 1, Vector((0, 0, 1))),
}


def curve(points):
    """Monotone cubic through (y, value) points: smooth, and never overshoots between them."""
    xs, ys = [p[0] for p in points], [p[1] for p in points]
    n = len(xs)
    d = [(ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]) for i in range(n - 1)]
    m = [d[0]] + [0.0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i]) for i in range(1, n - 1)] + [d[-1]]

    def at(x):
        if x <= xs[0]:
            return ys[0]
        if x >= xs[-1]:
            return ys[-1]
        i = max(k for k in range(n - 1) if xs[k] <= x)
        h = xs[i + 1] - xs[i]
        t = (x - xs[i]) / h
        return ((2 * t ** 3 - 3 * t ** 2 + 1) * ys[i] + (t ** 3 - 2 * t ** 2 + t) * h * m[i]
                + (-2 * t ** 3 + 3 * t ** 2) * ys[i + 1] + (t ** 3 - t ** 2) * h * m[i + 1])
    return at


def broken(points, hard):
    """Like `curve`, but with a crease at each y in `hard` (windscreen foot, roof edge, tail lip)."""
    parts, start = [], 0
    for i, p in enumerate(points):
        if i == len(points) - 1 or any(abs(p[0] - h) < 1e-6 for h in hard):
            if i > start:
                parts.append((p[0], curve(points[start:i + 1]) if i - start > 1 else line(points[start], p)))
                start = i

    def at(y):
        for end, f in parts:
            if y <= end:
                return f(max(y, points[0][0]))
        return points[-1][1]
    return at


def line(a, b):
    return lambda y: a[1] + (b[1] - a[1]) * min(1.0, max(0.0, (y - a[0]) / (b[0] - a[0])))


def mix(a, b, t):
    return a + (b - a) * t


def ease(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


class Skin:
    def __init__(self, s, paint, accent):
        s.setdefault("stations", [s["cowl"], s["cowl"] + 0.16, s["header"], s["roof_mid"], mix(s["roof_mid"], s["rear_header"], 0.5), s["rear_header"], s["glass_end"]])
        self.s, self.paint, self.accent = s, paint, accent
        self.tris = []      # [(a, b, c), mat]; x >= 0 only, mirrored at the end
        self.pods = None    # pop-up lamps
        self.solid = []     # [points, mat, mirrored]: boxes, wings, tips
        L = s["length"]
        self.y0, self.y1 = -L * 0.5, L * 0.5
        self.yf = self.y0 + s["front_overhang"]
        self.yr = self.yf + s["wheelbase"]
        hard = [s["cowl"]] + ([s["glass_end"]] if s.get("notch") else []) + s.get("creases", [])
        self.zc = broken(s["zc"], hard)
        self.belt, self.w, self.rail, self.crown = (curve(s[k]) for k in ("belt", "w", "rail", "crown"))
        self.cabin = curve(s["cabin"]) if "cabin" in s else None
        self.foot = curve(s["foot"]) if "foot" in s else (lambda y: self.belt(y) + 0.02)
        self.gone = set()
        self.front = [(0.0, 0.0)] + s["front_lean"]
        self.skin()

    # --- the surface -----------------------------------------------------------------------------------------------
    def height(self, x, y):
        """Centre line height as seen at x: windscreen and rear window are bowed in plan."""
        r = (x / max(0.2, self.s["rail"][0][1] * 1.3)) ** 2
        mid, h = self.s["roof_mid"], self.s["header"]
        if h < y < mid:     # the windscreen's bow dies out over the front of the roof, or the corners of the roof dip
            d = self.s.get("bow_front", 0.13) * r
            return mix(self.zc(y), self.zc(h - d) + self.zc(y) - self.zc(h), 1 - ease((y - h) / (mid - h)))
        if y < mid:
            return self.zc(min(mid, max(y - self.s.get("bow_front", 0.13) * r, self.y0)) if y > self.s["cowl"] - 0.02 else y)
        return self.zc(max(mid, min(y + self.s.get("bow_rear", 0.10) * r, self.y1)))

    def sill(self, y):
        z = self.s["sill_z"]
        end = max((self.yf - self.s["arch_r"] - y) / 0.5, (y - self.yr - self.s["arch_r"]) / 0.5, 0.0)
        return z + self.s.get("end_rise", 0.03) * min(1.0, end)

    def arch(self, y):
        R = self.s["arch_r"]
        for c in (self.yf, self.yr):
            d = y - c
            if abs(d) < R - 1e-4:
                return self.s["arch_z"] + math.sqrt(R * R - d * d)
        return 0.0

    def ring(self, y, end=None):
        """Nine points from the sill over the shoulder to the centre line. end: front or rear face function."""
        s = self.s
        W, zB, cr = self.w(y), self.belt(y), s.get("roof_crown", 0.045)
        zb = max(self.sill(y), self.arch(y))
        flare = s.get("flare", 0.02) * sum(math.exp(-((y - c) / 0.40) ** 2) for c in (self.yf, self.yr))
        sill = self.sill(y)
        side = [(W + flare * 0.7 - s.get("tuck", 0.05) * (0 if self.arch(y) else 1), zb)]
        for f, inset in ((0.32, 0.008), (0.60, 0.0), (0.86, s.get("shoulder", 0.022))):
            side.append((W + flare - inset, max(mix(sill, zB, f), zb + 0.016 + 0.055 * (f - 0.32))))
        wb = W - s.get("belt_in", 0.055)
        side.append((wb, max(zB, zb + 0.062)))
        zB = side[-1][1]
        xr = min(self.rail(y), wb - 0.12)
        zr = self.height(xr, y) - cr
        k = ease((zr - zB) / 0.20)
        fc = self.crown(y)
        hood5 = (mix(wb, xr, 0.42), zB + fc)
        cabin5 = (mix(wb, xr, 0.5) + 0.022, mix(zB, zr, 0.5))
        if self.cabin:      # the shoulder runs in to the foot of the glass
            cabin5 = (min(wb - 0.02, max(self.cabin(y), xr + 0.02)), max(zB - 0.02, min(self.foot(y), zr - 0.02)))
        z0 = self.zc(y)
        hood6 = (xr, mix(zB + fc, self.height(xr, y), 0.72))
        p5 = tuple(mix(a, b, k) for a, b in zip(hood5, cabin5))
        p6 = (xr, mix(hood6[1], zr, k))
        x7 = xr * 0.55
        p7 = (x7, mix(mix(hood6[1], z0, 0.75), self.height(x7, y) - cr * 0.25, k))
        pts = side + [p5, p6, p7, (0.0, z0)]
        return [Vector((x, end(x, z) if end else y, z)) for x, z in pts]

    def face_front(self, x, z):
        s = self.s
        return self.y0 + s["front_sweep"] * (x / self.w(self.y0)) ** s.get("front_pow", 2.2) + lean(s["front_lean"], z)

    def face_rear(self, x, z):
        s = self.s
        return self.y1 - s["rear_sweep"] * (x / self.w(self.y1)) ** s.get("rear_pow", 2.6) - lean(s["rear_lean"], z)

    def quad(self, a, b, c, d, mat, out):
        """a b c d round the face; out: roughly outward. Split along the diagonal that bulges, never the one that dents."""
        split = ((a, b, c), (a, c, d))
        if mat == self.paint and ((a + c) - (b + d)).dot(out) < -1e-5 and out.z > 0.3:
            split = ((b, c, d), (b, d, a))
        for t in split:
            n = (t[1] - t[0]).cross(t[2] - t[0])
            if n.length < 1e-7:
                continue
            self.tris.append([t if n.dot(out) >= 0 else (t[0], t[2], t[1]), mat])

    def skin(self):
        s = self.s
        R = s["arch_r"]
        ys = set()
        for c in (self.yf, self.yr):
            ys |= {round(c - math.cos(math.radians(a)) * R, 4) for a in (0, 28, 68, 112, 152, 180)}
        keep = sorted(ys)
        for y in s["stations"]:
            if all(abs(y - k) > 0.045 for k in ys):
                ys.add(y)
        ys = sorted(ys)
        a0, a1 = ys[0], ys[-1]
        rings = [self.ring(y) for y in ys]
        nose, tail = self.ring(self.y0, self.face_front), self.ring(self.y1, self.face_rear)
        # one ring half way to each end, its points on the real hood and deck
        def between(end, arch_ring, y_end, y_arch, t):
            y = mix(y_end, y_arch, t)
            r = self.ring(y)
            return [Vector((p.x, mix(e.y, a.y, t), p.z)) for p, e, a in zip(r, end, arch_ring)]
        rings = [nose, between(nose, rings[0], self.y0, a0, 0.45)] + rings + [between(tail, rings[-1], self.y1, a1, 0.5), tail]
        self.rings = rings
        for a, b in zip(rings, rings[1:]):
            for i in range(8):
                mid = (a[i] + b[i + 1]) * 0.5
                self.quad(a[i], b[i], b[i + 1], a[i + 1], self.paint, Vector((mid.x + 0.05 if i < 5 else mid.x * 0.3, 0, 0.0 if i < 3 else 0.6)))
        # front and rear faces
        for ring, f, out, tag in ((nose, self.face_front, Vector((0, -1, 0)), "front"), (tail, self.face_rear, Vector((0, 1, 0)), "rear")):
            xs = [ring[i].x / ring[4].x for i in (5, 6, 7, 8)]
            rows = []
            for r in range(4):
                z = ring[r].z
                rows.append([ring[r]] + [Vector((u * ring[r].x, f(u * ring[r].x, z), z)) for u in xs])
            for a, b in zip(rows, rows[1:]):
                for i in range(4):
                    self.quad(a[i], a[i + 1], b[i + 1], b[i], self.paint, out)
            top = [ring[4], ring[5], ring[6], ring[7], ring[8]]
            for i in range(4):
                self.quad(rows[3][i], rows[3][i + 1], top[i + 1], top[i], self.paint, out)
        # floor and wheel wells
        floor = s["sill_z"] + 0.01
        down = Vector((0, 0, -1))
        prev = None
        for r in rings:
            e = Vector((min(r[0].x, s["track_f"] * 0.5 - s["tire_w"] * 0.5 - 0.03) if self.arch(r[0].y) else r[0].x, r[0].y, floor))
            if self.arch(r[0].y) > 0:
                up = Vector((e.x, e.y, r[0].z))
            else:
                up = None
            if prev is not None:
                pe, pup, pr = prev
                if up is not None or pup is not None:
                    a, b = pup or Vector((pr[0].x - 0.28, pr[0].y, pr[0].z)), up or Vector((r[0].x - 0.28, r[0].y, r[0].z))
                    self.quad(pr[0], r[0], b, a, "Grille_Dark", down)
                    self.quad(a, b, Vector((b.x, b.y, floor)), Vector((a.x, a.y, floor)), "Grille_Dark", Vector((1, 0, 0)))
            prev = (e, up, r)
        xi = s["track_f"] * 0.5 - s["tire_w"] * 0.5 - 0.03
        self.quad(Vector((0, a0, floor)), Vector((xi, a0, floor)), Vector((xi, a1, floor)), Vector((0, a1, floor)), "Grille_Dark", down)
        a, b = self.yf + R, self.yr - R
        x = min(self.w(a), self.w(b)) - s.get("tuck", 0.05)
        self.quad(Vector((xi, a, floor)), Vector((x, a, floor)), Vector((x, b, floor)), Vector((xi, b, floor)), "Grille_Dark", down)
        # under the bumpers the floor follows the body's own lower edge, out to the curve of the nose and the tail
        for (end, mid, arch), f in ((rings[:3], self.face_front), (rings[:-4:-1], self.face_rear)):
            edge = [Vector((arch[0].x, arch[0].y, floor)), mid[0], end[0]]
            for p, q in zip(edge, edge[1:]):
                self.quad(Vector((0, p.y, p.z)), p, q, Vector((0, q.y, q.z)), "Grille_Dark", down)
            z = end[0].z
            bow = [end[0]] + [Vector((end[i].x / end[4].x * end[0].x, f(end[i].x / end[4].x * end[0].x, z), z)) for i in (5, 6, 7, 8)]
            hub = Vector((0, end[0].y, z))
            for p, q in zip(bow, bow[1:]):
                self.quad(hub, p, q, q, "Grille_Dark", down)
        self.weld_normals()

    def weld_normals(self):
        self.vn = {}
        for t, m in self.tris:
            if m != self.paint:
                continue
            n = (t[1] - t[0]).cross(t[2] - t[0])
            for v in t:
                k = tuple(round(c, 4) for c in v)
                self.vn[k] = self.vn.get(k, Vector()) + n
        for k in self.vn:
            if abs(k[0]) < 1e-3:
                self.vn[k].x = 0.0      # the other half pulls it straight
            self.vn[k].normalize()
        self.shell = [t for t, m in self.tris if m == self.paint]
        self.covered = set()

    # --- patches ---------------------------------------------------------------------------------------------------
    def patch(self, poly, view, mat, off=0.008, cone=0.15, cover=True):
        """Lays polygon `poly` (2D, in this view) on the skin. Skin triangles wholly under it are dropped."""
        i, j, out = VIEWS[view]
        for idx, t in enumerate(self.shell):
            if idx in self.gone:
                continue
            n = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
            if n.dot(out) < cone:
                continue
            at = (t[0].y + t[1].y + t[2].y) / 3
            if (view == "front" and at > self.yf) or (view == "rear" and at < self.yr):
                continue        # a lamp seen from the front lies on the nose, not on the door behind it
            tri = [(v[i], v[j]) for v in t]
            area = cross2(tri[0], tri[1], tri[2])
            if abs(area) < 1e-9:
                continue
            clip = tri if area > 0 else tri[::-1]
            piece = [tuple(p) for p in poly]
            for k in range(3):
                piece = cut(piece, clip[k], clip[(k + 1) % 3])
                if len(piece) < 3:
                    break
            piece = tidy(piece)
            if len(piece) < 3:
                continue
            got = abs(sum(piece[k][0] * piece[k - 1][1] - piece[k - 1][0] * piece[k][1] for k in range(len(piece)))) 
            if got < 2e-6:
                continue
            if cover and got > abs(area) * 0.999:
                self.covered.add(idx)
            ns = [self.vn[tuple(round(c, 4) for c in v)] for v in t]
            pts = []
            for p in piece:
                wa = cross2(p, tri[1], tri[2]) / area
                wb = cross2(tri[0], p, tri[2]) / area
                wc = 1.0 - wa - wb
                pts.append(t[0] * wa + t[1] * wb + t[2] * wc + (ns[0] * wa + ns[1] * wb + ns[2] * wc).normalized() * off)
            for k in range(1, len(pts) - 1):
                self.quad(pts[0], pts[k], pts[k + 1], pts[k + 1], mat, n)

    def scoop(self, poly, view, depth, mat="Grille_Dark", wall=None, cone=0.15):
        """A real opening: cuts convex polygon `poly` out of the skin and sinks a floor behind it. depth: metres, or a pair
        (at the polygon's low end, at its high end) along the view's first axis, for a duct that deepens. Call before the
        patches that lie round it."""
        i, j, out = VIEWS[view]
        if sum(cross2((0, 0), poly[k - 1], poly[k]) for k in range(len(poly))) < 0:
            poly = poly[::-1]
        lo, hi = min(p[0] for p in poly), max(p[0] for p in poly)
        d0, d1 = depth if isinstance(depth, tuple) else (depth, depth)
        sink = lambda v: v - out * mix(d0, d1, min(1.0, max(0.0, (v[i] - lo) / (hi - lo))))
        on_edge = lambda p, q: any(abs(cross2(a, b, p)) < 2e-5 and abs(cross2(a, b, q)) < 2e-5 for a, b in zip(poly, poly[1:] + poly[:1]))
        mid = (sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly))
        for idx in range(len(self.shell)):
            t = self.shell[idx]
            n = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
            at = (t[0].y + t[1].y + t[2].y) / 3
            if idx in self.gone or n.dot(out) < cone or (view == "front" and at > self.yf) or (view == "rear" and at < self.yr):
                continue
            tri = [(v[i], v[j]) for v in t]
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
            ns = [self.vn[tuple(round(c, 4) for c in v)] for v in t]

            def lift(p):
                wa, wb = cross2(p, tri[1], tri[2]) / area, cross2(tri[0], p, tri[2]) / area
                v = t[0] * wa + t[1] * wb + t[2] * (1 - wa - wb)
                self.vn.setdefault(tuple(round(c, 4) for c in v), (ns[0] * wa + ns[1] * wb + ns[2] * (1 - wa - wb)).normalized())
                return v
            self.gone.add(idx)
            for piece in keep:
                if len(piece) < 3:
                    continue
                q = [lift(p) for p in piece]
                for k in range(1, len(q) - 1):
                    f = [q[0], q[k], q[k + 1]]
                    m = (f[1] - f[0]).cross(f[2] - f[0])
                    if m.length < 1e-7:
                        continue
                    f = f if m.dot(n) > 0 else [f[0], f[2], f[1]]
                    self.shell.append(f)
                    self.tris.append([f, self.paint])
            q = [lift(p) for p in rest]
            for k in range(1, len(q) - 1):
                self.quad(sink(q[0]), sink(q[k]), sink(q[k + 1]), sink(q[k + 1]), mat, out)
            for k in range(len(rest)):
                p0, p1 = rest[k], rest[(k + 1) % len(rest)]
                if on_edge(p0, p1) and not (i == 0 and abs(p0[0]) < 1e-4 and abs(p1[0]) < 1e-4):
                    v0, v1 = q[k], q[(k + 1) % len(q)]
                    inward = Vector()
                    inward[i], inward[j] = mid[0] - (p0[0] + p1[0]) / 2, mid[1] - (p0[1] + p1[1]) / 2
                    self.quad(v0, v1, sink(v1), sink(v0), wall or mat, inward)

    def at(self, view, a, b):
        """Point and normal of the skin under (a, b) of a view: to stand mirrors, handles and wings on."""
        i, j, out = VIEWS[view]
        best = None
        for idx, t in enumerate(self.shell):
            if idx in self.gone:
                continue
            n = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
            if n.dot(out) < 0.05:
                continue
            tri = [(v[i], v[j]) for v in t]
            area = cross2(*tri)
            if abs(area) < 1e-9:
                continue
            wa, wb = cross2((a, b), tri[1], tri[2]) / area, cross2(tri[0], (a, b), tri[2]) / area
            if min(wa, wb, 1 - wa - wb) < -1e-4:
                continue
            p = t[0] * wa + t[1] * wb + t[2] * (1 - wa - wb)
            if best is None or p.dot(out) > best[0].dot(out):
                best = (p, n)
        assert best is not None, f"nothing under {view} {a:.2f} {b:.2f}"
        return best

    # --- glass, from the curves themselves ---------------------------------------------------------------------------
    def glass(self):
        s = self.s
        c, h = s["cowl"], s["header"]
        ins = s.get("pillar", 0.05)
        ys = [mix(c + 0.05, h - 0.015, k / 3) for k in range(4)]
        bow = s.get("bow_front", 0.13)
        edge = [(self.rail(y) - ins, y + (bow * 0.75 * (1 - k / 3))) for k, y in enumerate(ys)]
        self.patch([(0, c + 0.035)] + [(edge[0][0] * 0.55, c + 0.035 + bow * 0.3)] + edge + [(edge[-1][0] * 0.5, h - 0.035), (0, h - 0.04)], "top", "Car_Glass")
        # the wiper cowl, a dark strip in front of the glass
        self.patch([(0, c - 0.03), (edge[0][0] * 0.55, c - 0.03 + bow * 0.3), (edge[0][0], ys[0] + bow * 0.75 - 0.065), edge[0],
                    (edge[0][0] * 0.55, c + 0.035 + bow * 0.3), (0, c + 0.035)], "top", "Trim", off=0.006, cover=False)
        if s.get("rear_glass", True):
            r0, r1 = s["rear_header"] + 0.02, s["glass_end"] - 0.02
            ri = s.get("rear_pillar", 0.05)
            bowr = s.get("bow_rear", 0.10)
            n = 4
            e = []
            for k in range(n):
                y = mix(r0, r1, k / (n - 1))
                e.append((self.rail(y) - ri - s.get("rear_taper", 0.0) * k / (n - 1), y - bowr * 0.6 * k / (n - 1)))
            rc = s.get("rear_round", 0.05)
            last = e.pop()
            e += [(last[0], last[1] - rc), (last[0] - rc, last[1])]
            self.patch([(0, r0), (e[0][0] - rc, r0)] + [(e[0][0], e[0][1] + rc * 0.6)] + e[1:] + [(0, r1)], "top", "Car_Glass", cone=0.1)
        # side windows
        for a, b, *rest in s["side_glass"]:
            self.patch(self.window(a, b, *rest), "side", "Car_Glass", cone=0.22)

        for p, q in zip(s["side_glass"], s["side_glass"][1:] if s.get("dark_pillar", True) else []):     # the door pillar between two panes is dark
            lo, hi = self.sill_line(p[1]), min(self.ring(p[1])[6].z, self.ring(q[0])[6].z) - s.get("rail_in", 0.035) - 0.004
            la, lb = (p[3] if len(p) > 3 else 0.0), (q[2] if len(q) > 2 else 0.0)
            self.patch([(p[1] - 0.005, lo), (q[0] + 0.005, lo), (q[0] + lb + 0.005, hi), (p[1] + la - 0.005, hi)], "side", "Trim", off=0.006, cone=0.2, cover=False)

    def sill_line(self, y):
        """Lower edge of the side windows."""
        return self.foot(y) + 0.012 if self.cabin else self.belt(y) + 0.028

    def window(self, a, b, lean_a=0.0, lean_b=0.0, lift=0.0, drop=0.0):
        """Side window between y = a and b, its lower edge on the belt and its upper under the rail. lean_*: how far the
        ends lean back at the top. lift / drop: the lower edge climbs, the upper falls, towards the rear end."""
        lo = lambda y: self.sill_line(y) + lift * ease((y - a) / (b - a)) ** 2
        hi = lambda y: self.ring(y)[6].z - self.s.get("rail_in", 0.035) - drop * ease((y - a) / (b - a)) ** 2
        low = [(mix(a, b, k / 4), lo(mix(a, b, k / 4))) for k in range(5)]
        a2, b2 = a + lean_a, b + lean_b
        top = [(mix(a2, b2, k / 6), hi(mix(a2, b2, k / 6))) for k in range(7)]
        top = [p for p in top if p[1] > lo(min(max(p[0], a), b)) + 0.012]
        return low + top[::-1]

    def shut(self, points, width=0.009):
        """A door or panel gap through these side-view points."""
        for p, q in zip(points, points[1:]):
            self.patch([(p[0], p[1]), (p[0] + width, p[1]), (q[0] + width, q[1]), (q[0], q[1])], "side", "Trim", off=0.003, cone=0.1, cover=False)

    # --- short forms for a car's face, tail and trim ------------------------------------------------------------------
    def lamp(self, housing, *lenses, rear=False):
        v, c = ("rear", -0.1) if rear else ("front", -0.05)
        if housing:
            self.patch(housing, v, "Trim", cone=c)
        for l in lenses:
            self.patch(l, v, "Tail_Lamp" if rear else "Head_Lamp", off=0.016, cone=c)

    def eye(self, poly, split=(), inset=0.013, rear=False, rim="Trim"):
        """A lamp as the eye reads a real one: one big pane that fills its outline, a thin dark edge round it. split: x of dark
        bars that divide the pane into chambers."""
        x0, x1, z0, z1 = min(p[0] for p in poly), max(p[0] for p in poly), min(p[1] for p in poly), max(p[1] for p in poly)
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        kx, kz = 1 - 2 * inset / (x1 - x0), 1 - 2 * inset / (z1 - z0)
        pane = [(cx + (p[0] - cx) * kx, cz + (p[1] - cz) * kz) for p in poly]
        edges = [x0 - 1] + list(split) + [x1 + 1]
        panes = []
        for a, b in zip(edges, edges[1:]):
            q = cut(cut(pane, (b - 0.006, 0.0), (b - 0.006, 9.0)), (a + 0.006, 9.0), (a + 0.006, 0.0))
            if len(q) > 2:
                panes.append(q)
        self.lamp(poly, *panes, rear=rear)
        if rim != "Trim":
            self.patch(poly, "rear" if rear else "front", rim, off=0.011, cone=-0.05)

    def tail(self, housing, *lenses):
        self.lamp(housing, *lenses, rear=True)

    def grille(self, poly, frame=None, bars=(), upright=(), mat="Grille_Dark", bar_mat="Rim", view="front"):
        """An opening, with an optional bright frame (grown by 18 mm) and bars: heights, or x for upright ones."""
        if frame:
            cx, cz = 0.0 if min(p[0] for p in poly) < 0.001 else sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)
            big = [(p[0] + (0 if p[0] < 0.001 else math.copysign(0.018, p[0] - cx)), p[1] + math.copysign(0.018, p[1] - cz)) for p in poly]
            self.patch(big, view, frame, off=0.006)
        self.patch(poly, view, mat, off=0.012 if frame else 0.008)
        x0, x1 = min(p[0] for p in poly), max(p[0] for p in poly)
        z0, z1 = min(p[1] for p in poly), max(p[1] for p in poly)
        for z in bars:
            self.patch([(x0, z), (x1 - 0.01, z), (x1 - 0.01, z + 0.012), (x0, z + 0.012)], view, bar_mat, off=0.018)
        for x in upright:
            self.patch([(x - 0.006, z0 + 0.006), (x + 0.006, z0 + 0.006), (x + 0.006, z1 - 0.006), (x - 0.006, z1 - 0.006)], view, bar_mat, off=0.018)

    def plate(self, z, half=0.27, h=0.12):
        self.patch([(0, z), (half, z), (half, z + h), (0, z + h)], "rear", "Trim")

    def valance(self, z1=0.30, x=0.60, mat="Grille_Dark"):
        z0 = self.rings[-1][0].z + 0.012
        self.patch([(0, z0), (x, z0), (x - 0.06, z1), (0, z1 + 0.01)], "rear", mat)

    def bumper(self, z0, z1, mat="Rim", rear=False, out=0.035, half=0.99):
        """A separate bumper bar that follows the face round to the corners."""
        ring = self.rings[-1 if rear else 0]
        f, sg = (self.face_rear, 1.0) if rear else (self.face_front, -1.0)
        W = min(ring[1].x, ring[2].x) * half
        zm = (z0 + z1) * 0.5
        xs = [0.0, W * 0.5, W * 0.82, W]
        pts = [(x, f(x, zm) + sg * out) for x in xs] + [(W + 0.012, f(W, zm) - sg * 0.16)]
        for a, b in zip(pts, pts[1:]):
            lo0, lo1, hi1, hi0 = Vector((a[0], a[1], z0)), Vector((b[0], b[1], z0)), Vector((b[0], b[1], z1)), Vector((a[0], a[1], z1))
            self.solid.append([[lo0, lo1, hi1, hi0] if not rear else [lo1, lo0, hi0, hi1], mat, True])
            i0, i1 = Vector((a[0], a[1] - sg * (out + 0.03), z1)), Vector((b[0], b[1] - sg * (out + 0.03) if b is not pts[-1] else b[1], z1))
            self.solid.append([[hi0, hi1, i1, i0] if not rear else [hi1, hi0, i0, i1], mat, True])

    def lip(self, half, mat=None, rise=0.022, run=0.14):
        """A small spoiler lip moulded onto the end of the deck."""
        xs = [0.0, half * 0.5, half * 0.85, half]
        for a, b in zip(xs, xs[1:]):
            pts = []
            for x in (a, b):
                y = self.face_rear(x, self.rings[-1][4].z) - 0.03
                f, r = self.at("top", x, y - run)[0], self.at("top", x, y)[0]
                h = rise * (0.5 if x == half else 1.0)
                pts.append((f + Vector((0, 0, 0.002)), r + Vector((0, 0.012, h)), r + Vector((0, 0.016, -0.004))))
            (f0, t0, b0), (f1, t1, b1) = pts
            self.solid.append([[f0, f1, t1, t0], mat or self.paint, True])
            self.solid.append([[t0, t1, b1, b0], mat or self.paint, True])

    def roof_rails(self, x, mat, a=0.10, b=0.10):
        """Rails on the roof itself: from `a` behind the windscreen's top edge to `b` ahead of the rear window, following the roof."""
        y0, y1 = self.s["header"] + a, self.s["rear_header"] - b
        n = 5
        top = [self.at("top", x, mix(y0, y1, k / n))[0] for k in range(n + 1)]
        w = 0.013
        q = lambda p, lo, hi: [(p.x - w, p.y, p.z + lo), (p.x + w, p.y, p.z + lo), (p.x + w, p.y, p.z + hi), (p.x - w, p.y, p.z + hi)]
        for k in range(n):
            self.block(q(top[k], 0.030, 0.052), q(top[k + 1], 0.030, 0.052), mat)
        for p in (top[0], top[n // 2], top[-1]):
            self.box((p.x, p.y, p.z + 0.018), (0.024, 0.07, 0.050), mat)

    def popup(self, x0, x1, y0, y1, rise=0.13, lens="square", lid_mat=None):
        """Pop-up lamps: a pod hinged at its rear edge, a part of its own (Popup) that the game turns with the headlights.
        Built raised. lens: square, twin or round. A dark seam marks the lid when it is down."""
        g = 0.010
        self.patch([(x0 - g, y0 - g), (x1 + g, y0 - g), (x1 + g, y1 + g), (x0 - g, y1 + g)], "top", "Trim", off=0.004, cover=False)
        # the lid takes the hood's own curve, so that it lies flush when it is down
        nx, ny = 3, 4
        lid = [[self.at("top", mix(x0, x1, i / nx), mix(y0, y1, j / ny))[0] + Vector((0, 0, 0.011)) for i in range(nx + 1)] for j in range(ny + 1)]
        hinge = Vector((0.0, y1, sum(v.z for v in lid[-1]) / (nx + 1)))
        shut = math.asin(rise / (y1 - y0))
        c, sn = math.cos(shut), math.sin(shut)
        up = [[Vector((v.x, hinge.y + (v.y - hinge.y) * c + (v.z - hinge.z) * sn, hinge.z - (v.y - hinge.y) * sn + (v.z - hinge.z) * c)) for v in row] for row in lid]
        keep, self.solid = self.solid, []
        for a, b in zip(up, up[1:]):
            for i in range(nx):
                self.solid.append([[a[i], a[i + 1], b[i + 1], b[i]], (lid_mat or self.paint), True])
        drop = lambda v, j: Vector((v.x, v.y, v.z - mix(rise + 0.045, 0.02, j / ny)))
        for i in (0, nx):
            for j in range(ny):
                q = [up[j][i], up[j + 1][i], drop(up[j + 1][i], j + 1), drop(up[j][i], j)]
                self.solid.append([q if i == 0 else q[::-1], (lid_mat or self.paint), True])
        for i in range(nx):
            self.solid.append([[drop(up[0][i], 0), drop(up[0][i + 1], 0), up[0][i + 1], up[0][i]], (lid_mat or self.paint), True])
        yf = min(v.y for v in up[0])
        low = min(v.z for v in up[0])
        face = lambda pts, mat, dy: self.solid.append([[Vector((x, yf - dy, z)) for x, z in pts], mat, True])
        lo, hi = low - rise + 0.016, low - 0.012
        face([(x0 + 0.010, lo), (x1 - 0.010, lo), (x1 - 0.010, hi), (x0 + 0.010, hi)], "Trim", 0.004)
        cx, cz, hh = (x0 + x1) / 2, (lo + hi) / 2, (hi - lo) / 2
        if lens == "round":
            face(oval(cx, cz, hh * 0.92, hh * 0.86, 9), "Head_Lamp", 0.010)
        elif lens == "twin":
            for x in (mix(x0, x1, 0.28), mix(x0, x1, 0.72)):
                face([(x - 0.045, cz - hh * 0.66), (x + 0.045, cz - hh * 0.66), (x + 0.045, cz + hh * 0.66), (x - 0.045, cz + hh * 0.66)], "Head_Lamp", 0.010)
        else:
            face([(x0 + 0.030, cz - hh * 0.72), (x1 - 0.030, cz - hh * 0.72), (x1 - 0.030, cz + hh * 0.72), (x0 + 0.030, cz + hh * 0.72)], "Head_Lamp", 0.010)
        self.pods = {"parts": self.solid, "hinge": hinge, "shut": shut}
        self.solid = keep

    def pod_object(self, mats, order):
        """The Popup node: its origin is the hinge, and its name carries the angle it closes by (Popup_ + tenths of a degree)."""
        bm = bmesh.new()
        idx = {n: i for i, n in enumerate(order)}
        for pts, mat, _ in self.pods["parts"]:
            for m in (1, -1):
                q = [Vector((v[0] * m, v[1], v[2])) - self.pods["hinge"] for v in pts]
                fc = bm.faces.new([bm.verts.new(v) for v in (q if m == 1 else reversed(q))])
                fc.material_index = idx[mat]
        name = "Popup_%d" % round(math.degrees(self.pods["shut"]) * 10)
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        bake_vertex_colors(mesh, order)
        obj = bpy.data.objects.new(name, mesh)
        obj.location = self.pods["hinge"]
        bpy.context.collection.objects.link(obj)
        for n in order:
            obj.data.materials.append(mats[n])
        return obj

    def roof(self, mat, y0=None, y1=None, inset=0.0):
        """The roof panel in another colour."""
        s = self.s
        a, b = y0 if y0 is not None else s["header"] - 0.01, y1 if y1 is not None else s["rear_header"] + 0.01
        e = [(self.rail(mix(a, b, k / 3)) - inset, mix(a, b, k / 3)) for k in range(4)]
        self.patch([(0, a)] + e + [(0, b)], "top", mat, off=0.005, cone=0.2)

    def hood(self, mat, x0=0.40, x1=0.55, y0=None, y1=None):
        a, b = y0 if y0 is not None else self.y0 + 0.20, y1 if y1 is not None else self.s["cowl"] - 0.05
        self.patch([(0, a), (x0, a), (x1, b), (0, b)], "top", mat, off=0.006, cone=0.3)

    def stripes(self, x0, x1, mat):
        """Two racing stripes over hood, roof and tail; the glass lies over them."""
        s = self.s
        for a, b in ((self.y0 + 0.06, s["cowl"] - 0.03), (s["header"] - 0.02, s["rear_header"] + 0.02), (s["glass_end"], self.y1 - 0.03)):
            self.patch([(x0, a), (x1, a), (x1, b), (x0, b)], "top", mat, off=0.005, cone=0.2)

    def vent(self, pts, mat="Grille_Dark", view="side", off=0.008):
        self.patch(pts, view, mat, off=off)

    def side(self, doors=2, handle=None, mirror=None, strip=None, mirror_z=0.06):
        """Door gaps, handles and mirrors where this body's windows put them."""
        s = self.s
        c = s["cowl"] + 0.08
        low = s["sill_z"] + 0.09
        panes = s["side_glass"]
        self.shut([(c, low), (c - 0.03, mix(low, self.belt(c), 0.55)), (c + 0.02, self.belt(c) + 0.005)])
        for n in range(doors // 2):
            y = panes[n][1]
            if n == 1:      # the rear door curves over the wheel arch
                y0 = self.yr - s["arch_r"] * 0.86
                self.shut([(y0, s["arch_z"] + s["arch_r"] * 0.62), (self.yr - s["arch_r"] * 0.45, s["arch_z"] + s["arch_r"] * 1.05), (max(y, self.yr - s["arch_r"] * 0.3), self.belt(y) + 0.01)])
            else:
                top = min(y, self.yr - s["arch_r"] - 0.03)
                self.shut([(top, low), (top, mix(low, self.belt(top), 0.5)), (y, self.belt(y) + 0.01)])
            hy = (y if n == 0 else min(y, self.yr - 0.10)) - 0.14
            self.handle(hy, 0.10, handle)
        self.mirror(s["cowl"] + 0.34, mirror, mirror_z)
        if strip:
            a, b = self.yf + s["arch_r"] + 0.03, self.yr - s["arch_r"] - 0.03
            z = strip[0]
            self.patch([(a, z), (b, z), (b, z + strip[1]), (a, z + strip[1])], "side", strip[2], off=0.012, cone=0.3)

    # --- solid parts ------------------------------------------------------------------------------------------------
    def block(self, lo, hi, mat, mirror=True):
        """A six-sided solid between two quads (each four corners, in the same order round)."""
        lo, hi = [Vector(p) for p in lo], [Vector(p) for p in hi]
        mid = sum(lo + hi, Vector()) / 8
        for f in (lo, hi, *[[lo[k], lo[(k + 1) % 4], hi[(k + 1) % 4], hi[k]] for k in range(4)]):
            c = sum(f, Vector()) / 4
            n = (f[1] - f[0]).cross(f[2] - f[0])
            self.solid.append([f if n.dot(c - mid) >= 0 else f[::-1], mat, mirror])

    def box(self, c, size, mat, mirror=True, tilt=0.0):
        x, y, z = (v * 0.5 for v in size)
        ct, st = math.cos(tilt), math.sin(tilt)
        q = lambda dz: [(c[0] + a, c[1] + b * ct - dz * st, c[2] + b * st + dz * ct) for a, b in ((-x, -y), (x, -y), (x, y), (-x, y))]
        self.block(q(-z), q(z), mat, mirror)

    def wing(self, y, z, half, chord, mat, posts=(), post_y=None, plate=None, plate_mat="Trim", tilt=0.08, thick=0.028, post_mat=None):
        """Rear wing: an aerofoil in one span, posts down to the skin, optional end plates (height)."""
        # never thinner than 21 mm: the kit baker finds a factory wing by its thickness (KitHull._blade_at)
        nose = [(-half, y - chord * 0.5, z - thick * 0.5), (half, y - chord * 0.5, z - thick * 0.5), (half, y - chord * 0.5, z + thick * 0.5), (-half, y - chord * 0.5, z + thick * 0.5)]
        up = chord * tilt
        back = [(-half, y + chord * 0.5, z + up), (half, y + chord * 0.5, z + up), (half, y + chord * 0.5, z + up + 0.022), (-half, y + chord * 0.5, z + up + 0.022)]
        self.block(nose, back, mat, mirror=False)
        for x in posts:
            py = post_y if post_y is not None else y
            p, _ = self.at("top", x, py)
            self.block([(x - 0.014, py - 0.07, p.z - 0.02), (x + 0.014, py - 0.07, p.z - 0.02), (x + 0.014, py + 0.07, p.z - 0.02), (x - 0.014, py + 0.07, p.z - 0.02)],
                       [(x - 0.012, y - 0.06, z), (x + 0.012, y - 0.06, z), (x + 0.012, y + 0.06, z), (x - 0.012, y + 0.06, z)], post_mat or mat)
        if plate:
            self.box((half, y, z - plate * 0.22), (0.014, chord * 1.1, plate), plate_mat)

    def mirror(self, y, mat=None, z_up=0.06):
        p = self.at("side", y, self.belt(y) + 0.02)[0]
        z = self.belt(y) + z_up
        root = min(z - 0.035, p.z - 0.005)      # a tall mirror still stands on the skin
        self.block([(p.x - 0.03, y - 0.03, root), (p.x + 0.07, y - 0.02, z - 0.02), (p.x + 0.07, y + 0.03, z - 0.02), (p.x - 0.03, y + 0.03, root)],
                   [(p.x - 0.03, y - 0.03, z - 0.01), (p.x + 0.07, y - 0.02, z), (p.x + 0.07, y + 0.03, z), (p.x - 0.03, y + 0.03, z - 0.01)], "Trim")
        x0, x1 = p.x + 0.055, p.x + 0.205
        front = [(x0 + 0.02, y - 0.045, z - 0.02), (x1 - 0.02, y - 0.025, z - 0.015), (x1 - 0.02, y - 0.025, z + 0.055), (x0 + 0.02, y - 0.045, z + 0.06)]
        back = [(x0, y + 0.065, z - 0.03), (x1, y + 0.085, z - 0.025), (x1, y + 0.085, z + 0.07), (x0, y + 0.065, z + 0.075)]
        self.block(front, back, mat or self.paint)

    def handle(self, y, drop=0.10, mat=None, length=0.15):
        p, n = self.at("side", y, self.belt(y) - drop)
        self.box((p.x + 0.008, y, p.z), (0.024, length, 0.024), mat or self.paint)

    def tips(self, xs, z, r=0.04, y=None, sides=6):
        for x in xs:
            yy = y if y is not None else self.face_rear(x, z) + 0.03
            ring = lambda rr, dy: [Vector((x + math.cos(math.tau * k / sides) * rr, yy + dy, z + math.sin(math.tau * k / sides) * rr)) for k in range(sides)]
            out, inn = ring(r, 0.0), ring(r * 0.72, -0.004)
            back = ring(r, -0.09)
            for k in range(sides):
                j = (k + 1) % sides
                self.solid.append([[back[k], out[k], out[j], back[j]], "Rim", x > 0.001])
                self.solid.append([[out[k], inn[k], inn[j], out[j]], "Rim", x > 0.001])
            self.solid.append([inn, "Grille_Dark", x > 0.001])

    def splitter(self, depth=0.07, mat="Trim", half=None, z=None, thick=0.022, lip=None):
        """A lip that follows the nose in plan."""
        z = z if z is not None else self.rings[0][0].z - 0.005
        W = half or self.w(self.y0) - 0.03
        pts = [W * k / 4 for k in range(5)]
        for a, b in zip(pts, pts[1:]):
            ya, yb = self.face_front(a, z + 0.05), self.face_front(b, z + 0.05)
            self.solid_strip((a, ya - depth, ya + 0.10), (b, yb - depth * (0.6 if b == pts[-1] else 1), yb + 0.10), z, thick, mat, lip)

    def solid_strip(self, a, b, z, t, mat, lip=None):
        v = lambda x, y, dz: Vector((x, y, z + dz))
        for f, m in (([v(a[0], a[1], t), v(b[0], b[1], t), v(b[0], b[2], t), v(a[0], a[2], t)], mat),
                     ([v(a[0], a[2], 0), v(b[0], b[2], 0), v(b[0], b[1], 0), v(a[0], a[1], 0)], mat),
                     ([v(a[0], a[1], 0), v(b[0], b[1], 0), v(b[0], b[1], t), v(a[0], a[1], t)], lip or mat)):
            self.solid.append([f, m, True])

    def skirt(self, out=0.02, mat="Trim", height=0.06, lip=None):
        a, b = self.yf + self.s["arch_r"] + 0.02, self.yr - self.s["arch_r"] - 0.02
        for p, q in ((a, (a + b) / 2), ((a + b) / 2, b)):
            z = self.s["sill_z"] - 0.01
            xa, xb = self.w(p) + out, self.w(q) + out
            quad = lambda x, y: [(x - 0.10, y, z), (x, y, z), (x - 0.012, y, z + height), (x - 0.10, y, z + height)]
            self.block(quad(xa, p), quad(xb, q), mat)
            if lip:
                self.solid.append([[Vector((xa + 0.003, p, z)), Vector((xb + 0.003, q, z)), Vector((xb + 0.003, q, z + 0.014)), Vector((xa + 0.003, p, z + 0.014))], lip, True])

    # --- to Blender ------------------------------------------------------------------------------------------------
    def to_object(self, mats, order):
        bm = bmesh.new()
        idx = {n: i for i, n in enumerate(order)}

        def add(pts, mat):
            f = bm.faces.new([bm.verts.new(p) for p in pts])
            f.material_index = idx[mat]
        skip = {id(self.shell[i]) for i in self.covered | self.gone}
        for t, mat in self.tris:
            if id(t) in skip:
                continue
            add(t, mat)
            add([Vector((-v.x, v.y, v.z)) for v in reversed(t)], mat)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0006)
        for pts, mat, mirrored in self.solid:       # after the weld: solid parts keep their own corners
            add(pts, mat)
            if mirrored:
                add([Vector((-v.x, v.y, v.z)) for v in reversed(pts)], mat)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0004)
        flat = {idx[n] for n in ("Trim", "Grille_Dark", "Car_Glass", "Head_Lamp", "Tail_Lamp")}
        edges = [e for e in bm.edges if all(f.material_index in flat for f in e.link_faces)]
        verts = list({v for e in edges for v in e.verts if all(f.material_index in flat for f in v.link_faces)})
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(2.5), verts=verts, edges=edges, delimit={"MATERIAL"})
        # the roof is one soft panel whatever the crease of the rest: it is shaded smooth from windscreen to rear window
        s, paint = self.s, idx[self.paint]
        y0, y1 = s["header"] - 0.05, s["rear_header"] + 0.05
        low = self.belt(s["roof_mid"]) + 0.10
        on_roof = lambda e: all(f.material_index == paint and f.normal.z > 0.45 for f in e.link_faces) and all(y0 < v.co.y < y1 and v.co.z > low for v in e.verts)
        bm.normal_update()
        keep = math.radians(s.get("crease", 38.0))
        cuts = [e for e in bm.edges if len(e.link_faces) == 2 and (e.link_faces[0].material_index != e.link_faces[1].material_index
                or e.calc_face_angle(0.0) > (math.radians(50) if on_roof(e) else keep))]
        bmesh.ops.split_edges(bm, edges=cuts)
        mesh = bpy.data.meshes.new("Body")
        bm.to_mesh(mesh)
        bm.free()
        for p in mesh.polygons:
            p.use_smooth = True
        bake_vertex_colors(mesh, order)
        obj = bpy.data.objects.new("Body", mesh)
        bpy.context.collection.objects.link(obj)
        for n in order:
            obj.data.materials.append(mats[n])
        return obj


def shape(L, W, WB, FO, R, rim, T, nose, cowl, header, peak, rhead, gend, tail, belt, hood=None, sill=0.15, kind="coupe",
          taper=(0.90, 0.92), waist=0.015, roof=None, crown=(0.03, 0.02), sweep=(0.28, 0.20), deck=None, boxy=False, **over):
    """A SPEC from a car's real measures. Lengthwise places count from the front axle (cowl, header) and the rear axle
    (rhead, gend); each is (distance, height). belt: sill line of the windows at front axle, cowl, middle, rear axle, tail.
    nose, tail: height of the hood's and the deck's edge. kind: the windows (coupe, sedan, hatch, wagon, single, mid)."""
    y0, y1 = -L / 2, L / 2
    yf, yr = y0 + FO, y0 + FO + WB
    c, h, rh, g = yf + cowl[0], yf + header[0], yr + rhead[0], yr + gend[0]
    pk = mix(h, rh, 0.35)
    flare = over.pop("flare", 0.008 if boxy else 0.020)
    w = W / 2 - flare
    hood = hood if hood is not None else mix(nose, cowl[1], 0.62)
    roof = roof or (w - 0.17, w - 0.27, w - 0.29, w - 0.30)
    ym = (y0 + yf) / 2
    zc = [(y0, nose), (min(yf, c - 0.45), hood if c - yf > 0.3 else mix(nose, cowl[1], 0.52)), (c, cowl[1]), (mix(c, h, 0.5), mix(cowl[1], header[1], 0.57)), (h, header[1]), (pk, peak), (rh, rhead[1])]
    if g - rh > 0.35:
        zc.append((mix(rh, g, 0.5), mix(rhead[1], gend[1], 0.46)))
    zc.append((g, gend[1]))
    zc += [(y, z) for y, z in (deck or []) if g + 0.06 < y < y1 - 0.04]
    zc.append((y1, tail))
    b_mid = (c + yr) / 2
    bz = min(belt[0], nose) - 0.035
    bl = [(y0, bz), (ym, mix(bz, belt[0], 0.72)), (yf, belt[0])] + ([(c, belt[1])] if c - yf > 0.15 else []) + [(b_mid, belt[2]), (yr, belt[3]), (y1, min(belt[4], tail - 0.02))]
    a = c + 0.24
    la = (h - c) * 0.46
    ends = {"coupe": mix(rh, g, 0.50), "mid": mix(rh, g, 0.42), "single": mix(rh, g, 0.30), "sedan": mix(rh, g, 0.34), "hatch": mix(rh, g, 0.25), "wagon": mix(rh, g, 0.25)}
    e = over.pop("pane_end", ends[kind])
    if kind == "single":
        glass = [(a, e, la, 0.02, 0.03, 0.02)]
    elif kind in ("coupe", "mid", "hatch"):
        b = over.pop("pillar_y", mix(a, e, 0.66 if kind != "mid" else 0.74))
        glass = [(a, b, la, 0.02), (b + 0.045, e, 0.02, 0.06 if kind != "hatch" else 0.0, 0.02, 0.01)]
    else:
        b = over.pop("pillar_y", mix(yf, yr, 0.53))
        d = min(yr + 0.02, mix(b, e, 0.80 if kind == "sedan" else 0.60))
        glass = [(a, b, la, 0.02), (b + 0.05, d, 0.02, 0.03), (d + 0.04, e, 0.03, 0.02 if kind == "wagon" else 0.0, 0.02, 0.01)]
    zt = tail
    s = {
        "length": L, "width": W, "wheelbase": WB, "front_overhang": FO, "wheel_r": R, "rim_r": rim, "tire_w": T,
        "track_f": W - T - 0.045, "track_r": W - T - 0.040, "wheel_sides": 12, "arch_r": R + 0.036, "arch_z": R + 0.002, "sill_z": sill, "flare": flare,
        "cowl": c, "header": h, "roof_mid": pk, "rear_header": rh, "glass_end": g, "zc": zc, "belt": bl,
        "w": [(y0, w * taper[0]), (yf, w), (b_mid, w - waist), (yr, w), (y1, w * taper[1])],
        "rail": [(y0, w * 0.58)] + ([(yf, w * 0.64)] if c - yf > 0.2 else [(c - 0.4, w * 0.64)]) + [(c, roof[0]), (h, roof[1]), (rh, roof[2]), (g, roof[3]), (max(y1, g + 0.05), roof[3] - 0.02)],
        "crown": [(y0, 0.015), (yf, crown[0]), (c + 0.1, 0.010), (b_mid + 0.2, 0.0), (yr, crown[1]), (y1, 0.012)],
        "front_sweep": sweep[0], "rear_sweep": sweep[1],
        "front_lean": [(sill, 0.05), (sill + 0.16, 0.0), (mix(sill, nose, 0.62), 0.01), (nose, 0.07 if boxy else 0.12)],
        "rear_lean": [(sill + 0.02, 0.08), (sill + 0.26, 0.0), (mix(sill, zt, 0.72), 0.02), (zt, 0.04 if boxy else 0.07)],
        "side_glass": glass,
    }
    if boxy:
        s.update({"shoulder": 0.008, "belt_in": 0.035, "roof_crown": 0.030, "tuck": 0.03, "front_pow": 3.4, "rear_pow": 3.6, "bow_front": 0.07, "bow_rear": 0.05})
    # measured curves, as compare_views.py --measure prints them: (distance from the front axle, metres)
    for key, name in (("profile", "zc"), ("plan", "w"), ("belts", "belt"), ("rails", "rail"), ("cabins", "cabin"), ("feet", "foot"), ("crowns", "crown")):
        if key in over:
            s[name] = [(yf + y, v) for y, v in over.pop(key)]
    if "glass_side" in over:
        s["side_glass"] = [(yf + a, yf + b, *rest) for a, b, *rest in over.pop("glass_side")]
    s.update(over)
    for name in ("cowl",) + (("glass_end",) if s.get("notch") else ()):     # a crease needs its own point on the line
        if all(abs(p[0] - s[name]) > 1e-6 for p in s["zc"]):
            s["zc"] = sorted(s["zc"] + [(s[name], curve(s["zc"])(s[name]))])
    return s


def lean(points, z):
    """How far a face falls back at height z, from (z, metres) points."""
    if z <= points[0][0]:
        return points[0][1]
    for a, b in zip(points, points[1:]):
        if z <= b[0]:
            return mix(a[1], b[1], ease((z - a[0]) / (b[0] - a[0])) * 0.5 + (z - a[0]) / (b[0] - a[0]) * 0.5)
    return points[-1][1]


def cross2(a, b, c):
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])


def cut(poly, a, b):
    """The part of poly left of the line a to b."""
    out = []
    for k, p in enumerate(poly):
        q = poly[(k + 1) % len(poly)]
        dp, dq = cross2(a, b, p), cross2(a, b, q)
        if dp >= 0:
            out.append(p)
        if (dp > 0 > dq) or (dp < 0 < dq):
            t = dp / (dp - dq)
            out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
    return out


def tidy(poly):
    out = []
    for p in poly:
        if not out or math.dist(p, out[-1]) > 0.0008:
            out.append(p)
    while len(out) > 2 and math.dist(out[0], out[-1]) < 0.0008:
        out.pop()
    keep = [p for k, p in enumerate(out) if abs(cross2(out[k - 1], p, out[(k + 1) % len(out)])) > 1e-7]
    return keep


def oval(cx, cy, rx, ry, n=8, turn=0.0):
    return [(cx + math.cos(turn + math.tau * k / n) * rx, cy + math.sin(turn + math.tau * k / n) * ry) for k in range(n)]


def run_skin_car(nn, name, tier, spec, dress, script_path):
    """Entry point of a car script. dress(k): the car's own lamps, grilles and parts on its Skin k."""
    root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(script_path)), "..", "..", ".."))
    glb = os.path.join(root, "assets", "cars", tier, f"{nn}_{name}.glb")
    os.makedirs(os.path.dirname(glb), exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = make_materials(name, spec)
    paint = f"Paint_{name}"
    order = [paint] + ([f"Accent_{name}"] if spec.get("accent_hex") else []) + ["Car_Glass", "Trim", "Grille_Dark", "Rim", "Head_Lamp", "Tail_Lamp"] + (["Carbon"] if spec.get("use_carbon") else [])
    k = Skin(spec, paint, f"Accent_{name}" if spec.get("accent_hex") else paint)
    k.glass()
    dress(k)
    body = k.to_object(mats, order)
    sides = min(spec.get("wheel_sides", 14), 14)
    wz = spec["wheel_r"] * (math.cos(math.pi / sides) if sides % 2 == 0 else 1.0)
    objs = [body] + ([k.pod_object(mats, order)] if k.pods else [])
    bpy.context.view_layer.update()
    for tag, y, track in (("F", k.yf, spec["track_f"]), ("R", k.yr, spec["track_r"])):
        objs.append(build_wheel(f"Wheel_{tag}L", (track * 0.5, y, wz), True, mats, spec))
        objs.append(build_wheel(f"Wheel_{tag}R", (-track * 0.5, y, wz), False, mats, spec))
    total = sum(tri_count(o) for o in objs)
    print(f"=== {nn} {name}: body {tri_count(body)}, total {total}, height {max(v.co.z for v in body.data.vertices):.3f}")
    if os.environ.get("COUNT"):
        import collections
        c = collections.Counter(order[p.material_index] for p in body.data.polygons)
        print(dict(c), "shell", len(k.shell) * 2, "covered", len(k.covered) * 2)
    assert total <= int(os.environ.get("MAX_TRIS", MAX_TRIS)), f"{name}: {total} triangles"
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_materials="EXPORT")
