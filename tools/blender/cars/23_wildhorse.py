"""23 Wildhorse: retro V8 fastback: lamps in the grille, triple tail bars, deck spoiler (proportions: 2005 pony car)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_C import fix_side_window_spike, places
from skin_builder import oval, run_skin_car, shape

L, FO = 4.765, 0.950
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s, t = places(F)
    k.grille([(0, 0.590), (0.47, 0.590), (0.49, 0.765), (0, 0.772)])
    k.lamp(None, oval(0.340, 0.680, 0.074, 0.072, 9))
    k.lamp([(0.555, 0.585), (0.815, 0.590), (0.845, 0.650), (0.820, 0.750), (0.580, 0.760)], oval(0.690, 0.670, 0.082, 0.070, 9))
    k.patch([(0.56, 0.465), (0.82, 0.465), (0.83, 0.505), (0.56, 0.505)], "front", "Trim")
    k.grille([(0, 0.290), (0.50, 0.290), (0.53, 0.395), (0, 0.395)], upright=(0.0, 0.27), bar_mat=k.paint)
    k.splitter(0.03)
    # sides: the coved door with its slanted rear edge
    k.vent(s([(0.95, 0.478), (1.95, 0.500), (2.10, 0.580), (2.07, 0.585), (1.94, 0.515), (0.95, 0.490)]), "Trim", off=0.004)
    k.vent(s([(2.10, 0.580), (2.19, 0.745), (2.13, 0.620)]), "Trim", off=0.004)
    k.tail([(0.440, 0.775), (0.795, 0.775), (0.800, 0.960), (0.440, 0.970)], *[[(x, 0.790), (x + 0.100, 0.790), (x + 0.100, 0.952), (x, 0.955)] for x in (0.452, 0.566, 0.680)])
    k.patch(oval(0, 0.865, 0.070, 0.070, 9), "rear", "Rim", off=0.010)
    k.plate(0.450, 0.25, 0.165)
    k.valance(0.315, 0.56)
    k.tips([0.62], 0.320, 0.045)
    k.wing(F + 3.58, 1.128, 0.72, 0.22, k.paint, posts=(0.50,), post_y=F + 3.54, tilt=0.06)
    k.side(2)


SPEC = shape(
    L=L, W=1.877, WB=2.720, FO=FO, R=0.346, rim=0.232, T=0.245, sill=0.185, nose=0.775, cowl=(0.46, 1.005), header=(1.26, 1.330), peak=1.405, rhead=(-0.33, 1.352), gend=(0.47, 1.092), tail=1.050,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", flare=0.016, sweep=(0.36, 0.13), front_pow=2.6, rear_pow=3.2, shoulder=0.014, belt_in=0.050, bow_front=0.22, bow_rear=0.05, roof_crown=0.045, dark_pillar=False,
    profile=[(-0.950, 0.770), (-0.59, 0.880), (-0.34, 0.940), (0.10, 0.992), (0.46, 1.005), (0.85, 1.160), (1.26, 1.335), (1.47, 1.390), (1.75, 1.408), (2.12, 1.395), (2.39, 1.352), (2.80, 1.235), (3.19, 1.092), (3.45, 1.080), (3.815, 1.055)],
    plan=[(-0.950, 0.840), (-0.45, 0.900), (0.0, 0.908), (0.90, 0.890), (2.00, 0.890), (2.72, 0.908), (3.20, 0.872), (3.60, 0.850), (3.815, 0.820)],
    belts=[(-0.950, 0.715), (-0.50, 0.845), (0.0, 0.900), (0.50, 0.928), (2.10, 0.985), (3.20, 1.005), (3.815, 0.995)],
    rails=[(-0.950, 0.58), (0.0, 0.66), (0.50, 0.745), (1.27, 0.625), (1.70, 0.610), (2.35, 0.635), (3.19, 0.700), (3.815, 0.68)],
    glass_side=[(0.84, 2.05, 0.48, 0.05), (2.29, 2.76, 0.05, -0.12, 0.0, 0.060)], rear_pillar=0.055, rear_round=0.03,
    front_lean=[(0.185, 0.04), (0.30, 0.01), (0.50, 0.0), (0.57, 0.03), (0.60, 0.09), (0.77, 0.06)], rear_lean=[(0.22, 0.08), (0.36, 0.01), (0.66, 0.0), (0.76, 0.06), (1.05, 0.17)],
    wheel_style="5_spoke", paint_hex="5B84A4", paint_metallic=0.42, paint_roughness=0.32, rim_hex="A4ABB2",
)

if __name__ == "__main__":
    run_skin_car("23", "Wildhorse", "Tier_C", SPEC, dress, __file__)
