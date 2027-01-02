"""70 Warden: police patrol SUV, three rows and a push bar (proportions: modern American patrol SUV)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import oval, run_skin_car, shape


def dress(k):
    k.grille([(0, 0.700), (0.52, 0.710), (0.54, 0.920), (0, 0.935)], "Trim", bars=(0.760, 0.820, 0.880), bar_mat="Trim")
    k.lamp([(0.58, 0.790), (0.86, 0.800), (0.935, 0.870), (0.92, 0.960), (0.60, 0.910)], [(0.62, 0.812), (0.85, 0.822), (0.885, 0.872), (0.63, 0.858)], [(0.64, 0.875), (0.74, 0.882), (0.74, 0.912), (0.64, 0.902)])
    k.grille([(0, 0.320), (0.66, 0.330), (0.62, 0.480), (0, 0.480)])
    for z in (0.420, 0.640, 0.860):
        k.box((0, k.y0 - 0.10, z), (0.84, 0.036, 0.036), "Trim", mirror=False)
    k.box((0.40, k.y0 - 0.085, 0.640), (0.045, 0.055, 0.56), "Trim")
    k.vent([(-1.14, 0.235), (0.96, 0.235), (0.96, 0.370), (-1.14, 0.370)], "Trim")
    k.tail([(0.66, 0.880), (0.90, 0.880), (0.93, 0.980), (0.91, 1.130), (0.68, 1.130)], [(0.69, 0.905), (0.885, 0.905), (0.895, 0.985), (0.70, 0.990)], [(0.705, 1.015), (0.885, 1.012), (0.88, 1.100), (0.71, 1.100)])
    k.plate(0.800, 0.30)
    k.valance(0.440, 0.74, "Trim")
    k.tips([0.62], 0.350, 0.046)
    k.box((0, SPEC["rear_header"] + 0.07, 1.725), (1.20, 0.22, 0.034), k.paint, mirror=False, tilt=-0.08)
    k.side(4, handle="Trim", mirror="Trim")


SPEC = shape(
    L=5.040, W=2.020, WB=3.025, FO=0.900, R=0.390, rim=0.256, T=0.260, sill=0.235, nose=1.040, cowl=(0.24, 1.190), header=(0.98, 1.690), peak=1.760, rhead=(0.62, 1.690), gend=(0.96, 1.230), tail=1.180,
    belt=(1.060, 1.115, 1.145, 1.170, 1.150), kind="wagon", flare=0.030, taper=(0.92, 0.93), sweep=(0.20, 0.12), shoulder=0.014, belt_in=0.045, rear_pillar=0.06, front_pow=2.8, rear_pow=3.0,
    wheel_style="steel_hubcap", paint_hex="151922", paint_metallic=0.38, paint_roughness=0.28, rim_hex="C8CDD4",
)

if __name__ == "__main__":
    run_skin_car("70", "Warden", "Tier_D", SPEC, dress, __file__)
