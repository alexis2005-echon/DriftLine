"""04 Precinct: full-size body-on-frame patrol sedan (proportions: 2005 big American sedan)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_F import fix_side_window_spike
from skin_builder import oval, run_skin_car, shape


def dress(k):
    fix_side_window_spike(k)
    # nose: wide mesh grille between flat lamps with amber ends, long lower slot
    k.eye([(0.47, 0.645), (0.82, 0.645), (0.935, 0.690), (0.905, 0.795), (0.48, 0.775)], (0.70,))
    # A-pillar spotlights
    p = k.at("side", k.yf + 0.86, 1.06)[0]
    k.box((p.x + 0.060, k.yf + 0.86, 1.075), (0.09, 0.09, 0.11), "Trim")
    k.box((p.x + 0.060, k.yf + 0.810, 1.075), (0.07, 0.015, 0.085), "Head_Lamp")
    k.grille([(0.0, 0.612), (0.36, 0.612), (0.425, 0.690), (0.415, 0.775), (0.33, 0.800), (0, 0.805)], "Trim", bars=(0.660, 0.705, 0.750), bar_mat="Trim")
    k.patch([(0, 0.265), (0.62, 0.270), (0.66, 0.300), (0.64, 0.335), (0, 0.325)], "front", "Grille_Dark")
    for a, b in ((0.470, 0.488),):      # bumper crease
        k.patch([(0, a), (0.95, a), (0.95, b), (0, b)], "front", "Trim", off=0.004, cone=-0.1, cover=False)
    for z in (0.380, 0.580, 0.750):      # push bar
        k.box((0, k.y0 - 0.075, z), (0.72, 0.035, 0.035), "Trim", mirror=False)
    k.box((0.34, k.y0 - 0.060, 0.560), (0.040, 0.050, 0.42), "Trim")
    k.box((0.34, k.y0 + 0.010, 0.420), (0.036, 0.140, 0.05), "Trim")
    # tail: tall curved lamps, black panel and plate between them
    k.patch([(0, 0.715), (0.62, 0.715), (0.60, 0.895), (0, 0.895)], "rear", "Trim")
    k.tail([(0.59, 0.712), (0.895, 0.712), (0.890, 0.810), (0.850, 0.925), (0.780, 0.985), (0.700, 0.970)], [(0.622, 0.730), (0.895, 0.730), (0.890, 0.808), (0.850, 0.914), (0.775, 0.966), (0.712, 0.953)])
    k.patch([(k.yf + y, z) for y, z in ((3.93, 0.725), (4.24, 0.725), (4.24, 0.850), (4.12, 0.950), (3.97, 0.962))], "side", "Tail_Lamp", off=0.016, cone=0.75)
    k.patch([(0, 0.535), (0.94, 0.535), (0.94, 0.555), (0, 0.555)], "rear", "Trim", off=0.004, cone=-0.1, cover=False)
    k.valance(0.310, 0.55)
    k.side(4, strip=(0.570, 0.055, "Trim"), mirror="Trim")


SPEC = shape(
    L=5.330, W=1.960, WB=2.913, FO=1.050, R=0.345, rim=0.214, T=0.225, sill=0.195, nose=0.800, cowl=(0.68, 1.010), header=(1.27, 1.350), peak=1.422, rhead=(-0.16, 1.345), gend=(0.34, 1.050), tail=1.000,
    belt=(0.890, 0.935, 0.965, 0.990, 0.930), kind="sedan", sweep=(0.24, 0.14), front_pow=3.0, rear_pow=3.4, shoulder=0.014, flare=0.014, belt_in=0.075, roof_crown=0.050, bow_front=0.16, bow_rear=0.10,
    profile=[(-1.05, 0.800), (-0.90, 0.862), (-0.60, 0.915), (-0.10, 0.967), (0.40, 0.995), (0.68, 1.010), (0.92, 1.168), (1.27, 1.350), (1.56, 1.418), (1.90, 1.422), (2.40, 1.408), (2.753, 1.345), (3.02, 1.222), (3.253, 1.050), (3.60, 1.040), (4.05, 1.025), (4.28, 0.985)],
    plan=[(-1.05, 0.900), (-0.60, 0.925), (0.0, 0.955), (0.90, 0.966), (2.90, 0.966), (3.60, 0.945), (4.28, 0.895)],
    belts=[(-1.05, 0.740), (-0.70, 0.860), (0.0, 0.925), (0.75, 0.945), (1.80, 0.955), (2.913, 0.985), (3.60, 0.975), (4.28, 0.925)],
    crowns=[(-1.05, 0.010), (0.0, 0.018), (0.90, 0.004), (1.80, 0.0), (2.913, 0.012), (4.28, 0.012)],
    rails=[(-1.05, 0.62), (-0.20, 0.68), (0.68, 0.765), (1.27, 0.630), (1.90, 0.610), (2.753, 0.600), (3.253, 0.700), (4.28, 0.68)],
    glass_side=[(0.80, 1.72, 0.46, 0.09), (1.88, 2.31, 0.04, 0.0), (2.35, 2.68, 0.0, -0.16)],
    front_lean=[(0.195, 0.10), (0.34, 0.01), (0.56, 0.0), (0.63, 0.06), (0.80, 0.18)], rear_lean=[(0.26, 0.14), (0.42, 0.01), (0.68, 0.0), (0.73, 0.06), (0.985, 0.13)],
    wheel_style="steel_hubcap", paint_hex="14171D", paint_metallic=0.32, paint_roughness=0.30, rim_hex="C6CACD",
)

if __name__ == "__main__":
    run_skin_car("04", "Precinct", "Tier_F", SPEC, dress, __file__)
