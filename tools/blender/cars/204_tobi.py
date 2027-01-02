"""204 Tobi: square-shouldered two-door saloon with four round lamps, a favourite budget drifter (proportions: 1970 two-door saloon)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import oval, run_skin_car, shape
from extra_F import bumper, fix_side_window_spike, rounds

L, FO = 3.985, 0.625
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s = lambda pts: [(F + y, z) for y, z in pts]
    # nose: full-width dark grille with two round lamps at each end, chrome bumper with overriders
    k.grille([(0, 0.590), (0.655, 0.590), (0.670, 0.680), (0.655, 0.765), (0, 0.765)], "Rim", bars=(0.645, 0.700), bar_mat="Rim")
    rounds(k, "front", [(0.590, 0.678), (0.420, 0.678)], 0.060, "Head_Lamp", "Trim", 8)
    bumper(k, 0.430, 0.505, out=0.065)
    k.box((0.455, k.y0 - 0.060, 0.465), (0.05, 0.04, 0.12), "Rim")
    k.patch([(0, 0.335), (0.60, 0.335), (0.60, 0.400), (0, 0.400)], "front", "Trim", off=0.005)
    # tail: low lamps in chrome, plate between, chrome bumper
    k.patch([(0.385, 0.655), (0.655, 0.655), (0.655, 0.760), (0.385, 0.760)], "rear", "Rim", off=0.007)
    k.tail(None, [(0.400, 0.670), (0.490, 0.670), (0.490, 0.745), (0.400, 0.745)], [(0.505, 0.670), (0.640, 0.670), (0.640, 0.745), (0.505, 0.745)])
    k.plate(0.530, 0.19, 0.175)
    bumper(k, 0.420, 0.505, rear=True, out=0.055)
    k.box((0.49, k.y1 + 0.050, 0.460), (0.05, 0.04, 0.12), "Rim")
    k.valance(0.340, 0.50)
    k.tips([0.42], 0.285, 0.028)
    # louvres on the rear pillar, thin chrome line along the waist and the sill
    k.vent(s([(2.37, 0.930), (2.56, 0.930), (2.53, 0.995), (2.36, 0.995)]), "Trim")
    k.vent(s([(-0.50, 0.708), (3.30, 0.712), (3.30, 0.724), (-0.50, 0.720)]), "Rim", off=0.006)
    k.vent(s([(0.42, 0.285), (2.02, 0.285), (2.02, 0.302), (0.42, 0.302)]), "Rim", off=0.006)
    k.side(2, handle="Rim", mirror="Rim", mirror_z=0.07)


SPEC = shape(
    L=L, W=1.560, WB=2.420, FO=FO, R=0.305, rim=0.200, T=0.170, sill=0.245, nose=0.780, cowl=(0.43, 0.957), header=(0.91, 1.355), peak=1.402, rhead=(-0.05, 1.345), gend=(0.36, 0.960), tail=0.845,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", boxy=True, notch=True, flare=0.012, sweep=(0.07, 0.07), front_pow=3.2, rear_pow=3.2, shoulder=0.014, belt_in=0.065, roof_crown=0.045, bow_front=0.10, bow_rear=0.07, crease=34.0,
    profile=[(-0.625, 0.790), (-0.54, 0.838), (-0.34, 0.865), (0.0, 0.905), (0.43, 0.957), (0.67, 1.160), (0.91, 1.355), (1.05, 1.387), (1.40, 1.402), (1.82, 1.400), (2.20, 1.378), (2.37, 1.345), (2.58, 1.150), (2.78, 0.960), (3.05, 0.918), (3.36, 0.862)],
    plan=[(-0.625, 0.735), (-0.20, 0.755), (0.0, 0.762), (1.20, 0.770), (2.420, 0.768), (3.00, 0.755), (3.36, 0.735)],
    belts=[(-0.625, 0.755), (-0.30, 0.812), (0.0, 0.845), (0.55, 0.880), (1.60, 0.885), (2.420, 0.872), (2.90, 0.850), (3.36, 0.808)],
    crowns=[(-0.625, 0.006), (0.0, 0.010), (0.60, 0.004), (2.420, 0.006), (3.36, 0.008)],
    rails=[(-0.625, 0.56), (0.0, 0.60), (0.43, 0.660), (0.91, 0.575), (1.50, 0.575), (2.37, 0.565), (2.78, 0.640), (3.36, 0.62)],
    glass_side=[(0.66, 1.555, 0.32, 0.015), (1.625, 2.34, 0.02, -0.25)], rail_in=0.040, rear_pillar=0.045, dark_pillar=False,
    front_lean=[(0.245, 0.10), (0.34, 0.04), (0.50, 0.03), (0.66, 0.02), (0.785, 0.0)], rear_lean=[(0.28, 0.12), (0.40, 0.06), (0.60, 0.03), (0.78, 0.0), (0.862, 0.03)],
    wheel_style="5_spoke", paint_hex="C68E28", paint_metallic=0.22, paint_roughness=0.34, rim_hex="D0D3D6",
)

if __name__ == "__main__":
    run_skin_car("204", "Tobi", "Tier_F", SPEC, dress, __file__)
