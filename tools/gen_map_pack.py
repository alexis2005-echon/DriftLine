"""Generates the DRIFTLINE map pack (six maps) into data/maps/driftline_map_pack/.

The six maps recreate the plan's contour maps procedurally (the original art had no scale and no data):
Mountain Pass, City (river crossing), Suburban, Closed Circuit, Coastal, Dirt Rally.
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

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "maps", "driftline_map_pack")
GW, GH = 296, 599            # heightmap grid
CELL_PX = 3                  # image pixels per grid cell
IW, IH = GW * CELL_PX, GH * CELL_PX   # 888 x 1797 image pixels
MPP = 1.0                    # metres per pixel (all six maps; the JSON carries it per map)
ROAD_W = 14.0
SEA = 0.0                    # water level (m)


# --------------------------------------------------------------------------- splines / geometry
def cr(p0, p1, p2, p3, t):
    t2, t3 = t * t, t * t * t
    return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)


def spline(points, closed, per=24):
    p = np.asarray(points, dtype=float)
    n = len(p)
    out = []
    segs = n if closed else n - 1
    for j in range(segs):
        p0 = p[(j - 1) % n] if closed else p[max(j - 1, 0)]
        p1 = p[j]
        p2 = p[(j + 1) % n] if closed else p[j + 1]
        p3 = p[(j + 2) % n] if closed else p[min(j + 2, n - 1)]
        for k in range(per):
            out.append(cr(p0, p1, p2, p3, k / per))
    if not closed:
        out.append(p[-1])
    return np.array(out)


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
    d = np.roll(s, -1, axis=0) - np.roll(s, 1, axis=0) if closed else np.gradient(s, axis=0)
    ang = np.arctan2(d[:, 1], d[:, 0])
    ds = total / (n if closed else n - 1)
    k = np.zeros(n)
    for i in range(n):
        a = ang[(i - 2) % n] if closed else ang[max(i - 2, 0)]
        b = ang[(i + 2) % n] if closed else ang[min(i + 2, n - 1)]
        k[i] = abs((b - a + math.pi) % (2 * math.pi) - math.pi) / (4 * ds)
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


# --------------------------------------------------------------------------- graph maps (city, suburban)
class Graph:
    def __init__(self):
        self.nodes = {}     # id -> (x,y)
        self.edges = set()  # (a,b) a<b
        self.bridges = set()

    def add_edge(self, a, b):
        self.edges.add((min(a, b), max(a, b)))

    def adj(self):
        m = {n: [] for n in self.nodes}
        for a, b in self.edges:
            m[a].append(b)
            m[b].append(a)
        return m

    def length(self, a, b):
        return float(np.linalg.norm(np.array(self.nodes[a]) - np.array(self.nodes[b])))

    def path_between(self, src, dst, forbid=()):
        adj = self.adj()
        dist = {src: 0.0}
        prev = {}
        pq = [(0.0, src)]
        while pq:
            d, u = heappop(pq)
            if u == dst:
                break
            if d > dist.get(u, 1e18):
                continue
            for v in adj[u]:
                if v in forbid:
                    continue
                nd = d + self.length(u, v)
                if nd < dist.get(v, 1e18):
                    dist[v] = nd
                    prev[v] = u
                    heappush(pq, (nd, v))
        if dst not in prev and src != dst:
            return None
        path = [dst]
        while path[-1] != src:
            path.append(prev[path[-1]])
        return path[::-1]

    def path_length(self, path):
        return sum(self.length(path[i], path[i + 1]) for i in range(len(path) - 1))

    def points(self, path):
        return [self.nodes[n] for n in path]


def build_city(rng):
    g = Graph()
    cols, rows, sx, sy, x0, y0 = 8, 16, 92.0, 92.0, 80.0, 220.0
    # river: a diagonal band from the upper left to the lower right
    ax, ay, bx, by = 0.0, 520.0, 888.0, 1330.0
    L = math.hypot(bx - ax, by - ay)

    def signed(x, y):
        return ((x - ax) * (by - ay) - (y - ay) * (bx - ax)) / L

    half = 46.0
    for j in range(rows):
        for i in range(cols):
            x, y = x0 + i * sx, y0 + j * sy
            if abs(signed(x, y)) > half + 8:
                g.nodes[j * cols + i] = (x, y)
    ids = {(i, j): j * cols + i for j in range(rows) for i in range(cols) if j * cols + i in g.nodes}
    bridge_rows = [-10]
    for (i, j), n in ids.items():
        for di, dj in ((1, 0), (0, 1)):
            m = ids.get((i + di, j + dj))
            if m is None:
                continue
            (xa, ya), (xb, yb) = g.nodes[n], g.nodes[m]
            crosses = any(abs(signed(xa + (xb - xa) * t, ya + (yb - ya) * t)) < half for t in np.linspace(0, 1, 12))
            if crosses:
                if di == 1 and j in bridge_rows:
                    g.add_edge(n, m)
                    g.bridges.add((min(n, m), max(n, m)))
                continue
            g.add_edge(n, m)
    # bridges: two-step spans across the river on chosen rows
    for (i, j), n in ids.items():
        m = ids.get((i + 2, j))
        if m is None or len(g.bridges) >= 3 or any(abs(j - bj) < 3 for bj in bridge_rows):
            continue
        (xa, ya), (xb, yb) = g.nodes[n], g.nodes[m]
        if any(abs(signed(xa + (xb - xa) * t, ya + (yb - ya) * t)) < half for t in np.linspace(0, 1, 14)):
            g.add_edge(n, m)
            g.bridges.add((min(n, m), max(n, m)))
            bridge_rows.append(j)
    used = {n for e in g.edges for n in e}
    g.nodes = {n: p for n, p in g.nodes.items() if n in used}
    print('  city graph: %d nodes, %d edges, %d bridges' % (len(g.nodes), len(g.edges), len(g.bridges)))
    river = np.array([[ax, ay], [bx, by]])
    return g, river, half, signed, cols


def build_suburban(rng):
    g = Graph()
    cols, rows, sx, sy, x0, y0 = 7, 14, 112.0, 112.0, 110.0, 260.0
    ponds = [(300.0, 520.0, 70.0), (620.0, 1010.0, 85.0), (260.0, 1290.0, 60.0)]
    ids = {}
    for j in range(rows):
        for i in range(cols):
            x = x0 + i * sx + rng.uniform(-26, 26)
            y = y0 + j * sy + rng.uniform(-26, 26)
            if any(math.hypot(x - px, y - py) < pr + 40 for px, py, pr in ponds):
                continue
            n = j * cols + i
            g.nodes[n] = (x, y)
            ids[(i, j)] = n
    for (i, j), n in ids.items():
        for di, dj in ((1, 0), (0, 1)):
            m = ids.get((i + di, j + dj))
            if m is None:
                continue
            if rng.random() < 0.12 and 0 < i < cols - 1 and 0 < j < rows - 1:
                continue    # thin the grid a little: organic streets
            g.add_edge(n, m)
    # twisty cul-de-sac loop in the upper right
    cx, cy, r = 700.0, 380.0, 62.0
    ring = []
    for k in range(10):
        a = math.tau * k / 10
        nid = 1000 + k
        g.nodes[nid] = (cx + r * math.cos(a), cy + r * math.sin(a))
        ring.append(nid)
    for k in range(10):
        g.add_edge(ring[k], ring[(k + 1) % 10])
    # connect the ring to the grid
    best = min((n for n in ids.values() if n in g.nodes), key=lambda n: math.hypot(g.nodes[n][0] - cx, g.nodes[n][1] - cy))
    g.add_edge(best, ring[5])
    used = {n for e in g.edges for n in e}
    g.nodes = {n: p for n, p in g.nodes.items() if n in used}
    return g, ponds, cols, (cx, cy, r)


def path_ok(g, path, min_radius=15.0):
    pts = round_corners(g.points(path), 22.0)
    return route_stats(pts, False)[1] >= min_radius


def find_rect_loop(g, cols, i_range, j_range, w, h, avoid=()):
    """Find a w x h block rectangle (in grid index units) whose whole perimeter exists in graph g."""
    for j in range(*j_range):
        for i in range(*i_range):
            chain = [(i + k, j) for k in range(w)] + [(i + w, j + k) for k in range(h)] + \
                    [(i + w - k, j + h) for k in range(w)] + [(i, j + h - k) for k in range(h)]
            ids = [jj * cols + ii for ii, jj in chain]
            if all(n in g.nodes for n in ids) and not (set(ids) & set(avoid)) and all((min(ids[k], ids[(k + 1) % len(ids)]), max(ids[k], ids[(k + 1) % len(ids)])) in g.edges for k in range(len(ids))):
                return ids
    return None


# --------------------------------------------------------------------------- the six maps
def make_maps():
    rng = np.random.default_rng(20261221)
    maps = {}
    X, Y = grid_coords()

    # ===== 1. Closed Circuit ==========================================================
    cc_pts = [(300, 700), (380, 640), (470, 630), (560, 680), (600, 760), (560, 840), (480, 880), (400, 860), (370, 930), (420, 1010),
              (520, 1040), (600, 1110), (570, 1190), (470, 1200), (380, 1160), (330, 1080), (300, 980), (280, 880), (270, 790)]
    cc_pts = scale_to_length(cc_pts, True, 1300.0)
    cc_poly = spline(cc_pts, True)
    cc2_pts = scale_to_length(cc_pts, True, 1900.0)   # Grand Circuit: the same layout, a longer lap for Tier B and up
    cc2_poly = spline(cc2_pts, True)
    d = dist_to_polys([cc_poly, cc2_poly])
    cx, cy = cc_pts.mean(axis=0)
    plateau = 24.0 * np.exp(-(((X - cx) / 330.0) ** 2 + ((Y - cy) / 420.0) ** 2) ** 1.6)
    h = plateau + noise(rng, (GH, GW), 6, 2.5) + 4.0
    maps["closed_circuit"] = dict(
        name="Closed Circuit Track", environment="track", surface="asphalt", modes=["circuit"], night=False,
        heights=h, water=np.zeros((GH, GW), bool),
        roads=[cc_poly, cc2_poly], routes=[dict(id="closed_circuit_lap", name="Closed Circuit", mode="circuit", closed=True, points=cc_pts, laps=3, tiers=["F", "S"]),
                                           dict(id="grand_circuit", name="Grand Circuit", mode="circuit", closed=True, points=cc2_pts, laps=3, tiers=["B", "S"])],
        buildings=[], trees=dict(density_per_km2=180, biome="sparse"), network=None)

    # ===== 2. Coastal =================================================================
    co_pts = [(330, 1720), (360, 1600), (330, 1480), (380, 1380), (470, 1330), (520, 1230), (470, 1130), (400, 1080), (420, 980), (520, 930),
              (600, 860), (570, 760), (500, 690), (520, 590), (600, 500), (640, 400), (600, 300), (540, 220)]
    co_pts = scale_to_length(co_pts, False, 1800.0)
    co_poly = spline(co_pts, False)
    # sea to the left of the road
    shore = np.full(GH, 0.0)
    ys = (np.arange(GH) + 0.5) * CELL_PX
    order = np.argsort(co_poly[:, 1])
    road_x = np.interp(ys, co_poly[order, 1], co_poly[order, 0])
    shore = ndimage.gaussian_filter1d(road_x - 85.0, 6)
    dx = X - shore[:, None]
    inland = np.clip(dx / 200.0, 0, 1)
    h = (smoothstep(inland) * 70.0 + noise(rng, (GH, GW), 5, 6.0) * smoothstep(dx / 120.0)) - 6.0 * smoothstep(-dx / 160.0) - 2.0
    h += 45.0 * smoothstep((dx - 220.0) / 160.0) * (0.6 + 0.4 * np.abs(noise(rng, (GH, GW), 18, 1.0)))   # steep hills inland act as a wall
    water = h < SEA
    maps["coastal"] = dict(
        name="Coastal", environment="track", surface="asphalt", modes=["sprint"], night=False,
        heights=h, water=water, roads=[co_poly],
        routes=[dict(id="coastal_run", name="Coastal Run", mode="sprint", closed=False, points=co_pts, tiers=["F", "S"])],
        buildings=[], trees=dict(density_per_km2=420, biome="palm"), network=None)

    # ===== 3. Dirt Rally ==============================================================
    th = np.linspace(0, math.tau, 30, endpoint=False)
    rr = 1.0 + 0.20 * np.sin(3 * th + 0.6) + 0.10 * np.sin(5 * th + 1.9) + 0.05 * np.sin(8 * th)
    dr_pts = np.stack([444 + 230 * rr * np.cos(th), 900 + 340 * rr * np.sin(th)], axis=1)
    dr_pts = scale_to_length(dr_pts, True, 1400.0)
    dr_poly = spline(dr_pts, True)
    cx, cy = dr_pts.mean(axis=0)
    ridge = 55.0 * np.exp(-(((X - cx) / 150.0) ** 2 + ((Y - cy) / 260.0) ** 2))
    h = ridge + 6.0 + noise(rng, (GH, GW), 5, 4.0) + 8.0 * smoothstep((np.hypot((X - cx) / 400.0, (Y - cy) / 620.0) - 0.8) * 2.0)
    maps["dirt_rally"] = dict(
        name="Dirt Rally Track", environment="dirt", surface="dirt", modes=["circuit"], night=False,
        heights=h, water=np.zeros((GH, GW), bool), roads=[dr_poly],
        routes=[dict(id="dirt_rally_loop", name="Dirt Rally Loop", mode="circuit", closed=True, points=dr_pts, laps=3, tiers=["F", "C"])],
        buildings=[], trees=dict(density_per_km2=480, biome="pine"), network=None)

    # ===== 4. Mountain Pass ===========================================================
    ks = np.arange(15)
    mp_pts = np.stack([444 + 95 * np.sin(ks * 0.95) + 25 * np.sin(ks * 2.1), 1700 - ks * 112.0], axis=1)
    mp_pts = scale_to_length(mp_pts, False, 1750.0)
    mp_poly = spline(mp_pts, False)
    t24 = np.linspace(0, math.tau, 22, endpoint=False)
    r2 = 1.0 + 0.22 * np.sin(2 * t24 + 0.4) + 0.12 * np.sin(4 * t24 + 1.2)
    ml_pts = np.stack([640 + 150 * r2 * np.cos(t24), 520 + 210 * r2 * np.sin(t24)], axis=1)
    ml_pts = scale_to_length(ml_pts, True, 1300.0)
    ml_poly = spline(ml_pts, True)
    spurs = []
    for (sx0, sy0, ex, ey) in [(mp_poly[60, 0], mp_poly[60, 1], 200, 1450), (mp_poly[170, 0], mp_poly[170, 1], 720, 900), (mp_poly[270, 0], mp_poly[270, 1], 180, 700)]:
        spurs.append(spline([(sx0, sy0), ((sx0 + ex) / 2 + 20, (sy0 + ey) / 2 - 15), (ex, ey)], False))
    d = dist_to_polys([mp_poly, ml_poly] + spurs)
    h = 150.0 * smoothstep(d / 240.0) + noise(rng, (GH, GW), 5, 10.0) * smoothstep(d / 100.0) + 5.0
    maps["mountain_pass"] = dict(
        name="Mountain Pass", environment="mountain", surface="asphalt", modes=["sprint", "circuit"], night=False,
        heights=h, water=np.zeros((GH, GW), bool), roads=[mp_poly, ml_poly] + spurs,
        routes=[dict(id="summit_run", name="Summit Run", mode="sprint", closed=False, points=mp_pts, tiers=["F", "S"]),
                dict(id="ridge_loop", name="Ridge Loop", mode="circuit", closed=True, points=ml_pts, laps=3, tiers=["F", "S"])],
        buildings=[], trees=dict(density_per_km2=660, biome="pine"), network=None)

    # ===== 5. City (river crossing) ===================================================
    g, river, half, signed, cols = build_city(rng)
    ys_ = np.arange(GH)
    rd = np.abs(((X - river[0][0]) * (river[1][1] - river[0][1]) - (Y - river[0][1]) * (river[1][0] - river[0][0])) / math.hypot(*(river[1] - river[0])))
    h = 4.0 + noise(rng, (GH, GW), 10, 1.5) - 7.0 * smoothstep(1.0 - rd / (half + 25.0))
    water = rd < half
    edges_m = [np.array([g.nodes[a], g.nodes[b]]) for a, b in g.edges]
    # routes
    r1 = find_rect_loop(g, cols, (0, 5), (0, 12), 4, 3) or find_rect_loop(g, cols, (0, 6), (0, 13), 3, 3)
    r2 = find_rect_loop(g, cols, (0, 4), (6, 15), 5, 2, r1 or ()) or find_rect_loop(g, cols, (0, 6), (4, 15), 4, 2, r1 or ()) or find_rect_loop(g, cols, (0, 6), (0, 15), 4, 3, r1 or ())
    city_routes = []
    for rid, nm, ids in (("downtown_loop", "Downtown Loop", r1), ("riverside_loop", "Riverside Loop", r2)):
        if ids is None:
            continue
        pts = round_loop(g.points(ids), 22.0)
        city_routes.append(dict(id=rid, name=nm, mode="circuit", closed=True, points=pts, laps=3, tiers=["F", "S"], nodes=ids))
    # sprint over a bridge: far apart nodes on opposite banks
    srcs = [n for n, (x, y) in g.nodes.items() if signed(x, y) > 0]
    dsts = [n for n, (x, y) in g.nodes.items() if signed(x, y) < 0]
    best = None
    for s in srcs:
        for t_ in dsts:
            p = g.path_between(s, t_)
            if p and 1300 < g.path_length(p) < 2100 and (best is None or abs(g.path_length(p) - 1700) < abs(g.path_length(best) - 1700)) and path_ok(g, p):
                best = p
    if best:
        pts = round_corners(g.points(best), 22.0)
        city_routes.append(dict(id="bridge_run", name="Bridge Run", mode="sprint", closed=False, points=pts, tiers=["F", "S"], nodes=best))
    # buildings: infill blocks, taller toward the centre
    bld = []
    cxy = np.array([450.0, 900.0])
    node_xy = g.nodes
    for j in range(15):
        for i in range(cols - 1):
            ns = [j * cols + i, j * cols + i + 1, (j + 1) * cols + i, (j + 1) * cols + i + 1]
            if not all(n in node_xy for n in ns):
                continue
            (xa, ya), (xb, _), _, (_, yd) = node_xy[ns[0]], node_xy[ns[1]], node_xy[ns[2]], node_xy[ns[3]]
            bx0, by0, bx1, by1 = xa + 14, ya + 14, xb - 14, yd - 14
            if bx1 - bx0 < 20 or by1 - by0 < 20:
                continue
            mx, my = (bx0 + bx1) / 2, (by0 + by1) / 2
            if abs(signed(mx, my)) < half + 28:
                continue
            for qx in (0, 1):
                for qy in (0, 1):
                    w = (bx1 - bx0) / 2 - 3
                    hh = (by1 - by0) / 2 - 3
                    if rng.random() < 0.12:
                        continue
                    x = bx0 + qx * (w + 6) + rng.uniform(0, 3)
                    y = by0 + qy * (hh + 6) + rng.uniform(0, 3)
                    dist_c = np.hypot(x + w / 2 - cxy[0], y + hh / 2 - cxy[1])
                    floors = int(round(2 + 14 * math.exp(-dist_c / 330.0) + rng.uniform(0, 2)))
                    bld.append([round(x, 1), round(y, 1), round(w, 1), round(hh, 1), floors])
    maps["city"] = dict(
        name="City (river crossing)", environment="city", surface="asphalt", modes=["circuit", "sprint", "pursuit"], night=False,
        heights=h, water=water, roads=[np.array(e) for e in edges_m], routes=city_routes,
        buildings=bld, trees=dict(density_per_km2=90, biome="street"), network=dict(nodes=g.nodes, edges=sorted(g.edges), bridges=sorted(g.bridges)),
        pursuit=dict(start_node=min(g.nodes, key=lambda n: g.nodes[n][1]), time_limit_s=150.0))

    # ===== 6. Suburban ================================================================
    sg, ponds, scols, ring = build_suburban(rng)
    d_roads = None
    roads_m = [np.array([sg.nodes[a], sg.nodes[b]]) for a, b in sg.edges]
    d = dist_to_polys(roads_m)
    hills = 22.0 * np.exp(-(((X - 330) / 230.0) ** 2 + ((Y - 760) / 330.0) ** 2)) + 14.0 * np.exp(-(((X - 640) / 160.0) ** 2 + ((Y - 1300) / 220.0) ** 2))
    h = 6.0 + hills + noise(rng, (GH, GW), 9, 3.0)
    water = np.zeros((GH, GW), bool)
    for px_, py_, pr in ponds:
        dd = np.hypot(X - px_, Y - py_)
        h -= 9.0 * smoothstep(1.0 - dd / (pr + 18.0))
        water |= dd < pr
    water &= h < 3.0 + 1.0
    sub_routes = []
    r1 = find_rect_loop(sg, scols, (0, 4), (2, 11), 4, 2) or find_rect_loop(sg, scols, (0, 5), (2, 11), 3, 3) or find_rect_loop(sg, scols, (0, 5), (2, 11), 3, 2)
    if r1:
        pts = round_loop(sg.points(r1), 22.0)
        sub_routes.append(dict(id="hilltop_loop", name="Hilltop Loop", mode="circuit", closed=True, points=pts, laps=3, tiers=["F", "S"], nodes=r1))
    dst = 1000 + 8
    pth = None
    for s_ in [n for n in sg.nodes if n < 1000]:
        p_ = sg.path_between(s_, dst)
        if p_ and 1100 < sg.path_length(p_) < 2300 and (pth is None or abs(sg.path_length(p_) - 1700) < abs(sg.path_length(pth) - 1700)) and path_ok(sg, p_, 10.0):
            pth = p_
    src = pth[0] if pth else dst
    if pth:
        pts = round_corners(sg.points(pth), 22.0)
        sub_routes.append(dict(id="cul_de_sac_sprint", name="Cul-de-Sac Sprint", mode="sprint", closed=False, points=pts, tiers=["F", "S"], nodes=pth))
    best = None
    for s in [n for n in sg.nodes if n < 1000]:
        for t_ in [n for n in sg.nodes if n < 1000]:
            if abs(sg.nodes[s][1] - sg.nodes[t_][1]) > 900:
                p = sg.path_between(s, t_)
                if p and 1300 < sg.path_length(p) < 2100 and (best is None or abs(sg.path_length(p) - 1700) < abs(sg.path_length(best) - 1700)) and p[0] != pth[0] if False else p and 1300 < sg.path_length(p) < 2100 and (best is None or abs(sg.path_length(p) - 1700) < abs(sg.path_length(best) - 1700)) and (not pth or p != pth) and path_ok(sg, p):
                    best = p
    if best:
        pts = round_corners(sg.points(best), 22.0)
        sub_routes.append(dict(id="pond_run", name="Pond Run", mode="sprint", closed=False, points=pts, tiers=["F", "S"], nodes=best))
    bld = []
    for a, b in sg.edges:
        pa, pb = np.array(sg.nodes[a]), np.array(sg.nodes[b])
        L = np.linalg.norm(pb - pa)
        if L < 60:
            continue
        u = (pb - pa) / L
        nrm = np.array([-u[1], u[0]])
        k = 0
        while 24 + k * 34 < L - 24:
            t = 24 + k * 34
            for side in (-1, 1):
                if rng.random() < 0.25:
                    continue
                c = pa + u * t + nrm * side * 22.0
                if any(np.hypot(c[0] - px_, c[1] - py_) < pr + 14 for px_, py_, pr in ponds):
                    continue
                ang_w = abs(u[0]) > abs(u[1])
                w, hh = (10.0, 8.0) if ang_w else (8.0, 10.0)
                bld.append([round(c[0] - w / 2, 1), round(c[1] - hh / 2, 1), w, hh, 1])
            k += 1
    maps["suburban"] = dict(
        name="Suburban", environment="city", surface="asphalt", modes=["circuit", "sprint", "pursuit"], night=False,
        heights=h, water=water, roads=roads_m, routes=sub_routes, buildings=bld,
        trees=dict(density_per_km2=1020, biome="suburb"), network=dict(nodes=sg.nodes, edges=sorted(sg.edges), bridges=[]),
        pursuit=dict(start_node=src, time_limit_s=150.0))
    return maps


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
    for road in m["roads"]:
        d.line([(float(x) / MPP / sc, float(y) / MPP / sc) for x, y in road], fill=(60, 50, 45), width=3)
    for b in m["buildings"]:
        d.rectangle([b[0] / MPP / sc, b[1] / MPP / sc, (b[0] + b[2]) / MPP / sc, (b[1] + b[3]) / MPP / sc], fill=(30, 30, 34))
    return im


def keep_raw(path):
    """Godot import type 'Keep File': the PNG is shipped byte-for-byte (the heightmap must stay lossless)."""
    with open(path + ".import", "w") as f:
        f.write("[remap]" + chr(10) + chr(10) + 'importer="keep"' + chr(10))


def write_map(mid, m):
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
                     length_m=round(total, 1), min_radius_m=round(radius, 1))
        if "laps" in r:
            entry["laps"] = r["laps"]
        routes.append(entry)
        print("  route %-20s %-7s %6.0f m  min radius %5.1f m  %d pts" % (r["id"], r["mode"], total, radius, len(r["points"])))
    roads_px = [px(r) if len(r) < 400 else px(r[::max(1, len(r) // 300)]) for r in m["roads"]]
    doc = dict(
        _comment="DRIFTLINE map pack (generated by tools/gen_map_pack.py). Coordinates are image pixels; metres = px * metres_per_pixel.",
        id=mid, name=m["name"], environment=m["environment"], surface=m["surface"], modes=m["modes"], night=m["night"],
        image_px=[IW, IH], grid=dict(cols=GW, rows=GH, cell_px=CELL_PX), metres_per_pixel=MPP,
        height_range_m=[round(lo, 2), round(hi, 2)], vertical_exaggeration=1.15, water_level_m=SEA,
        road_width_m=ROAD_W,
        files=dict(heightmap=mid + "_height.png", water=mid + "_water.png", minimap=mid + "_minimap.png"),
        minimap_scale=0.5,
        roads_px=roads_px, routes=routes, buildings_px=m["buildings"], trees=m["trees"])
    if m.get("network"):
        net = m["network"]
        ids = sorted(net["nodes"])
        index = {n: i for i, n in enumerate(ids)}
        doc["network"] = dict(nodes=[[round(net["nodes"][n][0] / MPP, 1), round(net["nodes"][n][1] / MPP, 1)] for n in ids],
                              edges=[[index[a], index[b]] for a, b in net["edges"] if a in index and b in index],
                              bridges=[[index[a], index[b]] for a, b in net["bridges"]])
        pur = dict(m["pursuit"])
        pur["start_node"] = index[pur["start_node"]]
        doc["pursuit"] = pur
    with open(os.path.join(OUT, mid + ".json"), "w") as f:
        json.dump(doc, f, separators=(",", ":"))
    print("wrote %s.json" % mid)


README = """DRIFTLINE map pack
==================
Six portrait maps (about 1:2) recreating the plan's contour maps. Generated by tools/gen_map_pack.py
(deterministic; re-run the script to regenerate). Needs numpy, scipy, Pillow.

Maps: mountain_pass, city, suburban, closed_circuit, coastal, dirt_rally

Per map (<id>):
  <id>.json          map definition (below)
  <id>_height.png    16-bit heightmap, 296 x 599 cells. Stored as RGB so any loader reads it losslessly:
                     value16 = R * 256 + G; height_m = height_range_m[0] + value16 / 65535 * (range[1] - range[0]).
  <id>_water.png     8-bit mask, 296 x 599, 255 = water
  <id>_minimap.png   444 x 899 colour minimap (half the image size, minimap_scale = 0.5), parchment style

JSON fields (all coordinates are IMAGE PIXELS, x right / y down; metres = px * metres_per_pixel):
  image_px           [888, 1797]
  grid               {cols: 296, rows: 599, cell_px: 3}   one heightmap cell = 3 image px
  metres_per_pixel   scale (the source art had none)
  height_range_m     metres mapped to the 16-bit range
  vertical_exaggeration  multiplies heights in game so hills read from the high camera
  water_level_m      flat water plane height
  road_width_m       road width (the terrain is flattened under roads)
  surface            asphalt | dirt (surface of the roads; off-road is always dirt)
  environment        city | track | dirt | mountain (MAP-01 access rules)
  roads_px           [[ [x,y], ... ], ...] polylines of the whole road network
  routes             [{id, name, mode circuit|sprint, closed, points_px (spline control points), laps, tiers, length_m, min_radius_m}]
  buildings_px       [[x, y, w, h, floors], ...] footprints (city: floors by distance to centre; suburban: houses)
  trees              {density_per_km2, biome (sparse|palm|pine|street|suburb)}
  network            (city, suburban) {nodes, edges, bridges}: the road graph used by Police Pursuit
  pursuit            (city, suburban) {start_node, time_limit_s}

Sprint = A to B (first to last point), circuit = closed lap. Coastal and Closed Circuit have one route each.
Dirt Rally is for Touring and Import, Tier F to C only (MAP-01); route "tiers" lists the tier range.
"""


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    maps = make_maps()
    for mid in ["mountain_pass", "city", "suburban", "closed_circuit", "coastal", "dirt_rally"]:
        print(mid)
        write_map(mid, maps[mid])
    with open(os.path.join(OUT, "README.txt"), "w") as f:
        f.write(README)
    print("done")
