"""Traces the red routes (and blue water) of map-reference/proposed-map.png into tools/traced_routes.json.

The reference is a 3x2 sheet of portrait contour maps. For each panel this finds the frame, cuts out the red
route layer, thins it to a 1 px skeleton and walks it into a graph: junction/end nodes and the pixel chains
between them. Coordinates are written in the generator's image space (888 x 1797 px per map, x right / y down).
Needs numpy, scipy, Pillow, scikit-image.   Run: python tools/trace_reference.py
"""
import json
import os

import numpy as np
from PIL import Image
from scipy import ndimage
from skimage.morphology import skeletonize

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "map-reference", "proposed-map.png")
OUT = os.path.join(HERE, "traced_routes.json")
IW, IH = 888, 1797
SCALE = 2.0577   # displayed preview -> original pixels (3768 / 1831)

# frame (inner black border) of each panel in the 1831 px wide preview: x0, y0, x1, y1
FRAMES_DISPLAY = {
    "mountain_pass": (167, 89, 600, 963), "city": (665, 89, 1097, 963), "suburban": (1162, 89, 1595, 963),
    "closed_circuit": (167, 1085, 600, 1958), "coastal": (665, 1085, 1097, 1958), "dirt_rally": (1162, 1085, 1595, 1958),
}
N8 = [(dy, dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dy or dx]


def find_frame(dark, guess):
    """Snap the guessed frame to the nearest long dark lines."""
    x0, y0, x1, y1 = [int(round(v * SCALE)) for v in guess]
    snap_col = lambda x: max(range(x - 14, x + 15), key=lambda c: dark[y0 + 40:y1 - 40, c].mean())
    snap_row = lambda y: max(range(y - 14, y + 15), key=lambda r: dark[r, x0 + 40:x1 - 40].mean())
    return snap_col(x0), snap_row(y0), snap_col(x1), snap_row(y1)


def walk(sk):
    """Skeleton -> node centres and chains of pixels between nodes (junctions/ends); pure loops come back separately."""
    h, w = sk.shape
    nb = ndimage.convolve(sk.astype(np.uint8), np.ones((3, 3), np.uint8), mode="constant") - 1
    node_mask = sk & (nb != 2)
    lab, n = ndimage.label(node_mask, structure=np.ones((3, 3)))
    centres = []
    for i in range(1, n + 1):
        ys, xs = np.where(lab == i)
        centres.append((float(xs.mean()), float(ys.mean())))
    pts = set(zip(*[a.tolist() for a in np.where(sk)]))
    visited = set()
    chains = []
    for i in range(1, n + 1):
        for sy, sx in zip(*[a.tolist() for a in np.where(lab == i)]):
            for dy, dx in N8:
                first = (sy + dy, sx + dx)
                if first not in pts or lab[first] == i or first in visited:
                    continue
                path = [(sy, sx), first]
                visited.add(first)
                cur = first
                end = None
                while True:
                    if lab[cur] != 0:
                        end = int(lab[cur])
                        break
                    cand = [(cur[0] + a, cur[1] + b) for a, b in N8 if (cur[0] + a, cur[1] + b) in pts and (cur[0] + a, cur[1] + b) not in visited and (cur[0] + a, cur[1] + b) != path[-2]]
                    if not cand:
                        break
                    node_c = [q for q in cand if lab[q] != 0]
                    cur = node_c[0] if node_c else cand[0]
                    if lab[cur] == 0:
                        visited.add(cur)
                    path.append(cur)
                if end is not None and not (end == i and len(path) < 10):
                    chains.append((i - 1, end - 1, [(float(x), float(y)) for y, x in path]))
    rest = sk.copy()
    for (y, x) in visited:
        rest[y, x] = False
    rest &= (lab == 0)
    rl, rn = ndimage.label(rest, structure=np.ones((3, 3)))
    loops = []
    for i in range(1, rn + 1):
        comp = set(zip(*[a.tolist() for a in np.where(rl == i)]))
        if len(comp) < 40:
            continue
        cur = next(iter(comp))
        path = [cur]
        seen = {cur}
        while True:
            cand = [(cur[0] + a, cur[1] + b) for a, b in N8 if (cur[0] + a, cur[1] + b) in comp and (cur[0] + a, cur[1] + b) not in seen]
            if not cand:
                break
            cur = cand[0]
            seen.add(cur)
            path.append(cur)
        loops.append([(float(x), float(y)) for y, x in path])
    return centres, chains, loops


def smooth(poly, closed, sigma):
    p = np.asarray(poly, float)
    if len(p) < 6:
        return p
    mode = "wrap" if closed else "nearest"
    q = np.stack([ndimage.gaussian_filter1d(p[:, 0], sigma, mode=mode), ndimage.gaussian_filter1d(p[:, 1], sigma, mode=mode)], axis=1)
    if not closed:
        q[0], q[-1] = p[0], p[-1]
    return q


def rdp(pts, eps):
    pts = np.asarray(pts, float)
    if len(pts) < 3:
        return pts
    a, b = pts[0], pts[-1]
    ab = b - a
    L = np.linalg.norm(ab)
    if L > 1e-9:
        d = np.abs(ab[0] * (pts[:, 1] - a[1]) - ab[1] * (pts[:, 0] - a[0])) / L
    else:
        d = np.linalg.norm(pts - a, axis=1)
    i = int(np.argmax(d))
    if d[i] > eps:
        l, r = rdp(pts[:i + 1], eps), rdp(pts[i:], eps)
        return np.vstack([l[:-1], r])
    return np.vstack([a, b])


def trace_panel(name, dark, red, blue):
    x0, y0, x1, y1 = find_frame(dark, FRAMES_DISPLAY[name])
    fw, fh = x1 - x0, y1 - y0
    pad = 4
    m = red[y0 + pad:y1 - pad + 1, x0 + pad:x1 - pad + 1]
    m = ndimage.binary_closing(m, iterations=2)
    sk = skeletonize(m)
    lab, n = ndimage.label(sk, structure=np.ones((3, 3)))
    for i, s in enumerate(ndimage.sum(sk, lab, range(1, n + 1)), 1):
        if s < 30:
            sk[lab == i] = False
    # prune hair (spurs shorter than ~10 px): peel end pixels 10 times, then regrow is not needed at this scale
    base = sk.copy()
    for _ in range(10):
        nb = ndimage.convolve(sk.astype(np.uint8), np.ones((3, 3), np.uint8), mode="constant") - 1
        sk = sk & ~(sk & (nb <= 1))
    # regrow the true line ends that the peeling shortened (dilate within the original skeleton, 10 steps)
    for _ in range(10):
        sk = ndimage.binary_dilation(sk, structure=np.ones((3, 3))) & base & ~(sk) | sk
    centres, chains, loops = walk(sk)
    sx, sy = IW / (fw - 2 * pad), IH / (fh - 2 * pad)
    conv = lambda x, y: (round(x * sx, 1), round(y * sy, 1))
    out_chains = []
    for a, b, path in chains:
        p = rdp(smooth(path, False, 3.0), 1.6)
        out_chains.append(dict(a=a, b=b, pts=[conv(x, y) for x, y in p]))
    out_loops = [[conv(x, y) for x, y in rdp(smooth(path, True, 3.0), 1.6)] for path in loops]
    w = blue[y0 + pad:y1 - pad + 1, x0 + pad:x1 - pad + 1]
    w = ndimage.binary_opening(w, iterations=2)
    water = np.array(Image.fromarray((w * 255).astype(np.uint8)).resize((296, 599), Image.BILINEAR)) > 127
    runs = []
    for y in range(water.shape[0]):
        d = np.diff(np.concatenate([[0], water[y].astype(int), [0]]))
        for s, e in zip(np.where(d == 1)[0], np.where(d == -1)[0]):
            runs.append([y, int(s), int(e)])
    return dict(frame=[x0, y0, x1, y1], nodes=[conv(x, y) for x, y in centres], chains=out_chains, loops=out_loops, water_rle=runs), int(water.sum())


def main():
    im = np.array(Image.open(SRC).convert("RGB")).astype(int)
    r, g, b = im[..., 0], im[..., 1], im[..., 2]
    dark = ((r + g + b) < 150).astype(float)
    red = (r > 170) & (g < 90) & (b < 90)
    blue = (b > r + 20) & (g > r + 12) & (b > 150) & (r < 200)
    res = {}
    for name in FRAMES_DISPLAY:
        data, wc = trace_panel(name, dark, red, blue)
        res[name] = data
        print("%-15s frame %s nodes %3d chains %3d loops %d water cells %d" % (name, data["frame"], len(data["nodes"]), len(data["chains"]), len(data["loops"]), wc))
    with open(OUT, "w") as f:
        json.dump(res, f, separators=(",", ":"))


if __name__ == "__main__":
    main()
