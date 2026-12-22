"""Balances the five stats of every car (data/cars.json and data/special_vehicles.json) around the starter car.

new = anchor + (old - anchor) * k, anchor = the Tsubame (starter) stat, so the starter drives exactly as before and the
top of the roster no longer drives almost three times as fast as the bottom. Tier order and the order of the cars
inside a tier are kept (the transform never reorders). Run once: python tools/balance_stats.py [--dry]
"""
import json
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ANCHOR = {"acceleration": 27, "top_speed": 26, "handling": 36, "grip": 34, "boost": 31}   # Tsubame
K = {"acceleration": 0.45, "top_speed": 0.45, "handling": 0.5, "grip": 0.5, "boost": 0.5}


def bal(stat, v):
    return int(round(ANCHOR[stat] + (v - ANCHOR[stat]) * K[stat] + 1e-9))


def phys(s):
    top = s["top_speed"] * 1.0556
    top = 40 + (top - 40) * 0.5 if top > 40 else top
    acc = min(max(6.0 + 0.2278 * s["acceleration"], 5.0), 24.0)
    return min(top, 80.0), acc


def main():
    dry = "--dry" in sys.argv
    p = os.path.join(ROOT, "data", "cars.json")
    d = json.load(open(p, encoding="utf-8"))
    rows = {}
    for c in d["cars"]:
        old = dict(c["stats"])
        c["stats"] = {k: bal(k, v) for k, v in old.items()}
        rows.setdefault(c["tier"], []).append((phys(old), phys(c["stats"])))
    for t in "FDCBAS":
        r = rows[t]
        print(t, "top m/s before %.1f-%.1f after %.1f-%.1f | accel before %.1f-%.1f after %.1f-%.1f" % (
            min(a[0][0] for a in r), max(a[0][0] for a in r), min(a[1][0] for a in r), max(a[1][0] for a in r),
            min(a[0][1] for a in r), max(a[0][1] for a in r), min(a[1][1] for a in r), max(a[1][1] for a in r)))
    sp = os.path.join(ROOT, "data", "special_vehicles.json")
    txt = open(sp, encoding="utf-8", newline="").read()

    def sub(m):
        st = {k: int(v) for k, v in re.findall(r'"(\w+)":\s*(\d+)', m.group(1))}
        return '"stats": { ' + ", ".join('"%s": %d' % (k, bal(k, v)) for k, v in st.items()) + " }"

    txt = re.sub(r'"stats":\s*\{([^}]*)\}', sub, txt)
    if dry:
        return
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        json.dump(d, f, indent=1, ensure_ascii=False)
    with open(sp, "w", encoding="utf-8", newline="") as f:
        f.write(txt)


main()
