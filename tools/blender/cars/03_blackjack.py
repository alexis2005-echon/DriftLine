"""03 Blackjack: square-cut 80s coupe with a half-vinyl roof and bright bumpers (proportions: 1987 mid-size coupe)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_F import bumper, fix_side_window_spike
from skin_builder import oval, run_skin_car, shape

F = -4.760 / 2 + 0.910      # front axle


def dress(k):
    fix_side_window_spike(k)
    # nose: tall upright grille, twin square lamps each side, bright bumper with amber slots
    k.grille([(0, 0.535), (0.375, 0.535), (0.375, 0.775), (0, 0.800)], "Rim", upright=(0.06, 0.12, 0.18, 0.24, 0.30))
    k.eye([(0.425, 0.585), (0.850, 0.585), (0.850, 0.762), (0.425, 0.762)], (0.638,))
    bumper(k, 0.395, 0.525, out=0.100)
    k.patch([(0.47, 0.305), (0.80, 0.305), (0.80, 0.360), (0.47, 0.360)], "front", "Trim")
    k.patch([(0, 0.245), (0.23, 0.245), (0.23, 0.385), (0, 0.385)], "front", "Trim")
    # tail: wide lamp panels up to the plate
    bumper(k, 0.415, 0.545, rear=True, out=0.130)
    k.tail([(0.19, 0.600), (0.855, 0.600), (0.855, 0.745), (0.19, 0.745)], [(0.21, 0.618), (0.62, 0.618), (0.62, 0.728), (0.21, 0.728)], [(0.64, 0.618), (0.84, 0.618), (0.84, 0.728), (0.64, 0.728)])
    k.plate(0.590, 0.16, 0.15)
    # the rear half of the roof in vinyl, down to the belt beside the upright rear window
    a, c, b = F + 1.98, SPEC["rear_header"] + 0.02, SPEC["glass_end"]
    k.patch([(0, a), (k.rail(a), a), (k.rail(c), c), (0, c)], "top", k.accent, off=0.003, cone=0.2)
    k.patch([(k.rail(c) - 0.045, c), (k.rail(c), c), (k.rail(b), b), (k.rail(b) - 0.045, b)], "top", k.accent, off=0.003, cone=0.1)
    k.patch([(F + 2.02, 0.985), (F + 2.08, 1.335), (F + 2.56, 1.300), (F + 2.78, 0.985)], "side", k.accent, off=0.003, cone=0.15, cover=False)
    k.side(2, strip=(0.465, 0.022, "Rim"), handle="Rim")


SPEC = shape(
    L=4.760, W=1.819, WB=2.746, FO=0.910, R=0.338, rim=0.225, T=0.205, sill=0.215, nose=0.830, cowl=(0.56, 1.030), header=(1.14, 1.365), peak=1.408, rhead=(-0.16, 1.345), gend=(0.09, 0.985), tail=0.900,
    belt=(0.900, 0.930, 0.945, 0.965, 0.930), kind="coupe", boxy=True, sweep=(0.10, 0.06), notch=True, flare=0.012, roof_crown=0.035, belt_in=0.060, bow_front=0.14, bow_rear=0.07, crease=34.0,
    profile=[(-0.91, 0.835), (-0.70, 0.900), (-0.30, 0.955), (0.15, 0.995), (0.56, 1.030), (0.85, 1.198), (1.14, 1.365), (1.34, 1.398), (1.70, 1.408), (2.20, 1.392), (2.586, 1.345), (2.70, 1.160), (2.836, 0.985), (3.20, 0.945), (3.68, 0.902), (3.85, 0.900)],
    plan=[(-0.91, 0.850), (-0.60, 0.872), (0.0, 0.897), (1.40, 0.888), (2.60, 0.897), (3.30, 0.880), (3.85, 0.865)],
    belts=[(-0.91, 0.800), (-0.70, 0.835), (0.0, 0.885), (0.70, 0.910), (1.80, 0.905), (2.746, 0.905), (3.30, 0.885), (3.85, 0.850)],
    crowns=[(-0.91, 0.010), (0.0, 0.016), (0.8, 0.006), (2.746, 0.016), (3.85, 0.012)],
    rails=[(-0.91, 0.60), (-0.2, 0.64), (0.56, 0.735), (1.14, 0.625), (1.70, 0.620), (2.586, 0.635), (2.836, 0.715), (3.85, 0.70)],
    glass_side=[(0.72, 1.985, 0.46, 0.0), (2.09, 2.36, 0.0, -0.06)], dark_pillar=False, rail_in=0.030, rear_pillar=0.045, rear_round=0.03,
    front_lean=[(0.215, 0.02), (0.36, 0.0), (0.50, 0.0), (0.62, 0.0), (0.835, 0.07)], rear_lean=[(0.28, 0.02), (0.42, 0.0), (0.60, 0.0), (0.90, 0.06)],
    wheel_style="multi_spoke", paint_hex="7C8284", paint_metallic=0.48, paint_roughness=0.34, rim_hex="DCDFE2", accent_hex="1A2027",
)

if __name__ == "__main__":
    run_skin_car("03", "Blackjack", "Tier_F", SPEC, dress, __file__)
