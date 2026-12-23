"""Before/after picture of one map: top views plus a height profile per route.
Run:  python model-sources/maps/report.py <map> [<map> ...]   -> model-sources/maps/report_<map>.png
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "tools"))
import check_map_pack as chk   # noqa: E402

SC = 1.0   # report pixels per map image pixel
GROUND = dict(plaza=(186, 180, 170), park=(128, 176, 98), parking=(140, 138, 136), field_a=(214, 192, 110),
              field_b=(178, 160, 92), dirt_path=(168, 132, 96), rock=(140, 132, 124), forest_floor=(92, 122, 72),
              sand=(226, 208, 160), paddock=(168, 164, 158))


def load(pack, mid):
    d = json.load(open(os.path.join(pack, mid + ".json")))
    return d, chk.load_height(d, pack), chk.load_water(d, pack)


def top_view(d, h, water, title, lo, hi):
    w, hh = int(888 * SC), int(1797 * SC)
    g = ndimage.zoom(h * 1.15, (hh / 599, w / 296), order=1)
    wz = ndimage.zoom(water.astype(float), (hh / 599, w / 296), order=0) > 0.5
    gy, gx = np.gradient(g)
    cell = d["metres_per_pixel"] / SC
    shade = np.clip(0.72 - (gx + gy) / cell * 0.55, 0.3, 1.15)
    t = np.clip((g - lo) / max(hi - lo, 1.0), 0, 1)[..., None]
    base = np.array([150, 184, 112]) * (1 - t) + np.array([222, 204, 164]) * t
    img = base * shade[..., None]
    img[np.degrees(np.arctan(np.hypot(gx, gy) / cell)) > 35.0] *= 0.62   # cliffs
    img[wz] = (104, 164, 214)
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")
    dr = ImageDraw.Draw(im, "RGBA")
    P = lambda pts: [(x * SC, y * SC) for x, y in pts]
    mpp = d["metres_per_pixel"]
    rw = max(2, int(14.0 / mpp * SC))
    for gp in d.get("ground_px", []):
        dr.polygon(P(gp["px"]), fill=GROUND.get(gp["type"], (200, 100, 200)) + (215,), outline=(70, 60, 50))
    for fp in d.get("forest_px", []):
        dr.polygon(P(fp["px"]), fill=(40, 96, 52, 130), outline=(20, 60, 30))
    for o in d.get("parking_lots", []):
        dr.polygon(P(o["px"]), fill=(96, 96, 104), outline=(255, 255, 255))
    for x in d.get("exit_roads", []):
        dr.line(P(x["px"]), fill=(128, 118, 128), width=rw, joint="curve")
    for line in d["roads_px"] + d.get("turns_px", []):
        dr.line(P(line), fill=(48, 44, 48), width=rw, joint="curve")
    for x, y, bw, bh, _f in d.get("buildings_px", []):
        dr.rectangle([x * SC, y * SC, (x + bw) * SC, (y + bh) * SC], fill=(176, 92, 70), outline=(60, 30, 24))
    for pl in d.get("placements", []):
        x, y = pl["px"]
        dr.ellipse([x * SC - 4, y * SC - 4, x * SC + 4, y * SC + 4], fill=(255, 230, 60), outline=(0, 0, 0))
        dr.text((x * SC + 6, y * SC - 5), pl["kit"], fill=(20, 20, 20))
    for i, o in enumerate(d.get("parking_lots", [])):
        c = np.mean(o["px"], axis=0) * SC
        dr.text((c[0] - 14, c[1] - 5), "P%d %s" % (i, o["style"][:4]), fill=(255, 255, 255))
    for i, x in enumerate(d.get("exit_roads", [])):
        bx, by = np.array(x["barrier_px"]) * SC
        dr.ellipse([bx - 7, by - 7, bx + 7, by + 7], fill=(224, 40, 40), outline=(255, 255, 255))
        dr.text((bx + 9, by - 5), "X%d barrier" % i, fill=(150, 0, 0))
    for r in d["routes"]:
        if not r["closed"]:
            for q, lab, col in ((r["points_px"][0], "S", (30, 150, 40)), (r["points_px"][-1], "F", (200, 40, 40))):
                dr.ellipse([q[0] * SC - 5, q[1] * SC - 5, q[0] * SC + 5, q[1] * SC + 5], fill=col)
                dr.text((q[0] * SC + 6, q[1] * SC + 2), lab + " " + r["id"], fill=(0, 0, 0))
    dr.rectangle([0, 0, w, 18], fill=(255, 255, 255))
    dr.text((8, 3), title, fill=(0, 0, 0))
    return im


def profile(d, h, rid):
    r = next((r for r in d["routes"] if r["id"] == rid), None)
    if r is None:
        return None
    line = chk.sample_polyline_m(r["points_px"], d["metres_per_pixel"], 4.0)
    ground = chk.game_ground(d, h, d.get("exit_roads", []))
    hs = [chk.height_at(ground, d["metres_per_pixel"], 3.0, x / d["metres_per_pixel"], y / d["metres_per_pixel"]) for x, y in line]
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    return s, np.array(hs)


def main(mid):
    before = load(os.path.join(HERE, "backup", "driftline_map_pack"), mid)
    after = load(os.path.join(HERE, "staged"), mid)
    lo = float(min(before[1].min(), after[1].min())) * 1.15
    lo = max(lo, -5.0)
    hi = float(max(before[1].max(), after[1].max())) * 1.15
    a = top_view(*before, mid + " BEFORE", lo, hi)
    b = top_view(*after, mid + " AFTER", lo, hi)
    routes = [r["id"] for r in after[0]["routes"]]
    ncol, ph, pw = 3, 190, (a.width + b.width + 20) // 3
    nrow = (len(routes) + ncol - 1) // ncol
    out = Image.new("RGB", (a.width + b.width + 20, a.height + nrow * ph + 10), (255, 255, 255))
    out.paste(a, (0, 0))
    out.paste(b, (a.width + 20, 0))
    dr = ImageDraw.Draw(out)
    for i, rid in enumerate(routes):
        x0, y0 = (i % ncol) * pw, a.height + 10 + (i // ncol) * ph
        curves = [(profile(before[0], before[1], rid), (170, 170, 170)), (profile(after[0], after[1], rid), (20, 90, 200))]
        curves = [(c, col) for c, col in curves if c is not None]
        top = max(c[1].max() for c, _ in curves)
        bot = min(c[1].min() for c, _ in curves)
        top, bot = max(top, bot + 10.0), bot
        length = max(c[0][-1] for c, _ in curves)
        for c, col in curves:
            pts = [(x0 + 36 + s / length * (pw - 46), y0 + ph - 24 - (v - bot) / (top - bot) * (ph - 50)) for s, v in zip(*c)]
            dr.line(pts, fill=col, width=2)
        dr.rectangle([x0 + 34, y0 + 22, x0 + pw - 8, y0 + ph - 22], outline=(120, 120, 120))
        dr.text((x0 + 36, y0 + 6), "%s  %.0f m  (grey before, blue after)" % (rid, length), fill=(0, 0, 0))
        dr.text((x0 + 4, y0 + 22), "%.0f m" % top, fill=(0, 0, 0))
        dr.text((x0 + 4, y0 + ph - 32), "%.0f m" % bot, fill=(0, 0, 0))
    path = os.path.join(HERE, "report_%s.png" % mid)
    out.save(path, optimize=True)
    print(path)


if __name__ == "__main__":
    for m in sys.argv[1:]:
        main(m)
