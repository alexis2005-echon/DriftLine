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

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "maps", "driftline_map_pack")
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
SHARPEN_SIGMA = 4.5   # samples (8 m apart) of the smoothing that defines "straight": bends tighter than ~25 m scale are exaggerated


def polylen(p):
    p = np.asarray(p, float)
    return float(np.linalg.norm(np.diff(p, axis=0), axis=1).sum()) if len(p) > 1 else 0.0


class Net:
    """The traced road graph of one map, in metres. Nodes are junctions and dead ends; edges are the smoothed road chains."""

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
            self.edges.append(dict(a=c["a"], b=c["b"], pts=pts, len=polylen(pts)))
        self.adj = {i: [] for i in range(len(self.nodes))}
        for k, e in enumerate(self.edges):
            self.adj[e["a"]].append((k, e["b"]))
            if e["b"] != e["a"]:
                self.adj[e["b"]].append((k, e["a"]))
        self.loops = [np.array(l, float) * mpp for l in t["loops"]]

    def total_m(self):
        return sum(e["len"] for e in self.edges) + sum(polylen(np.vstack([l, l[:1]])) for l in self.loops)

    def edge_poly(self, k, frm):
        e = self.edges[k]
        return e["pts"] if e["a"] == frm else e["pts"][::-1]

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
        return self.join(src, seq)

    def join(self, src, seq):
        """seq = [(edge, from_node)] -> one polyline, plus the node list."""
        pts = []
        nodes = [src]
        for k, frm in seq:
            seg = self.edge_poly(k, frm)
            pts.extend(seg if not pts else seg[1:])
            e = self.edges[k]
            nodes.append(e["b"] if e["a"] == frm else e["a"])
        return np.array(pts), nodes

    def longest_path(self, src, dst):
        """Longest simple path (no node twice) between two nodes: a small exhaustive search, the graphs have a dozen nodes."""
        best = [None, -1.0]

        def dfs(u, seq, visited, total):
            if u == dst:
                if total > best[1]:
                    best[0], best[1] = list(seq), total
                return
            for k, v in self.adj[u]:
                if v in visited:
                    continue
                dfs(v, seq + [(k, u)], visited | {v}, total + self.edges[k]["len"])

        dfs(src, [], {src}, 0.0)
        return self.join(src, best[0])[0]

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


def edge_midpoints_in(net, mask_fn):
    return [k for k, e in enumerate(net.edges) if mask_fn(e["pts"][len(e["pts"]) // 2])]


def dist_field(polys_m):
    return dist_to_polys(polys_m)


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


def subdivide_net(net, water, step=26.0):
    """Edge-and-node graph for Police Pursuit: every road chain cut into straight pieces about `step` metres long."""
    nodes = [tuple(map(float, p)) for p in net.nodes]
    edges, bridges = [], []
    cell = CELL_PX * MPP
    for e in net.edges:
        pts, _ = resample(e["pts"], step, False)
        prev = e["a"]
        for i in range(1, len(pts) - 1):
            nodes.append((float(pts[i][0]), float(pts[i][1])))
            cur = len(nodes) - 1
            edges.append((prev, cur))
            prev = cur
        edges.append((prev, e["b"]))
    for a, b in edges:
        mx, my = (nodes[a][0] + nodes[b][0]) / 2, (nodes[a][1] + nodes[b][1]) / 2
        if water[int(np.clip(my / cell, 0, GH - 1)), int(np.clip(mx / cell, 0, GW - 1))]:
            bridges.append((a, b))
    return nodes, [(min(a, b), max(a, b)) for a, b in edges if a != b], [(min(a, b), max(a, b)) for a, b in bridges]


def keep_roads_dry(water, roads, margin_m=11.0):
    """Roads never sit under water: cut a causeway through the mask along every road (this is how bridges read)."""
    d = dist_to_polys(roads)
    return water & (d > margin_m), d


def make_route(rid, name, mode, pts, closed, laps=None, tiers=("F", "S")):
    p = relax_to_radius(pts, closed, CORNER_FLOOR)
    r = dict(id=rid, name=name, mode=mode, closed=closed, points=p, tiers=list(tiers))
    if laps:
        r["laps"] = laps
    return r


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
    grand = make_route("grand_circuit", "Grand Circuit", "circuit", grand_pts, True, 3, ("B", "S"))
    lap = make_route("closed_circuit_lap", "Closed Circuit", "circuit", short[:-1], True, 3, ("F", "S"))
    roads = [spline(grand["points"], True), spline(lap["points"], True)]
    d = dist_to_polys(roads)
    cx, cy = grand_pts.mean(axis=0)
    plateau = 24.0 * np.exp(-(((X - cx) / 330.0) ** 2 + ((Y - cy) / 420.0) ** 2) ** 1.6)
    h = plateau + noise(rng, (GH, GW), 6, 2.5) + 4.0
    maps["closed_circuit"] = dict(
        name="Closed Circuit Track", environment="track", surface="asphalt", modes=["circuit"], night=False, mpp=MPP,
        heights=h, water=np.zeros((GH, GW), bool), roads=roads, routes=[lap, grand],
        buildings=[], trees=dict(density_per_km2=180, biome="sparse"), network=None)

    # ===== 2. Coastal: the shoreline road, sea on the left ============================
    MPP = MPP_BY_MAP["coastal"]
    X, Y = grid_coords()
    net = Net("coastal", MPP)
    ends = [i for i in net.adj if len(net.adj[i]) == 1]
    top = min(ends, key=lambda i: net.nodes[i][1])
    bottom = max(ends, key=lambda i: net.nodes[i][1])
    # the route is the longest simple path from the top end to the bottom end (it takes the peninsula side-loop)
    co_route = net.path(top, bottom)[0]
    co = make_route("coastal_run", "Coastal Run", "sprint", co_route, False, None, ("F", "S"))
    roads = [e["pts"] for e in net.edges]
    water = traced_water("coastal")
    water, d = keep_roads_dry(water, roads)
    dw = ndimage.distance_transform_edt(~water) * CELL_PX * MPP
    land = smoothstep(dw / 190.0)
    h = 2.0 + land * 55.0 + noise(rng, (GH, GW), 5, 4.0) * smoothstep(dw / 80.0) + 38.0 * smoothstep((dw - 260.0) / 200.0) * (0.6 + 0.4 * np.abs(noise(rng, (GH, GW), 18, 1.0)))
    sea_depth = ndimage.distance_transform_edt(water) * CELL_PX * MPP
    h = np.where(water, -2.0 - 12.0 * smoothstep(sea_depth / 260.0), h)
    h = np.where(d < ROAD_W, np.maximum(h, 2.2), h)
    maps["coastal"] = dict(
        name="Coastal", environment="track", surface="asphalt", modes=["sprint"], night=False, mpp=MPP,
        heights=h, water=water, roads=roads, routes=[co],
        buildings=[], trees=dict(density_per_km2=420, biome="palm"), network=None)

    # ===== 3. Dirt Rally ==============================================================
    MPP = MPP_BY_MAP["dirt_rally"]
    X, Y = grid_coords()
    net = Net("dirt_rally", MPP)
    cyc = pick_cycle(net, 1500.0, 0.6, 1.6)
    dr = make_route("dirt_rally_loop", "Dirt Rally Loop", "circuit", cyc[0], True, 3, ("F", "C"))
    roads = [e["pts"] for e in net.edges]
    d = dist_to_polys(roads)
    allpts = np.vstack(roads)
    cx, cy = allpts.mean(axis=0)
    ridge = 55.0 * np.exp(-(((X - cx) / 150.0) ** 2 + ((Y - cy) / 300.0) ** 2))
    h = ridge + 6.0 + noise(rng, (GH, GW), 5, 4.0) + 8.0 * smoothstep((np.hypot((X - cx) / 400.0, (Y - cy) / 620.0) - 0.8) * 2.0)
    maps["dirt_rally"] = dict(
        name="Dirt Rally Track", environment="dirt", surface="dirt", modes=["circuit"], night=False, mpp=MPP,
        heights=h, water=np.zeros((GH, GW), bool), roads=roads, routes=[dr],
        buildings=[], trees=dict(density_per_km2=480, biome="pine"), network=None)

    # ===== 4. Mountain Pass ===========================================================
    MPP = MPP_BY_MAP["mountain_pass"]
    X, Y = grid_coords()
    net = Net("mountain_pass", MPP)
    ends = [i for i in net.adj if len(net.adj[i]) == 1]
    top = min(ends, key=lambda i: net.nodes[i][1])
    far = max(ends, key=lambda i: float(np.linalg.norm(net.nodes[i] - net.nodes[top])))
    summit = make_route("summit_run", "Summit Run", "sprint", net.path(top, far)[0], False, None, ("F", "S"))
    cyc = pick_cycle(net, 1700.0, 0.4, 1.8)
    ridge = make_route("ridge_loop", "Ridge Loop", "circuit", cyc[0], True, 3, ("F", "S"))
    roads = [e["pts"] for e in net.edges]
    d = dist_to_polys(roads)
    h = 150.0 * smoothstep(d / 240.0) + noise(rng, (GH, GW), 5, 10.0) * smoothstep(d / 100.0) + 5.0
    maps["mountain_pass"] = dict(
        name="Mountain Pass", environment="mountain", surface="asphalt", modes=["sprint", "circuit"], night=False, mpp=MPP,
        heights=h, water=np.zeros((GH, GW), bool), roads=roads, routes=[summit, ridge],
        buildings=[], trees=dict(density_per_km2=660, biome="pine"), network=None)

    # ===== 5. City (river crossing) ===================================================
    MPP = MPP_BY_MAP["city"]
    X, Y = grid_coords()
    net = Net("city", MPP)
    roads = [e["pts"] for e in net.edges]
    water = traced_water("city")
    water, d = keep_roads_dry(water, roads)
    nodes, edges, bridges = subdivide_net(net, traced_water("city"))
    # loops: one on each bank, the second must not reuse the first's junctions
    wfull = traced_water("city")
    cell = CELL_PX * MPP
    in_w = lambda pt: bool(wfull[int(np.clip(pt[1] / cell, 0, GH - 1)), int(np.clip(pt[0] / cell, 0, GW - 1))])
    c1 = pick_cycle(net, 1350.0, 0.5, 1.5)
    c2 = pick_cycle(net, 1350.0, 0.5, 1.5, avoid=[c1[1]] if c1 else ())
    city_routes = []
    for rid, nm, c in (("downtown_loop", "Downtown Loop", c1), ("riverside_loop", "Riverside Loop", c2)):
        if c:
            city_routes.append(make_route(rid, nm, "circuit", c[0], True, 3))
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
            if not any(k in bridge_edges for k, _ in seq):
                continue
            score = abs(dist[t_] - 1800)
            if best is None or score < best[0]:
                best = (score, s, t_)
    if best:
        pts = net.path(best[1], best[2])[0]
        city_routes.append(make_route("bridge_run", "Bridge Run", "sprint", pts, False))
    # the start grid of Police Pursuit sits on the first closed route
    city_routes.sort(key=lambda r: 0 if r["closed"] else 1)
    centre = np.vstack(roads).mean(axis=0)
    h = 4.0 + noise(rng, (GH, GW), 10, 1.5) - 7.0 * ndimage.gaussian_filter(wfull.astype(float), 6)
    h = np.where(wfull, np.minimum(h, -2.5), h)
    h = np.where(d < ROAD_W, np.maximum(h, 2.4), h)
    bld = building_field(water, roads, rng, centre, "city")
    start_node = min(range(len(nodes)), key=lambda i: math.hypot(nodes[i][0] - city_routes[0]["points"][0][0], nodes[i][1] - city_routes[0]["points"][0][1]))
    maps["city"] = dict(
        name="City (river crossing)", environment="city", surface="asphalt", modes=["circuit", "sprint", "pursuit"], night=False, mpp=MPP,
        heights=h, water=water, roads=roads, routes=city_routes,
        buildings=bld, trees=dict(density_per_km2=90, biome="street"), network=dict(nodes=dict(enumerate(nodes)), edges=sorted(set(edges)), bridges=sorted(set(bridges))),
        pursuit=dict(start_node=start_node, time_limit_s=150.0))

    # ===== 6. Suburban ================================================================
    MPP = MPP_BY_MAP["suburban"]
    X, Y = grid_coords()
    net = Net("suburban", MPP)
    roads = [e["pts"] for e in net.edges]
    pond = traced_water("suburban")
    pond = ndimage.binary_dilation(pond, iterations=2)
    pond, d = keep_roads_dry(pond, roads, 12.0)
    nodes, edges, bridges = subdivide_net(net, pond)
    sub_routes = []
    cyc = pick_cycle(net, 1500.0, 0.5, 1.6)
    if cyc:
        sub_routes.append(make_route("hilltop_loop", "Hilltop Loop", "circuit", cyc[0], True, 3))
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
        sub_routes.append(make_route(rid, nm, "sprint", net.path(src, t_)[0], False))
    h = 6.0 + 22.0 * np.exp(-(((X - 330 * MPP) / (230.0 * MPP)) ** 2 + ((Y - 760 * MPP) / (330.0 * MPP)) ** 2)) \
        + 14.0 * np.exp(-(((X - 640 * MPP) / (160.0 * MPP)) ** 2 + ((Y - 1300 * MPP) / (220.0 * MPP)) ** 2)) + noise(rng, (GH, GW), 9, 3.0)
    h -= 9.0 * ndimage.gaussian_filter(pond.astype(float), 3) * 1.5
    h = np.where(pond, np.minimum(h, -1.5), h)
    h = np.where(d < ROAD_W, np.maximum(h, 2.4), h)
    bld = building_field(pond, roads, rng, (0, 0), "suburb")
    cl = [r for r in sub_routes if r["closed"]]
    start_pt = (cl[0] if cl else sub_routes[0])["points"][0]
    start_node = min(range(len(nodes)), key=lambda i: math.hypot(nodes[i][0] - start_pt[0], nodes[i][1] - start_pt[1]))
    sub_routes.sort(key=lambda r: 0 if r["closed"] else 1)
    maps["suburban"] = dict(
        name="Suburban", environment="city", surface="asphalt", modes=["circuit", "sprint", "pursuit"], night=False, mpp=MPP,
        heights=h, water=pond, roads=roads, routes=sub_routes, buildings=bld,
        trees=dict(density_per_km2=1020, biome="suburb"), network=dict(nodes=dict(enumerate(nodes)), edges=sorted(set(edges)), bridges=sorted(set(bridges))),
        pursuit=dict(start_node=start_node, time_limit_s=150.0))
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
        roads_px=roads_px, routes=routes, buildings_px=[[round(b[0] / MPP, 1), round(b[1] / MPP, 1), round(b[2] / MPP, 1), round(b[3] / MPP, 1), b[4]] for b in m["buildings"]], trees=m["trees"])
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
(deterministic; re-run the script to regenerate). Needs numpy, scipy, Pillow. Roads, routes and water are traced from
map-reference/proposed-map.png by tools/trace_reference.py (needs scikit-image too).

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
  metres_per_pixel   scale (the source art had none; set per map in MPP_BY_MAP)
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
