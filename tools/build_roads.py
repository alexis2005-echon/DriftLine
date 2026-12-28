"""DRIFTLINE road builder (MAP-09). Run after gen_map_pack.py and carve_bridges.py:

    python tools/build_roads.py [map ids]          needs numpy, scipy, shapely >= 2, Pillow

Reads   model-sources/maps/staged/<map>.json (+ height, water)      the planned network
        model-sources/maps/backup/driftline_map_pack/<map>.json     only for the old dead-end ids
Writes  data/maps/driftline_map_pack/<map>.json, *_height/_water/_minimap.png   the network the game drives
        data/maps/driftline_map_pack/<map>_roads.json               the road surface, ready to drape on the terrain
        data/maps/driftline_map_pack/<map>_surface.png              signed distance to the road edge (collision)
        data/maps/driftline_map_pack/<map>_ground.png               ground colour areas

One road surface per map: all roads, turns, exits and parking lots are merged into ONE outline, the corners between them are
rounded, and shoulder, kerbs, edge lines and guardrails are all taken from that outline. Nothing overlaps at a junction.
The surface is cut along the terrain mesh's own triangles, so it lies exactly parallel to the ground.
Deterministic: same input, same output.
"""
import base64, json, math, os, shutil, sys
import numpy as np
import shapely
from shapely import STRtree
from shapely.geometry import LineString, MultiPolygon, Point, Polygon, box
from shapely.ops import unary_union
from PIL import Image, ImageDraw
from make_map_previews import STYLE as PREVIEW_STYLE, preview

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.environ.get("ROADS_SRC", os.path.join(ROOT, "model-sources/maps/staged"))
OLD = os.environ.get("ROADS_OLD", os.path.join(ROOT, "model-sources/maps/backup/driftline_map_pack"))
DST = os.environ.get("ROADS_DST", os.path.join(ROOT, "data/maps/driftline_map_pack"))
MAPS = ["mountain_pass", "city", "suburban", "closed_circuit", "coastal", "dirt_rally", "midnight_bayline", "maple_switchbacks", "pinewood_ring", "prairie_junction", "ironhook_port", "patchwork_ridge"]

HW = 7.0                 # half road width, m
CORNER_R = 26.0          # wanted radius where a road just bends at a two-way node
FILLET = 9.0             # radius of the rounded corners between roads
RAIL = 2.5               # guardrail outside the road edge (data/walls.json guardrail_offset_m)
CHUNK = 256.0            # mesh chunk, m (ChunkedSurface)
SDF_RANGE = 16.0         # metres covered by the distance image: 0 = 16 m inside, 255 = 16 m outside
BAY_W, BAY_D = 2.8, 5.4
LOT_W, LOT_D = 38.0, 25.0

# surface types (road_surface.gd): colour and height offset are decided in the game
BODY, SHOULDER, KERB_A, KERB_B, TRAP, EDGE, CENTRE, WHITE, LOT, APRON = range(10)

DRESS = json.load(open(os.path.join(ROOT, "data/dressing.json")))
BRIDGES = json.load(open(os.path.join(ROOT, "data/bridges.json")))["bridges"]
WALLS = json.load(open(os.path.join(ROOT, "data/walls.json")))["road_edge_walls"]


# ---------------------------------------------------------------- lines

def cum(p):
    return np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])


def resample(p, step, closed=False):
    p = np.asarray(p, float)
    if closed and np.hypot(*(p[0] - p[-1])) > 1e-6:
        p = np.vstack([p, p[:1]])
    s = cum(p)
    n = max(1, int(round(s[-1] / step)))
    t = np.linspace(0, s[-1], n + 1)
    q = np.column_stack([np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])])
    return q[:-1] if closed else q


def radius(p):
    """Smallest radius of a line sampled about every 2 m, measured over 8 m like the game does."""
    p = resample(p, 2.0)
    if len(p) < 7:
        return 1e9
    t = np.gradient(p, axis=0)
    a = np.unwrap(np.arctan2(t[:, 1], t[:, 0]))
    k = np.abs(a[4:] - a[:-4]) / 8.0
    return 1.0 / max(k.max(), 1e-9)


def bend(p, at, want, room):
    """Replace the corner at arc length `at` by the gentlest curve that fits within room = (before, after) metres."""
    s = cum(p)
    P = lambda x: np.array([np.interp(x, s, p[:, 0]), np.interp(x, s, p[:, 1])])
    best = None
    for t in np.arange(6.0, 90.0, 2.0):
        ta, tb = min(t, room[0]), min(t, room[1])
        a, b = P(at - ta), P(at + tb)
        da = a - P(max(at - ta - 3, 0)); db = b - P(min(at + tb + 3, s[-1]))
        if np.hypot(*da) < 1e-6 or np.hypot(*db) < 1e-6:
            continue
        da /= np.hypot(*da); db /= np.hypot(*db)
        L = np.hypot(*(b - a))
        for h in (0.35, 0.45, 0.55, 0.65, 0.8):
            u = np.linspace(0, 1, 60)[:, None]
            c1, c2 = a + da * L * h, b + db * L * h
            q = (1-u)**3*a + 3*(1-u)**2*u*c1 + 3*(1-u)*u*u*c2 + u**3*b
            line = np.vstack([p[s < at - ta - 0.5], q, p[s > at + tb + 0.5]])
            sl = cum(line)
            r = radius(line[(sl > at - ta - 12) & (sl < sl[-1] - (s[-1] - at - tb) + 12)])
            if best is None or r > best[0] + 0.3:
                best = (r, line, at - ta, at + tb)
        if best and best[0] >= want:
            break
    return best


# ---------------------------------------------------------------- network

class Net:
    def __init__(self, mid):
        self.id = mid
        self.d = d = json.load(open(f"{SRC}/{mid}.json"))
        self.m = m = d["metres_per_pixel"]
        self.lines = [np.array(l, float) * m for l in d["roads_px"]]
        self.turns = [np.array(l, float) * m for l in d["turns_px"]]
        self.nodes = np.array(d["graph"]["nodes"], float) * m
        self.edges = d["graph"]["edges"]
        self.routes = [np.array(r["points_px"], float) * m for r in d["routes"]]
        self.exits = [np.array(e["px"], float) * m for e in d.get("exit_roads", [])]
        self.lots = []
        self.log = []
        g = d["grid"]
        self.cell = g["cell_px"] * m
        self.cols, self.rows = g["cols"], g["rows"]
        self.size = (self.cols * self.cell, self.rows * self.cell)
        H = np.asarray(Image.open(f"{SRC}/{d['files']['heightmap']}").convert("RGB")).astype(float)
        lo, hi = d["height_range_m"]
        self.h = (lo + (H[..., 0] * 256 + H[..., 1]) / 65535 * (hi - lo)) * d["vertical_exaggeration"]
        W = np.asarray(Image.open(f"{SRC}/{d['files']['water']}").convert("L")) > 127
        self.water = unary_union([box(a * self.cell, r * self.cell, b * self.cell, (r + 1) * self.cell)
                                  for r in range(self.rows) for a, b in runs(W[r])]) if W.any() else Polygon()
        if "deck" in d:                 # MAP-10: every road of this map stands on a viaduct, so nothing below it matters
            self.water = Polygon()
        self.spans = [LineString([b["from"], b["to"]]) for b in BRIDGES if b["map"] == mid]

    def degree(self):
        c = {}
        for k, e in enumerate(self.edges):
            for side, n in enumerate(e):
                c.setdefault(n, []).append((k, side))
        return c

    def smooth_corners(self):
        """A node where only two roads meet is not a junction: make it an ordinary bend."""
        for n, inc in sorted(self.degree().items()):
            if len(inc) != 2 or inc[0][0] == inc[1][0]:
                continue
            (ka, sa), (kb, sb) = inc
            A = self.lines[ka] if sa == 1 else self.lines[ka][::-1]
            B = self.lines[kb] if sb == 0 else self.lines[kb][::-1]
            old = np.vstack([A, B[1:]])
            at, end = cum(A)[-1], cum(old)[-1]
            old_r = radius(old[(cum(old) > at - 40) & (cum(old) < at + 40)])
            if old_r >= CORNER_R:
                continue
            near = min([Point(self.nodes[n]).distance(b) for b in self.spans], default=999)
            room = [at * 0.62, (end - at) * 0.62]
            if near < 45:                       # the bridges are built for the road as it is
                room = [min(room[0], 12), min(room[1], 12)]
            got = bend(old, at, CORNER_R, room)
            if got is None or got[0] < old_r + 0.5:
                self.log.append(f"node {n}: corner stays at R {old_r:.0f} m")
                continue
            r, new, s0, s1 = got
            sn = cum(new)
            mid = s0 + (s1 - s0) * 0.5
            t1 = s0 + (sn[-1] - (end - s1) - s0) * 0.5      # middle of the new bend on the new line
            cut = np.array([np.interp(t1, sn, new[:, 0]), np.interp(t1, sn, new[:, 1])])
            A2 = np.vstack([new[sn < t1 - 0.05], cut]); B2 = np.vstack([cut, new[sn > t1 + 0.05]])
            self.lines[ka] = A2 if sa == 1 else A2[::-1]
            self.lines[kb] = B2 if sb == 0 else B2[::-1]
            old_node = self.nodes[n].copy()
            self.nodes[n] = cut
            # carry the routes over: points on the old corner move to the new bend
            zone = LineString(old).interpolate
            corner = LineString([zone(x) for x in np.arange(max(s0 - 1, 0), min(s1 + 1, end), 1.0)])
            o, nl = LineString(old), LineString(new)
            new_end = sn[-1] - (end - s1)
            for i, rp in enumerate(self.routes):
                near_c = shapely.distance(shapely.points(rp), corner) < 7.5
                pos = np.array([o.project(Point(q)) for q in rp])
                hit = near_c & (pos > s0 - 0.5) & (pos < s1 + 0.5)
                if not hit.any():
                    continue
                f = np.clip((pos[hit] - s0) / (s1 - s0), 0, 1)
                rp[hit] = np.array([nl.interpolate(s0 + x * (new_end - s0)).coords[0] for x in f])
            self.turns = [t for t in self.turns if Point(t[len(t) // 2]).distance(Point(old_node)) > 14
                          or sum(1 for q in self.nodes if np.hypot(*(q - t[len(t) // 2])) < 14) > 1 and
                          min(range(len(self.nodes)), key=lambda j: np.hypot(*(self.nodes[j] - t[len(t) // 2]))) != n]
            self.log.append(f"node {n}: corner R {old_r:.0f} -> {r:.0f} m")

    def finish_routes(self):
        for i, r in enumerate(self.d["routes"]):
            p = resample(self.routes[i], 4.0, r["closed"])
            for _ in range(2):          # take the last wobble out, ends stay
                q = p.copy()
                if r["closed"]:
                    q = (np.roll(p, 1, 0) + 2 * p + np.roll(p, -1, 0)) / 4
                else:
                    q[1:-1] = (p[:-2] + 2 * p[1:-1] + p[2:]) / 4
                p = q
            self.routes[i] = p


def room(s, p, back):
    """Metres of paved road straight on from the first point of p, away from the route."""
    t = (p[0] - p[2]) / np.hypot(*(p[0] - p[2]))
    side = np.array([-t[1], t[0]])
    for x in range(0, back + 1, 1):
        if not all(shapely.contains_xy(s, *(p[0] + t*x + side*o)) for o in (-4.6, 0, 4.6)):
            return x
    return back


def heads(net):
    """A road that simply ends gets a round turning head."""
    return [Point(net.nodes[n]).buffer(14, quad_segs=16) for n, i in net.degree().items()
            if len(i) == 1 and all(np.hypot(*(e[0] - net.nodes[n])) > 5 for e in net.exits)]


def barrier_clear(roads, line, at):
    """The whole width of a barrier at arc length `at` stands off every road."""
    q, r = (np.array(line.interpolate(at + o).coords[0]) for o in (0, 1))
    t = (r - q) / np.hypot(*(r - q)); v = np.array([-t[1], t[0]])
    bar = Polygon([q - v*9.8, q + v*9.8, q + v*9.8 + t*3, q - v*9.8 + t*3])
    return all(g.distance(bar) > HW + 1.0 for g in roads)


def join_exits(net):
    """Exit roads start on the road as it now runs."""
    roads = [LineString(l) for l in net.lines]
    net.barriers = []
    for i, (e, x) in enumerate(zip(net.exits, net.d.get("exit_roads", []))):
        road = min(roads, key=lambda g: g.distance(Point(e[0])))
        g = LineString(e)
        off = np.array([road.distance(Point(q)) for q in e])
        bar_s = g.project(Point(np.array(x["barrier_px"]) * net.m))
        crosses = [g.project(q) for r in roads for q in shapely.get_parts(r.intersection(g)) if q.geom_type == "Point"]
        if off[0] < 0.5 and max(crosses, default=0) < 0.5 and barrier_clear(roads, g, bar_s):
            net.barriers.append(Point(g.interpolate(bar_s)))
            continue
        cut = max(crosses, default=0.0)
        if cut < 0.5:                       # the road moved away: go straight from the road to where the exit left the map
            goal = e[-1]
            at = np.array(road.interpolate(road.project(Point(e[0]))).coords[0])
            line = resample(np.array([at, goal]), 4.0)
        else:
            line = resample(np.vstack([np.array(g.interpolate(cut).coords[0]), e[np.array([g.project(Point(q)) for q in e]) > cut + 0.5]]), 4.0)
        net.exits[i] = line
        h = LineString(line)
        at = min(max(bar_s - cut if cut >= 0.5 else 14.0, 14.0), h.length - 6)
        while not barrier_clear(roads, h, at) and at < h.length - 6:
            at += 1.0
        if not barrier_clear(roads, h, at):
            net.log.append(f"WARNING: exit {i}: barrier too close to the road")
        q, r = (np.array(h.interpolate(at + o).coords[0]) for o in (0, -1))
        t = (r - q) / np.hypot(*(r - q))
        x["px"] = (line / net.m).round(2).tolist()
        x["barrier_px"] = (q / net.m).round(2).tolist()
        x["barrier_yaw"] = round(math.degrees(math.atan2(-t[0], t[1])), 1)
        net.barriers.append(Point(q))
        net.log.append(f"exit {i} joined to the road again")


def soften(poly, sigma=2.5):
    """Take the last kinks out of the outline."""
    def ring(k):
        p = resample(np.array(k.coords), 1.0, True)
        if len(p) < 30:
            return p
        w = np.exp(-0.5 * (np.arange(-8, 9) / sigma) ** 2); w /= w.sum()
        return sum(w[j] * np.roll(p, j - 8, 0) for j in range(17))
    return Polygon(ring(poly.exterior), [ring(h) for h in poly.interiors]).buffer(0)


def sprint_ends(net):
    """A sprint starts with road under the whole grid and ends with room to stop: move the line along the road if needed."""
    s = unary_union([LineString(l).buffer(HW) for l in net.lines + net.turns + net.exits] + heads(net))
    hubs = [net.nodes[n] for n, i in net.degree().items() if len(i) > 2]
    for i, r in enumerate(net.d["routes"]):
        if r["closed"]:
            continue
        p = resample(net.routes[i], 2.0)
        for name, need in (("start", 18), ("finish", 20)):
            allow = 60 if name == "start" else max(cum(p)[-1] - 0.90 * r["length_m"], 0)   # the grid comes first
            q = p if name == "start" else p[::-1]
            best = None
            for k in range(0, int(allow // 2) + 1):
                if min(np.hypot(*(h - q[k])) for h in hubs) < 31:
                    continue
                have = room(s, q[k:k+6], need)
                if best is None or have > best[0]:
                    best = (have, k)
                if have >= need:
                    break
            if best and best[1]:
                net.log.append(f"{r['id']}: {name} moved {best[1]*2} m, {best[0]} m of road {'behind it' if name == 'start' else 'after it'}")
                q = q[best[1]:]
            p = q if name == "start" else q[::-1]
        net.routes[i] = p


def runs(row):
    e = np.flatnonzero(np.diff(np.concatenate([[0], row.astype(int), [0]])))
    return list(zip(e[::2], e[1::2]))


# ---------------------------------------------------------------- parking lots

def rect(c, u, w, d0, d1):
    """Rectangle against a road: c on the centre line, u away from the road, w along it, from d0 to d1 metres out."""
    v = np.array([-u[1], u[0]])
    return np.array([c + u*d0 - v*w/2, c + u*d0 + v*w/2, c + u*d1 + v*w/2, c + u*d1 - v*w/2])


def ground(net, pts):
    p = np.atleast_2d(pts) / net.cell
    return net.h[np.clip(p[:, 1].astype(int), 0, net.rows-1), np.clip(p[:, 0].astype(int), 0, net.cols-1)]


def place_lots(net):
    d, m = net.d, net.m
    road = unary_union([LineString(l).buffer(HW, cap_style="flat") for l in net.lines + net.turns + net.exits])
    keep_off = []
    for i, r in enumerate(d["routes"]):
        p = net.routes[i]
        keep_off += [Point(p[0])] + ([] if r["closed"] else [Point(p[-1])])
    barriers = net.barriers
    style = {"mountain_pass": "lookout", "maple_switchbacks": "lookout", "dirt_rally": "gravel"}.get(net.id, "asphalt")
    lots = []

    def add(spot, ids, reach):
        best = None
        for l in net.lines:
            g = LineString(l)
            s0 = g.project(Point(spot))
            if g.distance(Point(spot)) > reach:
                continue
            for s in np.arange(s0 - reach, s0 + reach, 4.0):
                if s < 12 or s > g.length - 12:
                    continue
                c = np.array(g.interpolate(s).coords[0])
                t = np.array(g.interpolate(min(s + 6, g.length)).coords[0]) - np.array(g.interpolate(s - 6).coords[0])
                t /= np.hypot(*t)
                for u in (np.array([-t[1], t[0]]), np.array([t[1], -t[0]])):
                    for w, dep in ((LOT_W, LOT_D), (32.0, 21.0), (27.0, 17.0)):
                        q = rect(c, u, w, HW - 2.5, HW + dep)
                        P = Polygon(q)
                        outer = Polygon(rect(c, u, w, HW + 1.0, HW + dep))
                        if P.distance(net.water) < 6 or not box(8, 8, net.size[0]-8, net.size[1]-8).contains(P):
                            continue
                        if outer.intersection(road).area > 0.10 * outer.area:
                            continue
                        back = Polygon(rect(c, u, w + 10, HW + 7.0, HW + dep + 7))
                        if back.intersects(road):
                            continue
                        front = LineString(rect(c, u, w, HW - 2.5, HW)[:2])
                        if front.difference(road).length > 0.35 * w:
                            continue
                        if any(P.distance(k) < 24 for k in keep_off) or any(P.distance(b) < 14 for b in barriers):
                            continue
                        if any(P.distance(b) < 40 for b in net.spans) or any(P.distance(o["poly"]) < 22 for o in lots):
                            continue
                        node_gap = min(P.distance(Point(net.nodes[n])) for n, i in net.degree().items() if len(i) > 2)
                        if node_gap < 8:
                            continue
                        gx = np.array([c + u*a + np.array([-u[1], u[0]])*b for a in np.linspace(9, HW+dep, 6) for b in np.linspace(-w/2, w/2, 7)])
                        dh = np.abs(ground(net, gx) - ground(net, c)[0])
                        if dh.max() > 16:
                            continue
                        hit = sum(P.buffer(3).intersects(b) for b in houses)
                        score = np.hypot(*(c - spot)) * 0.5 + dh.mean() * 5 + hit * 6 - w * 0.9
                        if best is None or score < best[0]:
                            best = (score, q, c, u, w, dep)
        if best is None:
            return False
        _, q, c, u, w, dep = best
        lots.append({"poly": Polygon(q), "c": c, "u": u, "w": w, "dep": dep, "ids": ids, "style": style})
        return True

    yaws = d.get("building_yaw", [])
    houses = [footprint(b, yaws[i] if len(yaws) == len(d["buildings_px"]) else None, m) for i, b in enumerate(d["buildings_px"])]
    old = f"{OLD}/{net.id}.json"        # MAP-10: the maps added later never had dead ends
    old = json.load(open(old)) if os.path.exists(old) else {"graph": {"nodes": [], "edges": []}}
    count = {}
    for e in old["graph"]["edges"]:
        for n in e:
            count[n] = count.get(n, 0) + 1
    spots = []
    for n in sorted(k for k, v in count.items() if v == 1):
        p = np.array(old["graph"]["nodes"][n], float) * m
        for s in spots:
            if np.hypot(*(s[0] - p)) < 40:
                s[1].append(n)
                break
        else:
            spots.append([p, [n]])
    dead = {}
    for p, ids in spots:
        ok = add(p, ids, 70) or add(p, ids, 130)
        for n in ids:
            dead[str(n)] = {"deadEndType": "parking_lot", "lot": len(lots) - 1} if ok else {"deadEndType": "closed_road"}
        if not ok:
            net.log.append(f"dead end {ids}: no room for a lot")
    for l in d.get("parking_lots", []):         # the lots of the plan that are not at an old dead end
        p = np.array(l["entrance_px"]) * m
        if all(np.hypot(*(o["c"] - p)) > 110 for o in lots):
            add(p, [], 60)
    net.lots = lots
    d["dead_ends"] = dead
    # houses make room
    gone = [i for i, h in enumerate(houses) if any(l["poly"].buffer(4).intersects(h) for l in lots)]
    for key in ("buildings_px", "building_yaw"):
        if key in d and len(d[key]) == len(houses):
            d[key] = [b for i, b in enumerate(d[key]) if i not in gone]
    if gone:
        net.log.append(f"{len(gone)} buildings removed for parking lots")


# ---------------------------------------------------------------- the one outline

def longer(g, by):
    a, b = np.array(g.coords)
    u = (b - a) / np.hypot(*(b - a))
    return LineString([a - u*by, b + u*by])


def outline(net):
    lines = [LineString(l) for l in net.lines + net.turns + net.exits]
    net.over = unary_union([longer(g, 9).buffer(17, cap_style="flat") for g in net.spans]) if net.spans else Polygon()
    base = unary_union([g.buffer(HW, quad_segs=12) for g in lines] + [l["poly"] for l in net.lots] + heads(net))
    closed = base.buffer(FILLET, quad_segs=16).buffer(-FILLET, quad_segs=16)
    fill = closed.difference(base)
    deg = net.degree()
    zone = unary_union([Point(net.nodes[n]).buffer(60) for n, i in deg.items() if len(i) != 2]
                       + [Point(net.nodes[n]).buffer(35) for n, i in deg.items() if len(i) == 2]
                       + [Point(e[0]).buffer(35) for e in net.exits] + [l["poly"].buffer(22) for l in net.lots]
                       + [LineString(t).buffer(20) for t in net.turns])
    fill = unary_union([f for f in shapely.get_parts(fill) if f.intersects(zone)] or [Polygon()]).difference(net.water.buffer(3))
    fill = fill.difference(net.over)
    s = unary_union([base, fill]).buffer(0.05).buffer(-0.05)
    polys = [Polygon(p.exterior, [h for h in p.interiors if Polygon(h).area > 90]) for p in shapely.get_parts(s)]
    s = unary_union(polys)
    s = s.buffer(-1.5, quad_segs=8).buffer(1.5, quad_segs=8)            # no spikes
    s = unary_union([soften(p) for p in shapely.get_parts(s)])
    s = s.intersection(box(0.2, 0.2, net.size[0] - 0.2, net.size[1] - 0.2)).simplify(0.04)
    if s.geom_type != "Polygon":
        net.log.append(f"WARNING: the road network is in {len(s.geoms)} separate parts")
    return s


def rings(s):
    for p in shapely.get_parts(s):
        yield np.array(p.exterior.coords), True
        for h in p.interiors:
            yield np.array(h.coords), False


# ---------------------------------------------------------------- cutting along the terrain triangles

class Mesh:
    def __init__(self, net):
        self.net = net
        self.c = net.cell
        self.out = {}        # chunk -> [x, z, type, lat] vertex list, triangles as vertex triples

    def tris(self, geom, kind, lat_fn=None):
        """Cut `geom` along the terrain mesh and store its triangles."""
        parts = [g for g in shapely.get_parts(geom) if g.geom_type == "Polygon" and g.area > 1e-4]
        c = self.c
        got = []
        for g in parts:
            shapely.prepare(g)
            x0, y0, x1, y1 = g.bounds
            I, J = np.meshgrid(np.arange(int(x0 // c), int(x1 // c) + 1), np.arange(int(y0 // c), int(y1 // c) + 1))
            I, J = I.ravel(), J.ravel()
            boxes = shapely.box(I*c, J*c, (I+1)*c, (J+1)*c)
            full = shapely.contains_properly(g, boxes)
            a = np.stack([I[full]*c, J[full]*c], 1)
            ex, ez = np.array([c, 0.0]), np.array([0.0, c])
            got += [np.stack([a, a+ex, a+ez], 1), np.stack([a+ex, a+ex+ez, a+ez], 1)]
            part = ~full & shapely.intersects(g, boxes)
            b = np.stack([I[part]*c, J[part]*c], 1)
            tri = np.concatenate([np.stack([b, b+ex, b+ez], 1), np.stack([b+ex, b+ex+ez, b+ez], 1)])
            cut = shapely.intersection(shapely.polygons(tri), g)
            for q in shapely.get_parts(cut):
                if q.geom_type != "Polygon" or q.area < 1e-4:
                    continue
                k = np.array(q.exterior.coords)[:-1]
                if len(q.interiors) == 0 and abs(q.convex_hull.area - q.area) < 1e-6:
                    got.append(np.array([[k[0], k[i], k[i+1]] for i in range(1, len(k)-1)]))
                else:
                    for t in shapely.get_parts(shapely.constrained_delaunay_triangles(q)):
                        got.append(np.array(t.exterior.coords)[:3][None])
        if not got:
            return 0
        T = np.concatenate(got)
        cr = (T[:,1,0]-T[:,0,0])*(T[:,2,1]-T[:,0,1]) - (T[:,1,1]-T[:,0,1])*(T[:,2,0]-T[:,0,0])
        T = T[np.abs(cr) > 2e-4]; cr = cr[np.abs(cr) > 2e-4]
        T[cr < 0] = T[cr < 0][:, ::-1]          # clockwise seen from above: Godot's front side
        lat = np.zeros(T.shape[:2]) if lat_fn is None else lat_fn(T.reshape(-1, 2)).reshape(T.shape[:2])
        mid = T.mean(1)
        key = (mid // CHUNK).astype(int)
        for k in np.unique(key, axis=0):
            w = (key == k).all(1)
            self.out.setdefault((int(k[0]), int(k[1])), []).append((T[w], np.full(w.sum(), kind), lat[w]))
        return len(T)

    def pack(self):
        """Per chunk: unique vertices (uint16 x, z in 1/200 m from the chunk corner less 8 m; type; lat) and uint16 indices."""
        res = []
        for (cx, cz), items in sorted(self.out.items()):
            T = np.concatenate([i[0] for i in items]); K = np.concatenate([i[1] for i in items]); L = np.concatenate([i[2] for i in items])
            o = np.array([cx, cz]) * CHUNK - 8.0
            xz = np.round((T.reshape(-1, 2) - o) * 200).astype(np.int64)
            assert xz.min() >= 0 and xz.max() < 65536
            v = np.column_stack([xz, np.repeat(K, 3), np.round(np.clip(L.reshape(-1), 0, 1) * 255)]).astype(np.int64)
            uq, inv = np.unique(v, axis=0, return_inverse=True)
            idx = inv.reshape(-1, 3)
            idx = idx[(idx[:,0] != idx[:,1]) & (idx[:,1] != idx[:,2]) & (idx[:,0] != idx[:,2])]
            a, b, c = (uq[idx[:, k], :2] for k in range(3))
            cr = (b[:, 0]-a[:, 0])*(c[:, 1]-a[:, 1]) - (b[:, 1]-a[:, 1])*(c[:, 0]-a[:, 0])
            idx[cr < 0] = idx[cr < 0][:, ::-1]           # a sliver can turn over when it is rounded
            idx = idx[cr != 0]
            assert len(uq) < 65536
            raw = np.zeros(len(uq), dtype=[("x", "<u2"), ("z", "<u2"), ("k", "u1"), ("l", "u1")])
            raw["x"], raw["z"], raw["k"], raw["l"] = uq.T
            res.append({"at": [cx, cz], "verts": len(uq), "v": base64.b64encode(raw.tobytes()).decode(),
                        "i": base64.b64encode(idx.astype("<u2").tobytes()).decode()})
        return res


def edge_dist(s):
    b = shapely.get_parts(s.boundary)
    segs = []
    for l in b:
        k = shapely.get_coordinates(l)
        segs.append(np.stack([k[:-1], k[1:]], 1))
    segs = shapely.linestrings(np.concatenate(segs))
    tree = STRtree(segs)

    def f(p):
        q = shapely.points(p)
        i = tree.nearest(q)
        return shapely.distance(q, segs[i])
    return f


def kerb_blocks(net, s, cfg, lots):
    """Red and white blocks along every tight part of the outline."""
    w, block = cfg["curb_width_m"], cfg["curb_block_m"]
    a, b, n = [], [], 0
    skip = unary_union([l["poly"].buffer(3.5) for l in lots]) if lots else Polygon()
    spans = unary_union([g.buffer(12) for g in net.spans]) if net.spans else Polygon()
    skip = unary_union([skip, spans] + [LineString(e).buffer(HW + 2) for e in net.exits])
    for k, _ in rings(s):
        p = resample(k, 1.0, True)
        N = len(p)
        if N < 20:
            continue
        t = np.roll(p, -3, 0) - np.roll(p, 3, 0)
        ang = np.arctan2(t[:, 1], t[:, 0])
        turn = (np.roll(ang, -4) - np.roll(ang, 4) + np.pi) % (2*np.pi) - np.pi
        tight = np.abs(turn) / 8 > 1 / cfg["corner_radius_m"]
        tight &= ~shapely.intersects(skip, shapely.points(p))
        out = np.column_stack([t[:, 1], -t[:, 0]]) / np.hypot(*t.T)[:, None]
        probe = shapely.contains_xy(s, *(p + out * 0.4).T)
        out[probe] *= -1
        idx = np.flatnonzero(~tight)
        if len(idx) == 0:
            segs = [(0, N)]
        else:
            r = np.roll(tight, -idx[0])
            segs = [(x + idx[0], y + idx[0]) for x, y in runs(r)]
        for x, y in segs:
            if y - x < 5:
                continue
            x, y = x - 3, y + 3
            n += 1
            m = max(1, round((y - x) / block))
            cuts = np.linspace(x, y, m + 1).round().astype(int)
            for j in range(m):
                ii = np.arange(cuts[j], cuts[j+1] + 1) % N
                q = Polygon(np.vstack([p[ii] - out[ii]*0.12, (p[ii] + out[ii]*(w - 0.12))[::-1]]))
                if q.is_valid and q.area > 0.2 and not q.intersects(skip):
                    (a if j % 2 == 0 else b).append(q)
    cut = lambda g: unary_union(g) if g else Polygon()
    A = cut(a); B = cut(b).difference(A)
    return A, B, n


def footprint(b, yaw, m):
    """The building as it stands: long side along the street, turned by its yaw."""
    x, y, w, h = (v * m for v in b[:4])
    if yaw is None:
        return box(x, y, x + w, y + h)
    a = math.radians(yaw); L, D = max(w, h) / 2, min(w, h) / 2
    c = np.array([x + w/2, y + h/2]); u = np.array([math.cos(a), math.sin(a)]); v = np.array([-u[1], u[0]])
    return Polygon([c - u*L - v*D, c + u*L - v*D, c + u*L + v*D, c - u*L + v*D])


def build(mid):
    net = Net(mid)
    net.smooth_corners()
    join_exits(net)
    sprint_ends(net)
    place_lots(net)
    net.finish_routes()
    d, m = net.d, net.m
    s = outline(net)
    net.surface = s
    b = d["buildings_px"]
    mid_lines = unary_union([LineString(l) for l in net.lines + net.turns]).buffer(HW + 0.3)
    yaws = d.get("building_yaw", [])
    quiet = unary_union([mid_lines] + [LineString(e) for e in net.exits] + [l["poly"] for l in net.lots]).buffer(9.5) if mid == "coastal" else Polygon()
    near = unary_union([mid_lines, quiet])
    keep = [i for i, q in enumerate(b) if not footprint(q, yaws[i] if len(yaws) == len(b) else None, m).intersects(s.buffer(1.6))
            and not box(q[0]*m, q[1]*m, (q[0]+q[2])*m, (q[1]+q[3])*m).intersects(near)]
    if len(keep) < len(b):
        net.log.append(f"{len(b) - len(keep)} buildings too close to the road removed")
        for key in ("building_yaw", "buildings_px"):
            if len(d.get(key, [])) == len(b):
                d[key] = [d[key][i] for i in keep]
    cfg = json.loads(json.dumps(DRESS["default"]))
    for k, v in DRESS["maps"].get(mid, {}).items():
        cfg[k] = {**cfg[k], **v} if isinstance(v, dict) and isinstance(cfg.get(k), dict) else v
    dirt = d["surface"] != "asphalt"
    sw = float(cfg["runoff"]["width_m"])
    dist = edge_dist(s)
    lots = unary_union([Polygon(rect(l["c"], l["u"], l["w"], HW + 0.4, HW + l["dep"])) for l in net.lots]).intersection(s) if net.lots else Polygon()
    decks = unary_union([g.buffer(HW + 1.9 + 2, cap_style="flat") for g in net.spans]) if net.spans else Polygon()
    wet = unary_union([net.water, decks])

    mesh = Mesh(net)
    lat = lambda p: 1.0 - np.clip(dist(p) / HW, 0, 1)
    n_tri = mesh.tris(s.difference(lots), BODY, lat)
    n_tri += mesh.tris(lots, LOT, lat)
    ring = s.buffer(sw, quad_segs=6).difference(s).difference(wet)
    if dirt:
        A = B = Polygon(); corners = 0
    else:
        A, B, corners = kerb_blocks(net, s, cfg, net.lots)
    kerbs = unary_union([A, B])
    trap = Polygon()
    if "corner_runoff" in cfg and not kerbs.is_empty:
        trap = ring.intersection(kerbs.buffer(sw)).difference(kerbs)
    out = lambda p: np.clip(dist(p) / sw, 0, 1)
    n_tri += mesh.tris(ring.difference(unary_union([kerbs, trap])), SHOULDER, out)
    n_tri += mesh.tris(trap, TRAP, out)
    n_tri += mesh.tris(A, KERB_A); n_tri += mesh.tris(B, KERB_B)
    # paint, laid 3 cm over the body
    crossings = 0
    if not dirt:
        ln = s.buffer(-0.5).difference(s.buffer(-0.72)).difference(lots.buffer(0.3))
        ln = ln.difference(unary_union([LineString(rect(l["c"], l["u"], l["w"] + 1, HW, HW)[:2]).buffer(0.8) for l in net.lots]) if net.lots else Polygon())
        deg = net.degree()
        hub = [Point(net.nodes[n]) for n, i in deg.items() if len(i) > 2]
        core = unary_union([h.buffer(15) for h in hub]) if hub else Polygon()
        dashes, bars = [], []
        todo = float(cfg["crosswalks"]["every_m"]) * 0.4 if cfg.get("crosswalks") else 1e9
        for l in net.lines + net.exits:
            g = LineString(l)
            n = max(1, round(g.length / 9.0))
            step = g.length / n
            for j in range(n):
                x = (j + 0.5) * step
                pc = np.array([g.interpolate(x + o).coords[0] for o in (-1.5, 0, 1.5)])
                dd = dist(pc)
                if dd.max() > HW + 0.55 or dd.min() < HW - 0.9 or core.contains(Point(pc[1])):
                    continue
                seg = shapely.ops.substring(g, x - 1.7, x + 1.7)
                if seg.length > 1:
                    dashes.append(seg.buffer(0.16, cap_style="flat"))
            if cfg.get("crosswalks") and any(l is e for e in net.lines):
                cw = cfg["crosswalks"]
                x = todo
                while x < g.length - 26:
                    pc = np.array([g.interpolate(x + o).coords[0] for o in range(-12, 13, 4)])
                    straight = LineString([pc[0], pc[-1]])
                    ok = x > 26 and max(straight.distance(Point(q)) for q in pc) < 0.5 and np.ptp(dist(pc)) < 0.5 and not Point(pc[3]).within(decks.buffer(10))
                    if ok:
                        t = (pc[-1] - pc[0]) / np.hypot(*(pc[-1] - pc[0])); v = np.array([-t[1], t[0]])
                        for o in np.arange(-HW + 1.2, HW - 1.3, 1.1):
                            c = pc[3] + v * (o + 0.25)
                            bars.append(LineString([c - t*1.7, c + t*1.7]).buffer(0.27, cap_style="flat"))
                        crossings += 1
                    x += cw["every_m"] if ok else 12
                todo = max(x - g.length, 0)
        bar = unary_union(bars) if bars else Polygon()
        dash = unary_union(dashes).intersection(s).difference(bar.buffer(1.2)) if dashes else Polygon()
        n_tri += mesh.tris(ln, EDGE); n_tri += mesh.tris(dash, CENTRE); n_tri += mesh.tris(bar, WHITE)
    # parking bays
    bays, cars, stops, info = [], [], [], []
    rng = np.random.default_rng(sum(map(ord, mid)))
    for k, l in enumerate(net.lots):
        u, v = l["u"], np.array([-l["u"][1], l["u"][0]])
        back = HW + l["dep"] - 1.0
        n = int((l["w"] - 3) // BAY_W)
        x0 = -n * BAY_W / 2
        for j in range(n + 1):
            q = l["c"] + v * (x0 + j * BAY_W)
            bays.append(LineString([q + u*(back - BAY_D), q + u*back]).buffer(0.07, cap_style="flat"))
        yaw = math.degrees(math.atan2(-u[0], u[1]))
        for j in range(n):
            q = l["c"] + v * (x0 + (j + 0.5) * BAY_W)
            stops.append([*(q + u*(back - 0.35)), round(yaw, 2)])
            if rng.random() < 0.42:
                cars.append([*(q + u*(back - 0.6 - 2.3)), round(yaw + (180 if rng.random() < 0.6 else 0), 2)])
        info.append({"px": (np.array(l["poly"].exterior.coords)[:4] / m).round(2).tolist(), "entrance_px": (l["c"] / m).round(2).tolist(),
                     "yaw": round(yaw, 1), "bays": n, "style": l["style"], "dead_end_ids": l["ids"]})
    if bays:
        n_tri += mesh.tris(unary_union(bays).intersection(lots), WHITE)
    # rails along the wall line, open where an exit leaves the map
    rails = []
    if WALLS.get(mid):
        inner = box(3, 3, net.size[0] - 3, net.size[1] - 3).difference(decks)
        g = s.buffer(RAIL, quad_segs=6).boundary.intersection(inner)
        for l in shapely.get_parts(shapely.line_merge(g)):
            if l.length > 6:
                rails.append(resample(np.array(l.coords), 3.0).round(2).tolist())
    # distance image, two samples per terrain cell
    gx, gy = net.cols * 2, net.rows * 2
    X, Y = np.meshgrid((np.arange(gx) + 0.5) * net.cell / 2, (np.arange(gy) + 0.5) * net.cell / 2)
    pts = np.column_stack([X.ravel(), Y.ravel()])
    near = shapely.contains_xy(s.buffer(SDF_RANGE + 1), *pts.T)
    sd = np.full(len(pts), SDF_RANGE)
    e = dist(pts[near]); ins = shapely.contains_xy(s, *pts[near].T)
    sd[near] = np.where(ins, -e, e)
    img = np.clip(np.round((sd / SDF_RANGE + 1) * 127.5), 0, 255).astype(np.uint8).reshape(gy, gx)
    # solid ground the centre lines do not cover, for "how far is the nearest road"
    core = s.buffer(-HW + 0.6)
    lines = unary_union([LineString(l) for l in net.lines + net.turns])
    q = pts[shapely.contains_xy(core, *pts.T)]
    q = q[shapely.distance(shapely.points(q), lines) > 2.5]
    extra = (q[::2]).round(1).tolist()

    # ---- write
    def px(p):
        return (np.asarray(p) / m).round(2).tolist()
    d["roads_px"] = [px(l) for l in net.lines]
    d["turns_px"] = [px(l) for l in net.turns]
    d["graph"]["nodes"] = px(net.nodes)
    deg = net.degree()
    d["junctions"] = [j | {"px": px(net.nodes[j["node"]])} for j in d["junctions"]]
    for i, r in enumerate(d["routes"]):
        p = net.routes[i]
        r["points_px"] = px(p)
        q = np.vstack([p, p[:1]]) if r["closed"] else p
        r["length_m"] = round(float(cum(q)[-1]), 1)
        r["min_radius_m"] = round(float(radius(np.vstack([p, p[:12]]) if r["closed"] else p)), 1)
    d["parking_lots"] = info
    os.makedirs(DST, exist_ok=True)
    for f in ("heightmap", "water"):
        if os.path.abspath(SRC) != os.path.abspath(DST):
            shutil.copy(f"{SRC}/{d['files'][f]}", f"{DST}/{d['files'][f]}")
    if "deck" in d and os.path.abspath(SRC) != os.path.abspath(DST):
        shutil.copy(f"{SRC}/{d['deck']['file']}", f"{DST}/{d['deck']['file']}")
    Image.fromarray(img).save(f"{DST}/{mid}_surface.png")
    ground_image(net).save(f"{DST}/{mid}_ground.png")
    minimap(net).save(f"{DST}/{d['files']['minimap']}")
    json.dump(d, open(f"{DST}/{mid}.json", "w"), separators=(",", ":"))
    if mid in PREVIEW_STYLE:   # the six first maps have their own preview style; it reads the files written above
        preview(mid, DST).save(f"{DST}/{d['files']['minimap']}")
    json.dump({"_comment": "DRIFTLINE road surface, generated by tools/build_roads.py. Do not edit.", "chunk_m": CHUNK, "cell_m": net.cell,
               "stats": {"kerb_corners": corners, "crosswalks": crossings, "trap_m2": round(trap.area), "triangles": n_tri},
               "chunks": mesh.pack(), "rails": rails, "extra": extra,
               "stops": np.round(stops, 2).tolist(), "cars": np.round(cars, 2).tolist()},
              open(f"{DST}/{mid}_roads.json", "w"), separators=(",", ":"))
    print(f"== {mid}: {n_tri} triangles, {len(net.lots)} lots, {corners} kerbed corners, {os.path.getsize(f'{DST}/{mid}_roads.json')//1024} KB")
    for l in net.log:
        print("  ", l)
    report(net)
    return net


GROUND = ["", "plaza", "park", "parking", "field_a", "field_b", "dirt_path", "rock", "forest_floor", "sand", "paddock"]


def ground_image(net):
    """Terrain corner grid (cols + 1) x (rows + 1), value = index into GROUND."""
    k = 4
    im = Image.new("L", ((net.cols + 1) * k, (net.rows + 1) * k), 0)
    dr = ImageDraw.Draw(im)
    f = net.m / net.cell * k
    for g in net.d.get("ground_px", []):
        if g["type"] in GROUND:
            dr.polygon([(x * f, y * f) for x, y in g["px"]], fill=GROUND.index(g["type"]))
    return im.resize((net.cols + 1, net.rows + 1), Image.NEAREST)


def minimap(net):
    sc = net.d["minimap_scale"]
    im = Image.open(f"{SRC}/{net.d['files']['minimap']}").convert("RGB")
    k = 4
    big = im.resize((im.width * k, im.height * k), Image.LANCZOS)
    dr = ImageDraw.Draw(big)
    f = sc * k / net.m
    for p in shapely.get_parts(net.surface.buffer(2.5)):
        dr.polygon([(x*f, y*f) for x, y in p.exterior.coords], fill=(236, 238, 240))
        for h in p.interiors:
            a = np.array(h.coords)
            c = im.getpixel((int(np.clip(a[:, 0].mean()*f/k, 0, im.width-1)), int(np.clip(a[:, 1].mean()*f/k, 0, im.height-1))))
            crop = Image.new("L", big.size, 0)
            ImageDraw.Draw(crop).polygon([(x*f, y*f) for x, y in h.coords], fill=255)
            big.paste(im.resize(big.size, Image.LANCZOS), (0, 0), crop)
    dr = ImageDraw.Draw(big)
    for l in net.lots:
        dr.polygon([(x*f, y*f) for x, y in l["poly"].exterior.coords], fill=(255, 176, 72))
    return big.resize(im.size, Image.LANCZOS)


def report(net):
    """Design checks: every route drives on paved road with room at both ends."""
    s, d = net.surface, net.d
    for i, r in enumerate(d["routes"]):
        p = net.routes[i]
        bad = int((~shapely.contains(s.buffer(0.3), shapely.points(p).tolist() and shapely.buffer(shapely.points(p), 6.0))).sum())
        line = f"   {r['id']}: {r['length_m']} m, tightest R {r['min_radius_m']}"
        if bad:
            line += f"  !! {bad} points without 6 m of road each side"
        if not r["closed"]:
            room = []
            for a, b in ((p[0], p[2]), (p[-1], p[-3])):
                t = (a - b) / np.hypot(*(a - b))
                room.append(next((x for x in range(0, 60) if not s.contains(Point(a + t*x).buffer(4.6))), 60))
            line += f"  road behind start {room[0]} m, after finish {room[1]} m"
        print(line)


if __name__ == "__main__":
    for name in (sys.argv[1:] or MAPS):
        build(name)
