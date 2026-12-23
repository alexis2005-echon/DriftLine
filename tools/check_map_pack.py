"""Automated checker for DriftLine map packs against backup.

Usage:
  python tools/check_map_pack.py [pack_dir] [backup_dir]

Defaults:
  pack_dir   = model-sources/maps/staged
  backup_dir = model-sources/maps/backup/driftline_map_pack
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DEFAULT_PACK = os.path.join(ROOT, "model-sources", "maps", "staged")
DEFAULT_BACKUP = os.path.join(ROOT, "model-sources", "maps", "backup", "driftline_map_pack")
MAPS = ["mountain_pass", "city", "suburban", "closed_circuit", "coastal", "dirt_rally"]
ROAD_W = 14.0
ROAD_HW = ROAD_W * 0.5


def load_height(defn, pack_dir):
    rgb = np.array(Image.open(os.path.join(pack_dir, defn["files"]["heightmap"])).convert("RGB")).astype(np.int64)
    raw = rgb[..., 0] * 256 + rgb[..., 1]
    lo, hi = defn["height_range_m"]
    return lo + raw / 65535.0 * (hi - lo)


def load_water(defn, pack_dir):
    return np.array(Image.open(os.path.join(pack_dir, defn["files"]["water"])).convert("L")) > 127


def height_at(hgrid, mpp, cell_px, x_px, y_px):
    rows, cols = hgrid.shape
    gx = np.clip(x_px / cell_px - 0.5, 0, cols - 1.001)
    gy = np.clip(y_px / cell_px - 0.5, 0, rows - 1.001)
    ix, iy = int(gx), int(gy)
    fx, fy = gx - ix, gy - iy
    h00 = hgrid[iy, ix]
    h10 = hgrid[iy, ix + 1]
    h01 = hgrid[iy + 1, ix]
    h11 = hgrid[iy + 1, ix + 1]
    return (h00 * (1 - fx) + h10 * fx) * (1 - fy) + (h01 * (1 - fx) + h11 * fx) * fy


def polyline_len_m(pts_px, mpp):
    p = np.asarray(pts_px, float)
    if len(p) < 2:
        return 0.0
    return float(np.linalg.norm(np.diff(p, axis=0), axis=1).sum() * mpp)


def sample_polyline_m(pts_px, mpp, step_m=2.0):
    p = np.asarray(pts_px, float) * mpp
    if len(p) < 2:
        return p
    seg = np.linalg.norm(np.diff(p, axis=0), axis=1)
    cum = np.concatenate([[0.0], np.cumsum(seg)])
    total = cum[-1]
    if total < 1e-3:
        return p[:1]
    n = max(2, int(round(total / step_m)) + 1)
    t = np.linspace(0, total, n)
    return np.stack([np.interp(t, cum, p[:, 0]), np.interp(t, cum, p[:, 1])], axis=1)


def route_min_radius_m(pts_px, closed, mpp):
    p = np.asarray(pts_px, float) * mpp
    n = len(p)
    if n < 5:
        return 1e9
    pts = np.vstack([p, p[:1]]) if closed else p
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    cum = np.concatenate([[0.0], np.cumsum(seg)])
    total = cum[-1]
    if total < 1e-3:
        return 1e9
    ds = 2.0
    m = max(8, int(round(total / ds)))
    t = np.linspace(0, total, m, endpoint=not closed) if closed else np.linspace(0, total, m)
    s = np.stack([np.interp(t, cum, pts[:, 0]), np.interp(t, cum, pts[:, 1])], axis=1)
    i = np.arange(m)
    if closed:
        d = np.roll(s, -1, axis=0) - np.roll(s, 1, axis=0)
        ia, ib = (i - 2) % m, (i + 2) % m
    else:
        d = np.gradient(s, axis=0)
        ia, ib = np.maximum(i - 2, 0), np.minimum(i + 2, m - 1)
    ang = np.arctan2(d[:, 1], d[:, 0])
    step = total / (m if closed else m - 1)
    k = np.abs((ang[ib] - ang[ia] + math.pi) % (2 * math.pi) - math.pi) / (4 * step)
    return 1.0 / k.max() if k.max() > 0 else 1e9


def point_in_poly(pt, poly):
    x, y = pt
    inside = False
    n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        if ((y1 > y) != (y2 > y)) and (x < (x2 - x1) * (y - y1) / (y2 - y1 + 1e-12) + x1):
            inside = not inside
    return inside


def max_slope_along(line_m, hgrid, mpp, cell_px, deck_fn=None, win_m=20.0):
    """Steepest rise over win_m along a line in metres. Returns (raw slope, point in px)."""
    seg = np.linalg.norm(np.diff(line_m, axis=0), axis=1)
    cum = np.concatenate([[0.0], np.cumsum(seg)])
    if cum[-1] <= win_m:
        return 0.0, None
    ts = np.arange(0.0, cum[-1] + 1e-3, 2.0)
    q = np.stack([np.interp(ts, cum, line_m[:, 0]), np.interp(ts, cum, line_m[:, 1])], axis=1)
    hs = np.array([height_at(hgrid, mpp, cell_px, x / mpp, y / mpp) for x, y in q])
    n = int(win_m / 2.0)
    sl = np.abs(hs[n:] - hs[:-n]) / win_m
    if deck_fn is not None:
        deck = np.array([deck_fn(x, y) for x, y in q])
        sl[deck[n:] | deck[:-n]] = 0.0
    i = int(np.argmax(sl))
    return float(sl[i]), (round(float(q[i, 0] / mpp)), round(float(q[i, 1] / mpp)))


def game_ground(d, hgrid, extra_lines=()):
    """The ground the game builds: TerrainMap.flatten_under() on the roads and turns, exaggeration applied. extra_lines
    (exit roads) are flattened the same way, as the game code will do."""
    mpp = float(d["metres_per_pixel"])
    cell = float(d["grid"]["cell_px"]) * mpp
    h = hgrid * float(d.get("vertical_exaggeration", 1.15))
    rows, cols = h.shape
    hw, fade = float(d["road_width_m"]) * 0.5 + 2.0, 12.0
    reach = hw + fade
    best_w = np.zeros(rows * cols)
    best_h = np.zeros(rows * cols)
    best_d = np.full(rows * cols, np.inf)
    rc = int(math.ceil(reach / cell))
    off = np.arange(-rc, rc + 1)
    OC, OR = np.meshgrid(off, off)
    for line in list(d["roads_px"]) + list(d.get("turns_px", [])) + [x["px"] for x in extra_lines]:
        pts = sample_polyline_m(line, mpp, 2.0)
        n = len(pts)
        if n < 2:
            continue
        ds = float(np.linalg.norm(np.diff(pts, axis=0), axis=1).mean())
        prof = np.array([height_at(h, mpp, float(d["grid"]["cell_px"]), x / mpp, y / mpp) for x, y in pts])
        cs = np.concatenate([[0.0], np.cumsum(prof)])
        i = np.arange(n)
        win = max(2, int(40.0 / ds))
        k = np.minimum(win, np.minimum(i, n - 1 - i))
        smooth = (cs[i + k + 1] - cs[i - k]) / (2 * k + 1)
        for j in range(0, n, max(1, int(cell * 2.5 / ds))):
            c0, r0 = int(pts[j, 0] / cell), int(pts[j, 1] / cell)
            C, R = (c0 + OC).ravel(), (r0 + OR).ravel()
            ok = (C >= 0) & (C < cols) & (R >= 0) & (R < rows)
            C, R = C[ok], R[ok]
            dist = np.hypot((C + 0.5) * cell - pts[j, 0], (R + 0.5) * cell - pts[j, 1])
            idx = R * cols + C
            m = (dist <= reach) & (dist < best_d[idx])
            idx, dist = idx[m], dist[m]
            t = np.clip((dist - hw) / fade, 0.0, 1.0)
            best_d[idx] = dist
            best_w[idx] = 1.0 - t * t * (3 - 2 * t)
            best_h[idx] = smooth[j]
    flat = h.ravel()
    return np.where(best_w > 0.0, flat + (best_h - flat) * best_w, flat).reshape(h.shape)


def lot_samples_m(lot, mpp, step=2.0):
    c = np.asarray(lot["px"], float) * mpp
    a, b, d = c[0], c[1], c[3]
    nu = max(2, int(np.linalg.norm(b - a) / step) + 1)
    nv = max(2, int(np.linalg.norm(d - a) / step) + 1)
    U, V = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv))
    return a + U.reshape(-1, 1) * (b - a) + V.reshape(-1, 1) * (d - a)


def check_sites(map_id, d, hgrid, water, road_pts_m, bridges, on_deck, fails, warns):
    """Section F (lots and closed exit roads), cliffs beside paved ground and the camera's view of the road."""
    mpp = float(d["metres_per_pixel"])
    cell_px = float(d["grid"]["cell_px"])
    cell = cell_px * mpp
    ex = float(d.get("vertical_exaggeration", 1.15))
    rows, cols = hgrid.shape
    iw, ih = d["image_px"]
    lots = d.get("parking_lots", [])
    exits = d.get("exit_roads", [])
    nodes = [np.asarray(n, float) * mpp for n in d["graph"]["nodes"]]
    deg = {}
    for e in d["graph"]["edges"]:
        deg[e[0]] = deg.get(e[0], 0) + 1
        deg[e[1]] = deg.get(e[1], 0) + 1
    paved = [road_pts_m] + [sample_polyline_m(t, mpp, 2.0) for t in d.get("turns_px", [])]
    road_tree = cKDTree(np.vstack(paved))
    exit_lines = [sample_polyline_m(x["px"], mpp, 2.0) for x in exits]
    lot_pts = [lot_samples_m(o, mpp) for o in lots]
    sprints = [(np.asarray(r["points_px"][0], float) * mpp, np.asarray(r["points_px"][-1], float) * mpp)
               for r in d["routes"] if not r["closed"]]
    blds = d.get("buildings_px", [])
    rects = [np.array([x, y, x + w, y + h], float) * mpp for x, y, w, h, _f in blds]

    def cell_of(q):
        return (np.clip((q[:, 1] / cell).astype(int), 0, rows - 1), np.clip((q[:, 0] / cell).astype(int), 0, cols - 1))

    def near_buildings(q, dist):
        hits = 0
        for r in rects:
            dx = np.maximum(np.maximum(r[0] - q[:, 0], q[:, 0] - r[2]), 0.0)
            dy = np.maximum(np.maximum(r[1] - q[:, 1], q[:, 1] - r[3]), 0.0)
            if np.hypot(dx, dy).min() < dist:
                hits += 1
        return hits

    # exits
    for i, (x, line) in enumerate(zip(exits, exit_lines)):
        tag = "exit %d" % i
        end = x["px"][-1]
        if not (end[0] <= 0.5 or end[1] <= 0.5 or end[0] >= iw - 0.5 or end[1] >= ih - 0.5):
            fails.append(f"{tag} does not reach the map border")
        bar = np.asarray(x["barrier_px"], float) * mpp
        cum = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        j = int(np.argmin(np.linalg.norm(line - bar, axis=1)))
        if np.linalg.norm(line[j] - bar) > 2.0:
            fails.append(f"{tag} barrier is not on its road")
        start = line[0]
        from_end = any(deg.get(n, 0) == 1 and np.linalg.norm(p - start) < 3.0 for n, p in enumerate(nodes))
        if not from_end and road_tree.query(bar)[0] < 12.0:
            fails.append(f"{tag} barrier {road_tree.query(bar)[0]:.1f} m from the main road (side exit needs 13)")
        for a, b in sprints:
            if np.linalg.norm(a - bar) < 18.0:
                fails.append(f"{tag} barrier takes the grid of a sprint")
            if np.linalg.norm(b - bar) < 29.0:
                warns.append(f"{tag} barrier {np.linalg.norm(b - bar):.0f} m from a sprint finish (30 wanted)")
        past = line[cum > 32.0]
        if len(past) and road_tree.query(past)[0].min() < 15.0:
            at = past[int(np.argmin(road_tree.query(past)[0]))] / mpp
            fails.append(f"{tag} meets another road near px {np.round(at).astype(int).tolist()}")
        if water[cell_of(line)].any():
            fails.append(f"{tag} crosses water")
        n = near_buildings(line, 9.0)
        if n:
            fails.append(f"{tag}: {n} buildings within 9 m of it")
        sl, at = max_slope_along(line, hgrid, mpp, cell_px)
        if sl > 0.1045:
            fails.append(f"{tag} slope {sl * 100:.1f}% raw at px {at}")
    # lots
    for i, (o, q) in enumerate(zip(lots, lot_pts)):
        tag = "lot %d" % i
        if road_tree.query(q)[0].min() < 6.5:
            fails.append(f"{tag} covers a road")
        ent = np.asarray(o["entrance_px"], float) * mpp
        if road_tree.query(ent)[0] > 10.0:
            fails.append(f"{tag} entrance is not on a road")
        if water[cell_of(q)].any():
            fails.append(f"{tag} on water")
        if q[:, 0].min() < 0 or q[:, 1].min() < 0 or q[:, 0].max() > iw * mpp or q[:, 1].max() > ih * mpp:
            fails.append(f"{tag} leaves the map")
        if near_buildings(q, 2.0):
            fails.append(f"{tag} touches a building")
        for a, b in sprints:
            if min(np.linalg.norm(q - a, axis=1).min(), np.linalg.norm(q - b, axis=1).min()) < 20.0:
                fails.append(f"{tag} covers a sprint grid or finish")
        hs = np.array([height_at(hgrid, mpp, cell_px, x / mpp, y / mpp) for x, y in q])
        if (hs.max() - hs.min()) * ex > 0.7:
            fails.append(f"{tag} not level ({(hs.max() - hs.min()) * ex:.1f} m)")
        for line in exit_lines:
            if cKDTree(line).query(q)[0].min() < 9.0:
                fails.append(f"{tag} touches an exit road")
    # every true dead end has a lot or an exit
    for n, p in enumerate(nodes):
        if deg.get(n, 0) != 1:
            continue
        ok = any(np.linalg.norm(line[0] - p) < 45.0 for line in exit_lines)
        ok = ok or any(np.linalg.norm(np.asarray(o["entrance_px"], float) * mpp - p) < 55.0 for o in lots)
        if not ok:
            fails.append(f"dead end at px {np.round(p / mpp).astype(int).tolist()} has no lot or exit road")
    # new areas keep clear of exits and lots
    extra = exit_lines + lot_pts
    if extra:
        q = np.vstack(extra) / mpp
        for key in ("ground_px", "forest_px"):
            hit = 0
            for gp in d.get(key, []):
                poly = gp["px"]
                if any(point_in_poly((x, y), poly) for x, y in q[::2]):
                    hit += 1
            if hit:
                fails.append(f"{key} polygons on a lot or exit road: {hit}")
        tree = cKDTree(q * mpp)
        bad = sum(1 for pl in d.get("placements", []) if tree.query(np.asarray(pl["px"], float) * mpp)[0] < 9.0)
        if bad:
            fails.append(f"placements on a lot or exit road: {bad}")
    # route slopes, measured on the ground the game builds
    ground = game_ground(d, hgrid, exits)
    worst = 0.0
    for r in d["routes"]:
        sl, at = max_slope_along(sample_polyline_m(r["points_px"], mpp, 2.0), ground, mpp, cell_px, on_deck)
        worst = max(worst, sl)
        if sl > 0.1205:
            fails.append(f"route {r['id']} slope {sl * 100:.1f}% in game at px {at}")
    d["_route_slope"] = worst
    if map_id == "mountain_pass":   # Summit Run: wall on one side, drop on the other
        line = sample_polyline_m(next(r for r in d["routes"] if r["id"] == "summit_run")["points_px"], mpp, 5.0)
        t = np.gradient(line, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1), 1e-9)[:, None]
        got = 0
        for p, u in zip(line, t):
            y0 = height_at(ground, mpp, cell_px, p[0] / mpp, p[1] / mpp)
            rise, fall = [0.0, 0.0], [0.0, 0.0]
            for i, side in enumerate((-1.0, 1.0)):
                for r in np.arange(15.0, 60.1, 3.0):
                    q = p + side * r * np.array([-u[1], u[0]])
                    if road_tree.query(q)[0] < 13.0:
                        break
                    dy = height_at(ground, mpp, cell_px, q[0] / mpp, q[1] / mpp) - y0
                    rise[i], fall[i] = max(rise[i], dy), min(fall[i], dy)
            got += any(rise[i] >= 6.0 and fall[1 - i] <= -6.0 for i in (0, 1))
        d["_wall_drop"] = got / len(line)
        if got / len(line) < 0.5:
            fails.append(f"wall and drop on only {100 * got / len(line):.0f}% of Summit Run (50% wanted)")
        if (hgrid.min()) < 3.45:
            fails.append(f"ground below 3.5 m raw: {hgrid.min():.2f}")
    # cliffs within 12 m of paved ground
    hx = np.pad(ground, 1, mode="edge")
    gx = (hx[1:-1, 2:] - hx[1:-1, :-2]) / (2 * cell)
    gy = (hx[2:, 1:-1] - hx[:-2, 1:-1]) / (2 * cell)
    cliff = np.degrees(np.arctan(np.hypot(gx, gy))) > 35.0
    rr, cc = np.nonzero(cliff)
    if len(rr):
        q = np.stack([(cc + 0.5) * cell, (rr + 0.5) * cell], axis=1)
        near = road_tree.query(q)[0] <= 12.0
        if exit_lines:
            near |= cKDTree(np.vstack(exit_lines)).query(q)[0] <= 12.0
        if lot_pts:
            near |= cKDTree(np.vstack(lot_pts)).query(q)[0] <= 12.0
        near &= ~np.array([on_deck(x, y) for x, y in q])
        if near.any():
            at = q[near][0] / mpp
            fails.append(f"cliff cells within 12 m of a road, lot or exit: {int(near.sum())} e.g. px {np.round(at).astype(int).tolist()}")
    # the camera (48 m up, 36 m behind) sees the car on every route
    hidden = 0
    for r in d["routes"]:
        line = sample_polyline_m(r["points_px"], mpp, 4.0)
        t = np.gradient(line, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1), 1e-9)[:, None]
        for p, u in zip(line, t):
            y0 = height_at(ground, mpp, cell_px, p[0] / mpp, p[1] / mpp)
            for f in (0.25, 0.5, 0.75, 1.0):
                q = p - u * 36.0 * f
                if height_at(ground, mpp, cell_px, q[0] / mpp, q[1] / mpp) > y0 + 48.0 * f - 1.0:
                    hidden += 1
                    break
    if hidden:
        fails.append(f"road hidden from the camera at {hidden} route samples")


def check_map(map_id, pack_dir, backup_dir, bridges):
    fails = []
    warns = []
    p_json = os.path.join(pack_dir, f"{map_id}.json")
    b_json = os.path.join(backup_dir, f"{map_id}.json")
    if not os.path.exists(p_json):
        return ["missing json"], [], {}
    d = json.load(open(p_json))
    b = json.load(open(b_json))

    mpp = float(d["metres_per_pixel"])
    ex = float(d.get("vertical_exaggeration", 1.15))
    cell_px = float(d["grid"]["cell_px"])
    hgrid = load_height(d, pack_dir)
    water = load_water(d, pack_dir)
    rows, cols = hgrid.shape

    # 1. Fixed metadata (section 4)
    if d["id"] != b["id"]:
        fails.append("map id changed")
    if d["metres_per_pixel"] != b["metres_per_pixel"]:
        fails.append("metres_per_pixel changed")
    if d["image_px"] != b["image_px"]:
        fails.append("image_px changed")

    # 2. Graph edges, stubs, sharp joins, total length
    nodes = d["graph"]["nodes"]
    edges = d["graph"]["edges"]
    polylines = d.get("roads_px") or [
        [nodes[e[0]], nodes[e[1]]] for e in edges
    ]
    deg = {}
    for e in edges:
        deg[e[0]] = deg.get(e[0], 0) + 1
        deg[e[1]] = deg.get(e[1], 0) + 1

    total_road_m = 0.0
    stubs = []
    all_road_pts_m = []
    for ei, (e, poly) in enumerate(zip(edges, polylines)):
        L = polyline_len_m(poly, mpp)
        total_road_m += L
        if (deg.get(e[0], 0) == 1 or deg.get(e[1], 0) == 1) and L < 25.0:
            stubs.append((ei, round(L, 1)))
        pts_m = sample_polyline_m(poly, mpp, 2.0)
        if len(pts_m) > 0:
            all_road_pts_m.append(pts_m)
    if stubs:
        fails.append(f"dead-end stubs < 25m: {stubs}")

    road_pts_m = np.vstack(all_road_pts_m) if all_road_pts_m else np.zeros((0, 2))
    road_tree = cKDTree(road_pts_m) if len(road_pts_m) else None

    # Sharp joins (< 50 deg)
    incident = {}
    for ei, (e, poly) in enumerate(zip(edges, polylines)):
        p = np.asarray(poly, float)
        if len(p) < 2:
            continue
        for end_idx, ni in ((0, e[0]), (-1, e[1])):
            nxt = 1 if end_idx == 0 else -2
            v = p[nxt] - p[end_idx]
            ln = float(np.linalg.norm(v))
            if ln > 1e-6:
                incident.setdefault(ni, []).append((ei, v / ln))
    sharp = []
    for ni, vecs in incident.items():
        if len(vecs) < 2:
            continue
        for i in range(len(vecs)):
            for j in range(i + 1, len(vecs)):
                cos_a = float(np.clip(np.dot(vecs[i][1], vecs[j][1]), -1.0, 1.0))
                ang = math.degrees(math.acos(cos_a))
                if ang < 50.0:
                    nx, ny = nodes[ni]
                    sharp.append((round(nx), round(ny), round(ang, 1)))
    if sharp:
        fails.append(f"sharp joins < 50 deg: {len(sharp)} e.g. {sharp[:5]}")

    # 3. Routes (section 4)
    b_routes = {r["id"]: r for r in b["routes"]}
    p_routes = {r["id"]: r for r in d["routes"]}
    for rid, br in b_routes.items():
        if rid not in p_routes:
            fails.append(f"missing route {rid}")
            continue
        pr = p_routes[rid]
        for k in ("name", "mode", "tiers"):
            if pr.get(k) != br.get(k):
                fails.append(f"route {rid} {k} changed")
        if pr.get("closed") != br.get("closed"):
            fails.append(f"route {rid} closed changed")
        len_diff = abs(pr["length_m"] - br["length_m"]) / max(br["length_m"], 1e-3)
        if len_diff > 0.05:
            fails.append(f"route {rid} length_m {pr['length_m']:.0f} vs {br['length_m']:.0f} ({len_diff*100:.1f}% > 5%)")
        closed = pr.get("closed", False)
        pts = pr.get("points_px", [])
        rmin = route_min_radius_m(pts, closed, mpp)
        if rmin < 13.0:
            fails.append(f"route {rid} min radius {rmin:.1f} m < 13.0 m")

    # 4. Road height range and road slope (measured over 20 m, max 10.4% raw / 12% in game)
    road_hs = []
    max_slope = 0.0
    max_slope_pos = None

    def on_deck(x_m, y_m):   # the river bed under a bridge is not the road
        for br in bridges:
            if br["map"] != map_id:
                continue
            a, b2 = np.asarray(br["from"], float), np.asarray(br["to"], float)
            ab = b2 - a
            t = float(np.clip(np.dot([x_m - a[0], y_m - a[1]], ab) / np.dot(ab, ab), 0.0, 1.0))
            if math.hypot(*(np.array([x_m, y_m]) - (a + t * ab))) < 30.0:
                return True
        return False

    for ei, poly in enumerate(polylines):
        pts_px = np.asarray(poly, float)
        if len(pts_px) < 2:
            continue
        seg = np.linalg.norm(np.diff(pts_px, axis=0), axis=1) * mpp
        cum = np.concatenate([[0.0], np.cumsum(seg)])
        total = cum[-1]
        if total < 2.0:
            continue
        ts = np.arange(0.0, total + 1e-3, 2.0)
        xs = np.interp(ts, cum, pts_px[:, 0])
        ys = np.interp(ts, cum, pts_px[:, 1])
        hs = np.array([height_at(hgrid, mpp, cell_px, x, y) for x, y in zip(xs, ys)])
        deck = np.array([on_deck(x * mpp, y * mpp) for x, y in zip(xs, ys)])
        road_hs.extend(hs[~deck].tolist())
        # 20 m window slope
        win = 10  # 10 * 2 m = 20 m
        if len(hs) > win:
            sl = np.abs(hs[win:] - hs[:-win]) / 20.0
            sl[deck[win:] | deck[:-win]] = 0.0
            idx = int(np.argmax(sl))
            if sl[idx] > max_slope:
                max_slope = float(sl[idx])
                max_slope_pos = (round(float(xs[idx])), round(float(ys[idx])))
    h_min = min(road_hs) if road_hs else 0.0
    h_max = max(road_hs) if road_hs else 0.0
    h_range_raw = h_max - h_min
    h_range_game = h_range_raw * ex
    if max_slope > 0.1045:
        fails.append(f"road slope {max_slope*100:.1f}% raw ({max_slope*ex*100:.1f}% game) > 10.4% at px {max_slope_pos}")

    # 5. Water on road (allow city bridges)
    map_bridges = [br for br in bridges if br["map"] == map_id]
    water_hits = 0
    for pt_m in road_pts_m[::2]:
        gx = int(np.clip(pt_m[0] / (cell_px * mpp), 0, cols - 1))
        gy = int(np.clip(pt_m[1] / (cell_px * mpp), 0, rows - 1))
        if water[gy, gx]:
            on_bridge = False
            for br in map_bridges:
                a = np.asarray(br["from"], float)
                b_pt = np.asarray(br["to"], float)
                ab = b_pt - a
                t = float(np.clip(np.dot(pt_m - a, ab) / (np.dot(ab, ab) + 1e-9), 0.0, 1.0))
                dist = float(np.linalg.norm(pt_m - (a + t * ab)))
                if dist <= br.get("carve_half_m", 12.0) + 4.0:
                    on_bridge = True
                    break
            if not on_bridge:
                water_hits += 1
    if water_hits > 0:
        fails.append(f"water on road: {water_hits} samples")

    # 6. Buildings (overlaps, road clearance, water)
    blds = d.get("buildings_px", [])
    b_overlaps = 0
    b_road_hits = 0
    b_water_hits = 0
    if blds:
        centers = []
        radii = []
        for bld in blds:
            x, y, w, h, fl = bld
            cx, cy = (x + w * 0.5) * mpp, (y + h * 0.5) * mpp
            r = 0.5 * math.hypot(w, h) * mpp
            centers.append([cx, cy])
            radii.append(r)
            if road_tree is not None:
                dist, _ = road_tree.query([cx, cy])
                if dist < ROAD_HW + 0.5 * min(w, h) * mpp:
                    b_road_hits += 1
            gx = int(np.clip(cx / (cell_px * mpp), 0, cols - 1))
            gy = int(np.clip(cy / (cell_px * mpp), 0, rows - 1))
            if water[gy, gx]:
                b_water_hits += 1
        c_arr = np.asarray(centers)
        r_arr = np.asarray(radii)
        btree = cKDTree(c_arr)
        max_r = float(r_arr.max())
        for i, j in btree.query_pairs(2.0 * max_r + 3.0):
            dist = float(np.linalg.norm(c_arr[i] - c_arr[j]))
            if dist < r_arr[i] + r_arr[j] + 3.0:
                b_overlaps += 1
        if b_overlaps > 0:
            fails.append(f"building overlaps/clearance < 3m: {b_overlaps} pairs")
        if b_road_hits > 0:
            fails.append(f"buildings on road: {b_road_hits}")
        if b_water_hits > 0:
            fails.append(f"buildings on water: {b_water_hits}")

    # 7. New data keys (ground_px, forest_px, placements)
    gpolys = d.get("ground_px", [])
    if len(gpolys) > 60:
        warns.append(f"ground_px count {len(gpolys)} > 60")
    poly_road_hits = 0
    if gpolys and len(road_pts_m) > 0:
        road_sample = road_pts_m[::5] / mpp
        for gp in gpolys:
            poly = gp.get("px", [])
            if len(poly) < 3:
                continue
            xs = [p[0] for p in poly]
            ys = [p[1] for p in poly]
            x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
            for rx, ry in road_sample:
                if x0 <= rx <= x1 and y0 <= ry <= y1:
                    if point_in_poly((rx, ry), poly):
                        poly_road_hits += 1
                        break
        if poly_road_hits > 0:
            fails.append(f"ground_px polygons covering roads: {poly_road_hits}")

    placements = d.get("placements", [])
    if len(placements) > 40:
        warns.append(f"placements count {len(placements)} > 40")
    place_hits = 0
    for pl in placements:
        px, py = pl["px"]
        if road_tree is not None:
            dist, _ = road_tree.query([px * mpp, py * mpp])
            if dist < ROAD_HW + 6.0:
                place_hits += 1
    if place_hits > 0:
        fails.append(f"placements within 6m of road edge: {place_hits}")

    check_sites(map_id, d, hgrid, water, road_pts_m, bridges, on_deck, fails, warns)

    info = {
        "lots": len(d.get("parking_lots", [])),
        "exits": len(d.get("exit_roads", [])),
        "road_m": round(total_road_m),
        "h_min": round(h_min, 1),
        "h_max": round(h_max, 1),
        "h_range_raw": round(h_range_raw, 1),
        "h_range_game": round(h_range_game, 1),
        "max_slope_pct": round(max_slope * 100, 1),
        "buildings": len(blds),
        "wall_drop": d.get("_wall_drop"),
        "route_slope": round(d.get("_route_slope", 0.0) * 100, 1),
        "ground_px": len(gpolys),
        "forest_px": len(d.get("forest_px", [])),
        "placements": len(placements),
    }
    return fails, warns, info


def main():
    pack_dir = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_PACK
    backup_dir = sys.argv[2] if len(sys.argv) > 2 else DEFAULT_BACKUP
    bridges_path = os.path.join(ROOT, "data", "bridges.json")
    bridges = json.load(open(bridges_path)).get("bridges", []) if os.path.exists(bridges_path) else []
    only = os.environ.get("CHECK_MAP")
    maps = [only] if only else MAPS

    print(f"Checking: {pack_dir}")
    print(f"Against : {backup_dir}\n")
    all_ok = True
    for mid in maps:
        fails, warns, info = check_map(mid, pack_dir, backup_dir, bridges)
        status = "PASS" if not fails else "FAIL"
        if fails:
            all_ok = False
        print(f"[{status}] {mid:15s} | road {info.get('road_m',0):4d} m | h {info.get('h_min',0):.1f}..{info.get('h_max',0):.1f} m (range {info.get('h_range_game',0):.1f} m game) | max slope {info.get('max_slope_pct',0):.1f}% raw, routes {info.get('route_slope',0):.1f}% game | blds {info.get('buildings',0)} | ground {info.get('ground_px',0)} | forest {info.get('forest_px',0)} | place {info.get('placements',0)} | lots {info.get('lots',0)} | exits {info.get('exits',0)}")
        if info.get("wall_drop") is not None:
            print(f"       wall and drop on {100 * info['wall_drop']:.0f}% of Summit Run")
        for f in fails:
            print(f"       FAIL: {f}")
        for w in warns:
            print(f"       WARN: {w}")
    sys.exit(0 if all_ok else 1)


if __name__ == "__main__":
    main()
