"""223 Arashi: box-flared rally sedan with huge round fog covers, vented hood and a tall two-deck wing (proportions: 1999 Japanese rally homologation sedan)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_C import fix_side_window_spike, hoop, one_tip, places
from skin_builder import oval, run_skin_car, shape

L, FO = 4.350, 0.920
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s, t = places(F)
    k.eye([(0.370, 0.590), (0.480, 0.565), (0.750, 0.565), (0.800, 0.620), (0.765, 0.680), (0.410, 0.685)], (0.58,))
    k.grille([(0, 0.555), (0.240, 0.560), (0.300, 0.675), (0, 0.690)], bars=(0.615,), bar_mat="Trim")
    # bumper: wide intercooler mouth, mesh beside it, the big round covers outboard
    k.scoop([(0, 0.285), (0.410, 0.285), (0.420, 0.480), (0, 0.485)], "front", 0.07)
    k.patch([(0.445, 0.300), (0.590, 0.300), (0.590, 0.475), (0.445, 0.480)], "front", "Grille_Dark")
    k.patch(oval(0.670, 0.405, 0.108, 0.098, 10), "front", "Trim", off=0.010)
    k.patch(oval(0.670, 0.405, 0.086, 0.078, 10), "front", "Head_Lamp", off=0.018)
    k.patch([(0.480, 0.212), (0.700, 0.215), (0.700, 0.250), (0.480, 0.250)], "front", "Grille_Dark")
    k.splitter(0.040, k.paint)
    for a, b in ((0.045, 0.270),):
        k.patch(t([(a, -0.58), (b - 0.06, -0.57), (b, -0.36), (a, -0.41)]), "top", "Grille_Dark")
    k.patch(t([(0.33, -0.44), (0.43, -0.14), (0.36, -0.16), (0.30, -0.36)]), "top", "Trim", off=0.005)
    k.skirt(0.020, k.paint)
    k.tail([(0.440, 0.735), (0.700, 0.715), (0.765, 0.760), (0.755, 0.870), (0.660, 0.960), (0.570, 0.960)], [(0.475, 0.748), (0.695, 0.732), (0.745, 0.768), (0.742, 0.835), (0.520, 0.838)], [(0.590, 0.875), (0.715, 0.872), (0.650, 0.944), (0.590, 0.944)])
    k.patch([(0, 0.745), (0.17, 0.745), (0.17, 0.905), (0, 0.905)], "rear", "Trim")
    k.patch([(0, 0.440), (0.38, 0.440), (0.38, 0.465), (0, 0.465)], "rear", "Trim")
    k.valance(0.330, 0.60)
    one_tip(k, 0.46, 0.320, 0.060)
    hoop(k, F + 3.25, 1.262, 0.640, 0.190, 0.640, post_y=F + 3.14, tilt=0.14, foot=0.16)
    k.wing(F + 3.27, 1.115, 0.600, 0.120, k.paint, tilt=0.10, thick=0.024)
    k.side(4)


SPEC = shape(
    L=L, FO=FO, belt=(0.8, 0.8, 0.8, 0.8, 0.8),
    W=1.770, WB=2.510, R=0.318, rim=0.226, T=0.230, sill=0.195, nose=0.690, cowl=(0.24, 0.928), header=(1.00, 1.345), peak=1.420, rhead=(-0.21, 1.375), gend=(0.37, 1.058), tail=0.995,
    kind="sedan", flare=0.030, sweep=(0.15, 0.13), front_pow=2.8, rear_pow=3.0, belt_in=0.050, shoulder=0.012, bow_front=0.18, bow_rear=0.10, roof_crown=0.046,
    profile=[(-0.920, 0.680), (-0.75, 0.750), (-0.62, 0.805), (-0.20, 0.878), (0.24, 0.928), (0.66, 1.160), (1.00, 1.345), (1.20, 1.395), (1.60, 1.420), (1.95, 1.414), (2.30, 1.375), (2.55, 1.262), (2.88, 1.058), (3.15, 1.038), (3.430, 1.000)],
    plan=[(-0.920, 0.830), (-0.45, 0.852), (0.0, 0.855), (0.50, 0.842), (1.80, 0.845), (2.51, 0.858), (3.05, 0.825), (3.430, 0.765)],
    belts=[(-0.920, 0.630), (-0.50, 0.765), (0.0, 0.828), (0.45, 0.862), (1.50, 0.912), (2.40, 0.965), (2.90, 0.985), (3.430, 0.965)],
    rails=[(-0.920, 0.50), (0.0, 0.62), (0.38, 0.690), (1.00, 0.560), (1.60, 0.530), (2.30, 0.540), (2.88, 0.620), (3.430, 0.60)],
    glass_side=[(0.60, 1.50, 0.46, 0.08), (1.57, 2.44, 0.07, -0.14, 0.010, 0.030)], rear_pillar=0.055,
    front_lean=[(0.195, 0.0), (0.27, 0.03), (0.50, 0.02), (0.57, 0.06), (0.68, 0.10)], rear_lean=[(0.24, 0.06), (0.36, 0.02), (0.60, 0.0), (0.68, 0.05), (0.995, 0.08)],
    wheel_style="multi_spoke", paint_hex="C62026", paint_metallic=0.38, paint_roughness=0.28, rim_hex="DDE0E4",
)

if __name__ == "__main__":
    run_skin_car("223", "Arashi", "Tier_C", SPEC, dress, __file__)
