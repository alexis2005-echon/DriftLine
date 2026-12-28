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

    info = {
        "road_m": round(total_road_m),
        "h_min": round(h_min, 1),
        "h_max": round(h_max, 1),
        "h_range_raw": round(h_range_raw, 1),
        "h_range_game": round(h_range_game, 1),
        "max_slope_pct": round(max_slope * 100, 1),
        "buildings": len(blds),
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
        print(f"[{status}] {mid:15s} | road {info.get('road_m',0):4d} m | h {info.get('h_min',0):.1f}..{info.get('h_max',0):.1f} m (range {info.get('h_range_game',0):.1f} m game) | max slope {info.get('max_slope_pct',0):.1f}% | blds {info.get('buildings',0)} | ground {info.get('ground_px',0)} | forest {info.get('forest_px',0)} | place {info.get('placements',0)}")
        for f in fails:
            print(f"       FAIL: {f}")
        for w in warns:
            print(f"       WARN: {w}")
    sys.exit(0 if all_ok else 1)


if __name__ == "__main__":
    main()
