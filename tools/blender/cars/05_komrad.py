"""05 Komrad: upright little sedan with bright bumpers and round eyes (proportions: 1970s eastern saloon)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_F import bumper, fix_side_window_spike
from skin_builder import oval, run_skin_car, shape


def dress(k):
    fix_side_window_spike(k)
    # nose: round lamps in bright rings at the ends of a full-width barred grille
    k.grille([(0, 0.520), (0.50, 0.520), (0.50, 0.720), (0, 0.720)], "Rim", bars=(0.556, 0.592, 0.628, 0.664, 0.696), bar_mat="Rim")
    k.patch(oval(0.605, 0.628, 0.112, 0.104, 10), "front", "Rim", off=0.015)
    k.lamp(None, oval(0.605, 0.628, 0.088, 0.080, 10))
    bumper(k, 0.395, 0.460, out=0.075)
    k.box((0.38, k.y0 - 0.082, 0.415), (0.05, 0.05, 0.18), "Trim")
    k.patch([(0, 0.290), (0.22, 0.290), (0.22, 0.375), (0, 0.375)], "front", "Trim")
    # tail: low rectangular lamps, plate between, overriders on the bumper
    bumper(k, 0.385, 0.450, rear=True, out=0.045)
    k.box((0.49, k.y1 + 0.045, 0.400), (0.05, 0.05, 0.17), "Trim")
    k.tail([(0.38, 0.580), (0.685, 0.580), (0.685, 0.680), (0.38, 0.680)], [(0.40, 0.597), (0.54, 0.597), (0.54, 0.664), (0.40, 0.664)], [(0.56, 0.597), (0.668, 0.597), (0.668, 0.664), (0.56, 0.664)])
    k.plate(0.545, 0.155, 0.150)
    k.valance(0.310, 0.50)
    k.side(4, strip=(0.495, 0.016, "Rim"), handle="Rim", mirror="Rim")


SPEC = shape(
    L=3.930, W=1.611, WB=2.424, FO=0.520, R=0.298, rim=0.180, T=0.165, sill=0.245, nose=0.755, cowl=(0.42, 0.905), header=(0.80, 1.285), peak=1.342, rhead=(-0.06, 1.255), gend=(0.33, 0.875), tail=0.775,
    belt=(0.865, 0.900, 0.915, 0.925, 0.880), kind="sedan", boxy=True, sweep=(0.07, 0.07), front_pow=3.0, rear_pow=3.0, notch=True, flare=0.010, belt_in=0.060, roof_crown=0.050, bow_front=0.09, bow_rear=0.07, crease=34.0,
    profile=[(-0.52, 0.775), (-0.40, 0.815), (-0.19, 0.845), (0.15, 0.880), (0.42, 0.905), (0.61, 1.100), (0.80, 1.285), (0.95, 1.322), (1.50, 1.342), (2.00, 1.328), (2.364, 1.262), (2.55, 1.080), (2.754, 0.872), (3.10, 0.828), (3.41, 0.765)],
    plan=[(-0.52, 0.735), (-0.15, 0.765), (0.0, 0.776), (1.20, 0.790), (2.00, 0.792), (2.50, 0.775), (3.00, 0.735), (3.41, 0.700)],
    belts=[(-0.52, 0.735), (-0.20, 0.800), (0.40, 0.835), (1.30, 0.840), (2.424, 0.825), (2.90, 0.805), (3.41, 0.735)],
    crowns=[(-0.52, 0.006), (0.0, 0.012), (0.60, 0.004), (2.424, 0.004), (3.41, 0.008)],
    rails=[(-0.52, 0.55), (0.0, 0.58), (0.42, 0.660), (0.80, 0.625), (1.50, 0.630), (2.364, 0.620), (2.754, 0.655), (3.41, 0.60)],
    glass_side=[(0.60, 1.43, 0.25, 0.0), (1.50, 2.03, 0.0, 0.0), (2.07, 2.29, 0.0, -0.15)], rail_in=0.045, rear_pillar=0.045,
    front_lean=[(0.245, 0.06), (0.36, 0.0), (0.55, 0.0), (0.775, -0.01)], rear_lean=[(0.245, 0.04), (0.40, 0.03), (0.60, 0.0), (0.765, 0.02)],
    wheel_style="steel_hubcap", paint_hex="9B241E", paint_metallic=0.16, paint_roughness=0.40, rim_hex="D8DBDE",
)

if __name__ == "__main__":
    run_skin_car("05", "Komrad", "Tier_F", SPEC, dress, __file__)
