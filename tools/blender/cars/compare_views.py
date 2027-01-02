"""Put a car's GLB beside its blueprint, view by view, and print the biggest outline gaps.

    python tools/blender/cars/compare_views.py 248             one sheet in docs/car_references/compare/
    python tools/blender/cars/compare_views.py 248 --measure   the blueprint's own curves, to write a SPEC from

Needs numpy and pillow only. Where the views sit on each sheet is in docs/car_references/views.json:
  "248": {"sheet": "file.jpg", "length": 4.75, "width": 1.986, "photo": "file", "views": {
      "side": {"box": [x0, y0, x1, y1], "faces": "left", "wheels": [x front, x rear], "wheelbase": 2.745, "ground": y},
      "front"/"rear": {"box": [...]},  "top": {"box": [...], "faces": "left"}}}
Boxes are pixels of the sheet. "ink": "light" for white lines on black. "photo_view": true marks a photograph, which is
only overlaid, never measured. "file" in a view overrides the sheet. "skip_z"/"skip_y": ranges left out of the numbers
(mirrors, a wing the sheet's version has but ours must not).
"""
import glob
import json
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
REF = os.path.join(ROOT, "docs", "car_references")
PX = 180            # pixels per metre on the sheet


# --- the model ------------------------------------------------------------------------------------------------------
def load_glb(path):
    """Triangles (n, 3, 3) in Blender axes (front is -Y), their base colours and material names."""
    d = open(path, "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    g, blob = json.loads(d[20:20 + n]), d[28 + n:]

    def acc(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        t = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        o = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(blob, t, a["count"] * k, o).reshape(-1, k)
    tris, cols, names, who = [], [], [], []
    for node in g["nodes"]:
        if "mesh" not in node:
            continue
        for p in g["meshes"][node["mesh"]]["primitives"]:
            v = acc(p["attributes"]["POSITION"]).astype(float)
            if "rotation" in node:
                x, y, z, w = node["rotation"]
                v = v @ np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]).T
            v = v * np.array(node.get("scale", [1, 1, 1])) + np.array(node.get("translation", [0, 0, 0]))
            v = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)
            i = acc(p["indices"]).reshape(-1, 3).astype(int)
            m = g["materials"][p["material"]]
            c = np.array(m.get("pbrMetallicRoughness", {}).get("baseColorFactor", [0.8, 0.8, 0.8, 1])[:3]) ** (1 / 2.2)
            tris.append(v[i]); cols.append(np.repeat(c[None], len(i), 0)); names += [m["name"]] * len(i); who += [node.get("name", "")] * len(i)
    return np.concatenate(tris), np.concatenate(cols), names, who


AXES = {"side": ([0, 1, 0], [0, 0, 1], [1, 0, 0]), "front": ([1, 0, 0], [0, 0, 1], [0, -1, 0]),
        "rear": ([1, 0, 0], [0, 0, 1], [0, 1, 0]), "top": ([0, 1, 0], [1, 0, 0], [0, 0, 1])}


def raster(tris, cols, right, up, out, box, px, two):
    """Orthographic z-buffered picture. box: (r0, u0, r1, u1) in metres. Returns RGB and the mask."""
    R, U, O = (np.array(a, float) for a in (right, up, out))
    w, h = int(round((box[2] - box[0]) * px)), int(round((box[3] - box[1]) * px))
    img, zb = np.full((h, w, 3), 1.0), np.full((h, w), -1e9)
    n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    light = (O * 0.55 + np.array([0.15, -0.1, 0.75])); light /= np.linalg.norm(light)
    a, b, d = (tris @ R - box[0]) * px, (box[3] - tris @ U) * px, tris @ O
    for t in range(len(tris)):
        if n[t] @ O <= 0:
            if not two[t]:
                continue
            n[t] = -n[t]
        x, y, z = a[t], b[t], d[t]
        x0, x1, y0, y1 = max(int(x.min()), 0), min(int(x.max()) + 2, w), max(int(y.min()), 0), min(int(y.max()) + 2, h)
        ar = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
        if x0 >= x1 or y0 >= y1 or abs(ar) < 1e-9:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        l0 = ((x[1] - gx) * (y[2] - gy) - (x[2] - gx) * (y[1] - gy)) / ar
        l1 = ((x[2] - gx) * (y[0] - gy) - (x[0] - gx) * (y[2] - gy)) / ar
        l2 = 1 - l0 - l1
        q = l0 * z[0] + l1 * z[1] + l2 * z[2]
        s = zb[y0:y1, x0:x1]
        ok = (l0 >= -1e-6) & (l1 >= -1e-6) & (l2 >= -1e-6) & (q > s)
        s[ok] = q[ok]
        img[y0:y1, x0:x1][ok] = np.clip(cols[t] * (0.42 + 0.62 * max(0.0, n[t] @ light)) + 0.05, 0, 1)
    return (img * 255).astype(np.uint8), zb > -1e8


# --- the blueprint ----------------------------------------------------------------------------------------------------
def largest(mask):
    """The piece of a mask that holds its middle: the car, without stray marks beside it."""
    h, w = mask.shape
    ys, xs = np.nonzero(mask)
    if len(xs) == 0:
        return mask
    n = np.argmin((ys - h / 2) ** 2 + (xs - w / 2) ** 2)
    im = Image.fromarray((mask * 255).astype(np.uint8)).copy()
    ImageDraw.floodfill(im, (int(xs[n]), int(ys[n])), 100)
    return np.array(im) == 100


def view_image(v, sheet):
    im = Image.open(os.path.join(REF, v.get("file", sheet))).convert("RGB").crop(v["box"])
    return im.transpose(Image.FLIP_LEFT_RIGHT) if v.get("faces") == "right" else im


def silhouette(im, ink, level, close):
    """Flood the paper from the edges; what it can't reach is the car."""
    k = 3
    g = np.array(im.convert("L").resize((im.width * k, im.height * k), Image.LANCZOS))
    line = (g > level) if ink == "light" else (g < level)
    L = Image.fromarray((line * 255).astype(np.uint8))
    for _ in range(close):
        L = L.filter(ImageFilter.MaxFilter(3))
    a = np.pad(np.array(L), 1)
    F = Image.fromarray(a).copy(); ImageDraw.floodfill(F, (0, 0), 128)
    m = np.array(F)[1:-1, 1:-1] != 128
    M = Image.fromarray((m * 255).astype(np.uint8))
    for _ in range(close):
        M = M.filter(ImageFilter.MinFilter(3))
    for f in (ImageFilter.MinFilter, ImageFilter.MaxFilter):        # drop thin stray lines and watermark crumbs
        for _ in range(2):
            M = M.filter(f(3))
    m = largest(np.array(M) > 128)
    return Image.fromarray((m * 255).astype(np.uint8)).resize(im.size, Image.BOX)


def place(name, v, sheet, car, box, px):
    """The blueprint view warped to the model's metres: (RGB, mask or None)."""
    im = view_image(v, sheet)
    w = im.width
    photo = v.get("photo_view")
    m = None if photo else silhouette(im, v.get("ink", car.get("ink", "dark")), v.get("level", car.get("level", 150)), v.get("close", car.get("close", 1)))
    fx = lambda x: (v["box"][2] - x) if v.get("faces") == "right" else x - v["box"][0]
    if name == "side" and "wheels" in v:
        f, r = fx(v["wheels"][0]), fx(v["wheels"][1])
        s = car["wheelbase"] / (r - f)
        ox = car["_yf"] - f * s
        if "ground" in v:
            bottom = v["ground"] - v["box"][1]
        else:
            bottom = np.nonzero(np.array(m).max(1) > 128)[0].max() + 1
        oy = bottom * s
    else:
        a = np.array(m) > 128 if m is not None else None
        if name == "top":
            xs = np.nonzero(a.any(0))[0]
            s = car["length"] / (xs.max() + 1 - xs.min())
            ox = car["_yf"] - car["front_overhang"] - xs.min() * s
            rows = np.nonzero(a[:, int(xs.max() * 0.97)])[0] if "axis" not in v else None
            cy = (v["axis"] - v["box"][1]) if "axis" in v else (rows.min() + rows.max() + 1) / 2
            oy = cy * s
        else:
            if "span" in v:                                 # body's own left and right edge, mirrors left out
                x0, x1 = v["span"][0] - v["box"][0], v["span"][1] - v["box"][0]
            else:
                low = np.nonzero(a[int(a.shape[0] * 0.60):].any(0))[0]
                x0, x1 = low.min(), low.max() + 1
            s = car["width"] / (x1 - x0)
            ox = -(x0 + x1) / 2 * s
            oy = (np.nonzero(a.any(1))[0].max() + 1) * s if "ground" not in v else (v["ground"] - v["box"][1]) * s
    W, H = int(round((box[2] - box[0]) * px)), int(round((box[3] - box[1]) * px))
    k = 1 / (px * s)
    t = (k, 0, (box[0] - ox) / s, 0, k, (oy - box[3]) / s)
    rgb = im.transform((W, H), Image.AFFINE, t, Image.BICUBIC, fillcolor=(0, 0, 0) if car.get("ink") == "light" else (255, 255, 255))
    return rgb, (np.array(m.transform((W, H), Image.AFFINE, t, Image.BILINEAR)) > 128 if m is not None else None)


def edge(mask):
    im = Image.fromarray((mask * 255).astype(np.uint8)).copy()
    return np.array(im.filter(ImageFilter.MaxFilter(3))) != np.array(im)


def profiles(name, mask, box, px):
    """The outline as curves: side and top along y, front and rear as half width by height."""
    h, w = mask.shape
    if name == "side":
        return {"roofline": [(box[0] + (i + 0.5) / px, box[3] - np.argmax(mask[:, i]) / px) for i in range(w) if mask[:, i].any()]}
    if name == "top":
        c = box[3] * px
        return {"half width": [(box[0] + (i + 0.5) / px, (np.nonzero(mask[:, i])[0].max() + 1 - np.nonzero(mask[:, i])[0].min()) / 2 / px) for i in range(w) if mask[:, i].any()]}
    return {"half width": [(box[3] - (j + 0.5) / px, (np.nonzero(mask[j])[0].max() + 1 - np.nonzero(mask[j])[0].min()) / 2 / px) for j in range(h) if mask[j].any()]}


def main():
    cid = sys.argv[1].zfill(2)
    views = {}
    for path in sorted(glob.glob(os.path.join(REF, "views*.json"))):     # views.json, and views_<tier>.json of each tier's session
        views.update(json.load(open(path, encoding="utf8")))
    car = views[cid]
    wb = car["wheelbase"]
    found = glob.glob(os.path.join(ROOT, "assets", "cars", "Tier_*", cid + "_*.glb"))
    measure = "--measure" in sys.argv
    L, W = car["length"], car["width"]
    if found and not measure:
        tris, cols, names, who = load_glb(found[0])
        two = np.array([w.startswith("Wheel") for w in who])
        wheel = [tris[[w == n for w in who]] for n in ("Wheel_FL", "Wheel_RL")]
        car["_yf"] = (wheel[0][..., 1].min() + wheel[0][..., 1].max()) / 2
    else:
        car["_yf"] = -L / 2 + car["front_overhang"]
    boxes = {"side": (-L / 2 - 0.25, -0.1, L / 2 + 0.35, 1.75), "top": (-L / 2 - 0.25, -1.2, L / 2 + 0.35, 1.2), "front": (-1.25, -0.1, 1.25, 1.75), "rear": (-1.25, -0.1, 1.25, 1.75)}
    tiles, worst = {}, []
    for name, v in car["views"].items():
        box = boxes[name]
        ref, rmask = place(name, v, car.get("sheet"), car, box, PX)
        if measure:
            if rmask is None:
                continue
            for label, c in profiles(name, rmask, box, PX).items():
                print(name, label)
                step = 0.10 if name in ("side", "top") else 0.05
                seen = {round(round(a / step) * step, 2): b for a, b in c if abs(a / step - round(a / step)) < 0.06}
                print("  ", "  ".join(f"{a - (car['_yf'] if name in ('side', 'top') else 0):+.2f}:{b:.3f}" for a, b in sorted(seen.items())))
            continue
        right, up, out = AXES[name]
        keep = np.ones(len(tris), bool)
        pic, mmask = raster(tris, cols, right, up, out, box, PX, two)
        over = np.array(ref).astype(float)
        over = over * 0.55 + (0 if car.get("ink") == "light" else 255 * 0.45)
        if rmask is not None:
            over[edge(rmask)] = (30, 90, 255)
        over[edge(mmask)] = (255, 30, 30)
        tiles[name] = [ref, Image.fromarray(pic), Image.fromarray(over.astype(np.uint8))]
        if rmask is None:
            continue
        for label, c in profiles(name, rmask, box, PX).items():
            mine = dict((round(a, 4), b) for a, b in profiles(name, mmask, box, PX)[label])
            skip = v.get("skip", [])
            gaps = [(abs(mine[round(a, 4)] - b), a, mine[round(a, 4)] - b) for a, b in c if round(a, 4) in mine and not any(s[0] <= a <= s[1] for s in skip)
                    and not (name in ("side", "top") and abs(a) > L / 2 - 0.06)]
            if gaps:
                g = max(gaps)
                mean = sum(x[0] for x in gaps) / len(gaps)
                big = sorted({round(x[1], 1): x for x in sorted(gaps)}.values(), reverse=True)[:5]
                print(f"{cid} {name:5} {label}: worst {g[0] * 100:.1f} cm, mean {mean * 100:.1f} cm | " + ", ".join(f"{'y' if name in ('side', 'top') else 'z'}={a:+.2f}: {d * 100:+.1f}" for _, a, d in big))
                worst.append(g[0])
    if measure:
        return
    a = np.array([0.72, -0.62, 0.32]); a /= np.linalg.norm(a)
    shots = []
    for sg in (1, -1):
        o = np.array([a[0], a[1] * sg, a[2]])
        r = np.cross([0, 0, 1], o); r /= np.linalg.norm(r)
        shots.append(Image.fromarray(raster(tris, cols, r, np.cross(o, r), o, (-2.6, -0.95, 2.6, 1.75), PX, two)[0]))
    rows = [tiles[n] for n in ("side", "top") if n in tiles]
    pair = [tiles[n] for n in ("front", "rear") if n in tiles]
    cw = int((L + 0.6) * PX)
    last = list(shots)
    if car.get("photo"):
        p = Image.open(os.path.join(REF, car["photo"])).convert("RGB")
        if car.get("photo_left_half"):
            p = p.crop((0, 0, p.width // 2, p.height))
        if car.get("photo_box"):
            p = p.crop(car["photo_box"])
        p.thumbnail((cw, shots[0].height))
        last.insert(0, p)
    strips = rows + [t for t in pair] + [last]
    H = sum(max(i.height for i in s) + 6 for s in strips)
    sheet = Image.new("RGB", (cw * 3 + 20, H), "white")
    y = 0
    for s in strips:
        for n, i in enumerate(s):
            sheet.paste(i, (n * (cw + 8), y))
        y += max(i.height for i in s) + 6
    os.makedirs(os.path.join(REF, "compare"), exist_ok=True)
    out = os.path.join(REF, "compare", os.path.basename(found[0])[:-4] + ".png")
    sheet.save(out)
    print(out, f"| {len(tris)} triangles | blue blueprint, red model")


if __name__ == "__main__":
    main()
