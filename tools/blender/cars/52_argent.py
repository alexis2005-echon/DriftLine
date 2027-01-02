"""52 Argent: endless-nose supercharged grand tourer with gills (proportions: 2004 Anglo-German supercar)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape, oval, Vector
from extra_A import bar, blade, disc, fix_side_window_spike, floor_strips, flush_tail, lamp, pipes, ring_lamp, shrink, side_floor, slim, uprights

L, FO = 4.656, 0.974
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # nose: a raised prow that runs on into the hood, slits beside it, twin lamps, a broad mesh mouth
    k.patch([(0.10, 0.535), (0.500, 0.545), (0.500, 0.640), (0.190, 0.640)], "front", "Grille_Dark")
    k.scoop([(0, 0.262), (0.630, 0.262), (0.630, 0.395), (0, 0.395)], "front", 0.05)
    k.patch([(0.175, 0.588), (0.490, 0.590), (0.490, 0.602), (0.180, 0.600)], "front", "Rim", off=0.012, cover=False)
    # the prow: a raised shield with walls of its own
    edge = [(0.075, 0.412), (0.145, 0.535), (0.215, 0.680), (0.245, 0.800)]
    k.patch([(0, 0.400)] + edge + [(0, 0.800)], "front", k.paint, off=0.030, cone=0.02)
    low = [k.at("front", *q) for q in edge]
    for (a, na), (b, nb) in zip(low, low[1:]):
        k.solid.append([[a + na * 0.001, b + nb * 0.001, b + nb * 0.030, a + na * 0.030], "Trim", True])
    k.patch(oval(0, 0.560, 0.066, 0.058, 8), "front", "Rim", off=0.040)
    # two big round glasses a side, each with a large and a small light
    for x, z, rx, rz, spots in ((0.553, 0.608, 0.084, 0.090, ((0.545, 0.586, 0.046), (0.560, 0.660, 0.026))),
                                (0.738, 0.640, 0.096, 0.102, ((0.722, 0.618, 0.054), (0.742, 0.704, 0.030)))):
        lamp(k, oval(x, z, rx, rz, 8), ("Rim", oval(x, z, rx - 0.011, rz - 0.011, 8)), cone=0.05)
        for a, b, r in spots:
            ring_lamp(k, a, b, [(r * 0.85, "Head_Lamp")], "front", 6 if r > 0.04 else 5, cone=0.05, off=0.009)
    k.patch(t([(0.27, 0.30), (0.64, 0.42), (0.67, 0.62), (0.27, 0.50)]), "top", "Grille_Dark")
    # sides: gills behind the front wheel under two bright bars, pipes in the sill
    k.patch(s([(0.42, 0.540), (0.58, 0.375), (1.06, 0.345), (1.04, 0.680), (0.42, 0.655)]), "side", "Grille_Dark")
    for z in (0.440, 0.555):
        k.patch(s([(0.47, z), (1.10, z + 0.012), (1.10, z + 0.034), (0.47, z + 0.022)]), "side", "Rim", off=0.016, cover=False)
    k.vent(s([(0.69, 0.172), (1.04, 0.172), (1.04, 0.222), (0.69, 0.222)]), "Rim", off=0.012)
    # tail: ribbed lamps, a slim dark strip, a deep diffuser
    flush_tail(k, [(0.440, 0.705), (0.742, 0.690), (0.726, 0.780), (0.696, 0.848), (0.590, 0.850)], [(0.470, 0.715), (0.732, 0.702), (0.716, 0.776), (0.690, 0.837), (0.597, 0.839)],
               wrap=[(3.040, 0.812), (3.200, 0.722), (3.462, 0.690), (3.462, 0.848), (3.200, 0.872)],
               wrap_lenses=([(3.070, 0.811), (3.208, 0.733), (3.462, 0.702), (3.462, 0.837), (3.210, 0.860)],), cone=0.12)
    k.patch([(0.560, 0.775), (0.715, 0.772), (0.706, 0.794), (0.572, 0.797)], "rear", "Rim", off=0.0095, cone=0.12, cover=False)
    k.patch(s([(3.170, 0.790), (3.460, 0.772), (3.460, 0.794)]), "side", "Rim", off=0.0095, cone=0.12, cover=False)
    k.plate(0.700, 0.255, 0.130)
    k.patch([(0, 0.470), (0.680, 0.470), (0.610, 0.545), (0, 0.550)], "rear", "Grille_Dark")
    k.patch([(0.400, 0.482), (0.645, 0.482), (0.598, 0.534), (0.440, 0.536)], "rear", "Tail_Lamp", off=0.014)
    k.patch([(0, 0.185), (0.560, 0.185), (0.560, 0.365), (0, 0.375)], "rear", "Trim")
    for x in (0.19, 0.38):
        k.patch([(x, 0.190), (x + 0.02, 0.190), (x + 0.02, 0.365), (x, 0.365)], "rear", k.paint, off=0.016, cover=False)
    slim(k)
    full = k.shut
    k.shut = lambda path, *a, **b: None      # front gap lies in the gills, rear gap is one thin strip
    k.side(2)
    k.shut = full
    k.vent(s([(2.285, 0.300), (2.297, 0.300), (2.297, 0.760), (2.285, 0.760)]))
    fix_side_window_spike(k)
    floor_strips(k)
    side_floor(k)


SPEC = shape(
    L=L, W=1.908, WB=2.700, FO=FO, R=0.346, rim=0.270, T=0.260, sill=0.150, nose=0.410, cowl=(0.80, 0.893), header=(1.56, 1.208), peak=1.268, rhead=(-0.20, 1.238), gend=(0.45, 1.045), tail=0.965,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.014, sweep=(0.36, 0.20), front_pow=2.0, rear_pow=3.0, shoulder=0.014, belt_in=0.055, roof_crown=0.050, bow_front=0.20, bow_rear=0.12, crease=32.0, tuck=0.03,
    profile=[(-0.974, 0.410), (-0.85, 0.545), (-0.75, 0.645), (-0.55, 0.733), (-0.25, 0.800), (0.15, 0.844), (0.55, 0.883), (0.80, 0.893), (0.95, 0.946), (1.15, 1.039), (1.35, 1.128), (1.56, 1.208), (1.85, 1.261), (2.15, 1.268), (2.50, 1.238), (2.75, 1.167), (2.95, 1.111), (3.15, 1.045), (3.35, 1.006), (3.682, 0.965)],
    plan=[(-0.974, 0.860), (-0.35, 0.922), (0.0, 0.935), (0.80, 0.938), (1.80, 0.940), (2.70, 0.938), (3.05, 0.920), (3.25, 0.880), (3.45, 0.810), (3.682, 0.750)],
    belts=[(-0.974, 0.385), (-0.70, 0.590), (-0.30, 0.700), (0.0, 0.750), (0.80, 0.775), (1.60, 0.790), (2.70, 0.830), (3.20, 0.868), (3.682, 0.862)],
    crowns=[(-0.974, 0.010), (0.0, 0.050), (0.8, 0.050), (1.6, 0.03), (2.70, 0.045), (3.682, 0.020)],
    rails=[(-0.974, 0.40), (0.0, 0.58), (0.80, 0.735), (1.56, 0.610), (2.00, 0.580), (2.50, 0.590), (2.85, 0.630), (3.15, 0.590), (3.682, 0.56)],
    cabins=[(-0.974, 0.72), (0.80, 0.815), (1.20, 0.805), (1.80, 0.785), (2.40, 0.740), (2.80, 0.705), (3.15, 0.670), (3.682, 0.64)],
    feet=[(-0.974, 0.41), (0.80, 0.845), (1.20, 0.865), (1.80, 0.895), (2.40, 0.935), (2.80, 0.960), (3.15, 0.950), (3.682, 0.88)],
    glass_side=[(1.10, 2.62, 0.60, -0.26)], rail_in=0.040, rear_pillar=0.045, rear_round=0.10,
    front_lean=[(0.15, 0.05), (0.26, 0.05), (0.36, 0.0), (0.410, 0.010)], rear_lean=[(0.16, 0.22), (0.36, 0.06), (0.55, 0.0), (0.74, 0.05), (0.965, 0.075)],
    wheel_style="multi_spoke", paint_hex="B2B7BC", paint_metallic=0.48, paint_roughness=0.24, rim_hex="D2D6DA",
)

if __name__ == "__main__":
    run_skin_car("52", "Argent", "Tier_A", SPEC, dress, __file__)
