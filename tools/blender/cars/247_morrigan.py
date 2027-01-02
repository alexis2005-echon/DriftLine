"""247 Morrigan: V12 road car shaped by the wind tunnel: teardrop canopy, open channels beside the nose, huge venturis (proportions: 2021 wind-tunnel hypercar)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import deck_lip, run
from skin_builder import Vector, curve, shape

L, FO = 4.506, 0.930
F = -L / 2 + FO      # front axle


# --- the canopy: a shell of its own, one smooth teardrop that stands in the body ---------------------------------------
TOP = curve([(-0.16, 0.690), (-0.05, 0.752), (0.14, 0.862), (0.34, 0.950), (0.60, 1.020), (0.90, 1.053), (1.18, 1.060), (1.50, 1.046), (1.90, 0.998), (2.30, 0.932), (2.70, 0.862), (3.10, 0.795), (3.36, 0.745)])
HALF = curve([(-0.16, 0.300), (0.10, 0.420), (0.40, 0.505), (0.72, 0.545), (1.10, 0.555), (1.50, 0.540), (1.90, 0.485), (2.30, 0.400), (2.70, 0.305), (3.10, 0.215), (3.36, 0.160)])
FOOT = 0.735
COLS = (0.0, 0.27, 0.52, 0.70, 0.83)      # share of the half width: centre, two roof lines, the edge of the roof
LOW = 0.987                               # the same for the lower edge of the side windows


def canopy(k):
    """Every line of glass is a row or a column of the shell, so no pane is cut across a fold."""
    def on(x, y):
        f = min(1.0, x / HALF(y))
        foot = min(FOOT, TOP(y) - 0.03)
        return Vector((x, F + y, foot + (TOP(y) - foot) * (1 - f ** 3.0) ** 0.58))

    def sunk(x, y):
        return Vector((x, F + y, k.at("top", x, F + y)[0].z - 0.02))

    def quad(a, b, c, d, mat):
        m = (a + b + c + d) / 4
        k.quad(a, b, c, d, mat, Vector((m.x * 1.2, -0.25 if m.y < F + 0.5 else 0.0, 0.5)))
    # the crescent of the windscreen: dark surround, lower edge, middle, upper edge
    rim = [sunk(x, y) for x, y in ((0, -0.135), (0.170, -0.105), (0.330, 0.030), (0.450, 0.290), (0.530, 0.620))]
    low = [on(x, y) for x, y in ((0, -0.050), (0.155, -0.020), (0.300, 0.105), (0.400, 0.330), (0.462, 0.610))]
    top = [on(x, y) for x, y in ((0, 0.340), (0.145, 0.368), (0.280, 0.470), (0.375, 0.610), (0.440, 0.730))]
    mid = [on((a.x + b.x) / 2, (a.y + b.y) / 2 - F) for a, b in zip(low, top)]
    for i in range(4):
        quad(rim[i], rim[i + 1], low[i + 1], low[i], "Carbon")
        quad(low[i], low[i + 1], mid[i + 1], mid[i], "Car_Glass")
        quad(mid[i], mid[i + 1], top[i + 1], top[i], "Car_Glass")
    # roof and sides, row by row; the first pillar leans with the screen
    rows, sides = [top], []
    for y in (0.95, 1.22, 1.50, 1.88, 2.28, 2.68, 3.06, 3.34):
        h = HALF(y)
        rows.append([on(c * h, y) for c in COLS])
        yl = 0.76 if y == 0.95 else y
        sides.append((on(LOW * HALF(yl), yl), sunk(HALF(yl) + 0.012, yl)))
    for a, b in zip(rows, rows[1:]):
        for i in range(4):
            quad(a[i], a[i + 1], b[i + 1], b[i], "Carbon")
    w0, f0 = sides[0]
    quad(top[4], mid[4], w0, rows[1][4], "Carbon")
    quad(mid[4], low[4], f0, w0, "Carbon")
    quad(low[4], rim[4], f0, f0, "Carbon")
    for n, (a, b) in enumerate(zip(sides, sides[1:])):
        quad(rows[n + 1][4], a[0], b[0], rows[n + 2][4], "Car_Glass" if n < 2 else "Carbon")
        quad(a[0], a[1], b[1], b[0], "Carbon")
    end = rows[-1] + list(sides[-1])
    tip = sunk(0, 3.42)
    for p, q in zip(end, end[1:]):
        k.quad(p, q, tip, tip, "Carbon", Vector((0, 1, 0.3)))
    # the intake on the spine and the low fin behind it
    z = lambda y: on(0, y).z
    a = [(0, F + 1.52, z(1.52) - 0.01), (0.095, F + 1.52, z(1.52) - 0.02), (0.075, F + 1.55, z(1.55) + 0.030), (0, F + 1.55, z(1.55) + 0.036)]
    b = [(0, F + 2.25, z(2.25) - 0.01), (0.035, F + 2.25, z(2.25) - 0.01), (0.014, F + 2.25, z(2.25) + 0.030), (0, F + 2.25, z(2.25) + 0.034)]
    c = [(0, F + 3.25, z(3.25) - 0.01), (0.014, F + 3.25, z(3.25) - 0.01), (0.010, F + 3.22, z(3.22) + 0.045), (0, F + 3.22, z(3.22) + 0.047)]
    a, b, c = ([Vector(p) for p in q] for q in (a, b, c))
    for p, q in ((a, b), (b, c)):
        for i in (1, 2):
            f = [p[i], p[i + 1], q[i + 1], q[i]]
            n = (f[1] - f[0]).cross(f[2] - f[0])
            k.solid.append([f if n.dot(Vector((1, 0, 1))) > 0 else f[::-1], "Carbon", True])
    k.solid.append([a if (a[1] - a[0]).cross(a[2] - a[0]).y < 0 else a[::-1], "Grille_Dark", True])
    k.solid.append([c if (c[1] - c[0]).cross(c[2] - c[0]).y > 0 else c[::-1], "Carbon", True])
    # skin that nobody can see under it
    for n, t in enumerate(k.shell):
        if all(0.15 < v.y - F < 3.1 and v.x < HALF(v.y - F) - 0.03 for v in t) and min(v.z for v in t) > 0.5:
            k.covered.add(n)


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # the builder's own windows go: this cabin has a shell of its own
    k.tris = [t for t in k.tris if t[1] not in ("Car_Glass", "Trim")]
    k.covered.clear()
    canopy(k)
    # the open channels between the nose and the front fenders
    k.scoop(t([(0.375, -0.330), (0.535, -0.250), (0.775, 0.560), (0.755, 0.620), (0.595, 0.620)]), "top", 0.24, cone=0.05)
    # bare carbon: the whole lower side
    k.patch(s([(0.40, 0.100), (2.38, 0.100), (2.20, 0.200), (1.86, 0.560), (0.86, 0.560), (0.66, 0.700), (0.36, 0.700)]), "side", "Carbon", off=0.006, cone=0.35)
    # nose: high and thin, a dark void below it
    k.patch([(0, 0.130), (0.93, 0.130), (0.94, 0.240), (0.66, 0.345), (0, 0.345)], "front", "Grille_Dark", cone=-0.1)
    k.eye([(0.745, 0.465), (0.865, 0.450), (0.905, 0.540), (0.880, 0.625), (0.740, 0.625), (0.715, 0.545)], (), 0.018)
    k.splitter(0.05, "Carbon", thick=0.02)
    # tail: open venturis, slim lamps out on the fenders, twin high exhausts
    k.patch([(0, 0.125), (0.66, 0.125), (0.72, 0.420), (0.56, 0.560), (0, 0.560)], "rear", "Grille_Dark")
    k.patch([(0, 0.180), (0.40, 0.200), (0.50, 0.320), (0.44, 0.450), (0, 0.470)], "rear", "Carbon", off=0.018)
    k.eye([(0.640, 0.590), (0.900, 0.570), (0.905, 0.630), (0.650, 0.655)], (), 0.012, rear=True)
    k.tail(None, [(0, 0.470), (0.045, 0.470), (0.045, 0.540), (0, 0.540)])
    k.tips([0.13], 0.620, 0.050, sides=8)
    deck_lip(k, 0.84, "Carbon", rise=0.030, run=0.12)
    k.mirror = lambda *a: None
    k.side(2)
    # slim camera pods on a thin stalk, out on the fenders
    p = k.at("top", 0.800, F + 0.42)[0]
    at = lambda x, y, z: (p.x + x, p.y + y, p.z + z)
    k.block([at(-0.010, -0.030, -0.02), at(0.010, -0.030, -0.02), at(0.010, 0.030, -0.02), at(-0.010, 0.030, -0.02)],
            [at(0.020, 0.010, 0.085), at(0.036, 0.010, 0.085), at(0.036, 0.055, 0.085), at(0.020, 0.055, 0.085)], "Carbon")
    k.block([at(-0.030, -0.040, 0.090), at(0.070, -0.030, 0.090), at(0.070, -0.030, 0.118), at(-0.030, -0.040, 0.122)],
            [at(-0.050, 0.085, 0.078), at(0.085, 0.100, 0.082), at(0.085, 0.100, 0.135), at(-0.050, 0.085, 0.140)], "Carbon")


SPEC = shape(
    L=L, W=1.980, WB=2.770, FO=FO, R=0.345, rim=0.268, T=0.290, sill=0.120, nose=0.420, cowl=(0.10, 0.745), header=(0.60, 0.985), peak=1.060, rhead=(-1.20, 1.000), gend=(0.20, 0.780), tail=0.730,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.006, sweep=(0.22, 0.10), front_pow=3.0, rear_pow=4.0, shoulder=0.030, belt_in=0.110, roof_crown=0.055, bow_front=0.0, bow_rear=0.0, crease=36.0, rear_glass=False, pillar=0.030,
    profile=[(-0.93, 0.415), (-0.75, 0.500), (-0.50, 0.580), (-0.20, 0.650), (0.10, 0.690), (0.60, 0.705), (1.40, 0.720), (2.20, 0.745), (2.97, 0.765), (3.576, 0.730)],
    plan=[(-0.93, 0.915), (-0.45, 0.975), (0.0, 0.984), (0.45, 0.955), (0.85, 0.885), (1.30, 0.890), (1.90, 0.950), (2.50, 0.984), (3.10, 0.980), (3.576, 0.945)],
    belts=[(-0.93, 0.385), (-0.60, 0.600), (-0.25, 0.745), (0.0, 0.775), (0.35, 0.740), (0.85, 0.640), (1.40, 0.690), (2.00, 0.770), (2.77, 0.815), (3.20, 0.800), (3.576, 0.700)],
    crowns=[(-0.93, 0.010), (-0.3, 0.030), (0.1, 0.030), (0.6, 0.006), (2.0, 0.008), (2.77, 0.030), (3.576, 0.010)],
    rails=[(-0.93, 0.34), (-0.2, 0.42), (0.10, 0.450), (1.20, 0.460), (2.40, 0.420), (3.576, 0.34)],
    glass_side=[(0.50, 1.28, 0.22, 0.01, 0.0, 0.010)], rail_in=0.030,
    front_lean=[(0.12, 0.10), (0.25, 0.10), (0.34, 0.0), (0.415, 0.02)], rear_lean=[(0.13, 0.16), (0.40, 0.05), (0.56, 0.0), (0.73, 0.03)],
    wheel_style="multi_spoke", paint_hex="2C6150", paint_metallic=0.40, paint_roughness=0.26, rim_hex="B4B8BC", use_carbon=True,
)

if __name__ == "__main__":
    run("247", "Morrigan", SPEC, dress, __file__, slack=0.0025)
