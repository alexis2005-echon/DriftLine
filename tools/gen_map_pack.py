"""Generates the DRIFTLINE map pack (six maps) into data/maps/driftline_map_pack/.

The six maps recreate map-reference/proposed-map.png: roads, routes and water come from tools/traced_routes.json
(made by tools/trace_reference.py from the red routes and blue water of that image); heights, buildings and trees are
generated to fit (the art has no elevation data). Maps: Mountain Pass, City (river crossing), Suburban, Closed Circuit,
Coastal, Dirt Rally.
Everything is deterministic (fixed seeds). Needs numpy, scipy, Pillow.

Run:  python tools/gen_map_pack.py
Layout: see the generated README.txt. All coordinates in the JSON are IMAGE PIXELS (x right, y down);
world metres = pixels * metres_per_pixel. Heightmap grid = 296 x 599 cells, one cell = 3 image px.
"""
import json
import math
import os
from heapq import heappop, heappush

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import shortest_path
from scipy.spatial import cKDTree

OUT = os.environ.get("MAP_PACK_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "maps", "driftline_map_pack")
GW, GH = 296, 599            # heightmap grid
CELL_PX = 3                  # image pixels per grid cell
IW, IH = GW * CELL_PX, GH * CELL_PX   # 888 x 1797 image pixels
MPP = 1.0                    # metres per pixel of the map being built (MPP_BY_MAP; the JSON carries it per map)
ROAD_W = 14.0
SEA = 0.0                    # water level (m)


# --------------------------------------------------------------------------- splines / geometry
def cr(p0, p1, p2, p3, t):
    t = np.asarray(t, float)
    t2, t3 = t * t, t * t * t
    t, t2, t3 = t[..., None], t2[..., None], t3[..., None]
    return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)


def spline(points, closed, per=24):
    p = np.asarray(points, dtype=float)
    n = len(p)
    segs = n if closed else n - 1
    j = np.arange(segs)
    p1 = p[j % n]
    p2 = p[(j + 1) % n]
    p0 = p[(j - 1) % n] if closed else p[np.maximum(j - 1, 0)]
    p3 = p[(j + 2) % n] if closed else p[np.minimum(j + 2, n - 1)]
    t = np.arange(per) / per
    out = cr(p0[:, None, :], p1[:, None, :], p2[:, None, :], p3[:, None, :], t[None, :]).reshape(-1, 2)
    if not closed:
        out = np.vstack([out, p[-1]])
    return out


def resample(poly, ds, closed):
    pts = np.vstack([poly, poly[:1]]) if closed else poly
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    cum = np.concatenate([[0], np.cumsum(seg)])
    total = cum[-1]
    n = max(8, int(round(total / ds)))
    t = np.linspace(0, total, n, endpoint=not closed) if not closed else np.arange(n) * total / n
    x = np.interp(t, cum, pts[:, 0])
    y = np.interp(t, cum, pts[:, 1])
    return np.stack([x, y], axis=1), total


def route_stats(points, closed):
    s, total = resample(spline(points, closed), 2.0, closed)
    n = len(s)
    i = np.arange(n)
    if closed:
        d = np.roll(s, -1, axis=0) - np.roll(s, 1, axis=0)
        ia, ib = (i - 2) % n, (i + 2) % n
    else:
        d = np.gradient(s, axis=0)
        ia, ib = np.maximum(i - 2, 0), np.minimum(i + 2, n - 1)
    ang = np.arctan2(d[:, 1], d[:, 0])
    ds = total / (n if closed else n - 1)
    k = np.abs((ang[ib] - ang[ia] + math.pi) % (2 * math.pi) - math.pi) / (4 * ds)
    return total, (1.0 / k.max() if k.max() > 0 else 1e9)


def scale_to_length(points, closed, target, min_radius=21.0):
    p = np.asarray(points, dtype=float)
    c = p.mean(axis=0)
    for it in range(60):
        for _ in range(3):
            total, _r = route_stats(p, closed)
            p = c + (p - c) * (target / total)
        total, radius = route_stats(p, closed)
        if radius >= min_radius:
            break
        q = p.copy()   # Laplacian relax: round the tight corners, keep the ends of sprints fixed
        for i in range(len(p)):
            if not closed and i in (0, len(p) - 1):
                continue
            q[i] = 0.5 * p[i] + 0.25 * (p[(i - 1) % len(p)] + p[(i + 1) % len(p)])
        p = q
    return p


def round_corners(points, radius, step_deg=15, max_gap=16.0):
    """Fillet the corners of a polyline (street grid routes) so the spline has no sharp turns."""
    p = [np.asarray(q, dtype=float) for q in points]
    out = [p[0]]
    for i in range(1, len(p) - 1):
        a, b, c = p[i - 1], p[i], p[i + 1]
        u, v = a - b, c - b
        lu, lv = np.linalg.norm(u), np.linalg.norm(v)
        u, v = u / lu, v / lv
        cosang = float(np.clip(np.dot(u, v), -1, 1))
        theta = math.acos(cosang)
        if theta > math.pi - 0.05:
            out.append(b)
            continue
        t = radius / math.tan(theta / 2)
        t = min(t, lu * 0.45, lv * 0.45)
        r = t * math.tan(theta / 2)
        p1, p2 = b + u * t, b + v * t
        bis = (u + v)
        bis /= np.linalg.norm(bis)
        center = b + bis * (r / math.sin(theta / 2))
        a1 = math.atan2(*(p1 - center)[::-1])
        a2 = math.atan2(*(p2 - center)[::-1])
        da = (a2 - a1 + math.pi) % (2 * math.pi) - math.pi
        steps = max(2, int(abs(da) / math.radians(step_deg)) + 1)
        for s in range(steps + 1):
            ang = a1 + da * s / steps
            out.append(center + r * np.array([math.cos(ang), math.sin(ang)]))
    out.append(p[-1])
    dense = [out[0]]
    for a, b in zip(out[:-1], out[1:]):
        gap = np.linalg.norm(b - a)
        k = int(gap // max_gap)
        for s_ in range(1, k + 1):
            dense.append(a + (b - a) * (s_ / (k + 1)))
        dense.append(b)
    return np.array(dense)


def round_loop(nodes_xy, radius):
    """Closed ring of street nodes -> control points with every corner filleted (start at an edge midpoint)."""
    n = [np.asarray(q, dtype=float) for q in nodes_xy]
    mid = (n[0] + n[1]) / 2
    poly = [mid] + n[1:] + [n[0], mid]
    return round_corners(poly, radius)[:-1]


def raster_polylines(polys, width_px, shape):
    img = Image.new("L", (shape[1], shape[0]), 0)
    d = ImageDraw.Draw(img)
    for poly in polys:
        d.line([(float(x), float(y)) for x, y in poly], fill=255, width=max(1, int(width_px)))
    return np.array(img) > 0


# --------------------------------------------------------------------------- terrain helpers
def noise(rng, shape, sigma, amp):
    n = rng.standard_normal(shape)
    n = ndimage.gaussian_filter(n, sigma, mode="reflect")
    n /= max(np.abs(n).max(), 1e-6)
    return n * amp


def grid_coords():
    gx = (np.arange(GW) + 0.5) * CELL_PX * MPP
    gy = (np.arange(GH) + 0.5) * CELL_PX * MPP
    return np.meshgrid(gx, gy)          # X (GH,GW), Y (GH,GW) in metres


def dist_to_polys(polys_m):
    """Distance (m) from each grid cell centre to the nearest polyline."""
    mask = raster_polylines([p / (MPP * CELL_PX) for p in polys_m], 1, (GH, GW))
    return ndimage.distance_transform_edt(~mask) * CELL_PX * MPP


def smoothstep(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


# --------------------------------------------------------------------------- traced reference
# tools/trace_reference.py cuts the red routes and the blue water out of map-reference/proposed-map.png.
# Everything below builds the six maps FROM that trace, so the road layout is the reference's layout.
TRACE = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "traced_routes.json")))

# metres per image pixel per map: sets the map's real size (plan section 9b: about 3.9 / 7.4 / 6.9 / 2.5 / 3.2 / 4.4 km of road)
MPP_BY_MAP = {"mountain_pass": 0.85, "city": 0.92, "suburban": 0.9, "closed_circuit": 0.55, "coastal": 0.69, "dirt_rally": 0.84}
MIN_RADIUS = 20.0     # corner radius (m) every traced road chain is first eased to (the plain, smooth layout)
CORNER_FLOOR = 13.0   # tightest corner (m) left after sharpening; the car and the AI both need this
SHARPEN = 0.7         # corner sharpening: how far every bend is pushed past its smoothed shape (0 = traced layout), so corners need a drift
SHARPEN_BY_MAP = {"dirt_rally": 0.3, "coastal": 0.35}   # maps whose routes would leave the MAP-02 lap windows at the full amount
ROUTE_DS = 4.0        # spacing (m) of the control points of roads and routes
SHARPEN_SIGMA = 4.5   # samples (8 m apart) of the smoothing that defines "straight": bends tighter than ~25 m scale are exaggerated


def polylen(p):
    p = np.asarray(p, float)
    return float(np.linalg.norm(np.diff(p, axis=0), axis=1).sum()) if len(p) > 1 else 0.0


class Net:
    """The road graph of one map, in metres. Nodes are junctions and dead ends; edges are the road chains.
    Each edge has two shapes: "pts" is the road as built (roads AND routes are made from it, so they agree), "sel" is
    the eased chain that route selection and event matching measure, so the same edges are picked every time."""

    def __init__(self, name, mpp):
        t = TRACE[name]
        self.mpp = mpp
        self.nodes = [np.array(p, float) * mpp for p in t["nodes"]]
        self.edges = []
        for c in t["chains"]:
            pts = np.array(c["pts"], float) * mpp
            if len(pts) < 2:
                continue
            pts[0], pts[-1] = self.nodes[c["a"]], self.nodes[c["b"]]
            if polylen(pts) > 60.0:
                # ease the chain's own hairpins once, here, so the drawn road and every route on it agree
                pts = relax_to_radius(pts, c["a"] == c["b"], MIN_RADIUS * 0.9, 8.0)
                pts = relax_to_radius(sharpen_corners(pts, c["a"] == c["b"], SHARPEN_BY_MAP.get(name, SHARPEN)), c["a"] == c["b"], CORNER_FLOOR, 8.0)
            self.add_edge(c["a"], c["b"], pts)
        self.loops = [np.array(l, float) * mpp for l in t["loops"]]
        self.link()

    def add_edge(self, a, b, sel, shaped=None):
        self.edges.append(dict(a=a, b=b, sel=sel, pts=shaped if shaped is not None else shape_edge(sel), len=polylen(sel)))

    def link(self):
        self.adj = {i: [] for i in range(len(self.nodes))}
        for k, e in enumerate(self.edges):
            self.adj[e["a"]].append((k, e["b"]))
            if e["b"] != e["a"]:
                self.adj[e["b"]].append((k, e["a"]))

    def total_m(self):
        return sum(e["len"] for e in self.edges) + sum(polylen(np.vstack([l, l[:1]])) for l in self.loops)

    def edge_poly(self, k, frm, key="pts"):
        e = self.edges[k]
        return e[key] if e["a"] == frm else e[key][::-1]

    def dijkstra(self, src):
        dist = {src: 0.0}
        prev = {}
        pq = [(0.0, src)]
        while pq:
            d, u = heappop(pq)
            if d > dist.get(u, 1e18):
                continue
            for k, v in self.adj[u]:
                nd = d + self.edges[k]["len"]
                if nd < dist.get(v, 1e18):
                    dist[v] = nd
                    prev[v] = (u, k)
                    heappush(pq, (nd, v))
        return dist, prev

    def path(self, src, dst):
        dist, prev = self.dijkstra(src)
        if dst not in dist:
            return None
        seq = []
        cur = dst
        while cur != src:
            u, k = prev[cur]
            seq.append((k, u))
            cur = u
        seq.reverse()
        return seq

    def join(self, src, seq):
        """seq = [(edge, from_node)] -> one selection polyline, plus the node list."""
        pts = []
        nodes = [src]
        for k, frm in seq:
            seg = self.edge_poly(k, frm, "sel")
            pts.extend(seg if not pts else seg[1:])
            e = self.edges[k]
            nodes.append(e["b"] if e["a"] == frm else e["a"])
        return np.array(pts), nodes

    def cycles(self, lo, hi, cap=250000):
        """Simple cycles (by node) whose length is in [lo, hi] metres. Returns [(length, [(edge, from_node)])]."""
        found = {}
        budget = [cap]
        for s in range(len(self.nodes)):
            dist, _ = self.dijkstra(s)

            def dfs(u, seq, visited, used, total):
                if budget[0] <= 0:
                    return
                budget[0] -= 1
                for k, v in self.adj[u]:
                    if k in used:
                        continue
                    nt = total + self.edges[k]["len"]
                    if nt > hi:
                        continue
                    if v == s:
                        if nt >= lo and len(used) + 1 >= 2:
                            key = frozenset(used | {k})
                            if key not in found:
                                found[key] = (nt, seq + [(k, u)])
                        continue
                    if v < s or v in visited or nt + dist.get(v, 1e18) > hi:
                        continue
                    dfs(v, seq + [(k, u)], visited | {v}, used | {k}, nt)

            dfs(s, [], {s}, frozenset(), 0.0)
            budget[0] = cap
        return [(L, seq) for L, seq in found.values()]


def sharpen_corners(pts, closed, amount=SHARPEN, sigma=SHARPEN_SIGMA, spacing=8.0):
    """Unsharp mask on a road chain: p + amount * (p - smooth(p)). Straights stay straight, bends get tighter, so the
    auto-brake speed in a corner drops below what plain steering holds and the player has to drift. The chain ends stay put."""
    p, _ = resample(np.asarray(pts, float), spacing, closed)
    mode = "wrap" if closed else "nearest"
    sm = np.stack([ndimage.gaussian_filter1d(p[:, 0], sigma, mode=mode), ndimage.gaussian_filter1d(p[:, 1], sigma, mode=mode)], axis=1)
    q = p + amount * (p - sm)
    if not closed:
        q[0], q[-1] = p[0], p[-1]
        w = np.minimum(1.0, np.minimum(np.arange(len(p)), np.arange(len(p))[::-1]) / (2.0 * sigma))[:, None]   # fade out at the ends
        q = p + w * (q - p)
    return resample(q, spacing, closed)[0]


def relax_to_radius(pts, closed, min_radius, spacing=10.0, iters=3000):
    """Resample a traced polyline and ease only its too-tight corners until the spline's tightest radius is >= min_radius."""
    p, _ = resample(np.asarray(pts, float), spacing, closed)
    n = len(p)
    # junction nodes sit on the centre of the traced blob, which leaves tiny kinks: smooth them out first
    mode = "wrap" if closed else "nearest"
    q = np.stack([ndimage.gaussian_filter1d(p[:, 0], 1.6, mode=mode), ndimage.gaussian_filter1d(p[:, 1], 1.6, mode=mode)], axis=1)
    if not closed:
        q[0], q[-1] = p[0], p[-1]
    p = q
    for _ in range(iters):
        total, radius = route_stats(p, closed)
        if radius >= min_radius:
            break
        a, c = np.roll(p, 1, axis=0), np.roll(p, -1, axis=0)
        u, v = p - a, c - p
        cross = np.abs(u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0])
        ang = np.arctan2(cross, (u * v).sum(axis=1))
        local_r = spacing / np.maximum(ang, 1e-6)
        m = local_r < min_radius * 1.6
        if not closed:
            m[0] = m[-1] = False
        # grow the eased zone by one point each side so the fix blends in
        m = m | np.roll(m, 1) | np.roll(m, -1)
        if not closed:
            m[0] = m[-1] = False
        q = p.copy()
        q[m] = 0.4 * p[m] + 0.3 * (a[m] + c[m])
        p, _ = resample(q, spacing, closed)   # keep the control points evenly spaced so the spline cannot overshoot
    return p


def pick_cycle(net, target_m, lo_frac=0.7, hi_frac=1.3, avoid=(), prefer_water=None):
    cands = net.cycles(target_m * lo_frac, target_m * hi_frac)
    best, best_score = None, 1e18
    for L, seq in cands:
        pts, nodes = net.join(seq[0][1], seq)
        if any(set(n for _, n in seq) & set(a) for a in avoid):
            continue
        # curvature penalty: prefer calm loops (fewer hairpins) on top of matching the target length
        p, _ = resample(pts, 12.0, True)
        d = np.roll(p, -1, axis=0) - p
        ang = np.arctan2(d[:, 1], d[:, 0])
        turn = np.abs((np.roll(ang, -1) - ang + math.pi) % (2 * math.pi) - math.pi)
        sharp = float((turn > math.radians(40)).sum())
        score = abs(L - target_m) / target_m + 0.04 * sharp
        if score < best_score:
            best, best_score = (pts, nodes, seq), score
    return best


def sample(field, x, y):
    cell = CELL_PX * MPP
    c = int(np.clip(x / cell, 0, GW - 1))
    r = int(np.clip(y / cell, 0, GH - 1))
    return float(field[r, c])


def traced_water(name):
    w = np.zeros((GH, GW), bool)
    for y, s, e in TRACE[name]["water_rle"]:
        w[y, s:e] = True
    lab, n = ndimage.label(w)
    if n:
        sizes = ndimage.sum(w, lab, range(1, n + 1))
        for i, s in enumerate(sizes, 1):
            if s < 120:      # legend boxes, specks
                w[lab == i] = False
    return ndimage.binary_closing(w, iterations=2)


def bridge_centres(net, water):
    """Centre of every stretch of road that runs over water (the river arch stands on one)."""
    cell = CELL_PX * MPP
    out = []
    for e in net.edges:
        run = []
        for q in list(resample(e["pts"], 4.0, False)[0]) + [None]:
            if q is not None and water[int(np.clip(q[1] / cell, 0, GH - 1)), int(np.clip(q[0] / cell, 0, GW - 1))]:
                run.append(q)
            elif run:
                out.append(np.mean(run, axis=0))
                run = []
    return out


def keep_roads_dry(water, roads, margin_m=11.0):
    """Roads never sit under water: cut a causeway through the mask along every road (this is how bridges read)."""
    d = dist_to_polys(roads)
    return water & (d > margin_m), d


def shape_edge(sel):
    """The final shape of one road chain (ends stay on their nodes). This is the only smoothing a route gets."""
    p = relax_to_radius(sel, False, CORNER_FLOOR, iters=1200)
    return resample(p, ROUTE_DS, False)[0]


def cumlen(p):
    return np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])


def at_s(p, cum, s):
    s = np.clip(s, 0.0, cum[-1])
    return np.stack([np.interp(s, cum, p[:, 0]), np.interp(s, cum, p[:, 1])], axis=-1)


def poly_radius(p):
    """Tightest radius of an open polyline, measured like route_stats (2 m samples, 8 m window)."""
    q, total = resample(p, 2.0, False)
    if len(q) < 8:
        return 1e9
    d = np.gradient(q, axis=0)
    ang = np.arctan2(d[:, 1], d[:, 0])
    k = np.abs((ang[4:] - ang[:-4] + math.pi) % (2 * math.pi) - math.pi) / (4 * total / (len(q) - 1))
    return 1.0 / k.max() if len(k) and k.max() > 0 else 1e9


def turn_curve(line, cum, a, b):
    """Cubic Bezier from arc position a to b of `line`, tangent to the road at both ends (a circular arc for a plain corner)."""
    p1, p2 = at_s(line, cum, a), at_s(line, cum, b)
    t1 = p1 - at_s(line, cum, a - 4.0)
    t2 = at_s(line, cum, b + 4.0) - p2
    t1 /= max(np.linalg.norm(t1), 1e-9)
    t2 /= max(np.linalg.norm(t2), 1e-9)
    chord = float(np.linalg.norm(p2 - p1))
    phi = math.acos(float(np.clip(np.dot(t1, t2), -1.0, 1.0)))
    h = chord * ((4.0 / 3.0) * math.tan(phi / 4.0) / (2.0 * math.sin(phi / 2.0)) if phi > 0.02 else 1.0 / 3.0)
    u = np.linspace(0.0, 1.0, max(8, int(chord)))[:, None]
    return (1 - u) ** 3 * p1 + 3 * (1 - u) ** 2 * u * (p1 + t1 * h) + 3 * (1 - u) * u ** 2 * (p2 - t2 * h) + u ** 3 * p2


def fillet(line, joints, margin=0.3):
    """Rounds `line` at the arc positions `joints` with turns of at least CORNER_FLOOR radius. A turn starts 10 m
    either side of its junction and grows until it is wide enough; turns that overlap become one. Returns
    (polyline, [(joint indices, curve)])."""
    cum = cumlen(line)
    reach = [10.0] * len(joints)
    while True:
        wins = []
        for i, sj in enumerate(joints):
            a, b = max(sj - reach[i], 4.0), min(sj + reach[i], cum[-1] - 4.0)
            if wins and a <= wins[-1][1] + 2.0:
                wins[-1][1] = max(wins[-1][1], b)
                wins[-1][2].append(i)
            else:
                wins.append([a, b, [i]])
        out, curves, cursor, bad = [], [], 0.0, []
        for a, b, members in wins:
            as_built = line[(cum >= a) & (cum <= b)]
            around = line[(cum >= a - 8.0) & (cum <= b + 8.0)]
            if len(as_built) > 1 and poly_radius(around) >= CORNER_FLOOR + margin:   # the road already turns widely enough here
                curve = as_built
            else:
                curve = turn_curve(line, cum, a, b)
            keep = line[(cum >= cursor) & (cum < a)]
            out += [keep, curve]
            curves.append((members, curve))
            cursor = b + 1e-6
            near = np.vstack([line[(cum >= a - 8.0) & (cum < a)], curve, line[(cum > b) & (cum <= b + 8.0)]])
            if poly_radius(near) < CORNER_FLOOR + margin:
                bad += [m for m in members if reach[m] < 70.0]
        if not bad:
            break
        for m in bad:
            reach[m] += 2.0
    out.append(line[cum >= cursor])
    return np.vstack(out), curves


def build_route(net, seq, closed, from_m=0.0, to_m=None, start_ref=None, margin=0.3):
    """seq = [(edge, from_node)]. A sprint starts from_m along its first edge and ends to_m along its last one.
    A circuit starts at the point nearest start_ref. Returns (control points, turns {key: polyline}, per-node reach)."""
    pieces = [resample(net.edge_poly(k, frm), 1.0, False)[0] for k, frm in seq]
    n = len(seq)
    if closed:   # cut the longest edge in two so no junction sits on the seam
        r = max(range(n), key=lambda i: polylen(pieces[i]))
        half = len(pieces[r]) // 2
        order = [(r + i) % n for i in range(n)]
        parts = [pieces[r][half:]] + [pieces[i] for i in order[1:]] + [pieces[r][:half + 1]]
        joints_at = [(order[i % n], order[i - 1]) for i in range(1, n + 1)]   # (edge index entered, edge index left)
    else:
        parts = list(pieces)
        if from_m > 0.0:
            parts[0] = parts[0][cumlen(parts[0]) >= from_m]
        if to_m is not None:
            parts[-1] = parts[-1][cumlen(pieces[-1])[-len(parts[-1]):] <= to_m]
        joints_at = [(i, i - 1) for i in range(1, n)]
    line = parts[0]
    joints = []
    for part in parts[1:]:
        joints.append(cumlen(line)[-1])
        line = np.vstack([line, part[1:]])
    line, curves = fillet(line, joints, margin) if joints else (line, [])
    if closed:
        pts = resample(line[:-1], ROUTE_DS, True)[0]
        if start_ref is not None:
            i0 = int(np.argmin(np.linalg.norm(pts - start_ref, axis=1)))
            pts = np.roll(pts, -i0, axis=0)
    else:
        pts = resample(line, ROUTE_DS, False)[0]
    turns, reach = {}, {}
    for members, curve in curves:
        nodes = [seq[joints_at[m][0]][1] for m in members]
        key = tuple(sorted((seq[joints_at[m][1]][0], seq[joints_at[m][0]][0]) if seq[joints_at[m][1]][0] <= seq[joints_at[m][0]][0]
                           else (seq[joints_at[m][0]][0], seq[joints_at[m][1]][0]) for m in members))
        turns[(key, tuple(sorted(nodes)))] = resample(curve, 3.0, False)[0]
        for nd in nodes:
            far = max(float(np.linalg.norm(curve[0] - net.nodes[nd])), float(np.linalg.norm(curve[-1] - net.nodes[nd])))
            reach[nd] = max(reach.get(nd, 0.0), far + 1.0)
    return pts, turns, reach


def blend_ends(seg, pa, pb, span=40.0):
    """Moves a polyline's ends onto pa / pb, fading the correction out over `span` metres."""
    cum = cumlen(seg)
    w0 = smoothstep(1.0 - cum / max(min(span, cum[-1]), 1e-6))[:, None]
    w1 = smoothstep(1.0 - (cum[-1] - cum) / max(min(span, cum[-1]), 1e-6))[:, None]
    return seg + w0 * (pa - seg[0]) + w1 * (pb - seg[-1])


def adopt_route_shapes(net, routes):
    """Gives the edges of the existing routes the shape those routes have always driven (the eased route line), and
    moves their junctions onto it, so the road lies where the route did and lengths and lap times stay. Edges on no
    route keep their own shape, bent onto any junction that moved. The first route over an edge decides its shape."""
    moved, taken = {}, set()
    for r in sorted(routes, key=lambda q: q["closed"]):   # sprints first: they turn off where a loop goes straight on
        seq, closed = r["seq"], r["closed"]
        pts, _nodes = net.join(seq[0][1], seq)
        old = relax_to_radius(pts, closed, CORNER_FLOOR)
        line = resample(spline(old, closed), 1.0, closed)[0]
        if closed:
            line = np.roll(line, -int(np.argmin(np.linalg.norm(line - net.nodes[seq[0][1]], axis=1))), axis=0)
            line = np.vstack([line, line[:1]])
        cum = cumlen(line)
        lens = np.concatenate([[0.0], np.cumsum([net.edges[k]["len"] for k, _ in seq])])
        cuts, names = [0], [seq[0][1]]
        for i, (k, frm) in enumerate(seq):
            e = net.edges[k]
            node = e["b"] if e["a"] == frm else e["a"]
            names.append(node)
            if i == len(seq) - 1:
                cuts.append(len(line) - 1)
                break
            want = lens[i + 1] * cum[-1] / lens[-1]
            near = np.where((np.abs(cum - want) < 150.0) & (np.arange(len(line)) > cuts[-1]))[0]
            cuts.append(int(near[np.argmin(np.linalg.norm(line[near] - net.nodes[node], axis=1))]) if len(near) else cuts[-1] + 1)
        for node, c in zip(names, cuts):
            if node not in moved and np.linalg.norm(line[c] - net.nodes[node]) < 70.0:
                moved[node] = line[c].copy()
        for i, (k, frm) in enumerate(seq):
            if k in taken:
                continue
            seg = line[cuts[i]:cuts[i + 1] + 1]
            if len(seg) < 2:
                continue
            if net.edges[k]["a"] != frm:
                seg = seg[::-1]
            net.edges[k]["route_shape"] = seg
            taken.add(k)
    for nd, q in moved.items():
        net.nodes[nd] = q
    for e in net.edges:
        base = e.pop("route_shape", e["pts"])
        if len(base) < 2:
            base = e["pts"]
        shape = blend_ends(resample(base, 1.0, False)[0], net.nodes[e["a"]], net.nodes[e["b"]])
        e["pts"] = resample(shape, ROUTE_DS, False)[0]


def route_spec(rid, name, mode, seq, closed, laps=None, tiers=("F", "S"), start_ref=None):
    r = dict(id=rid, name=name, mode=mode, closed=closed, seq=seq, tiers=list(tiers), start_ref=start_ref)
    if laps:
        r["laps"] = laps
    return r


def finish_routes(net, junctions, routes, adopt=True):
    """Fills in points and edge list of each route (in place) and records the turns it drives."""
    refs = []
    for r in routes:
        ref = r.pop("start_ref")
        if ref is None and r["closed"]:
            ref = net.join(r["seq"][0][1], r["seq"])[0][0]
        refs.append(ref)
    if adopt:
        adopt_route_shapes(net, routes)
    for r, ref in zip(routes, refs):
        seq = r.pop("seq")
        r["points"], turns, reach = build_route(net, seq, r["closed"], start_ref=ref)
        junctions.add(turns, reach)
        r["edges"] = [[k, 1 if net.edges[k]["a"] == frm else -1] for k, frm in seq]


class Junctions:
    """Paved areas: every turn any event on the map drives, as road-width ribbons."""

    def __init__(self):
        self.turns = {}
        self.reach = {}

    def add(self, turns, reach):
        for k, v in turns.items():
            self.turns.setdefault(k, v)
        for nd, r in reach.items():
            self.reach[nd] = max(self.reach.get(nd, 0.0), r)

    def lines(self):
        return [self.turns[k] for k in sorted(self.turns)]


# --------------------------------------------------------------------------- events of the plan file
PLAN = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "map_plan.json"), encoding="utf-8"))["maps"]


def match_event(net, pts, closed):
    """Snaps a drawn event line to graph edges (Viterbi over edges). Returns (seq, from_m, to_m) or (None, why, None)."""
    q = resample(np.asarray(pts, float), 3.0, closed)[0]
    E = len(net.edges)
    dist = np.stack([cKDTree(resample(e["sel"], 1.0, False)[0]).query(q)[0] for e in net.edges], axis=1)
    ends = [{e["a"], e["b"]} for e in net.edges]
    trans = np.array([[0.0 if i == j else (1.0 if ends[i] & ends[j] else 200.0) for j in range(E)] for i in range(E)])
    emit = np.minimum(dist, 40.0) ** 2 / 20.0
    cost = emit[0].copy()
    back = np.zeros((len(q), E), int)
    for i in range(1, len(q)):
        step = cost[:, None] + trans
        back[i] = np.argmin(step, axis=0)
        cost = step[back[i], np.arange(E)] + emit[i]
    state = [int(np.argmin(cost))]
    for i in range(len(q) - 1, 0, -1):
        state.append(int(back[i][state[-1]]))
    state.reverse()
    worst = max(dist[i, state[i]] for i in range(len(q)))
    if worst > 8.0:
        return None, "leaves the road by %.0f m" % worst, None
    runs = []
    for i, k in enumerate(state):
        if not runs or runs[-1][0] != k:
            runs.append([k, i, i])
        runs[-1][2] = i
    if closed and len(runs) > 1 and runs[0][0] == runs[-1][0]:
        runs[0][1] = runs.pop()[1]
    n = len(runs)
    seq = []
    for j, (k, i0, i1) in enumerate(runs):
        e = net.edges[k]
        nxt = runs[(j + 1) % n] if closed or j < n - 1 else None
        prv = runs[j - 1] if closed or j > 0 else None
        if nxt is not None:
            shared = [nd for nd in ends[k] if nd in ends[nxt[0]]]
            if not shared:
                return None, "edges %d and %d do not meet" % (k, nxt[0]), None
            out_node = min(shared, key=lambda nd: float(np.linalg.norm(net.nodes[nd] - q[i1])))
            frm = e["a"] if out_node == e["b"] else e["b"]
        elif prv is not None:
            shared = [nd for nd in ends[k] if nd in ends[prv[0]]]
            frm = min(shared, key=lambda nd: float(np.linalg.norm(net.nodes[nd] - q[i0])))
        else:   # one edge only: travel towards the end the line finishes nearer to
            frm = e["a"] if np.linalg.norm(net.nodes[e["b"]] - q[i1]) < np.linalg.norm(net.nodes[e["a"]] - q[i1]) else e["b"]
        seq.append((k, frm))
    seq = drop_spurs(net, seq, closed)
    from_m, to_m = 0.0, None
    if not closed:
        first = net.edge_poly(*seq[0])
        last = net.edge_poly(*seq[-1])
        from_m = float(cumlen(first)[int(np.argmin(np.linalg.norm(first - q[0], axis=1)))])
        to_m = float(cumlen(last)[int(np.argmin(np.linalg.norm(last - q[-1], axis=1)))])
    return seq, from_m, to_m


def drop_spurs(net, seq, closed):
    """A side road the matched line only brushes shows up as an edge the path does not need: it starts and ends where
    its neighbours already meet. Such edges are taken out."""
    def to(step):
        k, frm = step
        return net.edges[k]["b"] if net.edges[k]["a"] == frm else net.edges[k]["a"]

    seq = list(seq)
    i = 0
    while len(seq) > 2 and i < len(seq):
        if (closed or 0 < i < len(seq) - 1) and to(seq[i - 1]) == seq[(i + 1) % len(seq)][1]:
            del seq[i]
            i = 0
        else:
            i += 1
    return seq


def pave_events(name, net, junctions):
    """Adds the turns of the plan's events to the junction paving, so the road is the same once they are added."""
    for ev in PLAN[name]["new_events"]:
        pts = np.array(ev["points_px"], float) * MPP
        seq, from_m, to_m = match_event(net, pts, ev["closed"])
        if seq is None:
            print("  plan event %-18s not on the roads yet: %s" % (ev["id"], from_m))
            continue
        _pts, turns, reach = build_route(net, seq, ev["closed"], from_m, to_m, pts[0])
        junctions.add(turns, reach)


# --------------------------------------------------------------------------- new roads of the plan (MAP-05)
JOIN_M = 20.0        # a new road ending this close (along the road) to a junction joins that junction
NEW_GRADE = 0.07     # steepest new road profile before the game's vertical exaggeration (1.15 -> 8 %, margin for the grid)


def nearest_on(line, q):
    """(distance, arc position, point) of the closest point of a polyline to q."""
    a, b = line[:-1], line[1:]
    v = b - a
    t = np.clip(((q - a) * v).sum(axis=1) / np.maximum((v * v).sum(axis=1), 1e-9), 0.0, 1.0)
    p = a + v * t[:, None]
    d = np.linalg.norm(p - q, axis=1)
    i = int(np.argmin(d))
    return float(d[i]), float(cumlen(line)[i] + t[i] * np.linalg.norm(v[i])), p[i]


def split_edge(net, k, point, routes):
    """Cuts edge k at `point`: a new node there, the far half becomes a new edge, routes drive both halves."""
    e = net.edges[k]
    node = len(net.nodes)
    halves = {}
    for key in ("sel", "pts"):
        line = np.asarray(e[key], float)
        _d, s, _p = nearest_on(line, point)
        cum = cumlen(line)
        halves[key] = (np.vstack([line[cum < s - 0.5], point]), np.vstack([point, line[cum > s + 0.5]]))
    net.nodes.append(point)
    far = e["b"]
    e.update(b=node, sel=halves["sel"][0], pts=halves["pts"][0], len=polylen(halves["sel"][0]))
    new = len(net.edges)
    net.add_edge(node, far, halves["sel"][1], halves["pts"][1])
    net.edges[new]["new"] = e.get("new", False)
    for r in routes:
        out = []
        for edge, way in r["edges"]:
            out += ([[k, 1], [new, 1]] if way > 0 else [[new, -1], [k, -1]]) if edge == k else [[edge, way]]
        r["edges"] = out
    return node


def join_point(net, q, routes):
    """The node where a road ending near q meets the network (splitting an edge when it must)."""
    best = min(range(len(net.edges)), key=lambda k: nearest_on(np.asarray(net.edges[k]["pts"], float), q)[0])
    e = net.edges[best]
    line = np.asarray(e["pts"], float)
    _d, s, p = nearest_on(line, q)
    if s < JOIN_M:
        return e["a"]
    if s > cumlen(line)[-1] - JOIN_M:
        return e["b"]
    return split_edge(net, best, p, routes)


def add_new_roads(net, name, routes):
    """Adds the plan's new roads, each end joined to the nearest road. Returns the new edge indices."""
    for line in PLAN[name].get("new_roads", []):
        pts = np.array(line, float) * MPP
        a = join_point(net, pts[0], routes)
        b = join_point(net, pts[-1], routes)
        inner = pts[1:-1]
        inner = inner[(np.linalg.norm(inner - net.nodes[a], axis=1) > 6.0) & (np.linalg.norm(inner - net.nodes[b], axis=1) > 6.0)]
        sel = np.vstack([net.nodes[a], inner, net.nodes[b]])
        net.add_edge(a, b, sel)
        net.edges[-1]["new"] = True
        net.link()
    return [k for k, e in enumerate(net.edges) if e.get("new")]


def grade_new_roads(h, net, new_edges):
    """Cut and fill: the hills are generated, so they are shaped to give the new roads a gentle profile.
    Heights on the old roads stay; the new profile meets them where it joins."""
    cell = CELL_PX * MPP
    old = [net.edges[k]["pts"] for k in range(len(net.edges)) if k not in new_edges]
    old_tree = cKDTree(np.vstack([resample(p, 2.0, False)[0] for p in old]))
    index, pts, links = {}, [], []

    def point(p):
        key = (round(float(p[0]), 1), round(float(p[1]), 1))
        if key not in index:
            index[key] = len(pts)
            pts.append(p)
        return index[key]

    for k in new_edges:
        line = resample(net.edges[k]["pts"], 3.0, False)[0]
        line[0], line[-1] = net.nodes[net.edges[k]["a"]], net.nodes[net.edges[k]["b"]]
        ids = [point(p) for p in line]
        links += [(i, j, float(np.linalg.norm(pts[i] - pts[j]))) for i, j in zip(ids, ids[1:]) if i != j]
    pts = np.array(pts)
    n = len(pts)
    rows, cols, vals = zip(*links)
    dist = shortest_path(csr_matrix((vals, (rows, cols)), shape=(n, n)), directed=False)
    raw = ndimage.map_coordinates(h, [pts[:, 1] / cell - 0.5, pts[:, 0] / cell - 0.5], order=1, mode="nearest")
    reach = NEW_GRADE * dist
    z = 0.5 * ((raw[None, :] + reach).min(axis=1) + (raw[None, :] - reach).max(axis=1))
    anchors = np.where(old_tree.query(pts)[0] < 3.0)[0]
    if len(anchors):
        z = np.clip(z, (raw[anchors][None, :] - reach[:, anchors]).max(axis=1), (raw[anchors][None, :] + reach[:, anchors]).min(axis=1))
        z[anchors] = raw[anchors]
    X, Y = grid_coords()
    cells = np.stack([X.ravel(), Y.ravel()], axis=1)
    d_new, near = cKDTree(pts).query(cells, k=12)
    w = 1.0 / (d_new ** 2 + 25.0) ** 2
    target = ((z[near] * w).sum(axis=1) / w.sum(axis=1)).reshape(h.shape)
    d_new = d_new[:, 0].reshape(h.shape)
    d_old = old_tree.query(cells)[0].reshape(h.shape)
    blend = smoothstep((110.0 - d_new) / 92.0)
    blend *= np.maximum(smoothstep((d_old - 8.0) / 24.0), smoothstep((24.0 - d_new) / 8.0))
    return h * (1.0 - blend) + target * blend


def roadside_houses(water, net, new_edges, rng):
    """A few houses beside the new roads, at least 8 m from the edge of any road."""
    d = dist_to_polys([e["pts"] for e in net.edges])
    dw = ndimage.distance_transform_edt(~water) * CELL_PX * MPP
    w, hh = 10.0, 8.0
    half = 0.5 * math.hypot(w, hh)
    out = []
    for k in new_edges:
        line = resample(net.edges[k]["pts"], 4.0, False)[0]
        for i in range(12, len(line) - 12, 18):
            u = line[i + 1] - line[i - 1]
            u /= max(np.linalg.norm(u), 1e-6)
            c = line[i] + np.array([-u[1], u[0]]) * (1 if rng.random() < 0.5 else -1) * 24.0
            if sample(d, c[0], c[1]) < ROAD_W / 2 + 8.0 + half + 2.0 or sample(dw, c[0], c[1]) < 12.0 or rng.random() < 0.35:
                continue
            out.append([round(float(c[0] - w / 2), 1), round(float(c[1] - hh / 2), 1), w, hh, 1])
    return out


# --------------------------------------------------------------------------- new events of the plan (MAP-06)
END_CLEAR_M = 30.0     # a sprint starts and finishes this far from any junction
DEAD_END_M = 18.0      # and this far from a dead end, so the grid stands on the road
STRAIGHT_M = 60.0      # a circuit's start line stands on a straight this long
STRAIGHT_DEV_M = 1.5


def sprint_route(net, seq, from_m, to_m, ref, margin=0.3):
    """The sprint with both ends moved inwards until they are clear of every junction. None when nothing is left."""
    degree = {n: len(net.adj[n]) for n in net.adj}
    junction = np.array([net.nodes[n] for n in degree if degree[n] >= 3])
    dead = np.array([net.nodes[n] for n in degree if degree[n] == 1]).reshape(-1, 2)
    pts, turns, reach = build_route(net, seq, False, from_m, to_m, ref, margin)
    s = cumlen(pts)

    def clear(p):
        return (np.linalg.norm(junction - p, axis=1).min() >= END_CLEAR_M + 0.5
                and (not len(dead) or np.linalg.norm(dead - p, axis=1).min() >= DEAD_END_M))

    ok = [i for i in range(len(pts)) if clear(pts[i])]
    if not ok:
        return None
    first, last = ok[0], ok[-1]
    pts = pts[first:last + 1]
    # edges the trimmed line no longer drives are side roads again
    def driven(k):
        line = resample(net.edges[k]["pts"], 2.0, False)[0]
        return int((cKDTree(pts).query(line)[0] < 4.0).sum()) * 2.0 > min(12.0, 0.5 * polylen(line))
    seq = [(k, frm) for i, (k, frm) in enumerate(seq) if (0 < i < len(seq) - 1) or driven(k)]
    return pts, seq, turns, reach, float(s[last] - s[first])


def straight_start(pts):
    """Rotates a closed loop so the start line stands on a straight, the nearest one to the drawn start. None if none."""
    n = len(pts)
    step = polylen(np.vstack([pts, pts[:1]])) / n
    span = int(math.ceil(STRAIGHT_M / step))
    best = None
    for i in range(n):
        seg = pts[(i + np.arange(span + 1)) % n]
        chord = seg[-1] - seg[0]
        length = float(np.linalg.norm(chord))
        if length < STRAIGHT_M * 0.97:
            continue
        dev = np.abs((seg - seg[0]) @ np.array([-chord[1], chord[0]]) / length).max()
        if dev > STRAIGHT_DEV_M:
            continue
        at = (i + int(round(span * 0.65))) % n   # the grid reaches about 30 m back from the line
        away = min(at, n - at)
        if best is None or away < best[0]:
            best = (away, at)
    return None if best is None else np.roll(pts, -best[1], axis=0)


def plan_events(name, net, junctions):
    """The plan's new events as routes. One that breaks a rule of MAP-06 is left out and reported."""
    out = []
    for ev in PLAN[name]["new_events"]:
        pts_in = np.array(ev["points_px"], float) * MPP
        closed = ev["closed"]
        seq, from_m, to_m = match_event(net, pts_in, closed)
        why = None
        if seq is None:
            why = from_m
        elif len({k for k, _ in seq}) != len(seq):
            why = "uses a road twice"
        else:
            for margin in (0.3, 1.0, 2.0):   # two junctions close together can need rounder turns
                why = None
                edges = seq
                if closed:
                    pts, turns, reach = build_route(net, seq, True, start_ref=pts_in[0], margin=margin)
                    pts = straight_start(pts)
                    if pts is None:
                        why = "no straight of %d m for the start line" % STRAIGHT_M
                        continue
                else:
                    built = sprint_route(net, seq, from_m, to_m, pts_in[0], margin)
                    if built is None:
                        why = "no start or finish %d m from a junction" % END_CLEAR_M
                        break
                    pts, edges, turns, reach, _len = built
                total, radius = route_stats(pts, closed)
                if radius >= CORNER_FLOOR - 0.05:
                    break
                why = "turns at %.1f m radius" % radius
            seq = edges if why is None else seq
        if why is not None:
            print("  event %-18s LEFT OUT: %s" % (ev["id"], why))
            continue
        junctions.add(turns, reach)
        r = dict(id=ev["id"], name=ev["name"], mode=ev["mode"], closed=closed, points=pts,
                 tiers=["F", "S"],
                 edges=[[k, 1 if net.edges[k]["a"] == frm else -1] for k, frm in seq])
        if closed:
            r["laps"] = 2 if total > 1600.0 else 3
        out.append(r)
    return out


def building_field(water, roads, rng, centre, kind):
    """Footprints from road distance: city = blocks that fill the land beside the roads (taller toward the centre);
    suburban = small houses on both sides of every road. Nothing overlaps a road or the water."""
    d = dist_to_polys(roads)
    dw = ndimage.distance_transform_edt(~water) * CELL_PX * MPP
    out = []
    if kind == "city":
        step = 27.0
        for y in np.arange(step, GH * CELL_PX * MPP - step, step):
            for x in np.arange(step, GW * CELL_PX * MPP - step, step):
                w, hh = rng.uniform(13, 21), rng.uniform(13, 21)
                half = 0.71 * max(w, hh)
                dd = sample(d, x, y)
                if dd < half + ROAD_W / 2 + 3 or dd > 85 or sample(dw, x, y) < half + 4 or rng.random() < 0.18:
                    continue
                x0, y0 = x + rng.uniform(-3, 3), y + rng.uniform(-3, 3)
                if sample(d, x0, y0) < half + ROAD_W / 2 + 2:
                    continue
                dist_c = math.hypot(x - centre[0], y - centre[1])
                floors = int(round(2 + 14 * math.exp(-dist_c / 330.0) + rng.uniform(0, 2)))
                out.append([round(x0 - w / 2, 1), round(y0 - hh / 2, 1), round(w, 1), round(hh, 1), floors])
    else:
        for road in roads:
            pts, total = resample(road, 34.0, False)
            for i in range(1, len(pts) - 1):
                u = pts[i + 1] - pts[i - 1]
                u /= max(np.linalg.norm(u), 1e-6)
                nrm = np.array([-u[1], u[0]])
                for side in (-1, 1):
                    if rng.random() < 0.25:
                        continue
                    c = pts[i] + nrm * side * 22.0
                    if sample(d, c[0], c[1]) < 17.0 or sample(dw, c[0], c[1]) < 12.0:
                        continue
                    ang_w = abs(u[0]) > abs(u[1])
                    w, hh = (10.0, 8.0) if ang_w else (8.0, 10.0)
                    out.append([round(c[0] - w / 2, 1), round(c[1] - hh / 2, 1), w, hh, 1])
    return out


# --------------------------------------------------------------------------- the six maps
def remove_dead_end_stubs(net, routes, junctions, min_len_m=25.0):
    """Contract dead-end stub edges (< min_len_m) into their junction and remap edges/routes cleanly."""
    removed = set()
    while True:
        deg = {}
        for k, e in enumerate(net.edges):
            if k in removed:
                continue
            deg[e["a"]] = deg.get(e["a"], 0) + 1
            deg[e["b"]] = deg.get(e["b"], 0) + 1
        found = []
        for k, e in enumerate(net.edges):
            if k in removed:
                continue
            if e["len"] < min_len_m and (deg.get(e["a"], 0) == 1 or deg.get(e["b"], 0) == 1):
                found.append(k)
        if not found:
            break
        removed.update(found)
    if not removed:
        return {k: k for k in range(len(net.edges))}
    # Map old edge indices -> new edge indices
    old_to_new_e = {}
    new_edges = []
    used_nodes = set()
    for k, e in enumerate(net.edges):
        if k in removed:
            continue
        old_to_new_e[k] = len(new_edges)
        new_edges.append(e)
        used_nodes.add(e["a"])
        used_nodes.add(e["b"])
    # Map old node indices -> new node indices
    old_to_new_n = {}
    new_nodes = []
    for ni, pos in enumerate(net.nodes):
        if ni in used_nodes:
            old_to_new_n[ni] = len(new_nodes)
            new_nodes.append(pos)
    for e in new_edges:
        e["a"] = old_to_new_n[e["a"]]
        e["b"] = old_to_new_n[e["b"]]
    # Update net
    net.nodes = new_nodes
    net.edges = new_edges
    net.link()
    for r in routes:
        r["edges"] = [[old_to_new_e[k], d] for k, d in r["edges"] if k in old_to_new_e]
    rebuild_routes(net, routes, junctions)
    return old_to_new_e


def rebuild_routes(net, routes, junctions):
    """Builds the routes again on changed edges: build_route rounds the junction turns (13 m) and keeps the start line.
    The paved turns are keyed by edge number, so they start again too; call pave_events() after this."""
    junctions.turns.clear()
    junctions.reach.clear()
    for r in routes:
        seq = [(k, net.edges[k]["a" if d == 1 else "b"]) for k, d in r["edges"]]
        old = r["points"]
        for margin in (0.3, 1.0, 2.0):   # two junctions close together can need rounder turns
            pts, turns, reach = build_route(net, seq, r["closed"], start_ref=old[0] if r["closed"] else None, margin=margin)
            if route_stats(pts, r["closed"])[1] >= CORNER_FLOOR + 0.05:
                break
        if not r["closed"]:   # a sprint starts and finishes where it did (a plan sprint stops short of its junctions)
            n = len(pts)
            i0 = int(np.argmin(np.linalg.norm(pts[:max(2, int(n * 0.4))] - old[0], axis=1)))
            j0 = int(n * 0.6)
            i1 = j0 + int(np.argmin(np.linalg.norm(pts[j0:] - old[-1], axis=1)))
            pts = pts[i0:i1 + 1]
        r["points"] = pts
        junctions.add(turns, reach)


# --------------------------------------------------------------------------- road clean-up, grading, lots and exits
JOIN_MIN_DEG = 52.0    # two roads leave a junction at this angle or more (the checker wants 50)
ROAD_GRADE = 0.08      # steepest road profile before the 1.15 vertical exaggeration (limit 10.4 % over 20 m)
BANK_SLOPE = 0.45      # steepest cut or fill bank beside a road (raw; 27 degrees in game, never a cliff)
ROAD_CORE = 13.0       # the ground is level with the road this far from its centre line
EDGE_M = ROAD_W / 2.0  # road edge


def yaw_of(f):
    """Facing vector (image x right, y down) -> degrees: 0 faces +y, positive turns clockwise seen from above."""
    return round(math.degrees(math.atan2(-f[0], f[1])), 1)


def join_vectors(net, node):
    out = []
    for k, e in enumerate(net.edges):
        for end in ("a", "b"):
            if e[end] != node:
                continue
            line = np.asarray(e["pts"], float)
            if end == "b":
                line = line[::-1]
            p = at_s(line, cumlen(line), 4.0)
            v = p - line[0]
            n = np.linalg.norm(v)
            if n > 1e-6:
                out.append((k, end, v / n))
    return out


def widen_joins(net, fixed=(), reach_m=45.0, frozen=None):
    """Bends the roads apart where two of them leave a junction at less than JOIN_MIN_DEG: the first metres of each road
    are turned about the node, fading out over reach_m. Edges in `fixed` stay (bridges). Returns the changed edges."""
    changed = set()
    for _ in range(12):
        worst = False
        for node in range(len(net.nodes)):
            vecs = join_vectors(net, node)
            for i in range(len(vecs)):
                for j in range(i + 1, len(vecs)):
                    u, v = vecs[i][2], vecs[j][2]
                    ang = math.degrees(math.acos(float(np.clip(np.dot(u, v), -1, 1))))
                    if ang >= JOIN_MIN_DEG - 0.5:
                        continue
                    side = 1.0 if u[0] * v[1] - u[1] * v[0] >= 0.0 else -1.0   # turn v further away from u
                    movers = [(k, end, sg) for (k, end, sg) in ((vecs[i][0], vecs[i][1], -side), (vecs[j][0], vecs[j][1], side)) if k not in fixed]
                    if not movers:
                        continue
                    step = math.radians(min(JOIN_MIN_DEG - ang, 24.0)) / len(movers)
                    for k, end, sg in movers:
                        if turn_end(net, node, k, end, sg * step, reach_m, frozen):
                            changed.add(k)
                            worst = True
                    vecs = join_vectors(net, node)
        if not worst:
            break
    return changed


def turn_end(net, node, k, end, angle, reach_m, frozen=None):
    e = net.edges[k]
    line = np.asarray(e["pts"], float)
    if end == "b":
        line = line[::-1]
    line = resample(line, 2.0, False)[0]
    cum = cumlen(line)
    reach = min(reach_m, cum[-1] * (0.5 if e["a"] != e["b"] else 0.25))
    w = smoothstep(1.0 - cum / max(reach, 1e-6))
    c = net.nodes[node]
    d = line - c
    ca, sa = np.cos(angle * w), np.sin(angle * w)
    out = c + np.stack([d[:, 0] * ca - d[:, 1] * sa, d[:, 0] * sa + d[:, 1] * ca], axis=1)
    if frozen is not None:
        moved = np.linalg.norm(out - line, axis=1) > 0.6
        if moved.any() and frozen(line[moved]).any():
            return False
    out = resample(out, ROUTE_DS, False)[0]
    out[0], out[-1] = line[0], line[-1]
    e["pts"] = out if end == "a" else out[::-1]
    return True


def clean_roads(net, routes, junctions, fixed=(), frozen=None):
    """Stub removal, then wider joins. Returns {old edge number: new edge number}; call pave_events() after this."""
    mapping = remove_dead_end_stubs(net, routes, junctions, 25.0)
    changed = widen_joins(net, fixed={mapping[k] for k in fixed if k in mapping}, frozen=frozen)
    if changed:
        rebuild_routes(net, routes, junctions)
        print("  joins widened on edges %s" % sorted(changed))
    return mapping


def node_degrees(net):
    return {n: len(net.adj[n]) for n in net.adj}


def make_exit(net, spec, sprint_ends, mpp):
    """One closed exit road: from a road end (or out of the side of a road), through the via points to the map border.
    spec: from (px), via [px], to (px on the border), end (True = continues a road end). Returns metres."""
    want = np.array(spec["from"], float) * mpp
    via = [np.array(q, float) * mpp for q in spec.get("via", [])]
    border = np.array(spec["to"], float) * mpp
    ahead = via[0] if via else border
    if spec.get("end"):
        deg = node_degrees(net)
        node = min((n for n in deg if deg[n] == 1), key=lambda n: float(np.linalg.norm(net.nodes[n] - want)))
        k, _far = net.adj[node][0]
        line = np.asarray(net.edges[k]["pts"], float)
        if net.edges[k]["a"] == node:
            line = line[::-1]
        p0 = net.nodes[node].copy()
        t = line[-1] - at_s(line, cumlen(line), cumlen(line)[-1] - 8.0)
        t /= np.linalg.norm(t)
    else:
        best = min(range(len(net.edges)), key=lambda k: nearest_on(np.asarray(net.edges[k]["pts"], float), want)[0])
        line = np.asarray(net.edges[best]["pts"], float)
        _d, s, p0 = nearest_on(line, want)
        cum = cumlen(line)
        t = at_s(line, cum, s + 6.0) - at_s(line, cum, s - 6.0)
        t /= np.linalg.norm(t)
        t = np.array([-t[1], t[0]])
        if np.dot(t, ahead - p0) < 0:
            t = -t
        if spec.get("dir"):   # at a corner or a fork the nearest road does not say which way is out
            t = np.array(spec["dir"], float) / np.linalg.norm(spec["dir"])
    lead = min(28.0, 0.5 * float(np.linalg.norm(ahead - p0)))
    ctrl = [p0, p0 + t * lead] + via + [border]
    curve = resample(spline(ctrl, False), 4.0, False)[0]
    cum = cumlen(curve)
    near_finish = bool(len(sprint_ends)) and float(np.linalg.norm(np.asarray(sprint_ends) - p0, axis=1).min()) < 45.0
    open_m = spec.get("open_m", 30.0 if (spec.get("end") and near_finish) else (6.0 if spec.get("end") else 13.0))
    if not spec.get("end"):   # about 13 m from the centre of every road at the mouth
        roads = cKDTree(np.vstack([resample(np.asarray(e["pts"], float), 1.0, False)[0] for e in net.edges]))
        while open_m < cum[-1] - 4.0 and roads.query(at_s(curve, cum, open_m))[0] < 12.05:
            open_m += 1.0
    open_m = min(open_m, cum[-1] - 4.0)
    at = at_s(curve, cum, open_m)
    f = at_s(curve, cum, open_m - 2.0) - at_s(curve, cum, open_m + 2.0)
    return dict(pts=curve, barrier=at, barrier_yaw=yaw_of(f / np.linalg.norm(f)), open_m=open_m, end=bool(spec.get("end")))


def rect_points(c, u, n, w, d, step=2.5, pad=0.0):
    a = np.arange(-w / 2 - pad, w / 2 + pad + 1e-6, step)
    b = np.arange(-d / 2 - pad, d / 2 + pad + 1e-6, step)
    A, B = np.meshgrid(a, b)
    return c + A.reshape(-1, 1) * u + B.reshape(-1, 1) * n


def place_lot(net, junctions, spec, exits, sprint_ends, water, lots, mpp):
    """Finds room for a parking lot off the side or the end of a road, as near spec["at"] as it fits."""
    want = np.array(spec["at"], float) * mpp
    lines = [np.asarray(e["pts"], float) for e in net.edges] + [np.asarray(t, float) for t in junctions.lines()]
    road_tree = cKDTree(np.vstack([resample(p, 1.0, False)[0] for p in lines]))
    exit_tree = cKDTree(np.vstack([resample(x["pts"], 1.0, False)[0] for x in exits])) if exits else None
    cell = CELL_PX * MPP
    dw = ndimage.distance_transform_edt(~water) * cell
    W, H = IW * mpp, IH * mpp
    deg = node_degrees(net)
    best = None
    for w, d in spec.get("sizes", [(40.0, 28.0), (36.0, 26.0), (35.0, 25.0)]):
        cands = []
        for k, e in enumerate(net.edges):
            line = resample(e["pts"], 3.0, False)[0]
            cum = cumlen(line)
            for i in range(len(line)):
                if np.linalg.norm(line[i] - want) > spec.get("radius_px", 60.0) * mpp + 40.0:
                    continue
                t = at_s(line, cum, cum[i] + 5.0) - at_s(line, cum, cum[i] - 5.0)
                t /= max(np.linalg.norm(t), 1e-9)
                n = np.array([-t[1], t[0]])
                for side in (-1.0, 1.0):
                    for gap in (7.0, 7.6, 8.4):
                        cands.append((line[i] + side * n * (gap + d / 2), t, side * n, line[i] + side * n * gap))
            for node, pos, away in ((e["a"], line[0], line[0] - line[min(3, len(line) - 1)]), (e["b"], line[-1], line[-1] - line[max(-4, -len(line))])):
                if deg.get(node) == 1:
                    t = away / max(np.linalg.norm(away), 1e-9)
                    n = np.array([-t[1], t[0]])
                    for off in (0.0, -8.0, 8.0):
                        cands.append((pos + t * (d / 2 + 1.0) + n * off, n, t, pos + t * 1.0))
        for c, u, n, ent in cands:
            score = float(np.linalg.norm(c - want))
            if best is not None and score >= best[0]:
                continue
            if score > spec.get("radius_px", 60.0) * mpp + 30.0:
                continue
            q = rect_points(c, u, n, w, d)
            if q[:, 0].min() < 6 or q[:, 1].min() < 6 or q[:, 0].max() > W - 6 or q[:, 1].max() > H - 6:
                continue
            if road_tree.query(q)[0].min() < 6.8:
                continue
            if exit_tree is not None and exit_tree.query(q)[0].min() < EDGE_M + 3.0:
                continue
            if len(sprint_ends) and cKDTree(q).query(np.asarray(sprint_ends))[0].min() < 24.0:
                continue
            if water.any() and min(dw[int(np.clip(y / cell, 0, GH - 1)), int(np.clip(x / cell, 0, GW - 1))] for x, y in q) < 8.0:
                continue
            if any(cKDTree(q).query(rect_points(o["c"], o["u"], o["n"], o["w"], o["d"]))[0].min() < 8.0 for o in lots):
                continue
            best = (score, c, u, n, ent, w, d)
        if best is not None:
            break
    if best is None:
        print("  NO ROOM for the parking lot at %s" % (spec["at"],))
        return None
    _s, c, u, n, ent, w, d = best
    bays = int(w // 2.8) + 2 * int(max(d - 11.0, 0.0) // 2.8)
    corners = [c - u * w / 2 - n * d / 2, c + u * w / 2 - n * d / 2, c + u * w / 2 + n * d / 2, c - u * w / 2 + n * d / 2]
    return dict(c=c, u=u, n=n, w=w, d=d, corners=corners, entrance=ent, yaw=yaw_of(n), bays=bays, style=spec.get("style", "asphalt"))


def grade_roads(h, roads, exits, lots, grade=ROAD_GRADE, near_m=24.0, water=None, floor=None, cross_m=0.0):
    """Cut and fill along every road: a profile no steeper than `grade` (also between roads close to each other, so there
    is no wall between them), level lots, level ground beside the roads and banks of at most BANK_SLOPE beyond.
    Exit roads follow the heights of the real roads and never move them."""
    cell = CELL_PX * MPP
    road_p = np.vstack([resample(np.asarray(p, float), 3.0, False)[0] for p in roads])
    n_real = len(road_p)
    pts = np.vstack([road_p] + [resample(np.asarray(p, float), 3.0, False)[0] for p in exits])
    n_road = len(pts)
    tree = cKDTree(pts)
    pairs = tree.query_pairs(near_m, output_type="ndarray")
    rows = [pairs[:, 0]]
    cols = [pairs[:, 1]]
    vals = [np.maximum(np.linalg.norm(pts[pairs[:, 0]] - pts[pairs[:, 1]], axis=1), 1e-3)]
    if cross_m:   # hilly maps: roads a little further apart may differ only as much as a bank between them can take
        far = tree.query_pairs(cross_m, output_type="ndarray")
        dd = np.linalg.norm(pts[far[:, 0]] - pts[far[:, 1]], axis=1)
        far, dd = far[dd > near_m], dd[dd > near_m]
        rows.append(far[:, 0])
        cols.append(far[:, 1])
        vals.append(near_m + np.maximum(dd - 2.0 * ROAD_CORE, 0.0) * BANK_SLOPE * 0.85 / grade)
    for i, lot in enumerate(lots):
        rel = pts - lot["c"]
        near = np.where((np.abs(rel @ lot["u"]) <= lot["w"] / 2 + 6.0) & (np.abs(rel @ lot["n"]) <= lot["d"] / 2 + 12.0))[0]
        rows.append(np.full(len(near), n_road + i))
        cols.append(near)
        vals.append(np.full(len(near), 1e-3))
    N = n_road + len(lots)
    graph = csr_matrix((np.concatenate(vals), (np.concatenate(rows), np.concatenate(cols))), shape=(N, N))
    dist = shortest_path(graph, method="D", directed=False)[:, :n_road]
    reach = grade * np.where(np.isfinite(dist), dist, 1e6)
    raw = ndimage.map_coordinates(h, [pts[:, 1] / cell - 0.5, pts[:, 0] / cell - 0.5], order=1, mode="nearest")

    def envelope(values, n):   # the closest profile to `values` (the first n points) that keeps the grade
        r = reach[:, :n]
        return 0.5 * ((values[None, :n] + r).min(axis=1) + (values[None, :n] - r).max(axis=1))

    z = envelope(raw, n_real)
    if floor is not None:
        z = np.maximum(z, floor)
    if n_road > n_real:
        r = reach[n_real:n_road, :n_real]
        held = np.clip(raw[n_real:], (z[None, :n_real] - r).max(axis=1), (z[None, :n_real] + r).min(axis=1))
        values = np.concatenate([z[:n_real], held])
        z_all = envelope(values, n_road)
        z_all[:n_real] = z[:n_real]
        z_all[n_road:] = z[n_road:]
        z = z_all
    lot_pts = []
    road_z = z[:n_road].copy()
    for i, lot in enumerate(lots):
        inner = rect_points(np.zeros(2), np.array([1.0, 0]), np.array([0, 1.0]), lot["w"], lot["d"], 2.5, 2.0)
        lot_pts.append(lot["c"] + inner[:, :1] * lot["u"] + inner[:, 1:] * lot["n"])
        rel = pts - lot["c"]
        on = (np.abs(rel @ lot["u"]) <= lot["w"] / 2 + 4.0) & (np.abs(rel @ lot["n"]) <= lot["d"] / 2 + 10.0)
        road_z[on] = z[n_road + i]
        lot["z"] = float(z[n_road + i])
    all_pts = np.vstack([pts] + lot_pts)
    all_z = np.concatenate([road_z] + [np.full(len(p), z[n_road + i]) for i, p in enumerate(lot_pts)])
    X, Y = grid_coords()
    cells = np.stack([X.ravel(), Y.ravel()], axis=1)
    k = min(64, len(all_pts))
    d, idx = cKDTree(all_pts).query(cells, k=k)
    zz = all_z[idx]
    over = np.maximum(d - ROAD_CORE, 0.0) * BANK_SLOPE
    lower = (zz - over).max(axis=1)
    upper = (zz + over).min(axis=1)
    out = h.ravel().copy()
    out = np.where(lower <= upper, np.clip(out, lower, np.maximum(upper, lower)), 0.5 * (lower + upper))
    w = 1.0 / (d[:, :6] ** 2 + 4.0) ** 2
    level = (zz[:, :6] * w).sum(axis=1) / w.sum(axis=1)
    blend = smoothstep((ROAD_CORE + 3.0 - d[:, 0]) / 5.0)
    out = out * (1.0 - blend) + level * blend
    out = out.reshape(h.shape)
    if water is not None:
        out = np.where(water, h, out)
    return out


def dry_banks(m, margin_m=16.0):
    """Takes the water back to margin_m from every road and exit, so no bank beside one is steep enough to be a cliff."""
    wet = m["water"] & (dist_to_polys(road_lines(m)) > margin_m)
    m["heights"] = np.where(m["water"] & ~wet, np.maximum(m["heights"], 2.4), m["heights"])
    m["water"] = wet


def soften_banks(m, reach_m=14.0, max_deg=31.0):
    """Where two roads at different heights leave no room for a gentle bank, smooth the ground until nothing within
    reach_m of a road or lot is steep enough to count as a cliff."""
    cell = CELL_PX * MPP
    near = dist_to_polys(road_lines(m)) <= reach_m
    h = m["heights"]
    for _ in range(200):
        hx = np.pad(h * 1.15, 1, mode="edge")
        slope = np.hypot(hx[1:-1, 2:] - hx[1:-1, :-2], hx[2:, 1:-1] - hx[:-2, 1:-1]) / (2 * cell)
        steep = near & (slope > math.tan(math.radians(max_deg))) & ~m["water"]
        if not steep.any():
            break
        zone = ndimage.binary_dilation(steep, iterations=2) & ~m["water"]
        h = np.where(zone, ndimage.uniform_filter(h, 3, mode="nearest"), h)
    m["heights"] = h


def sprint_end_points(routes):
    return [p for r in routes if not r["closed"] for p in (r["points"][0], r["points"][-1])]


def build_sites(m, spec):
    """Exit roads first (their places are given), then the parking lots in the room that is left."""
    net, junctions, mpp = m["net"], m["junctions"], m["mpp"]
    ends = sprint_end_points(m["routes"])
    exits = [make_exit(net, x, ends, mpp) for x in spec.get("exits", [])]
    lots = []
    for s in spec.get("lots", []):
        lot = place_lot(net, junctions, s, exits, ends, m["water"], lots, mpp)
        if lot:
            lots.append(lot)
    m["exits"], m["lots"] = exits, lots


def road_lines(m):
    """Every paved line of a map: graph edges, junction turns and exit roads (metres)."""
    return [e["pts"] for e in m["net"].edges] + m["junctions"].lines() + [x["pts"] for x in m.get("exits", [])]


class Keepout:
    """Distances from roads, exit roads, lots and water, for placing things."""

    def __init__(self, m):
        self.road = cKDTree(np.vstack([resample(np.asarray(p, float), 1.0, False)[0] for p in road_lines(m)]))
        lots = m.get("lots", [])
        self.lot = cKDTree(np.vstack([rect_points(o["c"], o["u"], o["n"], o["w"], o["d"], 2.0) for o in lots])) if lots else None
        self.water = m["water"]
        self.houses = None
        if m.get("buildings"):
            pts = [rect_points(np.array([x + w / 2, y + h / 2]), np.array([1.0, 0]), np.array([0, 1.0]), w, h, 3.0) for x, y, w, h, _f in m["buildings"]]
            self.houses = cKDTree(np.vstack(pts))
        self.dw = ndimage.distance_transform_edt(~m["water"]) * CELL_PX * MPP
        self.mpp = m["mpp"]

    def road_d(self, q):
        return self.road.query(q)[0]

    def lot_d(self, q):
        return self.lot.query(q)[0] if self.lot is not None else np.full(np.shape(q)[:-1], 1e9)

    def house_d(self, q):
        return self.houses.query(q)[0] if self.houses is not None else np.full(np.shape(q)[:-1], 1e9)

    def water_d(self, q):
        q = np.asarray(q, float)
        cell = CELL_PX * MPP
        return self.dw[np.clip((q[..., 1] / cell).astype(int), 0, GH - 1), np.clip((q[..., 0] / cell).astype(int), 0, GW - 1)]

    def poly_px(self, poly_px, road_m=10.0, lot_m=3.0, water_m=4.0, step=4.0):
        """True when the whole polygon (area, not only its corners) keeps its distance."""
        poly = np.asarray(poly_px, float) * self.mpp
        lo, hi = poly.min(axis=0), poly.max(axis=0)
        img = Image.new("1", (int((hi[0] - lo[0]) / step) + 2, int((hi[1] - lo[1]) / step) + 2))
        ImageDraw.Draw(img).polygon([tuple((p - lo) / step) for p in poly], fill=1, outline=1)
        ys, xs = np.nonzero(np.array(img))
        q = np.vstack([lo + np.stack([xs, ys], axis=1) * step, resample(poly, step, True)[0]])
        W, H = IW * self.mpp, IH * self.mpp
        if q[:, 0].min() < 0 or q[:, 1].min() < 0 or q[:, 0].max() > W or q[:, 1].max() > H:
            return False
        return (self.road_d(q).min() >= road_m and self.lot_d(q).min() >= lot_m and self.house_d(q).min() >= 3.0
                and (not self.water.any() or self.water_d(q).min() >= water_m))


def blob(cx, cy, rx, ry, n=8, wob=0.14):
    """An irregular round polygon in image pixels."""
    out = []
    for i in range(n):
        a = 2.0 * math.pi * i / n
        s = 1.0 + wob * math.sin(i * 2.7 + cx * 0.03)
        out.append([round(min(max(cx + math.cos(a) * rx * s, 0.0), IW), 1), round(min(max(cy + math.sin(a) * ry * s, 0.0), IH), 1)])
    return out


def fit_blob(keep, cx, cy, rx, ry, taken=(), road_m=11.0, search=70, shrink=(1.0, 0.85, 0.7, 0.55), **kw):
    """The blob at (cx, cy), or at the nearest clear spot, a little smaller if it must be. None when nothing fits."""
    offs = sorted(((dx, dy) for dx in range(-search, search + 1, 14) for dy in range(-search, search + 1, 14)),
                  key=lambda o: o[0] * o[0] + o[1] * o[1])
    for f in shrink:
        for dx, dy in offs:
            x, y = cx + dx, cy + dy
            if any(((x - tx) / (rx * f + trx)) ** 2 + ((y - ty) / (ry * f + try_)) ** 2 < 1.0 for tx, ty, trx, try_ in taken):
                continue
            poly = blob(x, y, rx * f, ry * f)
            if keep.poly_px(poly, road_m=road_m, **kw):
                return poly, (x, y, rx * f, ry * f)
    print("  no clear spot for an area at %d,%d" % (cx, cy))
    return None, None


def ridged(rng, sigma_y, sigma_x):
    """0..1 noise made of long sharp-topped ridges (stretched along the pass when sigma_y > sigma_x)."""
    n = ndimage.gaussian_filter(rng.standard_normal((GH, GW)), (sigma_y, sigma_x), mode="reflect")
    n /= max(float(np.std(n)), 1e-9)
    return np.clip(1.0 - np.abs(n) / 1.6, 0.0, 1.0) ** 1.6


def mountain_walls(m):
    """Summit Run gets a rock wall on its uphill side and a drop on the valley side, 15 to 60 m out."""
    h = m["heights"]
    cell = CELL_PX * MPP
    X, Y = grid_coords()
    cells = np.stack([X.ravel(), Y.ravel()], axis=1)

    def at(field, q):
        return ndimage.map_coordinates(field, [q[:, 1] / cell - 0.5, q[:, 0] / cell - 0.5], order=1, mode="nearest")

    lines = road_lines(m)
    road_p = np.vstack([resample(np.asarray(p, float), 3.0, False)[0] for p in lines])
    road_z = at(h, road_p)
    tree = cKDTree(road_p)
    run = resample(next(r for r in m["routes"] if r["id"] == "summit_run")["points"], 4.0, False)[0]
    z = at(h, run)
    t = np.gradient(run, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1), 1e-9)[:, None]
    nrm = np.stack([-t[:, 1], t[:, 0]], axis=1)
    offs = np.arange(17.0, 57.0, 3.0)
    free, height = {}, {}
    for side in (-1.0, 1.0):
        q = run[:, None, :] + side * nrm[:, None, :] * offs[None, :, None]
        clear = tree.query(q.reshape(-1, 2))[0].reshape(len(run), len(offs)) > 15.0
        free[side] = np.cumprod(clear, axis=1).sum(axis=1) * 3.0
        height[side] = at(h, q.reshape(-1, 2)).reshape(len(run), len(offs)).mean(axis=1) - z
    # the wall goes where the ground already climbs and there is room for it
    pref = (free[1.0] - free[-1.0]) / 40.0 * 0.6 + np.clip((height[1.0] - height[-1.0]) / 20.0, -1, 1)
    wall = np.where(ndimage.gaussian_filter1d(pref, 14) >= 0.0, 1.0, -1.0)
    d, i = cKDTree(run).query(cells)
    s = ((cells - run[i]) * nrm[i]).sum(axis=1) * wall[i]
    crag = 0.75 + 0.5 * ridged(np.random.default_rng(4219), 6, 6).ravel()
    rise = 17.0 * crag * smoothstep((d - 15.0) / 13.0) * (1.0 - smoothstep((d - 44.0) / 40.0))
    drop = 15.0 * smoothstep((d - 15.0) / 20.0) * (1.0 - smoothstep((d - 62.0) / 40.0))
    out = h.ravel()
    target = np.where(s > 0, np.maximum(out, z[i] + rise), np.minimum(out, z[i] - drop))
    target = np.maximum(np.where(d > 85.0, out, target), 3.5)
    delta = ndimage.gaussian_filter((target - out).reshape(h.shape), 1.3).ravel()
    new = out + delta
    dist, idx = tree.query(cells, k=64)
    over = np.maximum(dist - 14.0, 0.0) * 1.15
    lower = (road_z[idx] - over).max(axis=1)
    upper = (road_z[idx] + over).min(axis=1)
    new = np.where(lower <= upper, np.clip(new, lower, np.maximum(upper, lower)), 0.5 * (lower + upper))
    keep = smoothstep((dist[:, 0] - 13.5) / 2.0)   # the corridor stays exactly as graded
    lots = m.get("lots", [])
    if lots:
        lt = cKDTree(np.vstack([rect_points(o["c"], o["u"], o["n"], o["w"], o["d"], 2.0) for o in lots]))
        keep = keep * smoothstep((lt.query(cells)[0] - 13.5) / 4.0)
    return np.maximum(out + (new - out) * keep, 3.5).reshape(h.shape)


def mountain_view(m):
    """Nothing may rise in front of a lookout: the ground past its back edge falls away."""
    h = m["heights"]
    X, Y = grid_coords()
    cells = np.stack([X.ravel(), Y.ravel()], axis=1)
    road_tree = cKDTree(np.vstack([resample(np.asarray(p, float), 3.0, False)[0] for p in road_lines(m)]))
    far_road = smoothstep((road_tree.query(cells)[0] - 14.0) / 16.0)
    out = h.ravel()
    for o in m["lots"]:
        if o["style"] != "lookout":
            continue
        rel = cells - o["c"]
        a = np.abs(rel @ o["u"])
        b = rel @ o["n"] - o["d"] / 2.0
        w = smoothstep((b - 13.0) / 12.0) * (1.0 - smoothstep((b - 80.0) / 40.0)) * (1.0 - smoothstep((a - o["w"] / 2.0 - b * 0.4) / 25.0))
        out = out + (np.minimum(out, o["z"] - np.clip((b - 13.0) * 0.45, 0.0, 16.0)) - out) * w * far_road
    return np.maximum(out, 3.5).reshape(h.shape)


def mountain_pass_heights(net, roads, junctions, mpp, mp_rng):
    """Real alpine pass: north summit (~68 m) descending to south valley (~6 m),
    smoothly interpolated along every edge, with rock walls/peaks on one side and
    a valley drop on the other."""
    # Assign elevations (m raw) by world pixel location so it's deterministic even if node IDs shift
    # (y=299 north summit -> 68 m, y=1411 south valley -> 6 m)
    def node_elev_target(p_m):
        px, py = p_m[0] / mpp, p_m[1] / mpp
        # Hand-tuned pass profile anchored to landmarks and road distances
        anchors = [
            (176.3,  299.4, 68.0),  # north summit (node 1)
            (291.2,  440.6, 58.0),  # high ridge
            (782.5,  658.4, 42.0),  # east ridge
            (331.5,  660.4, 40.0),  # west high pass
            (827.0,  740.6, 33.8),  # east cliff (Switchback Loop stays under 12 %)
            (598.3,  771.4, 34.0),  # mid saddle
            (484.2,  786.6, 30.0),  # west mid
            (354.4, 1078.7, 18.0),  # south-west
            (421.1, 1115.0, 16.0),  # central switchback
            (384.5, 1119.1, 16.5),  # lower junction
            (550.4, 1207.0, 12.0),  # south-east switchback
            (450.2, 1220.8, 14.0),  # lower valley
            (324.0, 1411.3,  6.0),  # valley floor
        ]
        best_a = min(anchors, key=lambda a: math.hypot(px - a[0], py - a[1]))
        if math.hypot(px - best_a[0], py - best_a[1]) < 40.0:
            return best_a[2]
        t = float(np.clip((py - 299.0) / (1411.0 - 299.0), 0.0, 1.0))
        return 68.0 * (1.0 - t) + 6.0 * t

    nelev = [node_elev_target(p) for p in net.nodes]

    # Sample every road edge with its smooth interpolated elevation
    r_pts = []
    r_hs = []
    for e in net.edges:
        p = np.asarray(e["pts"], float)
        seg = np.linalg.norm(np.diff(p, axis=0), axis=1)
        cum = np.concatenate([[0.0], np.cumsum(seg)])
        total = max(cum[-1], 1e-6)
        u = cum / total
        # Smoothstep easing near ends keeps slopes gentle and natural
        ue = u * u * (3.0 - 2.0 * u)
        za, zb = nelev[e["a"]], nelev[e["b"]]
        zs = za + (zb - za) * ue
        r_pts.append(p)
        r_hs.append(zs)
    for jline in junctions.lines():
        p = np.asarray(jline, float)
        if len(p) >= 2:
            zs = np.array([min(zip(net.nodes, nelev), key=lambda item: float(np.linalg.norm(pt - item[0])))[1] for pt in p])
            r_pts.append(p)
            r_hs.append(zs)

    rp = np.vstack(r_pts)
    rh = np.concatenate(r_hs)
    tree = cKDTree(rp)

    X, Y = grid_coords()  # metres
    pts = np.stack([X.ravel(), Y.ravel()], axis=1)

    # Smooth inverse-distance blend of nearest k=12 road samples so nearby roads never create cliffs
    dists, idxs = tree.query(pts, k=12)
    sigma = 38.0
    # measured from the nearest sample, so the weights never fade to zero far from the roads (the land would drop to 0 m)
    w = np.exp(-(dists ** 2 - dists[:, :1] ** 2) / sigma ** 2)
    w_sum = w.sum(axis=1) + 1e-9
    h_road = (w * rh[idxs]).sum(axis=1) / w_sum
    h_road = h_road.reshape(GH, GW)
    d = dists[:, 0].reshape(GH, GW)

    # Smooth the road height slightly in world space so edges blend smoothly at junctions
    h_road_smooth = ndimage.gaussian_filter(h_road, sigma=1.6)
    # Lock exact road corridor to smooth profile
    h_base = h_road_smooth

    # Alpine mountains rising strongly north/west/east of the pass, dropping toward south valley
    xn = X / (IW * mpp)
    yn = Y / (IH * mpp)
    # Distance fade: strictly flat 0 relief inside 16 m of road centreline so road slopes stay pure
    far = smoothstep((d - 16.0) / 135.0)
    # Peaks on west flank (x < 0.35), north summit crown (y < 0.25), east crag (x > 0.72)
    peak_w = 135.0 * np.exp(-(((xn - 0.10) / 0.26) ** 2 + ((yn - 0.36) / 0.28) ** 2))
    peak_n = 115.0 * np.exp(-(((xn - 0.42) / 0.34) ** 2 + ((yn - 0.10) / 0.18) ** 2))
    peak_e = 110.0 * np.exp(-(((xn - 0.90) / 0.24) ** 2 + ((yn - 0.32) / 0.24) ** 2))
    valley = -22.0 * smoothstep((yn - 0.68) / 0.28) * smoothstep((d - 22.0) / 90.0)
    # Multi-octave ridge noise outside road corridor
    n1 = (ridged(mp_rng, 17, 9) - 0.45) * 30.0 * smoothstep((d - 20.0) / 95.0)
    n2 = noise(mp_rng, (GH, GW), 8, 4.0) * smoothstep((d - 18.0) / 60.0)

    h = h_base + far * (peak_w + peak_n + peak_e) + valley + n1 + n2
    # the south: foothills on both sides of a winding valley (MAP overhaul)
    px, py = X / mpp, Y / mpp
    south = smoothstep((py - 1190.0) / 170.0)
    off_axis = smoothstep((np.abs(px - (430.0 + 120.0 * np.sin((py - 1250.0) / 110.0))) - 30.0) / 210.0)
    hills = 1.5 + off_axis * (7.0 + 26.0 * ridged(np.random.default_rng(4211), 14, 7)) + 10.0 * off_axis * smoothstep((py - 1500.0) / 260.0)
    h = h + south * smoothstep((d - 17.0) / 55.0) * hills
    # Guarantee no camera-blocking cliff directly beside road: gentle cap within 35 m of road
    near_cap = h_road_smooth + np.maximum(d - 16.0, 0.0) * 0.48
    h = np.where(d < 42.0, np.minimum(h, near_cap), h)
    # Final smooth blend inside road corridor to eliminate any residual micro-bumps
    lock = 1.0 - smoothstep((d - 8.0) / 14.0)
    h = h * (1.0 - lock) + h_road * lock
    return np.maximum(h, 3.5)   # there is no water here: lower ground would be coloured as beach


def mountain_pass_extras(m):
    """ground_px (rock & forest_floor), forest_px (pine groves) and placements, clear of every road, exit and lot."""
    keep = Keepout(m)
    mpp = m["mpp"]
    ground_candidates = [
        ("rock", 120, 220, 52, 46),
        ("rock", 560, 250, 68, 52),
        ("rock", 105, 580, 58, 72),
        ("rock", 770, 380, 56, 62),
        ("rock", 110, 960, 52, 68),
        ("rock", 785, 980, 48, 60),
        ("forest_floor", 610, 470, 58, 48),
        ("forest_floor", 170, 770, 56, 52),
        ("forest_floor", 670, 1080, 52, 48),
        ("forest_floor", 190, 1240, 54, 48),
        ("forest_floor", 690, 1360, 62, 54),
        ("forest_floor", 145, 1480, 58, 52),
    ]
    ground_px, taken = [], []
    for typ, cx, cy, rx, ry in ground_candidates:
        poly, spot = fit_blob(keep, cx, cy, rx, ry, taken, road_m=13.0)
        if poly:
            ground_px.append({"type": typ, "px": poly})
            taken.append(spot)
    # the valley in the south: meadows and dry fields between the foothills
    for typ, cx, cy, rx, ry in (("field_a", 560, 1600, 64, 46), ("field_b", 420, 1700, 70, 44), ("forest_floor", 800, 1650, 60, 70)):
        poly, spot = fit_blob(keep, cx, cy, rx, ry, taken, road_m=13.0)
        if poly:
            ground_px.append({"type": typ, "px": poly})
            taken.append(spot)

    forest_candidates = [
        ("pine", 1200, 165, 520, 48, 42),
        ("pine", 1300, 610, 470, 50, 44),
        ("pine", 1150, 175, 780, 48, 46),
        ("pine", 1250, 675, 1070, 46, 44),
        ("pine", 1200, 185, 1240, 50, 46),
        ("pine", 1350, 685, 1370, 56, 50),
        ("pine", 1100, 145, 1490, 54, 48),
    ]
    forest_px, groves = [], []
    for biome, dens, cx, cy, rx, ry in forest_candidates + [("pine", 1200, 90, 1650, 60, 70), ("pine", 1200, 800, 1660, 56, 66)]:
        poly, spot = fit_blob(keep, cx, cy, rx, ry, groves, road_m=12.0)
        if poly:
            forest_px.append({"biome": biome, "density_per_km2": dens, "px": poly})
            groves.append(spot)

    place_candidates = [
        ("Tea_House", 215, 340, 15, 1.0),
        ("Log_Cabin", 160, 430, -20, 1.0),
        ("Log_Cabin", 620, 540, 35, 1.0),
        ("Log_Cabin", 330, 1000, 10, 1.0),
        ("Log_Cabin", 650, 1260, -40, 1.0),
        ("Cliff_Rock_Large", 120, 260, 0, 1.2),
        ("Cliff_Rock_Large", 520, 290, 45, 1.3),
        ("Cliff_Rock_Large", 130, 620, 80, 1.2),
        ("Cliff_Rock_Large", 750, 430, 110, 1.25),
        ("Cliff_Rock_Large", 760, 920, 25, 1.1),
        ("Cliff_Rock_Large", 145, 1010, 60, 1.15),
        ("Fallen_Log", 210, 740, 40, 1.0),
        ("Fallen_Log", 660, 1110, -25, 1.0),
        ("Fallen_Log", 220, 1300, 15, 1.0),
    ]
    placements = []
    used = []
    for kit, px, py, yaw, sc in place_candidates:
        spot = fit_spot(m, keep, px, py, used, road_m=15.0, max_slope=1.2 if kit == "Cliff_Rock_Large" else 0.4)
        if spot:
            placements.append({"kit": kit, "px": spot, "yaw": yaw, "scale": sc})
            used.append(spot)

    m["ground_px"], m["forest_px"], m["placements"] = ground_px, forest_px, placements


def fit_spot(m, keep, px, py, used, road_m=13.0, max_slope=0.4, search=60):
    """The nearest spot to (px, py) that is clear of roads, lots, water and steep ground, for a special model."""
    mpp = m["mpp"]
    cell = CELL_PX * mpp
    gy, gx = np.gradient(m["heights"] * 1.15, cell)
    steep = np.hypot(gx, gy)
    offs = sorted(((dx, dy) for dx in range(-search, search + 1, 6) for dy in range(-search, search + 1, 6)),
                  key=lambda o: o[0] * o[0] + o[1] * o[1])
    for dx, dy in offs:
        x, y = px + dx, py + dy
        if not (12 <= x <= IW - 12 and 12 <= y <= IH - 12):
            continue
        q = np.array([x * mpp, y * mpp])
        if keep.road_d(q) < road_m or keep.lot_d(q) < 9.0 or (keep.water.any() and keep.water_d(q) < 8.0):
            continue
        if steep[int(np.clip(q[1] / cell, 0, GH - 1)), int(np.clip(q[0] / cell, 0, GW - 1))] > max_slope:
            continue
        if any(math.hypot(x - ux, y - uy) * mpp < 14.0 for ux, uy in used):
            continue
        return [round(float(x), 1), round(float(y), 1)]
    print("  no spot for a model at %d,%d" % (px, py))
    return None


MOUNTAIN_SITES = dict(
    exits=[{"from": (176, 299), "end": True, "via": [(105, 252), (55, 232)], "to": (0, 222)},
           {"from": (815, 772), "via": [(852, 778)], "to": (888, 786)},
           {"from": (272, 1398), "via": [(236, 1500), (250, 1640)], "to": (238, 1797)}],
    lots=[{"at": (232, 345), "style": "lookout", "radius_px": 110.0}])


def finish_mountain_pass(m):
    build_sites(m, MOUNTAIN_SITES)
    real = [e["pts"] for e in m["net"].edges] + m["junctions"].lines()
    m["heights"] = grade_roads(m["heights"], real, [x["pts"] for x in m["exits"]], m["lots"], grade=0.09, near_m=22.0, floor=3.5)
    m["heights"] = mountain_walls(m)
    m["heights"] = np.maximum(mountain_view(m), 3.5)
    mountain_pass_extras(m)


def make_maps():
    global MPP
    rng = np.random.default_rng(20261221)
    maps = {}

    # ===== 1. Closed Circuit: one closed loop, traced as drawn ==========================
    MPP = MPP_BY_MAP["closed_circuit"]
    X, Y = grid_coords()
    net = Net("closed_circuit", MPP)
    loop = sharpen_corners(relax_to_radius(net.loops[0], True, MIN_RADIUS), True)
    grand_pts, _ = resample(loop, 10.0, True)
    # the short layout cuts across the narrow neck between the two lobes with a straight link
    n = len(grand_pts)
    total = polylen(np.vstack([grand_pts, grand_pts[:1]]))
    best = None
    for i in range(0, n, 3):
        for j in range(i + n // 4, n, 3):
            chord = float(np.linalg.norm(grand_pts[i] - grand_pts[j]))
            arc = polylen(grand_pts[i:j + 1])
            for part in (arc, total - arc):
                if 0.6 * total < part + chord < 0.78 * total and (best is None or chord < best[0]):
                    best = (chord, i, j, arc >= total - arc)
    _, i, j, keep_arc = best
    short = grand_pts[i:j + 1] if keep_arc else np.vstack([grand_pts[j:], grand_pts[:i + 1]])
    short = np.vstack([short, short[:1]])   # closes the link straight back to the first point
    # the loop is split at the two ends of the link: two nodes, two arcs of the loop and the link itself
    shaped = relax_to_radius(grand_pts, True, CORNER_FLOOR, iters=1200)
    ia, ib = (int(np.argmin(np.linalg.norm(shaped - grand_pts[k], axis=1))) for k in (i, j))
    ia, ib = min(ia, ib), max(ia, ib)
    net.nodes = [shaped[ia], shaped[ib]]
    net.edges = []
    arcs = [shaped[ia:ib + 1], np.vstack([shaped[ib:], shaped[:ia + 1]])]
    for a, b, arc in ((0, 1, arcs[0]), (1, 0, arcs[1])):
        net.add_edge(a, b, arc, resample(arc, ROUTE_DS, False)[0])
    link = np.array([net.nodes[0], net.nodes[1]])
    net.add_edge(0, 1, link, resample(link, ROUTE_DS, False)[0])
    net.link()
    long_arc = 0 if net.edges[0]["len"] >= net.edges[1]["len"] else 1
    junctions = Junctions()
    grand = route_spec("grand_circuit", "Grand Circuit", "circuit", [(0, 0), (1, 1)], True, 3, ("B", "S"), start_ref=grand_pts[0])
    lap_seq = [(long_arc, long_arc), (2, 1 - long_arc)]
    lap = route_spec("closed_circuit_lap", "Closed Circuit", "circuit", lap_seq, True, 3, ("F", "S"), start_ref=short[0])
    finish_routes(net, junctions, [grand, lap], adopt=False)
    new_edges = add_new_roads(net, "closed_circuit", [grand, lap])
    pave_events("closed_circuit", net, junctions)
    roads = [e["pts"] for e in net.edges]
    d = dist_to_polys(roads + junctions.lines())
    cx, cy = grand_pts.mean(axis=0)
    plateau = 24.0 * np.exp(-(((X - cx) / 330.0) ** 2 + ((Y - cy) / 420.0) ** 2) ** 1.6)
    h = plateau + noise(rng, (GH, GW), 6, 2.5) + 4.0
    maps["closed_circuit"] = dict(
        name="Closed Circuit Track", environment="track", surface="asphalt", modes=["circuit"], night=False, mpp=MPP,
        heights=h, water=np.zeros((GH, GW), bool), roads=roads, routes=[lap, grand], net=net, junctions=junctions, new_edges=new_edges,
        buildings=[], trees=dict(density_per_km2=180, biome="sparse"), network=None)

    # ===== 2. Coastal: the shoreline road, sea on the left ============================
    MPP = MPP_BY_MAP["coastal"]
    X, Y = grid_coords()
    net = Net("coastal", MPP)
    ends = [i for i in net.adj if len(net.adj[i]) == 1]
    top = min(ends, key=lambda i: net.nodes[i][1])
    bottom = max(ends, key=lambda i: net.nodes[i][1])
    # the route is the longest simple path from the top end to the bottom end (it takes the peninsula side-loop)
    junctions = Junctions()
    co = route_spec("coastal_run", "Coastal Run", "sprint", net.path(top, bottom), False, None, ("F", "S"))
    finish_routes(net, junctions, [co])
    new_edges = add_new_roads(net, "coastal", [co])
    mapping = clean_roads(net, [co], junctions)
    new_edges = [mapping[k] for k in new_edges if k in mapping]
    pave_events("coastal", net, junctions)
    roads = [e["pts"] for e in net.edges]
    water = traced_water("coastal")
    water, d = keep_roads_dry(water, roads + junctions.lines())
    dw = ndimage.distance_transform_edt(~water) * CELL_PX * MPP
    land = smoothstep(dw / 190.0)
    h = 2.0 + land * 55.0 + noise(rng, (GH, GW), 5, 4.0) * smoothstep(dw / 80.0) + 38.0 * smoothstep((dw - 260.0) / 200.0) * (0.6 + 0.4 * np.abs(noise(rng, (GH, GW), 18, 1.0)))
    sea_depth = ndimage.distance_transform_edt(water) * CELL_PX * MPP
    h = np.where(water, -2.0 - 12.0 * smoothstep(sea_depth / 260.0), h)
    h = np.where(d < ROAD_W, np.maximum(h, 2.2), h)
    h = grade_new_roads(h, net, new_edges)
    h = np.where(water, np.minimum(h, -2.0), np.maximum(h, 2.2))
    houses = roadside_houses(water, net, new_edges, np.random.default_rng(20261223))
    maps["coastal"] = dict(
        name="Coastal", environment="track", surface="asphalt", modes=["sprint"], night=False, mpp=MPP,
        heights=h, water=water, roads=roads, routes=[co], net=net, junctions=junctions, new_edges=new_edges,
        buildings=houses, trees=dict(density_per_km2=420, biome="palm"), network=None)

    # ===== 3. Dirt Rally ==============================================================
    MPP = MPP_BY_MAP["dirt_rally"]
    X, Y = grid_coords()
    net = Net("dirt_rally", MPP)
    cyc = pick_cycle(net, 1500.0, 0.6, 1.6)
    junctions = Junctions()
    dr = route_spec("dirt_rally_loop", "Dirt Rally Loop", "circuit", cyc[2], True, 3, ("F", "S"))
    finish_routes(net, junctions, [dr])
    clean_roads(net, [dr], junctions)
    pave_events("dirt_rally", net, junctions)
    roads = [e["pts"] for e in net.edges]
    d = dist_to_polys(roads + junctions.lines())
    allpts = np.vstack(roads)
    cx, cy = allpts.mean(axis=0)
    ridge = 55.0 * np.exp(-(((X - cx) / 150.0) ** 2 + ((Y - cy) / 300.0) ** 2))
    h = ridge + 6.0 + noise(rng, (GH, GW), 5, 4.0) + 8.0 * smoothstep((np.hypot((X - cx) / 400.0, (Y - cy) / 620.0) - 0.8) * 2.0)
    maps["dirt_rally"] = dict(
        name="Dirt Rally Track", environment="dirt", surface="dirt", modes=["circuit"], night=False, mpp=MPP,
        heights=h, water=np.zeros((GH, GW), bool), roads=roads, routes=[dr], net=net, junctions=junctions,
        buildings=[], trees=dict(density_per_km2=480, biome="pine"), network=None)

    # ===== 4. Mountain Pass ===========================================================
    MPP = MPP_BY_MAP["mountain_pass"]
    X, Y = grid_coords()
    net = Net("mountain_pass", MPP)
    ends = [i for i in net.adj if len(net.adj[i]) == 1]
    top = min(ends, key=lambda i: net.nodes[i][1])
    far = max(ends, key=lambda i: float(np.linalg.norm(net.nodes[i] - net.nodes[top])))
    junctions = Junctions()
    summit = route_spec("summit_run", "Summit Run", "sprint", net.path(top, far), False, None, ("F", "S"))
    cyc = pick_cycle(net, 1700.0, 0.4, 1.8)
    ridge = route_spec("ridge_loop", "Ridge Loop", "circuit", cyc[2], True, 3, ("F", "S"))
    finish_routes(net, junctions, [summit, ridge])
    # Keep global rng state untouched so no other map changes
    _unused_mp = noise(rng, (GH, GW), 5, 10.0)
    mp_rng = np.random.default_rng(4207)
    mp_routes = [summit, ridge]
    remove_dead_end_stubs(net, mp_routes, junctions, 25.0)
    pave_events("mountain_pass", net, junctions)
    roads = [e["pts"] for e in net.edges]
    h = mountain_pass_heights(net, roads, junctions, MPP, mp_rng)
    maps["mountain_pass"] = dict(
        name="Mountain Pass", environment="mountain", surface="asphalt", modes=["sprint", "circuit"], night=False, mpp=MPP,
        heights=h, water=np.zeros((GH, GW), bool), roads=roads, routes=mp_routes, net=net, junctions=junctions,
        buildings=[], building_yaw=[],
        trees=dict(density_per_km2=660, biome="pine"), network=None)

    # ===== 5. City (river crossing) ===================================================
    MPP = MPP_BY_MAP["city"]
    X, Y = grid_coords()
    net = Net("city", MPP)
    # loops: one on each bank, the second must not reuse the first's junctions
    wfull = traced_water("city")
    cell = CELL_PX * MPP
    in_w = lambda pt: bool(wfull[int(np.clip(pt[1] / cell, 0, GH - 1)), int(np.clip(pt[0] / cell, 0, GW - 1))])
    c1 = pick_cycle(net, 1350.0, 0.5, 1.5)
    c2 = pick_cycle(net, 1350.0, 0.5, 1.5, avoid=[c1[1]] if c1 else ())
    junctions = Junctions()
    city_routes = []
    for rid, nm, c in (("downtown_loop", "Downtown Loop", c1), ("riverside_loop", "Riverside Loop", c2)):
        if c:
            city_routes.append(route_spec(rid, nm, "circuit", c[2], True, 3))
    # sprint over a bridge: a path between far apart junctions that crosses the river
    bridge_edges = {k for k in range(len(net.edges)) if any(in_w(p) for p in net.edges[k]["pts"][::4])}
    best = None
    for s in net.adj:
        dist, prev = net.dijkstra(s)
        for t_ in net.adj:
            if t_ <= s or t_ not in dist or not (1000 < dist[t_] < 2300):
                continue
            seq, cur = [], t_
            while cur != s:
                u, k = prev[cur]
                seq.append((k, u))
                cur = u
            seq.reverse()
            if not any(k in bridge_edges for k, _ in seq):
                continue
            score = abs(dist[t_] - 1800)
            if best is None or score < best[0]:
                best = (score, s, t_)
    if best:
        city_routes.append(route_spec("bridge_run", "Bridge Run", "sprint", net.path(best[1], best[2]), False))
    # the start grid of Police Pursuit sits on the first closed route
    city_routes.sort(key=lambda r: 0 if r["closed"] else 1)
    finish_routes(net, junctions, city_routes)
    roads = [e["pts"] for e in net.edges]
    centre = np.vstack([e["sel"] for e in net.edges]).mean(axis=0)
    pave_events("city", net, junctions)
    paved = roads + junctions.lines()
    water = traced_water("city")
    water, d = keep_roads_dry(water, paved)
    h = 4.0 + noise(rng, (GH, GW), 10, 1.5) - 7.0 * ndimage.gaussian_filter(wfull.astype(float), 6)
    h = np.where(wfull, np.minimum(h, -2.5), h)
    h = np.where(d < ROAD_W, np.maximum(h, 2.4), h)
    bld = building_field(water, paved, rng, centre, "city")
    maps["city"] = dict(
        name="City (river crossing)", environment="city", surface="asphalt", modes=["circuit", "sprint", "pursuit"], night=False, mpp=MPP,
        heights=h, water=water, roads=roads, routes=city_routes, net=net, junctions=junctions,
        buildings=bld, trees=dict(density_per_km2=90, biome="street"), bridges=bridge_centres(net, wfull),
        pursuit=dict(time_limit_s=150.0))

    # ===== 6. Suburban ================================================================
    MPP = MPP_BY_MAP["suburban"]
    X, Y = grid_coords()
    net = Net("suburban", MPP)
    roads = [e["pts"] for e in net.edges]
    # the stream as it stood before the City was reworked, so City changes cannot move the Suburban hills
    rng.bit_generator.state = {"bit_generator": "PCG64", "has_uint32": 0, "uinteger": 0,
                               "state": {"state": 48911790514002600104439378448843268907, "inc": 73243756881998895577771214811386004613}}
    pond = traced_water("suburban")
    pond = ndimage.binary_dilation(pond, iterations=2)
    junctions = Junctions()
    sub_routes = []
    cyc = pick_cycle(net, 1500.0, 0.5, 1.6)
    if cyc:
        sub_routes.append(route_spec("hilltop_loop", "Hilltop Loop", "circuit", cyc[2], True, 3))
    ends = [i for i in net.adj if len(net.adj[i]) == 1]
    cul = max(ends, key=lambda i: -net.nodes[i][1])          # the dead end in the twisty cul-de-sac (top right)
    far_ends = sorted((i for i in net.adj if i != cul), key=lambda i: -net.dijkstra(cul)[0].get(i, 0))
    for rid, nm, target in (("cul_de_sac_sprint", "Cul-de-Sac Sprint", 1700.0), ("pond_run", "Pond Run", 1600.0)):
        src = cul if rid == "cul_de_sac_sprint" else min(net.adj, key=lambda i: float(np.linalg.norm(net.nodes[i] - np.array([300.0 * MPP / 0.97, 1450.0 * MPP]))))
        dist, prev = net.dijkstra(src)
        cand = [t_ for t_ in dist if t_ != src and abs(dist[t_] - target) < 0.35 * target]
        if not cand:
            cand = sorted(dist, key=lambda t_: abs(dist[t_] - target))[1:2]
        t_ = min(cand, key=lambda t2: abs(dist[t2] - target))
        sub_routes.append(route_spec(rid, nm, "sprint", net.path(src, t_), False))
    finish_routes(net, junctions, sub_routes)
    clean_roads(net, sub_routes, junctions)
    roads = [e["pts"] for e in net.edges]
    pave_events("suburban", net, junctions)
    paved = roads + junctions.lines()
    pond, d = keep_roads_dry(pond, paved, 12.0)
    h = 6.0 + 22.0 * np.exp(-(((X - 330 * MPP) / (230.0 * MPP)) ** 2 + ((Y - 760 * MPP) / (330.0 * MPP)) ** 2)) \
        + 14.0 * np.exp(-(((X - 640 * MPP) / (160.0 * MPP)) ** 2 + ((Y - 1300 * MPP) / (220.0 * MPP)) ** 2)) + noise(rng, (GH, GW), 9, 3.0)
    h -= 9.0 * ndimage.gaussian_filter(pond.astype(float), 3) * 1.5
    h = np.where(pond, np.minimum(h, -1.5), h)
    h = np.where(d < ROAD_W, np.maximum(h, 2.4), h)
    bld = []   # finish_suburban() places the houses, once the exit road and lot are known
    sub_routes.sort(key=lambda r: 0 if r["closed"] else 1)
    maps["suburban"] = dict(
        name="Suburban", environment="city", surface="asphalt", modes=["circuit", "sprint", "pursuit"], night=False, mpp=MPP,
        heights=h, water=pond, roads=roads, routes=sub_routes, buildings=bld, net=net, junctions=junctions,
        trees=dict(density_per_km2=1020, biome="suburb"), bridges=bridge_centres(net, pond),
        pursuit=dict(time_limit_s=150.0))
    return maps


def fill_land(m, kinds, n_ground, forests, biome, density, min_r=17.0, max_r=72.0, taken=None):
    """Puts ground areas and groves into the largest open spaces: fields and yards as rectangles lined up with the
    nearest road, parks and woods as irregular shapes, in mixed sizes. kinds: ground types, used in turn.
    Returns (ground_px, forest_px)."""
    keep = Keepout(m)
    mpp = m["mpp"]
    X, Y = grid_coords()
    cells = np.stack([X.ravel(), Y.ravel()], axis=1)
    room = np.minimum(keep.road_d(cells) - 11.0, keep.lot_d(cells) - 4.0)
    room = np.minimum(room, keep.house_d(cells) - 5.0)
    if keep.water.any():
        room = np.minimum(room, keep.water_d(cells) - 5.0)
    room = np.minimum(room, np.minimum(np.minimum(X, IW * mpp - X), np.minimum(Y, IH * mpp - Y)).ravel() - 3.0)
    for p in list(m.get("placements", [])):
        room = np.minimum(room, np.linalg.norm(cells - np.array(p["px"]) * mpp, axis=1) - 9.0)
    for poly, pad in (taken or []):
        c = np.mean(poly, axis=0) * mpp
        r = np.linalg.norm(np.asarray(poly) * mpp - c, axis=1).max()
        room = np.minimum(room, np.linalg.norm(cells - c, axis=1) - r - pad)
    road_pts = np.vstack([resample(np.asarray(p, float), 4.0, False)[0] for p in road_lines(m)])
    road_tree = cKDTree(road_pts)
    ground, forest, gi = [], [], 0
    want = n_ground + forests
    for n in range(want * 4):
        if len(ground) + len(forest) >= want:
            break
        i = int(np.argmax(room))
        if room[i] < min_r:
            break
        c = cells[i]
        size = 0.55 + 0.45 * ((n * 0.618034) % 1.0)
        r = min(float(room[i]), max_r * size)
        make_forest = len(forest) < forests and (len(ground) >= n_ground or (len(ground) + len(forest)) % 2 == 1)
        kind = kinds[gi % len(kinds)] if kinds else ""
        j = int(road_tree.query(c)[1])
        u = road_pts[min(j + 1, len(road_pts) - 1)] - road_pts[max(j - 1, 0)]
        ang = math.atan2(u[1], u[0])
        u, v = np.array([math.cos(ang), math.sin(ang)]), np.array([-math.sin(ang), math.cos(ang)])
        for f in (1.0, 0.85, 0.7, 0.55):
            if not make_forest and kind in ("field_a", "field_b", "parking", "paddock", "plaza"):
                a_, b_ = r * f * (1.15 if n % 2 else 0.95), r * f * (0.68 if n % 2 else 0.85)
                corners = [c - u * a_ - v * b_, c + u * a_ - v * b_ * 0.86, c + u * a_ * 0.92 + v * b_, c - u * a_ + v * b_ * 0.93]
                poly = [[round(float(p[0] / mpp), 1), round(float(p[1] / mpp), 1)] for p in corners]
            else:
                poly = blob(c[0] / mpp, c[1] / mpp, r * f * 1.1 / mpp, r * f * (0.72 if n % 3 == 0 else 0.95) / mpp, n=11, wob=0.24)
            if keep.poly_px(poly, road_m=10.5):
                if make_forest:
                    forest.append({"biome": biome, "density_per_km2": density, "px": poly})
                else:
                    ground.append({"type": kind, "px": poly})
                    gi += 1
                break
        room = np.minimum(room, np.linalg.norm(cells - c, axis=1) - r - 6.0)
    return ground, forest


def house_slots(m, offsets, step=4.0):
    """Places a house could stand: rows beside every road, facing it. (centre, facing, along-road direction, row)."""
    out = []
    for k, e in enumerate(m["net"].edges):
        line = resample(e["pts"], step, False)[0]
        for i in range(1, len(line) - 1):
            u = line[i + 1] - line[i - 1]
            u /= max(np.linalg.norm(u), 1e-6)
            n = np.array([-u[1], u[0]])
            for row, off in enumerate(offsets):
                for side in (-1.0, 1.0):
                    out.append((line[i] + side * n * off, -side * n, u, row))
    return out


def house_box(c, u, long_m, short_m):
    """Axis-aligned [x, y, w, h, floors] with the long side along the road."""
    w, h = (long_m, short_m) if abs(u[0]) > abs(u[1]) else (short_m, long_m)
    return [float(c[0] - w / 2), float(c[1] - h / 2), w, h, 1]


def house_clear(m, keep, c, road_m=15.5, water_m=11.0):
    W, H = IW * m["mpp"], IH * m["mpp"]
    if not (9.0 < c[0] < W - 9.0 and 9.0 < c[1] < H - 9.0):
        return False
    if keep.road_d(c) < road_m or keep.lot_d(c) < 11.0:
        return False
    return not (keep.water.any() and keep.water_d(c) < water_m)


def neighbourhoods(m, slots, count, total, per, gap_m=16.2, reach_m=95.0, road_m=15.5):
    """Fills `count` neighbourhoods, spread over the road network, with up to `per` houses each (near rows first),
    `total` in all. Returns (buildings, yaws)."""
    keep = Keepout(dict(m, buildings=None))
    slots = [sl for sl in slots if house_clear(m, keep, sl[0], road_m)]
    P = np.array([sl[0] for sl in slots])
    row = np.array([sl[3] for sl in slots])
    centres = [P[int(np.argmin(P[:, 1]))]]
    dmin = np.linalg.norm(P - centres[0], axis=1)
    while len(centres) < count:
        i = int(np.argmax(np.where(row == 0, dmin, -1.0)))
        centres.append(P[i])
        dmin = np.minimum(dmin, np.linalg.norm(P - P[i], axis=1))
    cell = max(gap_m, 1.0)
    grid, out, yaws = {}, [], []

    def free(c):
        gx, gy = int(c[0] // cell), int(c[1] // cell)
        return all(np.hypot(*(c - q)) >= gap_m for dx in (-1, 0, 1) for dy in (-1, 0, 1) for q in grid.get((gx + dx, gy + dy), []))

    def put(i):
        c, f, u, _r = slots[i]
        grid.setdefault((int(c[0] // cell), int(c[1] // cell)), []).append(c)
        out.append(house_box(c, u, 10.0, 8.0))
        yaws.append(yaw_of(f))

    D = np.stack([np.linalg.norm(P - c, axis=1) for c in centres], axis=1)
    owner = np.argmin(D, axis=1)
    order = [sorted(np.where(owner == k)[0], key=lambda i: D[i, k] + 6.0 * row[i]) for k in range(count)]
    got, pos = [0] * count, [0] * count
    moved = True
    while moved and len(out) < total:   # one house for each neighbourhood in turn
        moved = False
        for k in range(count):
            while got[k] < per and pos[k] < len(order[k]) and len(out) < total:
                i = order[k][pos[k]]
                pos[k] += 1
                if D[i, k] <= reach_m and free(P[i]):
                    put(i)
                    got[k] += 1
                    moved = True
                    break
    for i in sorted(range(len(slots)), key=lambda i: D[i, owner[i]] + 6.0 * row[i]):   # top up
        if len(out) >= total:
            break
        if free(P[i]):
            put(i)
    return out, yaws


SUBURB_SITES = dict(
    lots=[{"at": (725, 428), "style": "asphalt", "radius_px": 75.0, "sizes": [(36.0, 26.0), (35.0, 25.0)]}],
    exits=[{"from": (690, 772), "via": [(760, 775), (830, 790)], "to": (888, 795)}])


def finish_suburban(m):
    build_sites(m, SUBURB_SITES)
    dry_banks(m)
    real = [e["pts"] for e in m["net"].edges] + m["junctions"].lines()
    m["heights"] = grade_roads(m["heights"], real, [x["pts"] for x in m["exits"]], m["lots"], water=m["water"], floor=2.4)
    m["buildings"], m["building_yaw"] = neighbourhoods(m, house_slots(m, (17.0, 34.0)), 17, 322, 21)
    # one thing in most back gardens
    keep = Keepout(m)
    placements, used = [], []
    kits = ["Shed", "Trampoline", "Swing_Set"]
    for i in range(0, len(m["buildings"]), 5):
        if len(placements) >= 36:
            break
        x, y, w, h, _f = m["buildings"][i]
        yaw = math.radians(m["building_yaw"][i])
        back = np.array([math.sin(yaw), -math.cos(yaw)])
        q = np.array([x + w / 2, y + h / 2]) + back * 10.5
        if keep.road_d(q) < 14.0 or keep.lot_d(q) < 9.0 or keep.water_d(q) < 8.0 or keep.house_d(q) < 3.0:
            continue
        px = [round(float(q[0] / m["mpp"]), 1), round(float(q[1] / m["mpp"]), 1)]
        if not (8 <= px[0] <= IW - 8 and 8 <= px[1] <= IH - 8) or any(math.hypot(px[0] - a, px[1] - b) < 14 for a, b in used):
            continue
        used.append(px)
        placements.append({"kit": kits[len(placements) % 3], "px": px, "yaw": m["building_yaw"][i], "scale": 1.0})
    m["placements"] = placements
    m["ground_px"], m["forest_px"] = fill_land(m, ["park", "field_a", "park", "field_b"], 26, 22, "suburb", 1400)


def edit_net(net, routes, junctions, delete=(), contract=(), reroute=()):
    """Simplifies a knot of junctions: removes unused roads (delete) and shrinks tiny links to one junction (contract).
    reroute: [(edges, via)] takes a second lane out and sends the routes that drove it along `via` instead.
    Edge numbers are those before the edit."""
    for drop, via in reroute:
        for r in routes:
            steps, done = [], False
            for k, d in r["edges"]:
                if k not in drop:
                    steps.append([k, d])
                elif not done:
                    steps.append([via, 0])   # direction set below, once the nodes are merged
                    done = True
            r["edges"] = steps
        delete = list(delete) + list(drop)
    used = {k for r in routes for k, _d in r["edges"]}
    assert not used & set(delete), "a route drives a road that was to be removed: %s" % sorted(used & set(delete))
    parent = list(range(len(net.nodes)))

    def root(n):
        while parent[n] != n:
            n = parent[n]
        return n

    for k in contract:
        parent[root(net.edges[k]["a"])] = root(net.edges[k]["b"])
    groups = {}
    for n in range(len(net.nodes)):
        groups.setdefault(root(n), []).append(n)
    target = {}
    for members in groups.values():
        c = np.mean([net.nodes[n] for n in members], axis=0)
        for n in members:
            target[n] = c
    gone = set(delete) | set(contract)
    mapping, edges = {}, []
    for k, e in enumerate(net.edges):
        if k in gone:
            continue
        a, b = e["a"], e["b"]
        if np.linalg.norm(target[a] - net.nodes[a]) + np.linalg.norm(target[b] - net.nodes[b]) > 0.1:
            line = resample(e["pts"], 1.0, False)[0]
            span = min(30.0, 0.8 * polylen(line))
            e["pts"] = resample(blend_ends(line, target[a], target[b], span), ROUTE_DS, False)[0]
            e["len"] = polylen(e["pts"])
        e["a"], e["b"] = root(a), root(b)
        mapping[k] = len(edges)
        edges.append(e)
    nodes, renum = [], {}
    for e in edges:
        for end in ("a", "b"):
            if e[end] not in renum:
                renum[e[end]] = len(nodes)
                nodes.append(target[e[end]])
            e[end] = renum[e[end]]
    net.nodes, net.edges = nodes, edges
    net.link()
    for r in routes:
        r["edges"] = [[mapping[k], d] for k, d in r["edges"] if k in mapping]
        for i, (k, d) in enumerate(r["edges"]):
            if d == 0:
                e = net.edges[k]
                if i > 0:
                    pk, pd = r["edges"][i - 1]
                    at = net.edges[pk]["b" if pd > 0 else "a"]
                    r["edges"][i][1] = 1 if e["a"] == at else -1
                else:
                    nk, nd = r["edges"][1]
                    at = net.edges[nk]["a" if nd > 0 else "b"]
                    r["edges"][i][1] = 1 if e["b"] == at else -1
    rebuild_routes(net, routes, junctions)
    return mapping


def near_bridges(map_id, reach_m=40.0):
    """A test for points (metres) within reach_m of a bridge span of data/bridges.json: the road there must not move."""
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "bridges.json")
    spans = [(np.array(b["from"], float), np.array(b["to"], float)) for b in json.load(open(path))["bridges"] if b["map"] == map_id]

    def test(q):
        out = np.zeros(len(q), bool)
        for a, b in spans:
            out |= np.linalg.norm(q - (a + np.clip((q - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)[:, None] * (b - a)), axis=1) < reach_m
        return out

    return test


def open_rect(m, target_px, size_m, road_m=10.0, search_px=110, avoid=()):
    """A rectangle of size_m (or a little less) near target_px, lined up with the nearest road. avoid: (centre m, radius)."""
    keep = Keepout(m)
    mpp = m["mpp"]
    road_pts = np.vstack([resample(np.asarray(p, float), 4.0, False)[0] for p in road_lines(m)])
    tree = cKDTree(road_pts)
    offs = sorted(((dx, dy) for dx in range(-search_px, search_px + 1, 8) for dy in range(-search_px, search_px + 1, 8)),
                  key=lambda o: o[0] * o[0] + o[1] * o[1])
    for f in (1.0, 0.85, 0.7, 0.55):
        w, h = size_m[0] * f, size_m[1] * f
        for dx, dy in offs:
            c = np.array([target_px[0] + dx, target_px[1] + dy], float) * mpp
            j = int(tree.query(c)[1])
            u = road_pts[min(j + 1, len(road_pts) - 1)] - road_pts[max(j - 1, 0)]
            u /= max(np.linalg.norm(u), 1e-6)
            v = np.array([-u[1], u[0]])
            if any(np.linalg.norm(c - ac) < ar + 0.5 * math.hypot(w, h) for ac, ar in avoid):
                continue
            corners = [c - u * w / 2 - v * h / 2, c + u * w / 2 - v * h / 2, c + u * w / 2 + v * h / 2, c - u * w / 2 + v * h / 2]
            poly = [[round(float(p[0] / mpp), 1), round(float(p[1] / mpp), 1)] for p in corners]
            if keep.poly_px(poly, road_m=road_m):
                return poly, (c, 0.5 * math.hypot(w, h))
    print("  no room for a rectangle near %s" % (target_px,))
    return None, None


CITY_MAX_BUILDINGS = 420


def city_blocks(m, centre, reserved, rng):
    """Buildings in rows along the streets, facing them, with further rows behind; taller towards the centre.
    Kept apart so that each may be turned to any angle and still leave 3 m to its neighbours."""
    keep = Keepout(dict(m, buildings=None))
    W, H = IW * m["mpp"], IH * m["mpp"]
    out, yaws, placed = [], [], []
    slots = house_slots(m, (19.0, 45.0, 71.0), step=3.0)
    slots.sort(key=lambda sl: (sl[3], float(np.hypot(*(sl[0] - centre))) if sl[3] else 0.0))   # every street front first, then the blocks behind, from the centre outwards
    for c, f, u, row in slots:
        dist_c = float(np.hypot(*(c - centre)))
        if len(out) >= CITY_MAX_BUILDINGS:   # a phone draws these
            break
        long_m, short_m = round(float(rng.uniform(16.0, 18.5)), 1), round(float(rng.uniform(13.5, 15.0)), 1)
        r = 0.5 * math.hypot(long_m, short_m)
        if not (r + 2 < c[0] < W - r - 2 and r + 2 < c[1] < H - r - 2):
            continue
        if keep.road_d(c) < r + 7.4 or keep.lot_d(c) < r + 3.0 or (keep.water.any() and keep.water_d(c) < r + 3.0):
            continue
        if any((c[0] - q[0]) ** 2 + (c[1] - q[1]) ** 2 < (r + qr + 3.1) ** 2 for q, qr in placed):
            continue
        if any(np.hypot(*(c - q)) < r + qr + 1.0 for q, qr in reserved):
            continue
        floors = int(round(2 + 14 * math.exp(-dist_c / 330.0) + float(rng.uniform(0, 2))))
        placed.append((c, r))
        out.append(house_box(c, u, long_m, short_m) [:4] + [floors])
        yaws.append(yaw_of(f))
    return out, yaws


CITY_SITES = dict(
    lots=[{"at": (377, 1135), "style": "asphalt", "radius_px": 80.0},
          {"at": (452, 930), "style": "asphalt", "radius_px": 110.0}],
    exits=[{"from": (792, 1661), "end": True, "via": [(840, 1712)], "to": (888, 1752)},
           {"from": (78, 422), "via": [(42, 424)], "to": (0, 430)}])


def finish_city(m):
    net, routes, junctions = m["net"], m["routes"], m["junctions"]
    # the knot by the north bridge: the unused links go, the tiny ones become single junctions
    edit_net(net, routes, junctions, delete=[14, 26, 38], contract=[32, 24, 27, 28], reroute=[([31, 37], 25)])
    clean_roads(net, routes, junctions, frozen=near_bridges("city"))
    m["roads"] = [e["pts"] for e in net.edges]
    build_sites(m, CITY_SITES)
    dry_banks(m)
    real = m["roads"] + junctions.lines()
    m["heights"] = grade_roads(m["heights"], real, [x["pts"] for x in m["exits"]], m["lots"], water=m["water"], floor=2.4)
    # open spaces first: the main square, the park and small car parks; the blocks fill the rest
    ground, reserved = [], []
    wanted = [("plaza", (420, 930), (54.0, 46.0)), ("park", (690, 500), (84.0, 70.0)), ("parking", (250, 830), (34.0, 24.0)),
              ("parking", (600, 1080), (34.0, 24.0)), ("parking", (300, 1300), (34.0, 24.0)), ("parking", (420, 230), (34.0, 24.0))]
    for kind, at, size in wanted:
        poly, spot = open_rect(m, at, size, road_m=9.0, search_px=130 if kind == "plaza" else 110, avoid=reserved)
        if poly:
            ground.append({"type": kind, "px": poly})
            reserved.append(spot)
    centre = np.vstack([e["pts"] for e in net.edges]).mean(axis=0)
    m["buildings"], m["building_yaw"] = city_blocks(m, centre, reserved, np.random.default_rng(7001))
    park = next((g for g in ground if g["type"] == "park"), None)
    groves = []
    if park:
        c = np.mean(park["px"], axis=0)
        groves.append({"biome": "street", "density_per_km2": 2600, "px": [[round(float(c[0] + (x - c[0]) * 0.9), 1), round(float(c[1] + (y - c[1]) * 0.9), 1)] for x, y in park["px"]]})
    more_ground, more_groves = fill_land(m, ["field_a", "field_b"], 12, 18, "street", 1500, max_r=60.0,
                                         taken=[(g["px"], 4.0) for g in ground])
    m["ground_px"], m["forest_px"], m["placements"] = ground + more_ground, groves + more_groves, []


def shore_areas(m, count, size_m=20.0, taken=()):
    """Sand on the beaches: round patches between a road and the sea, spread along the coast."""
    keep = Keepout(m)
    mpp = m["mpp"]
    X, Y = grid_coords()
    cells = np.stack([X.ravel(), Y.ravel()], axis=1)
    ok = (~m["water"].ravel()) & (keep.water_d(cells) < 9.0) & (keep.road_d(cells) > 20.0) & (keep.road_d(cells) < 90.0) & (keep.house_d(cells) > 14.0)
    pts = cells[ok]
    out = []
    while len(pts) and len(out) < count:
        c = pts[int(np.argmin(keep.road_d(pts) + 0.2 * keep.lot_d(pts).clip(0, 200)))]
        for f in (1.0, 0.8, 0.6):
            poly = blob(c[0] / mpp, c[1] / mpp, size_m * f * 1.2 / mpp, size_m * f * 0.8 / mpp, n=11, wob=0.22)
            if keep.poly_px(poly, road_m=10.5, water_m=0.0):
                out.append({"type": "sand", "px": poly})
                break
        pts = pts[np.linalg.norm(pts - c, axis=1) > 95.0]
    return out


COASTAL_SITES = dict(
    lots=[{"at": (272, 765), "style": "asphalt", "radius_px": 90.0},
          {"at": (398, 1301), "style": "asphalt", "radius_px": 90.0}],
    exits=[{"from": (178, 59), "end": True, "to": (172, 0), "open_m": 27.0},
           {"from": (773, 1774), "end": True, "to": (781, 1797), "open_m": 30.0}])


def finish_coastal(m):
    build_sites(m, COASTAL_SITES)
    dry_banks(m)
    real = [e["pts"] for e in m["net"].edges] + m["junctions"].lines()
    graded = grade_roads(m["heights"], real, [x["pts"] for x in m["exits"]], m["lots"], near_m=18.0, floor=2.4, cross_m=70.0)
    # the sea stays wherever the bank beside a road allows it
    m["water"] = m["water"] & (graded <= 0.5)
    m["heights"] = np.where(m["water"], np.minimum(m["heights"], graded), np.maximum(graded, 2.2))
    soften_banks(m)
    keep = Keepout(m)
    slots = [sl for sl in house_slots(m, (23.0, 41.0)) if keep.water_d(sl[0]) < 75.0]
    m["buildings"], m["building_yaw"] = neighbourhoods(m, slots, 7, 34, 5, gap_m=16.4, reach_m=60.0, road_m=22.0)
    # models: a shack by each car park, jetties on the shore, boats off them
    keep = Keepout(m)
    mpp = m["mpp"]
    placements, used = [], []
    for o in m["lots"]:
        spot = fit_spot(m, keep, o["c"][0] / mpp, o["c"][1] / mpp, used, road_m=15.0, search=90)
        if spot:
            placements.append({"kit": "Seafood_Shack", "px": spot, "yaw": o["yaw"], "scale": 1.0})
            used.append(spot)
    X, Y = grid_coords()
    cells = np.stack([X.ravel(), Y.ravel()], axis=1)
    land_d = ndimage.distance_transform_edt(m["water"]).ravel() * CELL_PX * mpp
    inside = (cells[:, 0] > 10) & (cells[:, 1] > 10) & (cells[:, 0] < IW * mpp - 10) & (cells[:, 1] < IH * mpp - 10)
    road_d = keep.road_d(cells)
    for kit, off_lo, off_hi, count in (("Jetty_Section", 2.0, 5.0, 4), ("Fishing_Boat", 12.0, 30.0, 6)):
        pool = cells[inside & (land_d > off_lo) & (land_d < off_hi) & (road_d > 16.0) & (road_d < 110.0)]
        for _ in range(count):
            if not len(pool):
                break
            c = pool[int(np.argmin(keep.road_d(pool)))]
            a, b = int(c[1] / (CELL_PX * mpp)), int(c[0] / (CELL_PX * mpp))
            gy, gx = np.gradient(ndimage.gaussian_filter(m["water"].astype(float), 3))
            placements.append({"kit": kit, "px": [round(float(c[0] / mpp), 1), round(float(c[1] / mpp), 1)],
                               "yaw": yaw_of((gx[a, b], gy[a, b])) if math.hypot(gx[a, b], gy[a, b]) > 1e-9 else 0.0, "scale": 1.0})
            pool = pool[np.linalg.norm(pool - c, axis=1) > 110.0]
    m["placements"] = placements
    sand = shore_areas(m, 9)
    ground, forest = fill_land(m, ["field_a", "park", "field_b", "park"], 12, 30, "palm", 1100, max_r=55.0,
                               taken=[(g["px"], 4.0) for g in sand])
    m["ground_px"], m["forest_px"] = sand + ground, forest


def path_area(m, keep, points_m, width_m=5.0, road_m=10.5):
    """A thin winding polygon (a dirt track) along points, cut off where it would reach a road, lot or water."""
    line = resample(spline(np.asarray(points_m, float), False), 6.0, False)[0]
    ok = (keep.road_d(line) >= road_m) & (keep.lot_d(line) >= 4.0)
    if keep.water.any():
        ok &= keep.water_d(line) >= 4.0
    W, H = IW * m["mpp"], IH * m["mpp"]
    ok &= (line[:, 0] > 4) & (line[:, 1] > 4) & (line[:, 0] < W - 4) & (line[:, 1] < H - 4)
    best, run = (0, 0), None
    for i, good in enumerate(list(ok) + [False]):
        if good and run is None:
            run = i
        elif not good and run is not None:
            if i - run > best[1] - best[0]:
                best = (run, i)
            run = None
    line = line[best[0]:best[1]]
    if len(line) < 6:
        return None
    d = np.gradient(line, axis=0)
    d /= np.maximum(np.linalg.norm(d, axis=1), 1e-9)[:, None]
    n = np.stack([-d[:, 1], d[:, 0]], axis=1) * width_m / 2.0
    ring = np.vstack([line + n, (line - n)[::-1]])
    return [[round(float(x / m["mpp"]), 1), round(float(y / m["mpp"]), 1)] for x, y in ring]


def open_spots(m, keep, count, min_room_m, apart_m):
    """The most open places of a map, spread apart (metres)."""
    X, Y = grid_coords()
    cells = np.stack([X.ravel(), Y.ravel()], axis=1)
    room = np.minimum(keep.road_d(cells), keep.lot_d(cells) + 8.0)
    if keep.water.any():
        room = np.minimum(room, keep.water_d(cells) + 8.0)
    room = np.minimum(room, np.minimum(np.minimum(X, IW * m["mpp"] - X), np.minimum(Y, IH * m["mpp"] - Y)).ravel())
    room = np.minimum(room, 70.0)
    gy, gx = np.gradient(m["heights"] * 1.15, CELL_PX * MPP)
    room = np.where(np.hypot(gx, gy).ravel() > 0.3, 0.0, room)
    ok = np.where(room >= min_room_m)[0]
    if not len(ok):
        return []
    out = [cells[ok[int(np.argmax(room[ok]))]]]
    far = np.linalg.norm(cells[ok] - out[0], axis=1)
    while len(out) < count:   # each next one as far from the others as it can be
        i = int(np.argmax(far))
        if far[i] < apart_m:
            break
        out.append(cells[ok[i]])
        far = np.minimum(far, np.linalg.norm(cells[ok] - out[-1], axis=1))
    return out


DIRT_SITES = dict(
    lots=[{"at": (508, 1285), "style": "gravel", "radius_px": 80.0}],
    exits=[{"from": (790, 1292), "dir": (1, -0.2), "via": [(840, 1284)], "to": (888, 1284)},
           {"from": (541, 1459), "dir": (-0.1, 1), "via": [(544, 1560), (554, 1680)], "to": (556, 1797)}])


def finish_dirt_rally(m):
    build_sites(m, DIRT_SITES)
    real = [e["pts"] for e in m["net"].edges] + m["junctions"].lines()
    m["heights"] = grade_roads(m["heights"], real, [x["pts"] for x in m["exits"]], m["lots"], near_m=18.0, floor=3.5, cross_m=70.0)
    soften_banks(m)
    keep = Keepout(m)
    mpp = m["mpp"]
    # farmyards on the most open ground, each with a track to the nearest road
    placements, used, tracks = [], [], []
    road_pts = np.vstack([resample(np.asarray(p, float), 3.0, False)[0] for p in real])
    road_tree = cKDTree(road_pts)
    farms = open_spots(m, keep, 4, 30.0, 190.0)
    for n, c in enumerate(farms):
        yaw = yaw_of(road_pts[int(road_tree.query(c)[1])] - c)
        for kit, off in (("Farmhouse", (0, 0)), ("Grain_Silo", (15, -6)), ("Stacked_Bales", (-14, 8)), ("Tractor", (6, 15))):
            spot = fit_spot(m, keep, (c[0] + off[0]) / mpp, (c[1] + off[1]) / mpp, used, road_m=15.0, search=40)
            if spot:
                placements.append({"kit": kit, "px": spot, "yaw": yaw, "scale": 1.0})
                used.append(spot)
        q = road_pts[int(road_tree.query(c)[1])]
        mid = (c + q) / 2.0 + np.array([-(q - c)[1], (q - c)[0]]) * (0.18 if n % 2 else -0.18)
        away = c + (c - q) / max(np.linalg.norm(c - q), 1e-9) * 55.0
        for pts in ([c + (q - c) * 0.12, mid, q], [c + (c - q) * 0.1, away]):
            poly = path_area(m, keep, pts)
            if poly:
                tracks.append({"type": "dirt_path", "px": poly})
    # bales left out in the fields
    for c in open_spots(dict(m, heights=m["heights"]), keep, 16, 18.0, 85.0):
        if len(placements) >= 28:
            break
        px = [c[0] / mpp, c[1] / mpp]
        if all(math.hypot(px[0] - a, px[1] - b) * mpp > 45.0 for a, b in used):
            spot = [round(float(px[0]), 1), round(float(px[1]), 1)]
            placements.append({"kit": "Stacked_Bales", "px": spot, "yaw": float((len(placements) * 47) % 180), "scale": 1.0})
            used.append(spot)
    m["placements"] = placements
    ground, forest = fill_land(m, ["field_a", "field_b", "field_b", "field_a"], 30, 20, "pine", 1300, max_r=62.0,
                               )
    def on_track(a):
        return any(point_in_area(q, a["px"]) for t in tracks for q in t["px"])

    ground = [g for g in ground if not on_track(g)]
    forest = [g for g in forest if not on_track(g)]
    m["ground_px"], m["forest_px"] = ground + tracks, forest


def point_in_area(q, poly):
    x, y = q
    inside = False
    for (x1, y1), (x2, y2) in zip(poly, poly[1:] + poly[:1]):
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
            inside = not inside
    return inside


def straights(m, length_m=80.0, count=3, depth_m=14.0, gap_m=23.0, taken=()):
    """Places beside long straights for spectator banks: (centre, along, away from the road)."""
    keep = Keepout(m)
    mpp = m["mpp"]
    W, H = IW * mpp, IH * mpp
    cands = []
    for e in m["net"].edges:
        line = resample(e["pts"], 4.0, False)[0]
        half = int(length_m / 8.0)
        for i in range(half, len(line) - half, 3):
            a, b = line[i - half], line[i + half]
            u = (b - a) / max(np.linalg.norm(b - a), 1e-9)
            bend = np.abs((line[i - half:i + half + 1] - a) @ np.array([-u[1], u[0]])).max()
            if bend > 4.0:
                continue
            for side in (-1.0, 1.0):
                n = np.array([-u[1], u[0]]) * side
                c = line[i] + n * gap_m
                q = rect_points(c, u, n, length_m * 0.8, depth_m, 3.0)
                if q[:, 0].min() < 8 or q[:, 1].min() < 8 or q[:, 0].max() > W - 8 or q[:, 1].max() > H - 8:
                    continue
                if keep.road_d(q).min() < 13.0 or keep.lot_d(q).min() < 5.0:
                    continue
                cands.append((bend, c, u, n))
    out = []
    for _bend, c, u, n in sorted(cands, key=lambda x: (x[0], x[1][0])):
        if len(out) < count and all(np.linalg.norm(c - o[0]) > length_m + 60.0 for o in out) and all(np.linalg.norm(c - t) > 70.0 for t in taken):
            out.append((c, u, n))
    return out


def raise_banks(m, banks, length_m=64.0, height_m=3.5):
    X, Y = grid_coords()
    cells = np.stack([X.ravel(), Y.ravel()], axis=1)
    road_d = cKDTree(np.vstack([resample(np.asarray(p, float), 2.0, False)[0] for p in road_lines(m)])).query(cells)[0]
    h = m["heights"].ravel().copy()
    for c, u, n in banks:
        rel = cells - c
        a, b = rel @ u, rel @ n
        rise = height_m * smoothstep((length_m / 2 + 8.0 - np.abs(a)) / 12.0) * smoothstep((b + 9.0) / 14.0) * smoothstep((24.0 - b) / 12.0)
        h += rise * smoothstep((road_d - 13.0) / 8.0)
    m["heights"] = h.reshape(m["heights"].shape)


def finish_closed_circuit(m):
    mpp = m["mpp"]
    lap = next(r for r in m["routes"] if r["id"] == "closed_circuit_lap")["points"]
    start = lap[0]
    build_sites(m, dict(lots=[{"at": (start[0] / mpp, start[1] / mpp), "style": "asphalt", "radius_px": 260.0, "sizes": [(44.0, 30.0), (38.0, 27.0)]}]))
    real = [e["pts"] for e in m["net"].edges] + m["junctions"].lines()
    m["heights"] = grade_roads(m["heights"], real, [], m["lots"], near_m=18.0, floor=3.5, cross_m=70.0)
    soften_banks(m)
    lot = m["lots"][0]
    keep = Keepout(m)
    placements, used = [], []

    def put(kit, q, face, search=60, road_m=17.0, scale=1.0):
        spot = fit_spot(m, keep, q[0] / mpp, q[1] / mpp, used, road_m=road_m, search=search)
        if spot:
            at = np.array(spot) * mpp
            f = face - at
            placements.append({"kit": kit, "px": spot, "yaw": yaw_of(f / max(np.linalg.norm(f), 1e-9)), "scale": scale})
            used.append(spot)

    # pit building and tower between the car park and the lap's start line
    t = lap[1] - lap[0]
    t /= np.linalg.norm(t)
    side = np.array([-t[1], t[0]])
    if np.dot(lot["c"] - start, side) < 0:
        side = -side
    put("Pit_Building", start + side * 19.0, start, road_m=17.0)
    put("Control_Tower", start + side * 20.0 + t * 24.0, start, road_m=15.0)
    for off in ((-26.0, -12.0), (-26.0, 4.0), (26.0, -12.0), (26.0, 4.0)):
        put("Tent_Paddock", lot["c"] + lot["u"] * off[0] + lot["n"] * off[1], lot["c"], search=80, road_m=15.0)
    areas, reserved = [], [(lot["c"], 0.5 * math.hypot(lot["w"], lot["d"]) + 4.0)]
    reserved += [(np.array(p) * mpp, 15.0) for p in used]
    for kind, size in (("paddock", (52.0, 34.0)), ("parking", (44.0, 26.0))):
        poly, spot = open_rect(m, (lot["c"] + lot["n"] * 30.0) / mpp, size, road_m=10.5, search_px=200, avoid=reserved)
        if poly:
            areas.append({"type": kind, "px": poly})
            reserved.append(spot)
    banks = straights(m, taken=[lot["c"]] + [np.mean(a["px"], axis=0) * mpp for a in areas])
    raise_banks(m, banks)
    soften_banks(m)
    keep = Keepout(m)
    for c, u, n in banks:
        corners = [c - u * 32 - n * 7, c + u * 32 - n * 7, c + u * 32 + n * 7, c - u * 32 + n * 7]
        poly = [[round(float(p[0] / mpp), 1), round(float(p[1] / mpp), 1)] for p in corners]
        if keep.poly_px(poly, road_m=10.5):
            areas.append({"type": "plaza", "px": poly})   # the spectator bank
        put("Sponsor_Arch_Panel", c + n * 16.0, c - n * 30.0, road_m=15.0)
    m["placements"] = placements
    ground, forest = fill_land(m, ["field_a", "park", "field_b", "park"], 18, 24, "sparse", 900, max_r=58.0,
                               taken=[(a["px"], 2.0) for a in areas])
    m["ground_px"], m["forest_px"] = areas + ground, forest


# Each entry runs after the plan events are in: lots, exit roads, grading, buildings and the new keys of one map.
FINISH = {"mountain_pass": finish_mountain_pass, "suburban": finish_suburban, "city": finish_city, "coastal": finish_coastal,
          "dirt_rally": finish_dirt_rally, "closed_circuit": finish_closed_circuit}


# --------------------------------------------------------------------------- writers
def encode_height16(h, lo, hi):
    v = np.clip((h - lo) / (hi - lo), 0, 1)
    v16 = (v * 65535.0 + 0.5).astype(np.uint16)
    rgb = np.zeros((GH, GW, 3), np.uint8)
    rgb[..., 0] = (v16 >> 8).astype(np.uint8)    # high byte
    rgb[..., 1] = (v16 & 255).astype(np.uint8)   # low byte
    return Image.fromarray(rgb, "RGB")


def hillshade(h):
    gy, gx = np.gradient(ndimage.zoom(h, 2, order=1))
    shade = np.clip(0.5 + 0.5 * (-gx * 0.7 - gy * 0.7) / 2.5, 0, 1)
    return shade


def minimap(m, hmin, hmax):
    sc = 2   # minimap = half the image size (444 x 899)
    w, hgt = IW // 2, IH // 2
    hz = ndimage.zoom(m["heights"], (hgt / GH, w / GW), order=1)
    wz = ndimage.zoom(m["water"].astype(float), (hgt / GH, w / GW), order=0) > 0.5
    shade = hillshade(m["heights"])
    shade = ndimage.zoom(shade, (hgt / shade.shape[0], w / shade.shape[1]), order=1)
    t = np.clip((hz - hmin) / max(hmax - hmin, 1), 0, 1)
    base = np.stack([0.80 - 0.25 * t, 0.77 - 0.18 * t, 0.62 - 0.15 * t], axis=-1)   # parchment, darker with height
    img = base * (0.72 + 0.4 * shade[..., None])
    img[wz] = np.array([0.45, 0.68, 0.85])
    im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(im)
    for lot in m.get("lots", []):
        d.polygon([(float(p[0]) / MPP / sc, float(p[1]) / MPP / sc) for p in lot["corners"]], fill=(96, 88, 80))
    for x in m.get("exits", []):
        d.line([(float(x_) / MPP / sc, float(y_) / MPP / sc) for x_, y_ in x["pts"]], fill=(125, 112, 100), width=3)
    for road in m["roads"] + m["junctions"].lines():
        d.line([(float(x) / MPP / sc, float(y) / MPP / sc) for x, y in road], fill=(60, 50, 45), width=3)
    for b in m["buildings"]:
        d.rectangle([b[0] / MPP / sc, b[1] / MPP / sc, (b[0] + b[2]) / MPP / sc, (b[1] + b[3]) / MPP / sc], fill=(30, 30, 34))
    return im


def keep_raw(path):
    """Godot import type 'Keep File': the PNG is shipped byte-for-byte (the heightmap must stay lossless)."""
    with open(path + ".import", "w") as f:
        f.write("[remap]" + chr(10) + chr(10) + 'importer="keep"' + chr(10))


def write_map(mid, m):
    global MPP
    MPP = m["mpp"]
    h = m["heights"]
    lo, hi = float(min(h.min(), -12.0)), float(max(h.max(), 20.0))
    for suffix, img in (("_height.png", encode_height16(h, lo, hi)),
                        ("_water.png", Image.fromarray((m["water"] * 255).astype(np.uint8), "L")),
                        ("_minimap.png", minimap(m, lo, hi))):
        path = os.path.join(OUT, mid + suffix)
        img.save(path)
        keep_raw(path)
    px = lambda a: [[round(float(x) / MPP, 1), round(float(y) / MPP, 1)] for x, y in a]
    routes = []
    for r in m["routes"]:
        total, radius = route_stats(r["points"], r["closed"])
        entry = dict(id=r["id"], name=r["name"], mode=r["mode"], closed=r["closed"], points_px=px(r["points"]), tiers=r["tiers"],
                     edges=r["edges"], length_m=round(total, 1), min_radius_m=round(radius, 1))
        if "laps" in r:
            entry["laps"] = r["laps"]
        routes.append(entry)
        print("  route %-20s %-7s %6.0f m  min radius %5.1f m  %d pts" % (r["id"], r["mode"], total, radius, len(r["points"])))
    roads_px = [px(r) for r in m["roads"]]
    net, junctions = m["net"], m["junctions"]
    graph = dict(nodes=px(net.nodes), edges=[[e["a"], e["b"]] for e in net.edges])
    areas = [dict(node=nd, px=px([net.nodes[nd]])[0], radius_m=round(r, 1)) for nd, r in sorted(junctions.reach.items())]
    doc = dict(
        _comment="DRIFTLINE map pack (generated by tools/gen_map_pack.py). Coordinates are image pixels; metres = px * metres_per_pixel.",
        id=mid, name=m["name"], environment=m["environment"], surface=m["surface"], modes=m["modes"], night=m["night"],
        image_px=[IW, IH], grid=dict(cols=GW, rows=GH, cell_px=CELL_PX), metres_per_pixel=MPP,
        height_range_m=[round(lo, 2), round(hi, 2)], vertical_exaggeration=1.15, water_level_m=SEA,
        road_width_m=ROAD_W,
        files=dict(heightmap=mid + "_height.png", water=mid + "_water.png", minimap=mid + "_minimap.png"),
        minimap_scale=0.5,
        roads_px=roads_px, graph=graph, junctions=areas, turns_px=[px(t) for t in junctions.lines()], routes=routes, buildings_px=[[round(b[0] / MPP, 1), round(b[1] / MPP, 1), round(b[2] / MPP, 1), round(b[3] / MPP, 1), b[4]] for b in m["buildings"]], trees=m["trees"])
    doc["areas"] = PLAN[mid]["areas"]
    doc["landmarks"] = PLAN[mid]["landmarks"]
    if m.get("new_edges"):
        doc["new_edges"] = m["new_edges"]
    if m.get("pursuit"):
        doc["pursuit"] = m["pursuit"]
        doc["bridges_px"] = px(m["bridges"]) if m["bridges"] else []
    if m.get("lots") is not None:
        doc["parking_lots"] = [dict(px=px(o["corners"]), entrance_px=px([o["entrance"]])[0], yaw=o["yaw"], bays=o["bays"],
                                    style=o["style"]) for o in m["lots"]]
    if m.get("exits") is not None:
        out = []
        for x in m["exits"]:
            line = px(x["pts"])
            line[-1] = [min(max(line[-1][0], 0.0), float(IW)), min(max(line[-1][1], 0.0), float(IH))]
            out.append(dict(px=line, barrier_px=px([x["barrier"]])[0], barrier_yaw=x["barrier_yaw"]))
        doc["exit_roads"] = out
    for opt_key in ("building_yaw", "ground_px", "forest_px", "placements"):
        if opt_key in m and m[opt_key] is not None:
            doc[opt_key] = m[opt_key]
    with open(os.path.join(OUT, mid + ".json"), "w") as f:
        json.dump(doc, f, separators=(",", ":"))
    print("wrote %s.json" % mid)


README = """DRIFTLINE map pack
==================
Six portrait maps (about 1:2) recreating the plan's contour maps. Generated by tools/gen_map_pack.py
(deterministic; re-run the script to regenerate). Needs numpy, scipy, Pillow. Roads, routes and water are traced from
map-reference/proposed-map.png by tools/trace_reference.py (needs scikit-image too).

Maps: mountain_pass, city, suburban, closed_circuit, coastal, dirt_rally

Per map (<id>):
  <id>.json          map definition (below)
  <id>_height.png    16-bit heightmap, 296 x 599 cells. Stored as RGB so any loader reads it losslessly:
                     value16 = R * 256 + G; height_m = height_range_m[0] + value16 / 65535 * (range[1] - range[0]).
  <id>_water.png     8-bit mask, 296 x 599, 255 = water
  <id>_minimap.png   444 x 899 colour minimap (half the image size, minimap_scale = 0.5), own colours per map, drawn by tools/make_map_previews.py

JSON fields (all coordinates are IMAGE PIXELS, x right / y down; metres = px * metres_per_pixel):
  image_px           [888, 1797]
  grid               {cols: 296, rows: 599, cell_px: 3}   one heightmap cell = 3 image px
  metres_per_pixel   scale (the source art had none; set per map in MPP_BY_MAP)
  height_range_m     metres mapped to the 16-bit range
  vertical_exaggeration  multiplies heights in game so hills read from the high camera
  water_level_m      flat water plane height
  road_width_m       road width (the terrain is flattened under roads)
  surface            asphalt | dirt (surface of the roads; off-road is always dirt)
  environment        city | track | dirt | mountain (MAP-01 access rules)
  roads_px           [[ [x,y], ... ], ...] one polyline per graph edge (the shape of the road, control points 4 m apart)
  graph              {nodes: [[x,y]], edges: [[a,b]]}: junctions and dead ends; edge k joins them along roads_px[k]
  junctions          [{node, px, radius_m}]: the paved area of each junction a route turns at
  turns_px           [[ [x,y], ... ], ...] the paved turns, road width, covering every turn any event drives
  routes             [{id, name, mode circuit|sprint, closed, edges [[edge, 1|-1]], points_px (made from those edges),
                       laps, tiers, length_m, min_radius_m}]
  buildings_px       [[x, y, w, h, floors], ...] footprints (city: floors by distance to centre; suburban and coastal: houses)
  trees              {density_per_km2, biome (sparse|palm|pine|street|suburb)}
  areas, landmarks   [{name, px}] labels and landmark positions
  new_edges          (coastal, closed_circuit) edge indices of the roads added from tools/map_plan.json; on
                     Coastal the heights are cut and filled along them (at most 8 % in game)
  parking_lots       [{px: 4 corners, entrance_px, yaw, bays, style asphalt|gravel|lookout}]; yaw points from the
                     entrance into the lot (0 = +y, clockwise seen from above); bays line the back and side edges
  exit_roads         [{px: [[x,y], ...], barrier_px, barrier_yaw}]: scenery roads to the map border, 14 m wide, not
                     part of graph or routes; barrier_yaw is the way the ROAD CLOSED board faces
  building_yaw       degrees per entry of buildings_px (0 = front faces +y, clockwise seen from above)
  ground_px          [{type, px}] ground areas; forest_px [{biome, density_per_km2, px}]
  placements         [{kit, px, yaw, scale}] models of assets/map_kits/
  pursuit            (city, suburban) {time_limit_s}: Police Pursuit drives the same graph
  bridges_px         (city, suburban) centre of every stretch of road over water

Roads and routes come from one graph per map: corners are eased and sharpened once, on the edges; a route is its
edges joined by turns of at least 13 m radius. New events, roads and labels of the plan are in tools/map_plan.json.
Sprint = A to B (first to last point), circuit = closed lap. Coastal and Closed Circuit have one route each.
Dirt Rally is for Touring and Import, Tier F to C only (MAP-01); route "tiers" lists the tier range.
"""


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    maps = make_maps()
    for mid in ["mountain_pass", "city", "suburban", "closed_circuit", "coastal", "dirt_rally"]:
        print(mid)
        m = maps[mid]
        MPP = m["mpp"]
        m["routes"] = m["routes"] + plan_events(mid, m["net"], m["junctions"])
        if mid in FINISH:
            FINISH[mid](m)
        for r in m["routes"]:
            if r["mode"] not in m["modes"]:
                m["modes"] = m["modes"] + [r["mode"]]
        write_map(mid, m)
    with open(os.path.join(OUT, "README.txt"), "w") as f:
        f.write(README)
    print("done")
