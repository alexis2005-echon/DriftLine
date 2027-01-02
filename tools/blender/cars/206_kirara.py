"""206 Kirara: 90s pocket-rocket turbo hatch with hood scoop and roof spoiler (proportions: 1996 three-door turbo hatch)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_F import close_floor, fix_side_window_spike, roof_spoiler, rounds
from skin_builder import oval, run_skin_car, shape

L, FO = 3.740, 0.750
F = -L / 2 + FO      # front axle


def dress(k):
    close_floor(k)
    fix_side_window_spike(k)
    # nose: lamps that taper toward a slim grille, round fogs beside a deep mouth
    k.eye([(0.345, 0.560), (0.735, 0.562), (0.752, 0.640), (0.715, 0.700), (0.60, 0.712), (0.43, 0.682)], (0.635,))
    k.grille([(0, 0.592), (0.265, 0.592), (0.285, 0.645), (0, 0.650)], "Trim", bars=(0.615,), bar_mat="Trim")
    k.patch([(0, 0.508), (0.23, 0.508), (0.26, 0.545), (0, 0.545)], "front", "Grille_Dark")
    k.scoop([(0, 0.265), (0.42, 0.265), (0.48, 0.440), (0, 0.440)], "front", 0.055)
    k.patch([(0.27, 0.262), (0.305, 0.262), (0.305, 0.444), (0.27, 0.444)], "front", k.paint, off=0.010, cover=False)
    rounds(k, "front", [(0.605, 0.350)], 0.050, "Head_Lamp", "Trim", 8)
    # hood scoop: a low wedge that opens forward
    y0, y1 = F - 0.30, F + 0.02
    a, b = k.at("top", 0.0, y0)[0].z, k.at("top", 0.0, y1)[0].z
    k.block([(-0.17, y0, a - 0.01), (0.17, y0, a - 0.01), (0.17, y0, a + 0.040), (-0.17, y0, a + 0.040)], [(-0.21, y1, b - 0.02), (0.21, y1, b - 0.02), (0.21, y1, b + 0.006), (-0.21, y1, b + 0.006)], k.paint, mirror=False)
    k.solid.append([[(-0.145, y0 - 0.003, a + 0.006), (0.145, y0 - 0.003, a + 0.006), (0.145, y0 - 0.003, a + 0.032), (-0.145, y0 - 0.003, a + 0.032)], "Grille_Dark", False])
    # tail: lamps stand in the corners and narrow upward, recessed plate, one fat pipe a side
    k.tail([(0.535, 0.590), (0.745, 0.590), (0.735, 0.720), (0.700, 0.835), (0.620, 0.840), (0.560, 0.760)], [(0.555, 0.606), (0.727, 0.606), (0.722, 0.690), (0.560, 0.690)], [(0.566, 0.706), (0.720, 0.706), (0.688, 0.820), (0.628, 0.824), (0.578, 0.756)])
    k.patch([(0, 0.570), (0.30, 0.570), (0.335, 0.680), (0.31, 0.820), (0, 0.825)], "rear", "Trim", off=0.005, cover=False)
    k.patch([(0, 0.580), (0.29, 0.580), (0.323, 0.680), (0.30, 0.810), (0, 0.815)], "rear", k.paint, off=0.008, cover=False)
    k.patch([(0, 0.600), (0.18, 0.600), (0.18, 0.775), (0, 0.775)], "rear", "Trim", off=0.011, cover=False)
    k.valance(0.255, 0.56)
    k.tips([0.36], 0.235, 0.036)
    roof_spoiler(k, F + 2.38, F + 2.67, 0.505, k.paint)
    k.side(2, mirror_z=0.07)


SPEC = shape(
    L=L, W=1.625, WB=2.300, FO=FO, R=0.285, rim=0.200, T=0.180, sill=0.180, nose=0.640, cowl=(0.27, 0.905), header=(0.95, 1.338), peak=1.402, rhead=(0.10, 1.345), gend=(0.52, 0.978), tail=0.835,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="hatch", flare=0.012, sweep=(0.24, 0.05), front_pow=2.7, rear_pow=3.2, shoulder=0.016, belt_in=0.055, roof_crown=0.045, bow_front=0.16, bow_rear=0.04,
    profile=[(-0.75, 0.625), (-0.68, 0.715), (-0.56, 0.782), (-0.35, 0.838), (-0.10, 0.878), (0.10, 0.893), (0.27, 0.905), (0.60, 1.135), (0.95, 1.338), (1.25, 1.388), (1.54, 1.402), (2.05, 1.392), (2.40, 1.345), (2.60, 1.212), (2.82, 0.978), (2.91, 0.888), (2.99, 0.835)],
    plan=[(-0.75, 0.690), (-0.45, 0.775), (0.0, 0.800), (1.15, 0.798), (2.300, 0.798), (2.72, 0.780), (2.99, 0.735)],
    belts=[(-0.75, 0.580), (-0.50, 0.715), (0.0, 0.790), (0.50, 0.808), (1.20, 0.858), (1.70, 0.872), (2.45, 0.876), (2.99, 0.800)],
    crowns=[(-0.75, 0.010), (0.0, 0.022), (0.55, 0.004), (1.60, 0.0), (2.300, 0.006), (2.99, 0.004)],
    rails=[(-0.75, 0.46), (0.0, 0.55), (0.27, 0.640), (0.95, 0.515), (1.60, 0.515), (2.40, 0.510), (2.82, 0.595), (2.99, 0.580)],
    glass_side=[(0.50, 1.57, 0.46, 0.08), (1.69, 2.42, 0.06, -0.18, 0.0, 0.0)], rear_pillar=0.045, rear_round=0.045, rail_in=0.040,
    front_lean=[(0.18, 0.05), (0.30, 0.01), (0.50, 0.0), (0.625, 0.045)], rear_lean=[(0.18, 0.05), (0.35, 0.0), (0.54, 0.0), (0.60, 0.04), (0.835, 0.055)],
    wheel_style="5_spoke", paint_hex="EAECEF", paint_metallic=0.22, paint_roughness=0.26, rim_hex="D2D5D8",
)

if __name__ == "__main__":
    run_skin_car("206", "Kirara", "Tier_F", SPEC, dress, __file__)
