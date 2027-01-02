"""205 Tsubute: short wedge hatch with a chopped tail, second window in the tail panel (proportions: 1990 kammback sports hatch)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_F import close_floor, fix_side_window_spike
from skin_builder import run_skin_car, shape

L, FO = 3.740, 0.750
F = -L / 2 + FO      # front axle


def dress(k):
    close_floor(k)
    fix_side_window_spike(k)
    s = lambda pts: [(F + y, z) for y, z in pts]
    # sides: rub strip at bumper height, dark sill
    k.vent(s([(0.34, 0.545), (1.96, 0.545), (1.96, 0.578), (0.34, 0.578)]), "Trim", off=0.007)
    k.vent(s([(0.35, 0.215), (1.95, 0.215), (1.95, 0.385), (0.35, 0.385)]), "Trim", off=0.005)
    # nose: flat wide lamps, strip across the bumper, ambers over a double mouth, dark chin
    k.eye([(0.37, 0.598), (0.79, 0.590), (0.775, 0.690), (0.720, 0.712), (0.41, 0.700)], (0.64,))
    k.patch([(0, 0.548), (0.84, 0.548), (0.84, 0.580), (0, 0.580)], "front", "Trim", cone=-0.1, off=0.006)
    k.lamp([(0.475, 0.410), (0.690, 0.410), (0.690, 0.485), (0.475, 0.485)], [(0.490, 0.424), (0.675, 0.424), (0.675, 0.471), (0.490, 0.471)])
    k.patch([(0, 0.385), (0.40, 0.385), (0.40, 0.425), (0, 0.425)], "front", "Grille_Dark")
    k.scoop([(0, 0.270), (0.41, 0.270), (0.41, 0.360), (0, 0.360)], "front", 0.05)
    k.patch([(0, 0.222), (0.80, 0.222), (0.80, 0.258), (0, 0.258)], "front", "Trim", cone=-0.1, off=0.006)
    # tail: glass panel under the edge of the deck, lamp band right across, strip and plate in the bumper
    k.patch([(0, 0.850), (0.700, 0.850), (0.660, 0.960), (0.590, 1.045), (0, 1.055)], "rear", "Car_Glass", off=0.009)
    k.patch([(0, 0.685), (0.765, 0.680), (0.752, 0.830), (0, 0.830)], "rear", "Trim")
    k.tail(None, [(0.385, 0.702), (0.560, 0.701), (0.560, 0.814), (0.385, 0.814)], [(0.575, 0.701), (0.748, 0.698), (0.738, 0.814), (0.575, 0.814)], [(0, 0.716), (0.300, 0.716), (0.300, 0.800), (0, 0.800)])
    k.patch([(0, 0.560), (0.84, 0.560), (0.84, 0.594), (0, 0.594)], "rear", "Trim", cone=-0.1, off=0.006)
    k.plate(0.350, 0.19, 0.140)
    k.valance(0.300, 0.60)
    k.tips([0.46, 0.54], 0.262, 0.026)
    k.side(2, mirror_z=0.07)


SPEC = shape(
    L=L, W=1.675, WB=2.300, FO=FO, R=0.296, rim=0.205, T=0.185, sill=0.215, nose=0.620, cowl=(0.31, 0.922), header=(0.98, 1.278), peak=1.326, rhead=(-0.45, 1.287), gend=(0.40, 1.092), tail=1.070,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="hatch", flare=0.010, sweep=(0.17, 0.05), front_pow=3.0, rear_pow=3.6, shoulder=0.014, belt_in=0.050, roof_crown=0.045, bow_front=0.18, bow_rear=0.03, crease=34.0,
    profile=[(-0.75, 0.612), (-0.62, 0.690), (-0.47, 0.757), (-0.27, 0.828), (0.04, 0.880), (0.31, 0.922), (0.65, 1.120), (0.98, 1.278), (1.16, 1.315), (1.40, 1.326), (1.85, 1.290), (2.20, 1.222), (2.54, 1.143), (2.70, 1.092), (2.99, 1.070)],
    plan=[(-0.75, 0.775), (-0.45, 0.818), (0.0, 0.828), (1.20, 0.822), (2.300, 0.828), (2.72, 0.820), (2.99, 0.795)],
    belts=[(-0.75, 0.570), (-0.50, 0.700), (0.0, 0.800), (0.50, 0.846), (1.20, 0.860), (1.80, 0.874), (2.50, 0.900), (2.99, 0.880)],
    crowns=[(-0.75, 0.006), (0.0, 0.020), (0.55, 0.004), (2.300, 0.006), (2.99, 0.010)],
    rails=[(-0.75, 0.50), (0.0, 0.58), (0.31, 0.665), (0.98, 0.520), (1.40, 0.515), (1.85, 0.510), (2.70, 0.570), (2.99, 0.57)],
    glass_side=[(0.56, 1.69, 0.50, 0.08), (1.79, 2.60, 0.07, -0.05, 0.05, 0.02)], rear_pillar=0.045, rear_round=0.04, rail_in=0.038,
    front_lean=[(0.215, 0.03), (0.30, 0.0), (0.56, 0.0), (0.612, 0.03)], rear_lean=[(0.24, 0.06), (0.36, 0.01), (0.60, 0.0), (0.67, 0.08), (1.07, 0.11)],
    wheel_style="5_spoke", paint_hex="C4281C", paint_metallic=0.30, paint_roughness=0.28, rim_hex="D4D6D8",
)

if __name__ == "__main__":
    run_skin_car("205", "Tsubute", "Tier_F", SPEC, dress, __file__)
