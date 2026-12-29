#!/usr/bin/env python3
"""GDM-12: sets performance_rating (PR) in data/cars.json from measured pace, so PR says how fast a car really is.

Run after changing car stats, stat_mapping.json or the driving physics (about 3 minutes):
  godot --headless --path . --script res://tests/sim/car_pace.gd -- driver=ai > ai.txt
  godot --headless --path . --script res://tests/sim/car_pace.gd -- driver=player > player.txt
  python tools/rate_cars.py ai.txt player.txt [--write]

The slowest car of a tier gets the tier's base + FIRST, every other car PER_MPS more for each m/s it is faster. Equal cars get
equal PR. Only the performance_rating numbers in the file change.
"""
import json, math, re, sys
from pathlib import Path

FIRST = 15        # every tier floor is its base + 15
PER_MPS = 11      # real top speeds spread the tiers wider, so each m/s counts for less
STARTER = 1       # car id
# With the speed match (accel.scale 0.15) cars differ less in pace, so each tier has its own scale: it keeps the PR range the
# King bars and campaign.json were made for. F is the most bunched: the starter must stay too weak for Dex.
PER_MPS_TIER = {"F": 37, "D": 19, "C": 23, "B": 15, "A": 12, "S": 15}
CARS = Path(__file__).resolve().parent.parent / "data" / "cars.json"


def read(path):
    out = {}
    for line in Path(path).read_text(encoding="utf-8", errors="replace").splitlines():
        p = line.split()
        if p[:1] == ["PACE"] and p[4] == "stock":
            out[int(p[1])] = [float(x) for x in p[5:]]
    return out


def mean(values):
    return math.exp(sum(math.log(v) for v in values) / len(values))


def paces(files):
    """Car id -> m/s over all routes and drivers. A run that did not finish (0) is left out against the route's average."""
    runs = [read(f) for f in files]
    total = {}
    for run in runs:
        routes = range(len(next(iter(run.values()))))
        average = [mean([v[r] for v in run.values() if v[r] > 0]) for r in routes]
        for car, v in run.items():
            total.setdefault(car, []).append(mean([v[r] / average[r] for r in routes if v[r] > 0]) * mean(average))
    return {car: mean(v) for car, v in total.items()}


def main():
    files = [a for a in sys.argv[1:] if not a.startswith("--")]
    pace = paces(files)
    text = CARS.read_text(encoding="utf-8")
    data = json.loads(text)
    base = data["tiers"]["pr_base"]
    cars = next(v for v in data.values() if isinstance(v, list))
    slowest = {t: min(pace[c["id"]] for c in cars if c["tier"] == t) for t in base}
    slowest["F"] = pace[STARTER]   # the starter keeps 115; a slower F car shares that floor
    same = {}   # equal stats and category: equal PR
    rated = {}
    for c in cars:
        key = (c["tier"], c["category"], tuple(c["stats"].values()))
        rated[c["id"]] = same.setdefault(key, base[c["tier"]] + FIRST + max(0, round((pace[c["id"]] - slowest[c["tier"]]) * PER_MPS_TIER.get(c["tier"], PER_MPS))))
    # the test driver is noisy (a point of handling can cost it a corner): a car at least as good in every stat as another
    # of its tier and kind never rates lower
    for _ in cars:
        for a in cars:
            for o in cars:
                if a["tier"] == o["tier"] and a["category"] == o["category"] and all(a["stats"][k] >= o["stats"][k] for k in a["stats"]):
                    rated[a["id"]] = max(rated[a["id"]], rated[o["id"]])
    for c in cars:
        pr = rated[c["id"]]
        print("%-2s %-12s %6.2f m/s  PR %3d -> %3d" % (c["tier"], c["name"], pace[c["id"]], c["performance_rating"], pr))
        pattern = r'("id": *%d,.*?"performance_rating": *)\d+' % c["id"]
        text, n = re.subn(pattern, lambda m: m.group(1) + str(pr), text, count=1, flags=re.S)
        assert n == 1, c["name"]
    check = json.loads(text)   # still valid, nothing else moved
    for a, b in zip(cars, next(v for v in check.values() if isinstance(v, list))):
        assert {k: v for k, v in a.items() if k != "performance_rating"} == {k: v for k, v in b.items() if k != "performance_rating"}
    if "--write" in sys.argv:
        CARS.write_bytes(text.encode("utf-8"))
        print("written")


if __name__ == "__main__":
    main()
