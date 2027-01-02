"""06 Pfennig: plain three-door hatch with a thick rear pillar (proportions: Mk4-era hatch)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_F import close_floor, fix_side_window_spike
from skin_builder import oval, run_skin_car, shape


def dress(k):
    close_floor(k)
    fix_side_window_spike(k)
    # nose: lamps rounded at the fender, three-bar grille between them, rub strips and a wide low mouth
    k.eye([(0.395, 0.590), (0.62, 0.582), (0.745, 0.630), (0.750, 0.720), (0.66, 0.757), (0.42, 0.712)], (0.555,))
    k.grille([(0, 0.605), (0.375, 0.605), (0.370, 0.695), (0, 0.705)], "Trim", bars=(0.628, 0.655, 0.682), bar_mat=k.paint)
    k.patch([(0.30, 0.475), (0.81, 0.475), (0.81, 0.540), (0.30, 0.540)], "front", "Trim", off=0.004, cone=-0.1, cover=False)
    k.patch([(0.30, 0.483), (0.81, 0.483), (0.81, 0.532), (0.30, 0.532)], "front", k.paint, off=0.009, cone=-0.1, cover=False)
    k.grille([(0, 0.300), (0.62, 0.305), (0.655, 0.345), (0.63, 0.395), (0, 0.395)], bars=(0.343,), upright=(0.34,), bar_mat="Trim")
    # tail: lamps stand on the corner pillar, plate in the bumper
    k.tail([(0.53, 0.645), (0.772, 0.645), (0.765, 0.780), (0.730, 0.905), (0.540, 0.905)], [(0.540, 0.665), (0.757, 0.665), (0.750, 0.750), (0.545, 0.750)], [(0.545, 0.825), (0.730, 0.825), (0.705, 0.888), (0.548, 0.888)])
    k.plate(0.420, 0.29, 0.140)
    k.patch([(0.36, 0.520), (0.80, 0.520), (0.80, 0.580), (0.36, 0.580)], "rear", "Trim", off=0.004, cone=-0.1, cover=False)
    k.patch([(0.36, 0.528), (0.80, 0.528), (0.80, 0.572), (0.36, 0.572)], "rear", k.paint, off=0.009, cone=-0.1, cover=False)
    k.valance(0.290, 0.58)
    k.tips([0.46], 0.265, 0.030)
    k.side(2, strip=(0.515, 0.040, "Trim"))


SPEC = shape(
    L=4.149, W=1.735, WB=2.511, FO=0.870, R=0.318, rim=0.225, T=0.205, sill=0.185, nose=0.690, cowl=(0.27, 0.970), header=(0.94, 1.360), peak=1.446, rhead=(0.31, 1.385), gend=(0.58, 1.015), tail=0.930,
    belt=(0.840, 0.890, 0.925, 0.945, 0.920), kind="hatch", sweep=(0.24, 0.05), front_pow=2.6, rear_pow=3.0, flare=0.018, belt_in=0.070, roof_crown=0.045, bow_front=0.16, bow_rear=0.04,
    profile=[(-0.87, 0.680), (-0.75, 0.755), (-0.52, 0.843), (-0.17, 0.918), (0.10, 0.955), (0.27, 0.970), (0.60, 1.188), (0.94, 1.360), (1.23, 1.428), (1.68, 1.446), (2.40, 1.430), (2.821, 1.385), (2.96, 1.230), (3.091, 1.015), (3.18, 0.965), (3.279, 0.940)],
    plan=[(-0.87, 0.775), (-0.45, 0.832), (0.0, 0.850), (1.30, 0.842), (2.511, 0.850), (3.00, 0.828), (3.279, 0.790)],
    belts=[(-0.87, 0.630), (-0.55, 0.775), (0.0, 0.860), (0.50, 0.850), (1.60, 0.878), (2.511, 0.915), (3.00, 0.910), (3.279, 0.870)],
    crowns=[(-0.87, 0.008), (0.0, 0.022), (0.60, 0.004), (1.60, 0.0), (2.511, 0.006), (3.279, 0.004)],
    rails=[(-0.87, 0.50), (-0.20, 0.57), (0.27, 0.680), (0.94, 0.575), (1.68, 0.560), (2.821, 0.545), (3.091, 0.615), (3.279, 0.61)],
    glass_side=[(0.52, 1.62, 0.55, 0.06), (1.74, 2.57, 0.03, -0.14, 0.02, 0.0)], rear_pillar=0.045, rail_in=0.040,
    front_lean=[(0.185, 0.07), (0.36, 0.01), (0.53, 0.0), (0.68, 0.07)], rear_lean=[(0.24, 0.10), (0.42, 0.01), (0.60, 0.0), (0.68, 0.06), (0.94, 0.085)],
    wheel_style="5_spoke", paint_hex="A7B0B8", paint_metallic=0.46, paint_roughness=0.32, rim_hex="D2D5D8",
)

if __name__ == "__main__":
    run_skin_car("06", "Pfennig", "Tier_F", SPEC, dress, __file__)
