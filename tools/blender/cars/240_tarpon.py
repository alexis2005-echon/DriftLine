"""240 Tarpon: mid-engine V8 sports car: boomerang side duct, twin lamps a side, glass engine hatch (proportions: 2020 mid-engine American sports car)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape

L, FO = 4.634, 1.039
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # sides: the big duct behind the door, a dark blade that runs forward from it
    k.scoop(s([(1.80, 0.700), (1.87, 0.775), (2.15, 0.560), (1.97, 0.440), (1.86, 0.510)]), "side", (0.03, 0.12))
    k.vent(s([(1.37, 0.812), (1.87, 0.765), (1.84, 0.735), (1.60, 0.772)]), "Trim")
    k.vent(s([(1.74, 0.945), (1.90, 0.985), (2.00, 1.070), (1.76, 1.150)]), "Trim", off=0.006)
    k.scoop([(0.50, 0.280), (0.80, 0.270), (0.84, 0.490), (0.56, 0.490)], "front", 0.06)
    # nose: blade lamps over mesh ducts, inner ducts, dark chin
    k.eye([(0.50, 0.630), (0.78, 0.632), (0.905, 0.690), (0.915, 0.750), (0.80, 0.745), (0.62, 0.690)], (), 0.011)
    k.vent([(0, 0.255), (0.47, 0.265), (0.49, 0.370), (0.39, 0.450), (0, 0.395)], view="front")
    k.grille([(0, 0.155), (0.80, 0.160), (0.78, 0.215), (0, 0.205)])
    # engine hatch: a dark louvred frame that ends in a point, glass in its middle
    k.patch(t([(0, 1.94), (0.47, 1.98), (0.42, 2.72), (0, 3.02)]), "top", "Trim", cone=0.05)
    k.patch(t([(0, 2.20), (0.33, 2.20), (0.27, 2.68), (0.18, 2.84), (0, 2.84)]), "top", "Car_Glass", off=0.014, cone=0.05, cover=False)
    # tail: two stepped lamps a side, corner meshes, plate recess, four square tips
    for a, b in ((0.61, 0.85), (0.38, 0.57)):
        k.eye([(a, 0.775), (b - 0.02, 0.765), (b, 0.870), (a + 0.03, 0.885)], (), 0.012, rear=True)
    k.vent([(0.64, 0.575), (0.83, 0.585), (0.86, 0.725), (0.68, 0.715)], view="rear")
    k.patch([(0, 0.630), (0.28, 0.630), (0.34, 0.720), (0.31, 0.810), (0, 0.810)], "rear", "Trim")
    k.patch([(0, 0.170), (0.66, 0.170), (0.86, 0.285), (0.86, 0.420), (0.60, 0.470), (0, 0.440)], "rear", "Trim")
    k.grille([(0, 0.180), (0.54, 0.180), (0.60, 0.270), (0, 0.290)], view="rear")
    k.tips([0.680, 0.785], 0.350, 0.046, sides=4)
    # the deck spoiler stands on two feet, its ends turned down into the fenders
    y = k.y1 - 0.20
    k.wing(y, 1.008, 0.74, 0.19, "Trim", posts=(0.50,), post_y=y - 0.02, tilt=0.05, thick=0.024)
    k.block([(0.73, y - 0.10, 0.925), (0.85, y - 0.12, 0.905), (0.85, y + 0.07, 0.900), (0.73, y + 0.09, 0.925)], [(0.72, y - 0.09, 0.994), (0.76, y - 0.09, 0.990), (0.76, y + 0.09, 1.008), (0.72, y + 0.09, 1.014)], "Trim")
    k.splitter(0.02)
    k.skirt(0.010, "Trim", height=0.045)
    k.side(2, mirror_z=0.09)


SPEC = shape(
    L=L, W=1.928, WB=2.722, FO=FO, R=0.347, rim=0.262, T=0.285, sill=0.150, nose=0.520, cowl=(0.12, 0.850), header=(1.00, 1.215), peak=1.250, rhead=(-0.74, 1.200), gend=(0.30, 1.005), tail=0.955,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.004, sweep=(0.50, 0.19), front_pow=2.0, rear_pow=3.4, shoulder=0.020, belt_in=0.080, roof_crown=0.045, bow_front=0.22, bow_rear=0.0, crease=32.0, rear_glass=False, pillar=0.045,
    profile=[(-1.039, 0.515), (-0.91, 0.590), (-0.71, 0.675), (-0.51, 0.738), (-0.31, 0.785), (0.12, 0.850), (0.39, 0.980), (0.69, 1.117), (1.00, 1.220), (1.34, 1.250), (1.69, 1.235), (1.99, 1.196), (2.39, 1.125), (2.79, 1.043), (3.02, 1.000), (3.30, 0.970), (3.595, 0.955)],
    plan=[(-1.039, 0.880), (-0.60, 0.930), (-0.25, 0.962), (0.30, 0.960), (1.00, 0.922), (1.55, 0.922), (1.95, 0.962), (2.70, 0.962), (3.20, 0.945), (3.595, 0.880)],
    belts=[(-1.039, 0.490), (-0.71, 0.650), (-0.35, 0.790), (0.0, 0.852), (0.40, 0.815), (1.20, 0.865), (1.90, 0.900), (2.72, 0.930), (3.20, 0.925), (3.595, 0.900)],
    crowns=[(-1.039, 0.006), (0.0, 0.012), (0.6, 0.004), (2.0, 0.008), (2.72, 0.030), (3.595, 0.016)],
    rails=[(-1.039, 0.52), (-0.2, 0.62), (0.12, 0.690), (1.00, 0.570), (1.60, 0.560), (1.98, 0.530), (3.02, 0.440), (3.595, 0.42)],
    cabins=[(-1.039, 0.78), (0.12, 0.810), (0.80, 0.770), (1.60, 0.745), (1.98, 0.700), (3.02, 0.560), (3.595, 0.54)],
    feet=[(-1.039, 0.50), (0.12, 0.835), (0.60, 0.845), (1.74, 0.930), (2.20, 0.985), (3.02, 0.970), (3.595, 0.93)],
    glass_side=[(0.48, 1.70, 0.44, -0.02, 0.0, 0.015)], rail_in=0.038,
    front_lean=[(0.15, 0.02), (0.22, 0.0), (0.42, 0.05), (0.515, 0.03)], rear_lean=[(0.16, 0.20), (0.40, 0.03), (0.70, 0.02), (0.955, 0.06)],
    wheel_style="5_spoke", paint_hex="C4281E", paint_metallic=0.30, paint_roughness=0.25, rim_hex="5A5D62",
)

if __name__ == "__main__":
    run_skin_car("240", "Tarpon", "Tier_A", SPEC, dress, __file__)
