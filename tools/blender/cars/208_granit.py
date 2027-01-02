"""208 Granit: long square two-door saloon with big dark bumpers and a diagonal bar on its grille (proportions: 1984 turbo brick)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_F import bumper, fix_side_window_spike
from skin_builder import run_skin_car, shape

L, FO = 4.695, 0.930
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s = lambda pts: [(F + y, z) for y, z in pts]
    # nose: lamps, corner indicators and grille in one dark band, the diagonal bar, big bumper and dark chin
    k.patch([(0, 0.545), (0.805, 0.545), (0.800, 0.765), (0, 0.765)], "front", "Trim", cone=-0.1)
    k.grille([(0, 0.560), (0.315, 0.560), (0.315, 0.770), (0, 0.785)], "Rim", bars=(0.600, 0.640, 0.680, 0.720), upright=(0.08, 0.16, 0.24), bar_mat="Trim")
    k.lamp(None, [(0.350, 0.562), (0.625, 0.562), (0.625, 0.750), (0.350, 0.750)], [(0.655, 0.562), (0.790, 0.562), (0.785, 0.750), (0.655, 0.750)])
    y = lambda z: k.face_front(0.0, z) - 0.024
    k.block([(-0.235, y(0.575), 0.572), (-0.205, y(0.575), 0.572), (-0.205, y(0.575) + 0.02, 0.572), (-0.235, y(0.575) + 0.02, 0.572)],
            [(0.205, y(0.765), 0.765), (0.235, y(0.765), 0.765), (0.235, y(0.765) + 0.02, 0.765), (0.205, y(0.765) + 0.02, 0.765)], "Rim", mirror=False)
    bumper(k, 0.335, 0.500, mat="Trim", out=0.110)
    k.patch([(0, 0.245), (0.74, 0.245), (0.74, 0.335), (0, 0.335)], "front", "Trim", cone=-0.1, off=0.006)
    # tail: lamps of six panes round the corner, plate between them, big bumper
    k.tail([(0.350, 0.570), (0.808, 0.570), (0.808, 0.755), (0.350, 0.755)],
           *[[(a, lo), (b, lo), (b, hi), (a, hi)] for a, b in ((0.364, 0.490), (0.502, 0.628), (0.640, 0.796)) for lo, hi in ((0.583, 0.655), (0.669, 0.742))])
    k.plate(0.580, 0.26, 0.125)
    bumper(k, 0.365, 0.530, mat="Trim", rear=True, out=0.115)
    k.valance(0.330, 0.60)
    k.tips([0.46], 0.275, 0.030)
    # sides: thin strip along the waist, dark sill
    k.vent(s([(-0.72, 0.752), (0.10, 0.772), (3.66, 0.772), (3.66, 0.788), (0.10, 0.788), (-0.72, 0.766)]), "Trim", off=0.006)
    k.vent(s([(0.42, 0.200), (2.28, 0.200), (2.28, 0.262), (0.42, 0.262)]), "Trim", off=0.005)
    k.side(2, handle="Trim", mirror="Trim", mirror_z=0.07)


SPEC = shape(
    L=L, W=1.710, WB=2.650, FO=FO, R=0.304, rim=0.205, T=0.195, sill=0.195, nose=0.880, cowl=(0.53, 1.012), header=(0.95, 1.392), peak=1.424, rhead=(-0.11, 1.372), gend=(0.27, 1.014), tail=0.950,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", boxy=True, notch=True, flare=0.010, sweep=(0.06, 0.05), front_pow=3.2, rear_pow=3.4, shoulder=0.012, belt_in=0.060, roof_crown=0.045, bow_front=0.10, bow_rear=0.07, crease=32.0,
    profile=[(-0.93, 0.872), (-0.78, 0.912), (-0.40, 0.948), (0.0, 0.980), (0.53, 1.012), (0.80, 1.285), (0.95, 1.392), (1.25, 1.420), (1.80, 1.424), (2.25, 1.415), (2.54, 1.372), (2.75, 1.170), (2.92, 1.014), (3.30, 0.996), (3.765, 0.958)],
    plan=[(-0.93, 0.822), (-0.40, 0.838), (0.0, 0.843), (1.30, 0.845), (2.650, 0.845), (3.30, 0.835), (3.765, 0.815)],
    belts=[(-0.93, 0.845), (-0.40, 0.890), (0.0, 0.915), (0.65, 0.945), (1.70, 0.952), (2.650, 0.946), (3.20, 0.938), (3.765, 0.905)],
    crowns=[(-0.93, 0.004), (0.0, 0.010), (0.60, 0.004), (2.650, 0.006), (3.765, 0.008)],
    rails=[(-0.93, 0.60), (0.0, 0.65), (0.53, 0.715), (0.95, 0.620), (1.80, 0.620), (2.54, 0.610), (2.92, 0.700), (3.765, 0.68)],
    glass_side=[(0.72, 1.780, 0.36, 0.0), (1.880, 2.64, 0.0, -0.25)], rail_in=0.045, rear_pillar=0.045, rear_round=0.03, dark_pillar=False,
    front_lean=[(0.195, 0.08), (0.32, 0.02), (0.52, 0.0), (0.872, 0.10)], rear_lean=[(0.23, 0.10), (0.36, 0.02), (0.54, 0.0), (0.93, 0.01), (0.958, 0.03)],
    wheel_style="5_spoke", paint_hex="4A6274", paint_metallic=0.38, paint_roughness=0.32, rim_hex="D4D7DA",
)

if __name__ == "__main__":
    run_skin_car("208", "Granit", "Tier_F", SPEC, dress, __file__)
