"""Body builder for the traf_* traffic models.

A vehicle body is one watertight shell: a stack of rounded plan outlines (sill -> bumper -> shoulder -> hood/deck ->
glass base -> roof rail -> roof). Lamps, grilles, windows, door gaps and wheel arches are then CUT into that shell from
their outline in the front, rear, side or top view, so nothing floats, tears or z-fights. Shading normals come from the
uncut shell, so the cuts never show as facets.

Spec coordinates are those of the reference sheets: d = metres behind the nose, x = metres from the centre line (already
scaled by kx = true half width / drawn half width), z = metres above the ground. The exported mesh is +Y forward, +Z up,
origin on the ground between the axles. Only the right half (+X) is modelled; everything is mirrored.
"""
import math
import bpy
import bmesh
from mathutils import Vector
from mathutils.geometry import normal as poly_normal

PAINT, GLASS, TRIM, METAL, HEAD, TAIL = range(6)
R_FLOOR, R_LOW, R_TOP, R_CAB, R_ROOF = range(5)
G_FRONT, G_SIDE, G_REAR = range(3)
FX = [0.0, 0.40, 0.68, 0.86, 0.96, 1.0]      # x share and depth share of the rounded nose / tail outline
FD = [0.0, 0.03, 0.12, 0.33, 0.64, 1.0]


def curve(pts):
    """Monotone cubic through (d, z) points, flat outside."""
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    n = len(pts)
    if n == 1:
        return lambda x: ys[0]
    h = [xs[i + 1] - xs[i] for i in range(n - 1)]
    s = [(ys[i + 1] - ys[i]) / h[i] for i in range(n - 1)]
    m = [s[0]] + [0.0 if s[i - 1] * s[i] <= 0 else 2 * s[i - 1] * s[i] / (s[i - 1] + s[i]) for i in range(1, n - 1)] + [s[-1]]

    def f(x):
        if x <= xs[0]:
            return ys[0]
        if x >= xs[-1]:
            return ys[-1]
        i = max(k for k in range(n - 1) if xs[k] <= x)
        t = (x - xs[i]) / h[i]
        return ((2 * t ** 3 - 3 * t * t + 1) * ys[i] + (t ** 3 - 2 * t * t + t) * h[i] * m[i]
                + (-2 * t ** 3 + 3 * t * t) * ys[i + 1] + (t ** 3 - t * t) * h[i] * m[i + 1])
    return f


def lerp(a, b, t):
    return a + (b - a) * t


# --- 2D outline helpers -------------------------------------------------------------------------------------------

def area(p):
    return 0.5 * sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p)))


def shrink(p, t):
    """Outline moved inward by t (points on the centre line x = 0 stay there)."""
    if area(p) < 0:
        p = p[::-1]
    n = len(p)
    out = []
    for i in range(n):
        a, b, c = Vector(p[i - 1]), Vector(p[i]), Vector(p[(i + 1) % n])
        e1, e2 = (b - a).normalized(), (c - b).normalized()
        t1 = 0.0 if abs(a.x) < 1e-6 and abs(b.x) < 1e-6 else t
        t2 = 0.0 if abs(c.x) < 1e-6 and abs(b.x) < 1e-6 else t
        n1, n2 = Vector((-e1.y, e1.x)), Vector((-e2.y, e2.x))
        det = n1.x * n2.y - n1.y * n2.x
        if abs(det) < 0.05:
            q = b + n1 * t1
        else:
            r1, r2 = n1.dot(b) + t1, n2.dot(b) + t2
            q = Vector(((r1 * n2.y - r2 * n1.y) / det, (n1.x * r2 - n2.x * r1) / det))
            if (q - b).length > 3.5 * t:
                q = b + (q - b).normalized() * 3.5 * t
        out.append((q.x, q.y))
    return out


def soft(p, r):
    """Cuts every corner of the outline by r (corners on the centre line stay)."""
    out = []
    n = len(p)
    for i in range(n):
        a, b, c = Vector(p[i - 1]), Vector(p[i]), Vector(p[(i + 1) % n])
        if abs(b.x) < 1e-6:
            out.append(tuple(b))
            continue
        out.append(tuple(b + (a - b).normalized() * min(r, (a - b).length * 0.45)))
        out.append(tuple(b + (c - b).normalized() * min(r, (c - b).length * 0.45)))
    return out


def rect(x0, x1, z0, z1):
    return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]


def strip(pts, w):
    """Thin closed outlines along a poly line (a door gap, a grille bar)."""
    res = []
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b)
        e = (b - a).normalized()
        n = Vector((-e.y, e.x)) * w * 0.5
        res.append([tuple(a - n), tuple(b - n), tuple(b + n), tuple(a + n)])
    return res


def inside(p, q):
    c = False
    for i in range(len(p)):
        (x1, y1), (x2, y2) = p[i - 1], p[i]
        if (y1 > q[1]) != (y2 > q[1]) and q[0] < (x2 - x1) * (q[1] - y1) / (y2 - y1) + x1:
            c = not c
    return c


class Soup:
    """Finished faces per exported node: (points, loop normals, material)."""

    def __init__(self):
        self.nodes = {}

    def add(self, node, pts, nrm, mat, mirror=True):
        self.nodes.setdefault(node, []).append((pts, nrm, mat))
        if mirror:
            m = lambda v: Vector((-v.x, v.y, v.z))
            self.nodes[node].append(([m(p) for p in reversed(pts)], [m(p) for p in reversed(nrm)], mat))

    def add_bm(self, node, bm, mat, mirror=False, crease=35.0, at=Vector()):
        """A plain part: smooth inside the crease angle, mat = index or function(face)."""
        bm.normal_update()
        lim = math.cos(math.radians(crease))
        for f in bm.faces:
            nr = []
            for lp in f.loops:
                s = Vector()
                for g in lp.vert.link_faces:
                    if g.normal.dot(f.normal) > lim:
                        s += g.normal * g.calc_area()
                nr.append(s.normalized() if s.length > 0 else f.normal.copy())
            self.add(node, [v.co + at for v in f.verts], nr, mat(f) if callable(mat) else mat, mirror)


class Body:
    """s: dict with the spec of one vehicle (see traffic_specs.py)."""

    def __init__(self, s, soup, node="Body", lamps=True):
        self.s, self.soup, self.node, self.lamps = s, soup, node, lamps
        self.hw = s["W"] * 0.5
        self.kx = self.hw / s["wd"]
        self.mid = (s["wheels"][0] + s["wheels"][1]) * 0.5
        self.shell()
        self.normals()

    # -- shell -----------------------------------------------------------------------------------------------------
    def H(self, x, d):
        u = min(abs(x) / max(self.hw - self.top_in, 0.1), 1.0)
        zs, zc = self.zs(d), self.zc(d)
        return zs + (zc - zs) * (1.0 - u ** self.s.get("crown_pow", 2.2))

    def outline(self, F, R, w, Df, Dr, ds):
        """Points (x, d) of every column of one plan outline."""
        fr = [(FX[i] * w, F + FD[i] * Df) for i in range(6)]
        rr = [(FX[i] * w, R - FD[i] * Dr) for i in range(5, -1, -1)]
        return fr + [(w, d) for d in ds] + rr

    def shell(self):
        s = self.s
        self.zs, self.zc = curve(s["shoulder"]), curve(s["top"])
        L0, L1 = s.get("nose", 0.0), s["L"] + s.get("nose", 0.0)
        Df, Dr = s.get("Df", 0.5), s.get("Dr", 0.4)
        fp, rp = s["front"], s["rear"]
        side = s.get("side", [(0.0, 0.07), (0.10, 0.02), (0.38, 0.0), (0.64, 0.0), (0.86, 0.014), (1.0, 0.05)])
        nr = len(side)
        self.top_in = side[-1][1]
        sill = s["sill"]
        c = s["cab"]
        # greenhouse side span at its base and at the rail
        b0, b1 = c["F0"] + c["D0"], c["R0"] - c["E0"]
        t0, t1 = c["F1"] + c["D1"], c["R1"] - c["E1"]
        a, b = L0 + Df, L1 - Dr
        marks = sorted({round(m, 3) for m in (b0, b1) if a + 0.05 < m < b - 0.05})
        ds = []
        knots = [a] + marks + [b]
        want = s.get("cols", 8)
        for k0, k1 in zip(knots, knots[1:]):
            n = max(1, round(want * (k1 - k0) / (b - a)))
            ds += [lerp(k0, k1, i / n) for i in range(n)][(1 if k0 == a else 0):]
        ds = [d for d in ds if a + 0.02 < d < b - 0.02]
        nc = 12 + len(ds)
        wf = [1 - FD[i] ** 1.3 for i in range(6)] + [0.0] * (nc - 6)
        wr = [0.0] * (nc - 6) + [1 - FD[i] ** 1.3 for i in range(5, -1, -1)]
        grp = [G_FRONT] * 5 + [G_SIDE] * (nc - 11) + [G_REAR] * 5
        barrel = s.get("barrel", 0.02)
        rows = []
        for r in range(nr):
            k, xin = side[r]
            out = self.outline(L0, L1, self.hw - xin, Df, Dr, ds)
            ring = []
            for i, (x, d) in enumerate(out):
                d += fp[r][1] * wf[i] - rp[r][1] * wr[i]
                if 5 < i < nc - 6:
                    t = (d - a) / (b - a)
                    x -= barrel * (2 * t - 1) ** 2
                elif i in (5, nc - 6) or wf[i] + wr[i] > 0:
                    x -= barrel * min(1.0, x / self.hw)
                zside = lerp(sill, self.zs(d), k)
                z = wf[i] * fp[r][0] + wr[i] * rp[r][0] + (1 - wf[i] - wr[i]) * zside
                if r == nr - 1:
                    z = self.H(x, d)
                ring.append((x, d, z))
            rows.append((ring, R_LOW))
        floor = [(0.0, d, z + 0.01) for x, d, z in rows[0][0]]
        # hood / deck rings towards the glass base
        base2 = self.outline(c["F0"], c["R0"], c["w0"], c["D0"], c["E0"], [min(max(d, b0), b1) for d in ds])
        # fender columns all end at the pillar foot
        sh = rows[-1][0]
        base = [(x, d, self.H(x, d) + c.get("lift", 0.0)) for x, d in base2]
        for q in (0.22, 0.58):
            ring = []
            for i in range(nc):
                x0, d0, _ = sh[i]
                x1, d1, z1 = base[i]
                if math.hypot(x1 - x0, d1 - d0) < 0.14:
                    ring.append(base[i])
                else:
                    x, d = lerp(x0, x1, q), lerp(d0, d1, q)
                    ring.append((x, d, self.H(x, d)))
            rows.append((ring, R_TOP))
        rows.append((base, R_TOP))
        # greenhouse
        zr, zroof = curve(c["rail"]), curve(c["roof"])
        rail2 = self.outline(c["F1"], c["R1"], c["w1"], c["D1"], c["E1"],
                             [lerp(t0, t1, (min(max(d, b0), b1) - b0) / (b1 - b0)) for d in ds])
        rail = []
        for i, (x, d) in enumerate(rail2):
            u = min(x / c["w1"], 1.0)
            rail.append((x, d, lerp(zroof(d), zr(d), u ** 3)))
        bulge, bf, br = c.get("bulge", 0.02), c.get("bulge_f", 0.02), c.get("bulge_r", 0.02)
        for q in c.get("mid", (0.5,)):
            ring = []
            e = 4 * q * (1 - q)
            for i in range(nc):
                (x0, d0, z0), (x1, d1, z1) = base[i], rail[i]
                ring.append((lerp(x0, x1, q) + bulge * e * min(1, x0 / c["w0"]) ** 3, lerp(d0, d1, q) - bf * e * wf[i] + br * e * wr[i], lerp(z0, z1, q)))
            rows.append((ring, R_CAB))
        rows.append((rail, R_CAB))
        # roof: a soft shoulder ring, an inner ring, the spine
        hd, hr = c.get("lip", 0.10), c.get("lip_r", 0.10)
        for q, lx in ((0.34, 0.86), (1.0, 0.5)):
            ring = []
            for i, (x, d, z) in enumerate(rail):
                x2, d2 = x * lx, d + hd * 2 * q * wf[i] - hr * 2 * q * wr[i]
                d2 = min(d2, rail[5][1]) if i < 5 else (max(d2, rail[nc - 6][1]) if i > nc - 6 else d2)   # never fold over
                u = x2 / c["w1"]
                edge = lerp(zroof(d2), zr(d2), u ** 3) if q == 1.0 else zroof(d2) - (zroof(d2) - zr(d2)) * 0.34 * u ** 3
                ring.append((x2, d2, edge))
            rows.append((ring, R_ROOF))
        rows.append(([(0.0, d, zroof(d)) for x, d, z in rows[-1][0]], R_ROOF))
        rows.insert(0, (floor, R_FLOOR))

        bm = self.bm = bmesh.new()
        self.lr = bm.faces.layers.int.new("region")
        self.lg = bm.faces.layers.int.new("group")
        self.li = bm.faces.layers.int.new("orig")
        V = [[bm.verts.new(p) for p in ring] for ring, _ in rows]
        for r in range(len(rows) - 1):
            reg = R_FLOOR if r == 0 else rows[r + 1][1]
            for i in range(nc - 1):
                f = bm.faces.new((V[r][i], V[r][i + 1], V[r + 1][i + 1], V[r + 1][i]))
                f[self.lr], f[self.lg] = reg, grp[i]
                f.material_index = TRIM if reg == R_FLOOR else PAINT
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.002)

    def normals(self):
        """Loop normals of the uncut shell, kept through every cut."""
        bm = self.bm
        ln = self.ln = bm.loops.layers.float_vector.new("n")
        bm.normal_update()
        cen = Vector((0, sum(self.s["wheels"]) / 2, 0.6))
        flip = sum((f.calc_center_median() - cen).dot(f.normal) * f.calc_area() for f in bm.faces) < 0
        if flip:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
            bm.normal_update()
        lim = math.cos(math.radians(self.s.get("crease", 38.0)))
        for f in bm.faces:
            for lp in f.loops:
                s = Vector()
                for g in lp.vert.link_faces:
                    if g.normal.dot(f.normal) > lim and (g[self.lr] == R_FLOOR) == (f[self.lr] == R_FLOOR):
                        s += g.normal * g.calc_area()
                        if abs(lp.vert.co.x) < 1e-5:
                            s += Vector((-g.normal.x, g.normal.y, g.normal.z)) * g.calc_area()
                lp[ln] = s.normalized()
        # the uncut shell stays as the shading reference
        vs, tr, self.ref_n, self.ref_v = [], [], [], []
        for i, f in enumerate(bm.faces):
            f[self.li] = i + 1
            lo = list(f.loops)
            for k in range(1, len(lo) - 1):
                t = (lo[0], lo[k], lo[k + 1])
                base = len(vs)
                vs += [l.vert.co.copy() for l in t]
                tr.append((base, base + 1, base + 2))
                self.ref_n.append([l[ln].copy() for l in t])
                self.ref_v.append([l.vert.co.copy() for l in t])
        from mathutils.bvhtree import BVHTree
        self.bvh = BVHTree.FromPolygons(vs, tr)

    def shade(self, p, toward):
        """Normal of the uncut shell at p, seen from the face around `toward` (keeps creases sharp)."""
        q = p + (toward - p) * 0.03
        loc, _, i, _ = self.bvh.find_nearest(q)
        a, b, c = self.ref_v[i]
        v0, v1, v2 = b - a, c - a, loc - a
        d00, d01, d11, d20, d21 = v0.dot(v0), v0.dot(v1), v1.dot(v1), v2.dot(v0), v2.dot(v1)
        den = d00 * d11 - d01 * d01
        if abs(den) < 1e-14:
            return self.ref_n[i][0]
        v = (d11 * d20 - d01 * d21) / den
        w = (d00 * d21 - d01 * d20) / den
        n = self.ref_n[i]
        return (n[0] * (1 - v - w) + n[1] * v + n[2] * w).normalized()

    def tidy(self):
        """Joins the pieces that a cut line split for nothing."""
        self.bm.normal_update()
        es = []
        for e in self.bm.edges:
            if len(e.link_faces) == 2:
                f, g = e.link_faces
                floor = f[self.lr] == R_FLOOR and g[self.lr] == R_FLOOR
                if f.material_index == g.material_index and (f[self.li] == g[self.li] or floor or f.normal.angle(g.normal, 1.0) < 0.035):
                    es.append(e)
        bmesh.ops.dissolve_edges(self.bm, edges=es, use_verts=False, use_face_split=False)
        for v in list(self.bm.verts):
            if len(v.link_edges) == 2:
                a, b = (e.other_vert(v).co for e in v.link_edges)
                if (v.co - a).normalized().dot((b - v.co).normalized()) > 0.99995:
                    bmesh.ops.dissolve_verts(self.bm, verts=[v])

    # -- cutting ---------------------------------------------------------------------------------------------------
    def view(self, v, name):
        co = v.co
        return (co.y, co.z) if name == "side" else ((co.x, co.y) if name == "top" else (co.x, co.z))

    def pick(self, name, regs):
        want = {"front": (G_FRONT,), "rear": (G_REAR,), "side": (G_SIDE,), "all": None, "top": None}[name]
        return [f for f in self.bm.faces if f[self.lr] in regs and (want is None or f[self.lg] in want)]

    def split(self, f, view, a, n, zero):
        """Cuts face f along the line through a with normal n; True when it was cut."""
        bm = self.bm
        dist = {v: (self.view(v, view)[0] - a[0]) * n[0] + (self.view(v, view)[1] - a[1]) * n[1] for v in f.verts}
        if not (min(dist.values()) < -zero and max(dist.values()) > zero):
            return
        on = [v for v in f.verts if abs(dist[v]) <= zero]
        for e in list(f.edges):
            v1, v2 = e.verts
            if (dist[v1] > zero and dist[v2] < -zero) or (dist[v1] < -zero and dist[v2] > zero):
                fac = dist[v1] / (dist[v1] - dist[v2])
                _, nv = bmesh.utils.edge_split(e, v1, fac)
                on.append(nv)
        best = None
        vs = list(f.verts)
        for i in range(len(on)):
            for j in range(i + 1, len(on)):
                ia, ib = vs.index(on[i]), vs.index(on[j])
                if abs(ia - ib) in (1, len(vs) - 1):
                    continue
                l = (on[i].co - on[j].co).length
                if best is None or l > best[0]:
                    best = (l, on[i], on[j])
        if best:
            bmesh.utils.face_split(f, best[1], best[2])

    def cut(self, view, poly, regs=(R_LOW, R_TOP), group=None, xmin=None):
        """Cuts the outline into the shell and returns the faces inside it."""
        bm = self.bm
        if area(poly) < 0:
            poly = poly[::-1]
        group = group or view
        n = len(poly)
        ok = lambda f: xmin is None or f.calc_center_median().x > xmin
        for i in range(n):
            a, b = Vector(poly[i]), Vector(poly[(i + 1) % n])
            e = b - a
            if e.length < 1e-5 or (abs(a.x) < 1e-6 and abs(b.x) < 1e-6 and view != "side"):
                continue
            ln = e.length
            e = e / ln
            nn = (-e.y, e.x)
            for f in self.pick(group, regs):
                if not ok(f):
                    continue
                # does the segment itself run through the face?
                lo, hi = 1e9, -1e9
                vs = [Vector(self.view(v, view)) for v in f.verts]
                dd = [(p - a).dot(Vector(nn)) for p in vs]
                for k in range(len(vs)):
                    d1, d2 = dd[k - 1], dd[k]
                    if (d1 > 0) != (d2 > 0):
                        t = ((vs[k - 1] + (vs[k] - vs[k - 1]) * (d1 / (d1 - d2))) - a).dot(e)
                        lo, hi = min(lo, t), max(hi, t)
                if min(hi, ln) - max(lo, 0.0) > 0.0015:
                    self.split(f, view, a, nn, 0.0008)
        res = []
        for f in self.pick(group, regs):
            if not ok(f):
                continue
            c = Vector((0, 0))
            tot = 0.0
            vs = [Vector(self.view(v, view)) for v in f.verts]
            for k in range(1, len(vs) - 1):
                ar = abs((vs[k] - vs[0]).cross(vs[k + 1] - vs[0])) + 1e-12
                c += (vs[0] + vs[k] + vs[k + 1]) / 3 * ar
                tot += ar
            if inside(poly, c / tot):
                res.append(f)
        return res

    def paint(self, view, poly, mat, **kw):
        fs = self.cut(view, poly, **kw)
        for f in fs:
            f.material_index = mat
        return fs

    def sink(self, faces, depth, rim=0.012, rim_mat=None):
        """Pushes the faces in behind a short wall."""
        faces = [f for f in faces if f.is_valid]
        if not faces:
            return
        avg = sum((f.normal * f.calc_area() for f in faces), Vector())
        avg.x = 0 if abs(avg.y) > abs(avg.x) else avg.x
        avg.normalize()
        keep = {f: [(v, self.shade(v.co, f.calc_center_median())) for v in f.verts] for f in faces}
        fset = set(faces)
        edges = [e for f in faces for e in f.edges if sum(g in fset for g in e.link_faces) == 1 and not all(abs(v.co.x) < 1e-4 for v in e.verts)]
        walls = []
        for e in edges:
            f = next(g for g in e.link_faces if g in fset)
            lp = next(l for l in f.loops if l.edge == e)
            p, q = lp.vert.co.copy(), lp.link_loop_next.vert.co.copy()
            walls.append([p, q, q - avg * depth, p - avg * depth])
        # the faces themselves leave the shell and go in deeper
        for f in faces:
            pts = [v.co - avg * depth for v in f.verts]
            self.extra.append((pts, [n for _, n in keep[f]], f.material_index))
        bmesh.ops.delete(self.bm, geom=faces, context="FACES")
        for w in walls:
            n = poly_normal(w)
            self.extra.append((w, [n] * 4, rim_mat if rim_mat is not None else TRIM))

    extra = None

    def arches(self):
        s = self.s
        xin = self.hw - s.get("arch_in", 0.30)
        for wi, d0 in enumerate(s["wheels"]):
            if wi not in s.get("arches", (0, 1)):
                continue
            r = s["arch"][wi] if isinstance(s["arch"], (list, tuple)) else s["arch"]
            zc = s["R"]
            lo = s["sill"] - 0.2
            n = 9
            arc = [(d0 + r * math.cos(math.pi * i / n), zc + r * math.sin(math.pi * i / n)) for i in range(n + 1)]
            poly = [(arc[0][0], lo)] + arc + [(arc[-1][0], lo)]
            for p_out, mat in s.get("arch_trim", []):
                ring = [(d0 + (r + p_out) * math.cos(math.pi * i / 8), zc + (r + p_out) * math.sin(math.pi * i / 8)) for i in range(9)]
                self.paint("side", [(ring[0][0], lo)] + ring + [(ring[-1][0], lo)], mat, regs=(R_LOW,), group="all", xmin=xin)
            # floor split so only the outer part goes
            for f in [f for f in self.bm.faces if f[self.lr] == R_FLOOR]:
                self.split(f, "top", (xin, 0), (1, 0), 0.001)
            fs = self.cut("side", poly, regs=(R_LOW, R_FLOOR), group="all", xmin=xin)
            bmesh.ops.delete(self.bm, geom=fs, context="FACES")
            flare = s.get("flare", 0.012)
            for v in self.bm.verts:
                if v.co.x > xin + 0.1 and v.co.z > s["sill"] + 0.03 and abs(math.hypot(v.co.y - d0, v.co.z - zc) - r) < 0.012:
                    v.co.x += flare
            # liner and back wall
            down = [(arc[0][0], s['sill'])] + arc + [(arc[-1][0], s['sill'])]
            for (da, za), (db, zb) in zip(down, down[1:]):
                q = [Vector((xin, da, za)), Vector((xin, db, zb)), Vector((self.hw - 0.012, db, zb)), Vector((self.hw - 0.012, da, za))]
                n_ = poly_normal(q)
                if n_.dot(Vector((0, d0, zc)) - (q[0] + q[1]) / 2) < 0:
                    q.reverse()
                    n_ = -n_
                # follow the body side: outer points sit on the arch edge
                for p in q:
                    if p.x > xin + 0.01:
                        p.x = self.edge_x(p.y, p.z, xin)
                self.extra.append((q, [n_] * 4, TRIM))
            wall = [Vector((xin, d, z)) for d, z in down]
            n_ = Vector((1, 0, 0))
            if poly_normal(wall[:3] + wall[3:4]).x < 0:
                wall.reverse()
            self.extra.append((wall, [n_] * len(wall), TRIM))

    def bed(self, x, d0, d1, z0):
        """Open cargo bed: a hole in the deck with a dark liner."""
        bmesh.ops.delete(self.bm, geom=self.cut("top", rect(0, x, d0, d1), regs=(R_TOP,)), context="FACES")
        V = lambda a, d, z: Vector((a, d, z))
        z = lambda d: self.H(x, d)
        for q in ([V(0, d0, z0), V(x, d0, z0), V(x, d1, z0), V(0, d1, z0)],
                  [V(x, d0, z0), V(x, d0, z(d0)), V(x, d1, z(d1)), V(x, d1, z0)],
                  [V(0, d0, z0), V(0, d0, z(d0)), V(x, d0, z(d0)), V(x, d0, z0)],
                  [V(0, d1, z0), V(x, d1, z0), V(x, d1, z(d1)), V(0, d1, z(d1))]):
            n = poly_normal(q)
            if n.dot(V(0, (d0 + d1) / 2, z0 + 0.3) - sum(q, Vector()) / 4) < 0:
                q.reverse()
                n = -n
            self.extra.append((q, [n] * 4, TRIM))

    def edge_x(self, d, z, xin):
        best = (9, self.hw - 0.03)
        for v in self.bm.verts:
            if v.co.x > xin + 0.05:
                q = (v.co.y - d) ** 2 + (v.co.z - z) ** 2
                if q < best[0]:
                    best = (q, v.co.x)
        return best[1] - 0.001

    # -- details of the spec ---------------------------------------------------------------------------------------
    def px(self, p):
        return [(x * self.kx, z) for x, z in p]

    def window(self, view, poly, frame=0.028, r=0.0, regs=(R_CAB,), group=None):
        p = self.px(poly) if view in ("front", "rear") else poly
        if r:
            p = soft(p, r)
        if frame:
            self.paint(view, p, TRIM, regs=regs, group=group)
            p = shrink(p, frame)
        self.paint(view, p, GLASS, regs=regs, group=group)

    def dress(self):
        s = self.s
        self.extra = []
        for w in s.get("glass", []):
            self.window(*w[:2], **(w[2] if len(w) > 2 else {}))
        for view, poly, mat, *o in s.get("marks", []):
            o = o[0] if o else {}
            p = self.px(poly) if view in ("front", "rear") else poly
            if o.get("r"):
                p = soft(p, o["r"])
            kw = dict(regs=o.get("regs", (R_LOW, R_TOP)))
            if mat in (HEAD, TAIL):
                rim = o.get("rim", 0.014)
                if rim:
                    self.paint(view, p, TRIM, **kw)
                    p = shrink(p, rim)
                fs = self.paint(view, p, mat, **kw)
            else:
                if o.get("rim"):
                    self.paint(view, p, o.get("rim_mat", METAL), **kw)
                    p = shrink(p, o["rim"])
                fs = self.paint(view, p, mat, **kw)
            for bar in o.get("bars", []):
                pts, w, bm_ = bar
                lim = self.px(pts) if view in ("front", "rear") else pts
                for q in strip(lim, w):
                    self.paint(view, q, bm_, **kw)
            if o.get("sink"):
                self.bm.normal_update()
                self.sink(self.cut(view, p, **kw), o["sink"])
        for w in s.get("panes", []):                     # glass inside an already dark band
            self.window(w[0], w[1], frame=0, regs=(R_LOW, R_TOP, R_CAB), **(w[2] if len(w) > 2 else {}))
        if "bed" in s:
            self.bed(*s["bed"])
        for line in s.get("gaps", []):
            for q in strip(line, s.get("gap_w", 0.011)):
                for f in self.cut("side", q, regs=(R_LOW, R_TOP, R_CAB)):
                    if f.material_index == PAINT:
                        f.material_index = TRIM
        self.arches()

    def finish(self):
        """Mirrors the half shell into the soup in the exported frame (+Y forward)."""
        self.tidy()
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces)      # before mirroring, so both halves match
        q = lambda v: Vector((v.x, self.mid - v.y, v.z))
        qn = lambda v: Vector((v.x, -v.y, v.z))

        def put(pts, nrm, mat):
            node = self.node
            if node == "Body":
                node = {GLASS: "Glass"}.get(mat, "Body")
                if mat in (HEAD, TAIL):
                    base = "HeadLamp" if mat == HEAD else "TailLamp"
                    pr, nrr = [q(p) for p in reversed(pts)], [qn(n) for n in reversed(nrm)]
                    self.soup.add(base + "_R", pr, nrr, METAL, False)
                    m = lambda v: Vector((-v.x, v.y, v.z))
                    self.soup.add(base + "_L", [m(p) for p in reversed(pr)], [m(p) for p in reversed(nrr)], METAL, False)
                    return
            elif mat in (HEAD, TAIL):
                mat = METAL if mat == HEAD else TRIM
            self.soup.add(node, [q(p) for p in reversed(pts)], [qn(n) for n in reversed(nrm)], mat)
        for f in self.bm.faces:
            c = f.calc_center_median()
            put([v.co.copy() for v in f.verts], [self.shade(v.co, c) for v in f.verts], f.material_index)
        for pts, nrm, mat in self.extra:
            put(pts, nrm, mat)
        self.bm.free()


# --- loose parts (d-coordinates in, exported frame out) ---------------------------------------------------------------

def part(soup, s, pts_faces, mat, node="Body", mirror=True, crease=35.0):
    bm = bmesh.new()
    vs = [bm.verts.new((x, (s["wheels"][0] + s["wheels"][1]) * 0.5 - d, z)) for x, d, z in pts_faces[0]]
    for f in pts_faces[1]:
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    soup.add_bm(node, bm, mat, mirror, crease)
    bm.free()


def box(soup, s, x, d, z, mat, bevel=0.0, node="Body", mirror=False, skip=(), taper=None, crease=35.0):
    """Axis box from (x0, x1), (d0, d1), (z0, z1). taper = (dx, dd0, dd1): inset of the top."""
    bm = bmesh.new()
    mid = (s["wheels"][0] + s["wheels"][1]) * 0.5
    tx, t0, t1 = taper or (0, 0, 0)
    c = []
    for zi, zz in enumerate(z):
        xa, xb = x[0] + tx * zi, x[1] - tx * zi
        da, db = d[0] + t0 * zi, d[1] - t1 * zi
        c += [bm.verts.new((xx, mid - dd, zz)) for xx, dd in ((xa, da), (xb, da), (xb, db), (xa, db))]
    F = {"bottom": (3, 2, 1, 0), "top": (4, 5, 6, 7), "front": (0, 1, 5, 4), "right": (1, 2, 6, 5), "back": (2, 3, 7, 6), "left": (3, 0, 4, 7)}
    for k, f in F.items():
        bm.faces.new([c[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges, offset=bevel, segments=1, affect="EDGES", profile=0.5)
        crease = 50.0
    elif skip:
        bm.normal_update()
        nn = {"bottom": (0, 0, -1), "top": (0, 0, 1), "front": (0, 1, 0), "back": (0, -1, 0), "right": (1, 0, 0), "left": (-1, 0, 0)}
        dele = [f for f in bm.faces if any(f.normal.dot(Vector(nn[k])) > 0.9 for k in skip)]
        bmesh.ops.delete(bm, geom=dele, context="FACES")
    soup.add_bm(node, bm, mat, mirror, crease)
    bm.free()


def tube(soup, s, pts, r, mat, node="Body", mirror=True, sides=4):
    """Square bar along a poly line of (x, d, z)."""
    mid = (s["wheels"][0] + s["wheels"][1]) * 0.5
    P = [Vector((x, mid - d, z)) for x, d, z in pts]
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        u = t.cross(Vector((1, 0, 0)) if abs(t.x) < 0.8 else Vector((0, 0, 1))).normalized()
        w = t.cross(u)
        rings.append([bm.verts.new(p + (u * math.cos(math.tau * (k + .5) / sides) + w * math.sin(math.tau * (k + .5) / sides)) * r * 1.3) for k in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    soup.add_bm(node, bm, mat, mirror, 35 if sides < 6 else 65)
    bm.free()


def mirror_part(soup, s, x0, x1, d, z0, z1, mat=PAINT, depth=0.14, foot=None):
    """Door mirror: rounded shell with a dark glass face to the rear and a foot to the door."""
    mid = (s["wheels"][0] + s["wheels"][1]) * 0.5
    bm = bmesh.new()
    zm, h, w = (z0 + z1) / 2, (z1 - z0) / 2, (x1 - x0) / 2
    xm = (x0 + x1) / 2
    oct_ = [(-1, -.55), (-.7, -1), (.55, -1), (1, -.45), (.95, .5), (.55, 1), (-.7, 1), (-1, .6)]
    back = [bm.verts.new((xm + a * w, mid - d, zm + b * h)) for a, b in oct_]
    front = [bm.verts.new((xm + a * w * .62, mid - d + depth, zm + b * h * .6)) for a, b in oct_]
    for i in range(8):
        bm.faces.new((back[i], back[(i + 1) % 8], front[(i + 1) % 8], front[i]))
    bm.faces.new(front)
    g = bm.faces.new(back[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    soup.add_bm("Body", bm, lambda f: TRIM if f.normal.y < -0.9 else mat, True, 50)
    bm.free()
    if foot:
        tube(soup, s, [foot, (x0 + w * 0.5, d - depth * 0.4, z0 + h * 0.3)], 0.022, TRIM)


def wheel(soup, name, r, rim, w, out_x, style="spoke", spokes=5, sides=16, dual=0.0):
    """One wheel round its own centre; out_x = +1 when the outer face looks to +X. Built facing +X."""
    faces = []
    N = sides

    def ring(x, rad, off=0.0):
        return [Vector((x, rad * math.sin(math.tau * (i + off) / N), rad * math.cos(math.tau * (i + off) / N))) for i in range(N)]

    def band(a, b, mat, n=None):
        for i in range(N):
            j = (i + 1) % N
            faces.append(([a[i], b[i], b[j], a[j]], mat))
    h = w / 2
    x_in = -h - dual
    band(ring(x_in, r), ring(h - 0.025, r), TRIM)
    band(ring(h - 0.025, r), ring(h, r - 0.03), TRIM)
    band(ring(h, r - 0.03), ring(h - 0.004, rim), TRIM)
    band(ring(h - 0.004, rim), ring(h - 0.018, rim * 0.88), METAL)
    well = h - (0.075 if style == "spoke" else 0.035)
    if style == "spoke":
        faces.append((ring(well, rim * 0.90), "cap_out_trim"))
        for k in range(spokes):
            a = math.tau * k / spokes
            p = lambda rad, da, x: Vector((x, rad * math.sin(a + da), rad * math.cos(a + da)))
            o, i_ = rim * 0.90, rim * 0.16
            wo, wi = 0.20 * 5 / spokes, 0.62
            xo, xi = h - 0.014, h - 0.028
            q = [p(i_, -wi, xi), p(o, -wo, xo), p(o, wo, xo), p(i_, wi, xi)]
            b = [v + Vector((-0.035, 0, 0)) for v in q]
            faces.append((q, "out"))
            faces.append(([b[0], b[1], q[1], q[0]], "side"))
            faces.append(([q[3], q[2], b[2], b[3]], "side"))
        hub = [Vector((h - 0.02, rim * 0.2 * math.sin(math.tau * i / 8), rim * 0.2 * math.cos(math.tau * i / 8))) for i in range(8)]
        faces.append((hub, "out"))
    else:                                               # pressed steel wheel: dish, dark slots, raised hub
        a, b, c = ring(h - 0.018, rim * 0.88), ring(h - 0.06, rim * 0.72), ring(h - 0.035, rim * 0.42)
        for i in range(N):
            j = (i + 1) % N
            faces.append(([a[i], b[i], b[j], a[j]], TRIM if i % 3 == 0 else METAL))
        band(b, c, METAL)
        m = 9
        ho = [Vector((h - 0.015, rim * 0.24 * math.sin(math.tau * i / m), rim * 0.24 * math.cos(math.tau * i / m))) for i in range(m)]
        faces.append((c, "out"))
        hb = [Vector((h - 0.035, v.y * 1.1, v.z * 1.1)) for v in ho]
        for i in range(m):
            j = (i + 1) % m
            faces.append(([hb[i], ho[i], ho[j], hb[j]], TRIM))
        faces.append((ho, "dark"))
    for pts, mat in faces:
        n = poly_normal(pts if len(pts) < 5 else pts)
        cen = sum(pts, Vector()) / len(pts)
        if mat == "cap_in":
            want, mt = Vector((-1, 0, 0)), TRIM
        elif mat in ("cap_out_trim", "dark"):
            want, mt = Vector((1, 0, 0)), TRIM
        elif mat in ("out",):
            want, mt = Vector((1, 0, 0)), METAL
        elif mat == "side":
            want, mt = n, METAL
        else:
            want, mt = Vector((0.6, cen.y, cen.z)) if abs(n.x) < 0.95 else Vector((1, 0, 0)), mat
            if rim * 0.3 < math.hypot(cen.y, cen.z) < rim * 0.9 and n.x < 0:
                want = Vector((1, 0, 0))
        if n.dot(want) < 0:
            pts = pts[::-1]
            n = -n
        if mat in (TRIM, METAL) and abs(n.x) < 0.9:
            nr = []
            for p in pts:
                rad = Vector((0, p.y, p.z)).normalized()
                axial = n.x
                rr = math.copysign(math.sqrt(max(0, 1 - axial * axial)), n.dot(Vector((0, cen.y, cen.z))))
                nr.append(Vector((axial, rad.y * rr, rad.z * rr)).normalized())
        else:
            nr = [n] * len(pts)
        if out_x < 0:
            m = lambda v: Vector((-v.x, v.y, v.z))
            pts, nr = [m(p) for p in reversed(pts)], [m(p) for p in reversed(nr)]
        soup.add(name, pts, nr, mt, False)


def prism(soup, s, prof, x, mat, bevel=0.0, node="Body", x0=None, crease=35.0, mirror=False):
    """Side outline [(d, z)] pulled from x0 (default -x) to x, edges optionally rounded."""
    mid = (s["wheels"][0] + s["wheels"][1]) * 0.5
    bm = bmesh.new()
    a = [bm.verts.new((-x if x0 is None else x0, mid - d, z)) for d, z in prof]
    b = [bm.verts.new((x, mid - d, z)) for d, z in prof]
    bm.faces.new(a)
    bm.faces.new(b[::-1])
    for i in range(len(prof)):
        j = (i + 1) % len(prof)
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel:
        bm.normal_update()
        es = [e for e in bm.edges if e.calc_face_angle(0) > 0.6]
        bmesh.ops.bevel(bm, geom=es, offset=bevel, segments=1, affect="EDGES", profile=0.5)
        crease = 50.0
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    soup.add_bm(node, bm, mat, mirror, crease)
    bm.free()
