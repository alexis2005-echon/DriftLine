"""239 Spigolo: cab-forward twelve-cylinder wedge with an arrow wing (proportions: 1985 Italian mid-engine supercar)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape, oval
from extra_A import bar, blade, disc, fix_side_window_spike, floor_pads, floor_strips, flush_tail, lamp, pipes, popup_rounds, ring_lamp, shrink, side_floor, slim

L, FO = 4.200, 0.980
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # sides: the sharp duct in the door, the slatted box behind the window
    k.scoop(s([(1.22, 0.622), (1.72, 0.535), (1.735, 0.735), (1.48, 0.680)]), "side", (0.005, 0.08))
    k.patch(s([(1.56, 1.000), (1.74, 0.845), (1.90, 0.850), (1.90, 0.995)]), "side", "Grille_Dark", cone=0.05)
    k.vent(s([(0.42, 0.345), (2.08, 0.345), (2.08, 0.360), (0.42, 0.360)]), "Trim")
    # nose: clear lamps let into the hood's edge, pop-ups behind them, square lamps in the bumper
    k.patch([(0, 0.265), (0.765, 0.265), (0.765, 0.345), (0, 0.350)], "front", "Trim", cone=-0.1)
    k.patch([(0.245, 0.272), (0.415, 0.272), (0.415, 0.338), (0.245, 0.340)], "front", "Rim", off=0.014)
    k.patch([(0.262, 0.282), (0.398, 0.282), (0.398, 0.329), (0.262, 0.330)], "front", "Head_Lamp", off=0.018)
    k.patch([(0.480, 0.190), (0.700, 0.200), (0.690, 0.250), (0.480, 0.245)], "front", "Grille_Dark")
    lamp(k, t([(0.465, -0.835), (0.790, -0.800), (0.800, -0.650), (0.465, -0.665)]), ("Rim", t([(0.480, -0.820), (0.775, -0.788), (0.785, -0.664), (0.480, -0.680)])), view="top")
    popup_rounds(k, 0.450, 0.800, F - 0.63, F - 0.40, 0.105, n=6)
    # tail: one slim lamp a side on the cut-off end, pipes below
    k.patch([(0, 0.415), (0.355, 0.415), (0.355, 0.520), (0, 0.525)], "rear", "Grille_Dark")
    flush_tail(k, [(0.375, 0.565), (0.775, 0.572), (0.772, 0.660), (0.375, 0.664)], [(0.512, 0.578), (0.628, 0.580), (0.628, 0.650), (0.512, 0.652)], [(0.640, 0.580), (0.764, 0.583), (0.762, 0.648), (0.640, 0.650)], cone=-0.1)
    k.patch([(0.386, 0.576), (0.500, 0.578), (0.500, 0.652), (0.386, 0.653)], "rear", "Rim", off=0.006, cover=False)
    k.patch([(0, 0.245), (0.400, 0.245), (0.400, 0.350), (0, 0.350)], "rear", "Trim")
    pipes(k, [0.205, 0.285], 0.298, 0.033)
    k.patch(t([(0.600, 2.70), (0.800, 2.70), (0.760, 3.02), (0.600, 3.02)]), "top", "Grille_Dark")
    for y in (2.20, 2.34, 2.48):
        k.patch(t([(0, y), (0.300, y), (0.300, y + 0.07), (0, y + 0.07)]), "top", "Grille_Dark")
    # the arrow wing on two fins
    lo = [(0.0, F + 2.85, 1.035), (0.860, F + 3.10, 1.050), (0.860, F + 3.35, 1.066), (0.0, F + 3.12, 1.050)]
    bar(k, lo, [(x, y, z + 0.032) for x, y, z in lo], k.paint, (True, True))
    bar(k, [(0.415, F + 2.84, 0.850), (0.445, F + 2.84, 0.850), (0.445, F + 3.10, 0.800), (0.415, F + 3.10, 0.800)],
            [(0.415, F + 2.93, 1.045), (0.445, F + 2.93, 1.045), (0.445, F + 3.14, 1.055), (0.415, F + 3.14, 1.055)], k.paint, (False, False))
    slim(k)
    k.side(2)
    fix_side_window_spike(k)
    floor_strips(k)
    side_floor(k)
    floor_pads(k)


SPEC = shape(
    L=L, W=2.000, WB=2.500, FO=FO, R=0.310, rim=0.215, T=0.300, sill=0.130, nose=0.370, cowl=(0.05, 0.770), header=(0.98, 1.056), peak=1.072, rhead=(-0.60, 1.030), gend=(-0.42, 1.012), tail=0.785,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.030, sweep=(0.05, 0.05), front_pow=4.0, rear_pow=4.0, shoulder=0.016, belt_in=0.045, roof_crown=0.012, bow_front=0.06, bow_rear=0.0, crease=24.0, tuck=0.03,
    profile=[(-0.98, 0.370), (-0.88, 0.425), (-0.68, 0.522), (-0.48, 0.603), (-0.28, 0.680), (-0.08, 0.736), (0.05, 0.770), (0.22, 0.828), (0.42, 0.890), (0.62, 0.953), (0.82, 1.010), (0.98, 1.056), (1.30, 1.072), (1.52, 1.062), (1.90, 1.030), (2.08, 1.012), (2.32, 0.965), (2.52, 0.922), (2.72, 0.885), (2.92, 0.850), (3.08, 0.818), (3.220, 0.785)],
    plan=[(-0.98, 0.830), (-0.68, 0.885), (-0.38, 0.940), (-0.05, 0.965), (0.35, 0.945), (0.80, 0.915), (1.50, 0.925), (2.00, 0.950), (2.50, 0.968), (2.90, 0.950), (3.220, 0.860)],
    belts=[(-0.98, 0.350), (-0.60, 0.510), (-0.30, 0.630), (0.0, 0.700), (0.30, 0.722), (0.70, 0.715), (1.20, 0.752), (1.80, 0.805), (2.40, 0.820), (2.80, 0.785), (3.220, 0.710)],
    crowns=[(-0.98, 0.004), (0.0, 0.006), (1.0, 0.0), (2.5, 0.006), (3.220, 0.004)],
    rails=[(-0.98, 0.50), (-0.2, 0.60), (0.05, 0.700), (0.98, 0.540), (1.60, 0.545), (2.08, 0.545), (3.220, 0.52)],
    cabins=[(-0.98, 0.80), (0.05, 0.790), (0.50, 0.850), (1.00, 0.860), (1.60, 0.865), (2.10, 0.850), (3.220, 0.74)],
    feet=[(-0.98, 0.35), (0.05, 0.735), (0.50, 0.738), (1.00, 0.755), (1.60, 0.805), (2.10, 0.830), (2.80, 0.795), (3.220, 0.72)],
    glass_side=[(0.44, 1.47, 0.52, 0.0)], rail_in=0.030, rear_pillar=0.020,
    front_lean=[(0.13, 0.10), (0.24, 0.08), (0.34, 0.0), (0.370, 0.0)], rear_lean=[(0.19, 0.24), (0.27, 0.02), (0.40, 0.0), (0.60, 0.0), (0.785, 0.03)],
    wheel_style="5_spoke", paint_hex="E3B40E", paint_metallic=0.05, paint_roughness=0.24, rim_hex="CDD0D4",
)

if __name__ == "__main__":
    run_skin_car("239", "Spigolo", "Tier_A", SPEC, dress, __file__)
