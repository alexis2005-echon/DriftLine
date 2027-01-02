"""226 Ardente: twin-turbo sports sedan with a deep shield grille, hood vents and four pipes (proportions: 2016 Italian super-saloon; its sheet is the plain version)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_C import fix_side_window_spike, places
from skin_builder import run_skin_car, shape

L, FO = 4.640, 0.790
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s, t = places(F)
    # face: the shield down to the splitter, slim swept lamps, wide ducts both sides
    k.grille([(0, 0.285), (0.045, 0.320), (0.180, 0.580), (0.185, 0.635), (0, 0.645)], "Rim")
    k.eye([(0.340, 0.655), (0.560, 0.600), (0.810, 0.595), (0.865, 0.680), (0.840, 0.745), (0.600, 0.700)], (), 0.011)
    k.scoop([(0.110, 0.225), (0.700, 0.225), (0.760, 0.275), (0.660, 0.385), (0.215, 0.385)], "front", 0.06)
    k.patch(t([(0.27, -0.16), (0.40, -0.12), (0.46, 0.14), (0.36, 0.10)]), "top", "Grille_Dark")
    k.skirt(0.016)
    k.tail([(0.320, 0.868), (0.580, 0.755), (0.815, 0.800), (0.850, 0.865), (0.820, 0.905), (0.560, 0.895)], [(0.380, 0.862), (0.590, 0.772), (0.800, 0.812), (0.825, 0.850), (0.580, 0.845)], [(0.560, 0.858), (0.825, 0.862), (0.805, 0.892), (0.565, 0.884)])
    k.patch([(0, 0.700), (0.26, 0.700), (0.26, 0.835), (0, 0.835)], "rear", "Trim")
    k.grille([(0, 0.185), (0.700, 0.185), (0.740, 0.300), (0.640, 0.430), (0, 0.440)], view="rear")
    k.tips([0.455, 0.570], 0.290, 0.046, sides=5)
    k.lip(0.68, "Trim", rise=0.034, run=0.11)
    k.side(4)


SPEC = shape(
    L=L, FO=FO, belt=(0.8, 0.8, 0.8, 0.8, 0.8),
    W=1.873, WB=2.820, R=0.335, rim=0.258, T=0.250, sill=0.170, nose=0.705, cowl=(0.50, 0.995), header=(1.24, 1.345), peak=1.436, rhead=(-0.09, 1.335), gend=(0.50, 1.100), tail=1.020,
    kind="sedan", flare=0.024, sweep=(0.35, 0.25), front_pow=2.4, rear_pow=3.0, belt_in=0.070, shoulder=0.026, bow_front=0.22, bow_rear=0.10, roof_crown=0.052,
    profile=[(-0.790, 0.700), (-0.60, 0.790), (-0.41, 0.865), (-0.10, 0.935), (0.25, 0.975), (0.50, 0.995), (0.85, 1.155), (1.24, 1.345), (1.50, 1.408), (1.80, 1.436), (2.20, 1.430), (2.73, 1.335), (3.00, 1.222), (3.32, 1.100), (3.60, 1.062), (3.850, 1.030)],
    plan=[(-0.790, 0.840), (-0.35, 0.895), (0.0, 0.908), (1.30, 0.898), (2.82, 0.912), (3.30, 0.882), (3.850, 0.805)],
    belts=[(-0.790, 0.650), (-0.40, 0.795), (0.0, 0.872), (0.55, 0.915), (1.50, 0.950), (2.60, 0.990), (3.30, 1.000), (3.850, 0.965)],
    rails=[(-0.790, 0.48), (0.0, 0.62), (0.60, 0.730), (1.24, 0.600), (1.90, 0.580), (2.73, 0.565), (3.32, 0.620), (3.850, 0.60)],
    glass_side=[(0.84, 1.72, 0.46, 0.08), (1.80, 2.78, 0.07, -0.18, 0.030, 0.035)], rear_pillar=0.050, rear_round=0.06,
    front_lean=[(0.17, 0.0), (0.28, 0.02), (0.50, 0.0), (0.70, 0.05)], rear_lean=[(0.21, 0.12), (0.40, 0.02), (0.62, 0.0), (0.72, 0.06), (1.02, 0.07)],
    wheel_style="5_spoke", paint_hex="196B3D", paint_metallic=0.48, paint_roughness=0.28, rim_hex="3A3E44",
)

if __name__ == "__main__":
    run_skin_car("226", "Ardente", "Tier_C", SPEC, dress, __file__)
