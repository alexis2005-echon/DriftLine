"""20 Cuneo: tiny mid-engine rally wedge: knife nose, visor of glass, slatted tail (proportions: 1974 Italian rally car)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_C import fix_side_window_spike, places
from skin_builder import Vector, oval, run_skin_car, shape

L, FO = 3.710, 0.870
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s, t = places(F)
    # the glass runs round the cabin like a visor: the pillars are black
    c, h = SPEC["cowl"], SPEC["header"]
    ys = [c + 0.02, (c + h) / 2, h - 0.01]
    k.patch([(k.rail(y) - 0.030, y + 0.24 * (1 - i / 2)) for i, y in enumerate(ys)] + [(k.rail(y) + 0.045, y + 0.24 * (1 - i / 2)) for i, y in reversed(list(enumerate(ys)))], "top", "Trim", off=0.007, cover=False)
    # fixed round lamps, flush in dark buckets
    k.patch([(0.395, 0.425), (0.685, 0.425), (0.700, 0.560), (0.410, 0.560)], "front", "Trim", off=0.008, cone=-0.1)
    k.lamp(None, oval(0.545, 0.492, 0.100, 0.062, 10))
    # nose: black bumper line, wide mouth, a lamp and a duct each side
    k.scoop([(0, 0.245), (0.36, 0.245), (0.36, 0.385), (0, 0.390)], "front", 0.05)
    k.lamp([(0.39, 0.300), (0.71, 0.300), (0.70, 0.385), (0.39, 0.385)], [(0.40, 0.312), (0.53, 0.312), (0.53, 0.373), (0.40, 0.373)], [(0.57, 0.322), (0.69, 0.322), (0.685, 0.368), (0.57, 0.368)])
    for n in range(6):
        y = -0.54 + n * 0.075
        k.patch(t([(0, y), (0.36, y), (0.36, y + 0.030), (0, y + 0.030)]), "top", "Grille_Dark")
    # slats over the engine, from the roof edge down the deck
    for n in range(5):
        y = 1.72 + n * 0.085
        k.patch(t([(0, y), (0.45, y), (0.46, y + 0.058), (0, y + 0.058)]), "top", "Grille_Dark", cone=0.05)
    k.vent(s([(1.80, 0.905), (1.99, 0.915), (1.84, 1.045), (1.79, 1.045)]))
    # the roof spoiler: a thin blade that grows out of the roof's rear edge
    row = []
    for x in (0.0, 0.25, 0.44, 0.52):
        a, b = k.at("top", x, F + 1.48)[0], k.at("top", x, F + 1.66)[0]
        up = a.z + (0.050 if x < 0.5 else 0.014)
        row.append((a + Vector((0, 0, 0.002)), Vector((x, F + 1.71, up)), Vector((x, F + 1.72, up - 0.018)), b))
    for p, q in zip(row, row[1:]):
        for m in range(3):
            k.solid.append([[p[m], q[m], q[m + 1], p[m + 1]], "Trim", True])
    # the cut-off tail: one big round lamp each side of a dark strip, ducktail above, pipes below
    k.patch([(0, 0.610), (0.52, 0.610), (0.52, 0.700), (0, 0.700)], "rear", "Trim")
    k.tail(oval(0.635, 0.640, 0.118, 0.112, 10), oval(0.635, 0.640, 0.092, 0.088, 10))
    k.patch([(0, 0.370), (0.14, 0.370), (0.14, 0.590), (0, 0.590)], "rear", "Trim")
    k.valance(0.330, 0.50)
    k.tips([0.34], 0.250, 0.040)
    a, b = F + 2.60, F + 2.84
    k.block([(-0.77, a, 0.790), (0.77, a, 0.790), (0.75, b, 0.765), (-0.75, b, 0.765)], [(-0.70, a + 0.14, 0.865), (0.70, a + 0.14, 0.865), (0.72, b + 0.08, 0.895), (-0.72, b + 0.08, 0.895)], "Trim", mirror=False)
    k.side(2)


SPEC = shape(
    L=L, W=1.750, WB=2.180, FO=FO, R=0.318, rim=0.206, T=0.250, sill=0.150, nose=0.420, cowl=(0.13, 0.785), header=(0.76, 1.075), peak=1.130, rhead=(-0.50, 1.122), gend=(-0.02, 0.965), tail=0.795,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.034, sweep=(0.09, 0.05), front_pow=3.0, rear_pow=3.4,
    bow_front=0.34, bow_rear=0.04, roof_crown=0.040, shoulder=0.030, belt_in=0.080, crease=32.0, pillar=0.012, rear_pillar=0.05, rail_in=0.030, rear_glass=False,
    profile=[(-0.870, 0.425), (-0.73, 0.505), (-0.45, 0.628), (-0.10, 0.732), (0.13, 0.785), (0.45, 0.930), (0.76, 1.075), (0.92, 1.120), (1.20, 1.130), (1.55, 1.130), (1.70, 1.118), (1.90, 1.045), (2.16, 0.965), (2.45, 0.885), (2.840, 0.800)],
    plan=[(-0.870, 0.680), (-0.45, 0.760), (0.0, 0.812), (0.45, 0.800), (1.00, 0.822), (1.70, 0.822), (2.18, 0.828), (2.55, 0.795), (2.840, 0.770)],
    belts=[(-0.870, 0.375), (-0.45, 0.590), (0.0, 0.715), (0.45, 0.750), (1.00, 0.785), (1.60, 0.845), (2.18, 0.868), (2.840, 0.775)],
    crowns=[(-0.870, 0.006), (0.0, 0.030), (0.5, 0.006), (1.6, 0.006), (2.18, 0.022), (2.840, 0.008)],
    rails=[(-0.870, 0.42), (-0.3, 0.50), (0.15, 0.600), (0.76, 0.475), (1.10, 0.470), (1.68, 0.500), (2.16, 0.520), (2.840, 0.50)],
    cabins=[(-0.870, 0.60), (0.15, 0.680), (0.76, 0.655), (1.60, 0.660), (2.16, 0.640), (2.840, 0.60)],
    feet=[(-0.870, 0.40), (0.15, 0.765), (0.76, 0.790), (1.50, 0.865), (2.16, 0.900), (2.840, 0.79)],
    glass_side=[(0.66, 1.57, 0.28, -0.05, 0.02, 0.01)],
    front_lean=[(0.15, 0.20), (0.25, 0.12), (0.36, 0.0), (0.425, 0.02)], rear_lean=[(0.17, 0.24), (0.36, 0.14), (0.58, 0.02), (0.68, 0.0), (0.80, 0.02)],
    wheel_style="5_spoke", paint_hex="D42818", paint_metallic=0.18, paint_roughness=0.30, rim_hex="B69044",
)

if __name__ == "__main__":
    run_skin_car("20", "Cuneo", "Tier_C", SPEC, dress, __file__)
