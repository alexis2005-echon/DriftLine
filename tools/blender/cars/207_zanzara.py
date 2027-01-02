"""207 Zanzara: round little hot hatch with twin eyes, side stripe and roof spoiler (proportions: 2018 retro-styled hot hatch)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_F import fix_side_window_spike, roof_spoiler, rounds
from skin_builder import oval, run_skin_car, shape

L, FO = 3.540, 0.700
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    # nose: big round lamps high in the fenders, small ones below, bright whisker, slim slot and a wide dark mouth with corner ducts
    rounds(k, "front", [(0.545, 0.735)], 0.096, "Head_Lamp", "Rim", 11)
    rounds(k, "front", [(0.600, 0.560)], 0.044, "Head_Lamp", "Rim", 8)
    k.patch([(0, 0.632), (0.29, 0.640), (0.29, 0.654), (0, 0.658)], "front", "Rim", off=0.009)
    k.patch([(0, 0.545), (0.27, 0.548), (0.29, 0.566), (0.27, 0.585), (0, 0.588)], "front", "Grille_Dark")
    k.scoop([(0, 0.235), (0.43, 0.240), (0.47, 0.415), (0, 0.415)], "front", 0.06)
    k.patch([(0.49, 0.240), (0.600, 0.255), (0.625, 0.425), (0.505, 0.418)], "front", "Grille_Dark")
    k.patch([(0.665, 0.300), (0.700, 0.310), (0.730, 0.470), (0.700, 0.480)], "front", "Grille_Dark", cone=-0.1)
    # tail: square ring lamps, plate under a bright bar, dark diffuser with twin pipes
    k.tail([(0.485, 0.725), (0.650, 0.725), (0.665, 0.900), (0.645, 0.930), (0.505, 0.930)], [(0.500, 0.740), (0.636, 0.740), (0.649, 0.897), (0.635, 0.914), (0.518, 0.914)])
    k.patch([(0.540, 0.782), (0.605, 0.782), (0.612, 0.875), (0.550, 0.875)], "rear", k.paint, off=0.019, cone=-0.1, cover=False)
    k.patch([(0, 0.868), (0.27, 0.868), (0.27, 0.888), (0, 0.890)], "rear", "Rim", off=0.009)
    k.plate(0.725, 0.19, 0.115)
    k.patch([(0, 0.205), (0.58, 0.205), (0.60, 0.330), (0.53, 0.412), (0, 0.418)], "rear", "Grille_Dark")
    k.patch([(0.655, 0.345), (0.700, 0.380), (0.725, 0.555), (0.680, 0.555)], "rear", "Grille_Dark", cone=-0.1)
    k.tips([0.43, 0.51], 0.272, 0.034)
    roof_spoiler(k, F + 2.10, F + 2.39, 0.525, k.paint)
    k.side(2, strip=(0.420, 0.078, k.accent), handle="Rim", mirror=k.accent, mirror_z=0.06)


SPEC = shape(
    L=L, W=1.627, WB=2.300, FO=FO, R=0.294, rim=0.222, T=0.195, sill=0.190, nose=0.650, cowl=(0.14, 1.025), header=(0.80, 1.428), peak=1.502, rhead=(-0.18, 1.458), gend=(0.22, 1.098), tail=0.800,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="hatch", flare=0.014, sweep=(0.27, 0.08), front_pow=2.4, rear_pow=2.8, shoulder=0.024, belt_in=0.085, roof_crown=0.055, bow_front=0.18, bow_rear=0.04, crease=44.0,
    profile=[(-0.70, 0.640), (-0.60, 0.745), (-0.47, 0.862), (-0.37, 0.910), (-0.15, 0.965), (0.14, 1.025), (0.40, 1.215), (0.68, 1.378), (0.91, 1.462), (1.20, 1.500), (1.55, 1.502), (1.90, 1.485), (2.12, 1.458), (2.30, 1.325), (2.52, 1.098), (2.65, 0.955), (2.75, 0.870), (2.84, 0.800)],
    plan=[(-0.70, 0.620), (-0.45, 0.728), (-0.15, 0.788), (0.10, 0.798), (1.20, 0.790), (2.300, 0.800), (2.58, 0.772), (2.84, 0.690)],
    belts=[(-0.70, 0.570), (-0.45, 0.745), (-0.10, 0.855), (0.30, 0.925), (0.90, 0.978), (1.60, 1.010), (2.12, 1.028), (2.50, 0.975), (2.84, 0.740)],
    crowns=[(-0.70, 0.014), (-0.10, 0.030), (0.40, 0.006), (1.60, 0.0), (2.300, 0.010), (2.84, 0.010)],
    rails=[(-0.70, 0.44), (-0.10, 0.54), (0.14, 0.620), (0.80, 0.530), (1.40, 0.525), (2.12, 0.520), (2.52, 0.600), (2.84, 0.540)],
    glass_side=[(0.44, 1.47, 0.43, 0.02), (1.60, 2.14, 0.0, -0.17, 0.0, 0.0)], rear_pillar=0.055, rear_round=0.05, rail_in=0.045,
    front_lean=[(0.19, 0.04), (0.28, 0.0), (0.50, 0.0), (0.640, 0.04)], rear_lean=[(0.20, 0.06), (0.34, 0.0), (0.62, 0.0), (0.80, 0.075)],
    wheel_style="multi_spoke", paint_hex="B5B9BE", paint_metallic=0.28, paint_roughness=0.28, rim_hex="4A4E54", accent_hex="C4221C",
)

if __name__ == "__main__":
    run_skin_car("207", "Zanzara", "Tier_F", SPEC, dress, __file__)
