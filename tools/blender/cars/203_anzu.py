"""203 Anzu: retro little coupe in pastel paint with a cream roof and plenty of chrome (proportions: 1991 retro convertible)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import oval, run_skin_car, shape
from extra_F import rounds, side_cover, soft_top

L, FO = 3.590, 0.640
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    side_cover(k, k.accent, F + 0.50, F + 2.20)
    soft_top(k, k.accent, F + 1.68, F + 1.50)
    # bright sill, side repeater and the chrome frame behind the windscreen
    k.vent(s([(0.34, 0.215), (1.96, 0.215), (1.96, 0.258), (0.34, 0.258)]), "Rim", off=0.006)
    k.vent(s([(0.19, 0.685), (0.24, 0.668), (0.30, 0.668), (0.32, 0.685), (0.28, 0.702), (0.22, 0.702)]), "Trim")
    # nose: round lamps in chrome, a smiling oval grille with bars, thin chrome bumper
    rounds(k, "front", [(0.560, 0.645)], 0.098, "Head_Lamp", "Rim", 9)
    k.patch(oval(0.0, 0.438, 0.500, 0.098, 16)[:5] + oval(0.0, 0.438, 0.500, 0.098, 16)[12:], "front", "Rim", off=0.006)
    k.patch([p for p in oval(0.0, 0.438, 0.465, 0.072, 16) if p[0] > -1e-6], "front", "Grille_Dark", off=0.012)
    for z, x in ((0.405, 0.40), (0.436, 0.45), (0.467, 0.40)):
        k.patch([(0, z), (x, z), (x, z + 0.010), (0, z + 0.010)], "front", "Rim", off=0.018)
    k.bumper(0.225, 0.300, out=0.050)
    # tail: two round lamps each side, chrome plate frame, chrome bumper
    rounds(k, "rear", [(0.525, 0.590), (0.520, 0.440)], 0.048, "Tail_Lamp", "Rim", 7)
    k.patch([(0, 0.385), (0.25, 0.385), (0.265, 0.560), (0.24, 0.630), (0, 0.635)], "rear", "Rim", off=0.008, cone=-0.1)
    k.patch([(0, 0.405), (0.165, 0.405), (0.165, 0.560), (0, 0.560)], "rear", "Trim", off=0.015, cone=-0.1)
    k.bumper(0.235, 0.310, rear=True, out=0.050)
    k.side(2, handle="Rim", mirror=k.accent, mirror_z=0.10)


SPEC = shape(
    L=L, W=1.630, WB=2.300, FO=FO, R=0.268, rim=0.178, T=0.165, sill=0.205, nose=0.730, cowl=(0.42, 0.950), header=(0.83, 1.290), peak=1.352, rhead=(-0.34, 1.245), gend=(-0.05, 0.968), tail=0.620,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.010, sweep=(0.20, 0.16), front_pow=2.6, rear_pow=2.5, shoulder=0.018, belt_in=0.075, roof_crown=0.055, bow_front=0.14, bow_rear=0.05, crease=44.0,
    profile=[(-0.64, 0.715), (-0.52, 0.760), (-0.20, 0.832), (0.10, 0.880), (0.42, 0.945), (0.62, 1.120), (0.83, 1.290), (1.05, 1.335), (1.40, 1.352), (1.72, 1.325), (1.96, 1.245), (2.11, 1.110), (2.25, 0.965), (2.50, 0.880), (2.72, 0.770), (2.95, 0.620)],
    plan=[(-0.64, 0.715), (-0.35, 0.770), (0.0, 0.792), (0.80, 0.805), (1.60, 0.805), (2.300, 0.800), (2.65, 0.772), (2.95, 0.700)],
    belts=[(-0.64, 0.640), (-0.40, 0.710), (0.0, 0.790), (0.50, 0.842), (1.20, 0.850), (1.90, 0.850), (2.300, 0.815), (2.65, 0.690), (2.95, 0.540)],
    crowns=[(-0.64, 0.014), (0.0, 0.030), (0.55, 0.006), (1.50, 0.002), (2.300, 0.020), (2.95, 0.020)],
    rails=[(-0.64, 0.46), (0.0, 0.54), (0.42, 0.620), (0.83, 0.545), (1.40, 0.535), (1.96, 0.510), (2.25, 0.545), (2.95, 0.42)],
    glass_side=[(0.62, 1.66, 0.28, -0.15)], pillar=0.045, rear_pillar=0.10, rear_round=0.06, rail_in=0.055,
    front_lean=[(0.205, 0.0), (0.42, 0.0), (0.56, 0.02), (0.72, 0.09)], rear_lean=[(0.22, 0.02), (0.36, 0.0), (0.46, 0.01), (0.62, 0.06)],
    wheel_style="disc", paint_hex="8BB89E", paint_metallic=0.22, paint_roughness=0.30, rim_hex="DCDFE1", accent_hex="ECE6D8",
)

if __name__ == "__main__":
    run_skin_car("203", "Anzu", "Tier_F", SPEC, dress, __file__)
