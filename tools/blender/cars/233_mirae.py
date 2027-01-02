"""233 Mirae: hydrogen-electric wedge coupe: pixel lamps in full-width dark bands, turbine discs, tall wing (proportions: 2022 rolling-lab coupe)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape

L, FO = 4.440, 0.800
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    # sides: the tall intake behind the door, black sill that climbs to the rear wheel, one thin line from nose to tail
    k.scoop(s([(2.11, 0.420), (2.47, 0.580), (2.49, 0.800), (2.12, 0.795)]), "side", (0.05, 0.11), wall="Trim")
    k.vent(s([(0.40, 0.100), (2.58, 0.100), (2.58, 0.545), (2.10, 0.405), (1.64, 0.215), (0.72, 0.215)]), "Trim")
    k.vent(s([(2.07, 0.170), (2.46, 0.170), (2.46, 0.350), (2.07, 0.350)]), off=0.014)
    for a, b in ((-0.74, -0.36), (0.38, 2.08), (3.28, 3.62)):
        k.vent(s([(a, 0.512), (b, 0.512), (b, 0.524), (a, 0.524)]), "Trim", off=0.005)
    # nose: dark lamp band, black bumper under it, trapezoid mouth over a deep splitter
    k.patch([(0, 0.400), (0.93, 0.400), (0.95, 0.605), (0, 0.605)], "front", "Trim", cone=-0.1)
    for x0, x1 in ((0.50, 0.68), (0.70, 0.88)):
        k.lamp(None, [(x0, 0.528), (x1, 0.528), (x1, 0.546), (x0, 0.546)], [(x0, 0.560), (x1, 0.560), (x1, 0.578), (x0, 0.578)])
    k.scoop([(0, 0.160), (0.62, 0.160), (0.74, 0.330), (0, 0.330)], "front", 0.07)
    k.splitter(0.10, "Trim", thick=0.03)
    k.block([(0.93, F - 0.66, 0.11), (1.00, F - 0.62, 0.11), (1.00, F - 0.40, 0.11), (0.93, F - 0.40, 0.11)], [(0.93, F - 0.56, 0.36), (0.975, F - 0.54, 0.36), (0.985, F - 0.42, 0.45), (0.93, F - 0.42, 0.45)], "Trim")
    # tail: the same band with pixel lamps, black lower body with a finned diffuser
    k.patch([(0, 0.650), (0.87, 0.650), (0.89, 0.800), (0, 0.815)], "rear", "Trim")
    for x0, x1 in ((0.41, 0.59), (0.61, 0.79)):
        k.tail(None, [(x0, 0.725), (x1, 0.725), (x1, 0.750), (x0, 0.750)], [(x0, 0.762), (x0 + 0.03, 0.762), (x0 + 0.03, 0.795), (x0, 0.795)], [(x1 - 0.03, 0.762), (x1, 0.762), (x1, 0.795), (x1 - 0.03, 0.795)])
    k.patch([(0, 0.130), (0.90, 0.130), (0.93, 0.330), (0.84, 0.520), (0, 0.530)], "rear", "Trim")
    k.grille([(0, 0.140), (0.60, 0.140), (0.66, 0.400), (0, 0.400)], view="rear", upright=(0.20, 0.42), bar_mat="Trim")
    k.tail(None, [(0.790, 0.330), (0.825, 0.330), (0.825, 0.510), (0.790, 0.510)], [(0, 0.430), (0.075, 0.500), (0, 0.500)])
    # wing: wide blade on two swan posts, short end plates
    y = k.y1 + 0.06
    k.wing(y, 1.085, 0.88, 0.30, "Trim", posts=(0.60,), post_y=k.y1 - 0.20, plate=0.13, plate_mat="Trim", tilt=0.16)
    k.side(2, mirror="Trim", mirror_z=0.06)


SPEC = shape(
    L=L, W=1.995, WB=2.905, FO=FO, R=0.352, rim=0.292, T=0.290, sill=0.115, nose=0.650, cowl=(0.64, 0.912), header=(1.38, 1.235), peak=1.275, rhead=(-0.53, 1.215), gend=(0.40, 0.935), tail=0.840,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", flare=0.020, sweep=(0.16, 0.10), front_pow=3.0, rear_pow=3.6, shoulder=0.012, belt_in=0.050, roof_crown=0.035, bow_front=0.14, bow_rear=0.05, crease=30.0, pillar=0.045,
    profile=[(-0.80, 0.640), (-0.62, 0.735), (-0.436, 0.800), (0.0, 0.862), (0.64, 0.912), (1.0, 1.092), (1.38, 1.237), (1.74, 1.275), (2.137, 1.262), (2.375, 1.213), (2.70, 1.120), (3.05, 1.008), (3.305, 0.938), (3.64, 0.840)],
    plan=[(-0.80, 0.925), (-0.40, 0.968), (0.0, 0.977), (0.50, 0.958), (1.40, 0.940), (2.10, 0.950), (2.905, 0.977), (3.30, 0.965), (3.64, 0.930)],
    belts=[(-0.80, 0.610), (-0.40, 0.765), (0.0, 0.830), (0.64, 0.852), (1.40, 0.872), (2.14, 0.895), (2.905, 0.905), (3.30, 0.885), (3.64, 0.815)],
    crowns=[(-0.80, 0.008), (0.0, 0.020), (0.8, 0.004), (2.2, 0.004), (2.905, 0.012), (3.64, 0.006)],
    rails=[(-0.80, 0.56), (0.2, 0.64), (0.64, 0.720), (1.38, 0.590), (2.00, 0.575), (2.375, 0.565), (3.305, 0.560), (3.64, 0.55)],
    cabins=[(-0.80, 0.85), (0.64, 0.860), (1.40, 0.835), (2.14, 0.825), (2.905, 0.800), (3.305, 0.760), (3.64, 0.74)],
    feet=[(-0.80, 0.62), (0.64, 0.868), (1.40, 0.885), (2.14, 0.905), (2.905, 0.920), (3.305, 0.915), (3.64, 0.83)],
    glass_side=[(1.00, 2.12, 0.42, 0.0), (2.36, 3.14, 0.02, -0.34, 0.0, 0.01)], rail_in=0.030, dark_pillar=False,
    front_lean=[(0.115, 0.0), (0.36, 0.0), (0.50, 0.01), (0.645, 0.05)], rear_lean=[(0.12, 0.10), (0.36, 0.0), (0.60, 0.0), (0.84, 0.05)],
    wheel_style="disc", paint_hex="A9ADB2", paint_metallic=0.58, paint_roughness=0.30, rim_hex="E6E7E8", rim_metallic=0.10,
)

if __name__ == "__main__":
    run_skin_car("233", "Mirae", "Tier_B", SPEC, dress, __file__)
