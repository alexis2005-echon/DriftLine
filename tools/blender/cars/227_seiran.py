"""227 Seiran: short-overhang straight-six sedan, the one that made clear round tail lamps famous (proportions: 2001 Japanese sports sedan; its sheet is the 4.40 m home-market car)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_C import fix_side_window_spike, one_tip, places
from skin_builder import oval, run_skin_car, shape

L, FO = 4.400, 0.750
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s, t = places(F)
    k.eye([(0.385, 0.625), (0.440, 0.555), (0.720, 0.545), (0.785, 0.630), (0.765, 0.705), (0.580, 0.720), (0.430, 0.690)], (0.56,))
    k.grille([(0, 0.530), (0.285, 0.530), (0.365, 0.650), (0, 0.672)], "Rim", bars=(0.560, 0.592, 0.624))
    k.scoop([(0, 0.280), (0.400, 0.285), (0.385, 0.395), (0, 0.400)], "front", 0.05)
    k.patch([(0.480, 0.295), (0.780, 0.300), (0.800, 0.400), (0.560, 0.400)], "front", "Trim")
    k.lamp(None, oval(0.700, 0.350, 0.046, 0.042, 8))
    k.splitter(0.025, k.paint)
    k.vent(s([(0.44, 0.490), (2.24, 0.530), (2.24, 0.550), (0.44, 0.510)]), "Trim", off=0.006)
    # tail: clear glass housings with round red lamps in them, two more in the trunk lid
    k.patch([(0.490, 0.672), (0.800, 0.665), (0.805, 0.765), (0.735, 0.905), (0.600, 0.920)], "rear", "Trim", cone=-0.1)
    k.patch([(0.507, 0.684), (0.787, 0.678), (0.790, 0.762), (0.727, 0.891), (0.609, 0.905)], "rear", "Rim", off=0.013, cone=-0.1)
    k.tail(None, oval(0.655, 0.805, 0.072, 0.070, 10), [(0.530, 0.692), (0.780, 0.688), (0.780, 0.718), (0.540, 0.722)])
    k.patch(oval(0.405, 0.805, 0.072, 0.070, 10), "rear", "Rim", off=0.010)
    k.tail(None, oval(0.405, 0.805, 0.054, 0.052, 9))
    k.patch([(0, 0.680), (0.26, 0.680), (0.29, 0.850), (0, 0.850)], "rear", "Trim")
    k.patch([(0, 0.600), (0.82, 0.600), (0.82, 0.609), (0, 0.609)], "rear", "Trim", off=0.004, cover=False)
    k.valance(0.290, 0.56)
    one_tip(k, -0.47, 0.285, 0.055)
    k.side(4)


SPEC = shape(
    L=L, FO=FO, belt=(0.8, 0.8, 0.8, 0.8, 0.8),
    W=1.725, WB=2.670, R=0.318, rim=0.230, T=0.215, sill=0.210, nose=0.665, cowl=(0.38, 0.955), header=(1.07, 1.310), peak=1.410, rhead=(-0.14, 1.355), gend=(0.50, 1.065), tail=1.000,
    kind="sedan", flare=0.014, sweep=(0.24, 0.14), front_pow=2.8, rear_pow=3.2, belt_in=0.060, shoulder=0.020, bow_front=0.18, bow_rear=0.08, roof_crown=0.050,
    profile=[(-0.750, 0.650), (-0.56, 0.770), (-0.33, 0.850), (0.0, 0.925), (0.38, 0.955), (0.73, 1.125), (1.07, 1.310), (1.27, 1.375), (1.60, 1.408), (2.15, 1.408), (2.53, 1.355), (2.85, 1.222), (3.17, 1.065), (3.45, 1.035), (3.650, 1.005)],
    plan=[(-0.750, 0.800), (-0.40, 0.835), (0.0, 0.848), (1.50, 0.846), (2.67, 0.848), (3.10, 0.825), (3.650, 0.750)],
    belts=[(-0.750, 0.595), (-0.40, 0.765), (0.0, 0.842), (0.50, 0.882), (1.60, 0.932), (2.60, 0.972), (3.20, 0.985), (3.650, 0.960)],
    rails=[(-0.750, 0.48), (0.0, 0.60), (0.50, 0.690), (1.07, 0.560), (1.60, 0.525), (2.53, 0.535), (3.17, 0.620), (3.650, 0.60)],
    glass_side=[(0.72, 1.58, 0.46, 0.09), (1.66, 2.62, 0.08, -0.30, 0.020, 0.030)], rear_pillar=0.055, rear_round=0.05,
    front_lean=[(0.21, 0.03), (0.34, 0.01), (0.47, 0.0), (0.53, 0.05), (0.65, 0.06)], rear_lean=[(0.25, 0.06), (0.40, 0.02), (0.58, 0.0), (0.66, 0.05), (1.005, 0.07)],
    wheel_style="5_spoke", paint_hex="555D66", paint_metallic=0.46, paint_roughness=0.28, rim_hex="C6CACF",
)

if __name__ == "__main__":
    run_skin_car("227", "Seiran", "Tier_C", SPEC, dress, __file__)
