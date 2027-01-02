"""01 Tsubame: small, honest four-door sedan (proportions: XP90-era compact)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_F import close_floor, fix_side_window_spike
from skin_builder import oval, run_skin_car, shape


def dress(k):
    close_floor(k)
    fix_side_window_spike(k)
    # nose: tall almond lamps that climb the fender, slim bright grille under the hood lip, one thin slot, wide lower mouth
    k.eye([(0.45, 0.640), (0.66, 0.615), (0.79, 0.680), (0.815, 0.825), (0.70, 0.825), (0.55, 0.750)], (0.635,))
    k.grille([(0, 0.650), (0.34, 0.672), (0.42, 0.742), (0, 0.722)], "Rim", bars=(0.684,))
    k.vent([(0, 0.575), (0.30, 0.592), (0.34, 0.628), (0, 0.612)], view="front")
    k.scoop([(0, 0.235), (0.44, 0.235), (0.38, 0.360), (0, 0.360)], "front", 0.05)
    k.patch([(0.55, 0.270), (0.74, 0.285), (0.73, 0.400), (0.60, 0.385)], "front", "Grille_Dark")
    k.lamp(None, oval(0.655, 0.335, 0.042, 0.040, 7))
    # tail: tall lamps round the corner, number-plate recess in the lid
    k.tail([(0.50, 0.735), (0.765, 0.725), (0.778, 0.800), (0.765, 0.970), (0.59, 0.965)], [(0.545, 0.757), (0.750, 0.742), (0.760, 0.835), (0.575, 0.842)])
    k.tail(None, [(0.595, 0.868), (0.758, 0.862), (0.748, 0.945), (0.612, 0.940)])
    k.plate(0.750, 0.27, 0.13)
    k.valance(0.285, 0.50)
    k.side(4)


SPEC = shape(
    L=4.300, W=1.700, WB=2.550, FO=0.830, R=0.302, rim=0.200, T=0.185, sill=0.190, nose=0.700, cowl=(0.24, 1.035), header=(0.98, 1.390), peak=1.458, rhead=(-0.25, 1.385), gend=(0.44, 1.100), tail=1.030,
    belt=(0.870, 0.920, 0.960, 1.000, 0.960), kind="sedan", sweep=(0.30, 0.20), front_pow=2.5, flare=0.018, belt_in=0.070, roof_crown=0.055, bow_front=0.17, bow_rear=0.11,
    profile=[(-0.83, 0.700), (-0.72, 0.800), (-0.59, 0.860), (-0.21, 0.968), (0.10, 1.015), (0.24, 1.035), (0.57, 1.222), (0.98, 1.390), (1.25, 1.440), (1.60, 1.458), (1.95, 1.450), (2.30, 1.385), (2.67, 1.255), (2.99, 1.100), (3.20, 1.072), (3.47, 1.030)],
    plan=[(-0.83, 0.745), (-0.45, 0.810), (0.0, 0.832), (1.30, 0.820), (2.55, 0.832), (3.05, 0.815), (3.47, 0.755)],
    belts=[(-0.83, 0.630), (-0.50, 0.785), (0.0, 0.868), (0.40, 0.910), (1.50, 0.978), (2.55, 1.025), (3.05, 1.010), (3.47, 0.960)],
    crowns=[(-0.83, 0.010), (0.0, 0.030), (0.50, 0.006), (1.60, 0.0), (2.55, 0.012), (3.47, 0.010)],
    rails=[(-0.83, 0.50), (-0.20, 0.57), (0.24, 0.650), (0.98, 0.500), (1.60, 0.500), (2.30, 0.485), (2.99, 0.530), (3.47, 0.53)],
    glass_side=[(0.44, 1.44, 0.52, 0.07), (1.50, 2.14, 0.07, 0.02), (2.18, 2.58, 0.02, -0.18, 0.03, 0.01)],
    front_lean=[(0.19, 0.04), (0.33, 0.0), (0.52, 0.0), (0.70, 0.06)], rear_lean=[(0.21, 0.10), (0.42, 0.0), (0.66, 0.0), (0.90, 0.05), (1.03, 0.10)],
    wheel_style="5_spoke", paint_hex="A82D26", paint_metallic=0.44, paint_roughness=0.32, rim_hex="D2D5D8",
)

if __name__ == "__main__":
    run_skin_car("01", "Tsubame", "Tier_F", SPEC, dress, __file__)
