"""44 Oni: big square-shouldered all-wheel-drive coupe, flat flanks, kinked roof pillar (proportions: R35-era coupe)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape
from extra_A import bar, fix_side_window_spike, lamp, pipes, ring_lamp, shrink, uprights, side_floor, slim

L, FO = 4.655, 0.910
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # nose: one tall mouth with a bar across it, dark lower edge
    k.patch([(0, 0.160), (0.92, 0.170), (0.92, 0.262), (0, 0.240)], "front", "Trim", cone=-0.1)
    k.scoop([(0, 0.240), (0.485, 0.240), (0.495, 0.530), (0.380, 0.685), (0, 0.692)], "front", 0.06)
    bar(k, [(0, k.y0 + 0.005, 0.540), (0.47, k.y0 + 0.055, 0.540), (0.47, k.y0 + 0.10, 0.540), (0, k.y0 + 0.06, 0.540)], [(0, k.y0 + 0.010, 0.578), (0.46, k.y0 + 0.060, 0.578), (0.46, k.y0 + 0.10, 0.578), (0, k.y0 + 0.06, 0.578)], k.paint, (True, True), hide=(2, 3))
    # tall stepped lamps: silver bowl, two projectors at the foot, a light strip up the outer edge
    eye = [(0.553, 0.690), (0.600, 0.613), (0.813, 0.636), (0.838, 0.868), (0.735, 0.856)]
    lamp(k, eye, (k.accent, shrink(eye, 0.012)), ("Trim", [(0.600, 0.632), (0.795, 0.652), (0.805, 0.735), (0.640, 0.722), (0.585, 0.690)]),
         ("Head_Lamp", [(0.770, 0.755), (0.806, 0.757), (0.818, 0.845), (0.778, 0.843)]))
    for x, z, r in ((0.645, 0.676, 0.033), (0.745, 0.692, 0.038)):
        ring_lamp(k, x, z, [(r, "Head_Lamp")], "front", 6, cone=0.1, off=0.012)
    k.patch(t([(0.33, -0.25), (0.40, -0.25), (0.47, 0.03), (0.30, 0.03)]), "top", "Grille_Dark")
    # sides: the blade vent behind the front wheel, dark sill
    k.vent(s([(0.49, 0.790), (0.53, 0.770), (0.76, 0.400), (0.79, 0.400), (0.62, 0.740), (0.74, 0.745), (0.74, 0.785)])[:4] + s([(0.60, 0.790)]))
    k.vent(s([(0.58, 0.745), (0.74, 0.745), (0.74, 0.788), (0.56, 0.788)]), "Trim")
    k.vent(s([(0.42, 0.150), (2.36, 0.150), (2.36, 0.265), (0.42, 0.265)]), "Trim")
    # tail: two round lamps each side, dark lower bumper
    for x, z, r in ((0.490, 0.872, 0.083), (0.697, 0.900, 0.100)):
        ring_lamp(k, x, z, [(r, "Trim"), (r * 0.90, "Tail_Lamp"), (r * 0.56, "Trim"), (r * 0.44, "Tail_Lamp" if x > 0.6 else k.accent)], n=9)
    k.patch([(0, 0.535), (0.315, 0.540), (0.340, 0.735), (0, 0.735)], "rear", "Trim")
    k.patch([(0, 0.200), (0.90, 0.200), (0.925, 0.400), (0.830, 0.455), (0, 0.455)], "rear", "Trim", cone=-0.1)
    pipes(k, [0.590, 0.712], 0.365, 0.056)
    # wing: a flat blade whose ends curve down, on wedge supports
    y0, y1 = F + 3.31, F + 3.60
    bl = lambda x, z: [(x, y0, z - 0.014), (x, y1, z + 0.030), (x, y1, z + 0.054), (x, y0, z + 0.014)]
    bar(k, bl(0.0, 1.122), bl(0.54, 1.118), k.paint, (False, False))
    bar(k, bl(0.54, 1.118), bl(0.725, 1.062), k.paint)
    uprights(k, 0.60, (3.30, 3.50), (3.38, 3.56), 1.100, k.paint)
    k.splitter(0.035)
    slim(k)
    k.side(2)
    fix_side_window_spike(k)
    side_floor(k)


SPEC = shape(
    L=L, W=1.895, WB=2.780, FO=FO, R=0.362, rim=0.278, T=0.265, sill=0.155, nose=0.700, cowl=(0.50, 1.008), header=(1.20, 1.345), peak=1.400, rhead=(-0.46, 1.346), gend=(0.32, 1.092), tail=1.030,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", flare=0.014, sweep=(0.31, 0.22), front_pow=3.6, rear_pow=3.2, shoulder=0.010, belt_in=0.050, roof_crown=0.045, bow_front=0.19, bow_rear=0.05, crease=30.0, tuck=0.03,
    profile=[(-0.91, 0.700), (-0.68, 0.794), (-0.48, 0.868), (-0.18, 0.938), (0.12, 0.982), (0.50, 1.008), (0.72, 1.106), (1.02, 1.256), (1.22, 1.350), (1.42, 1.394), (1.62, 1.402), (2.02, 1.383), (2.32, 1.344), (2.72, 1.233), (3.10, 1.094), (3.40, 1.050), (3.745, 1.030)],
    plan=[(-0.91, 0.865), (-0.50, 0.905), (0.0, 0.926), (0.60, 0.910), (1.20, 0.902), (2.00, 0.920), (2.78, 0.934), (3.20, 0.925), (3.745, 0.875)],
    belts=[(-0.91, 0.670), (-0.60, 0.765), (0.0, 0.870), (0.50, 0.905), (1.50, 0.935), (2.20, 0.960), (2.78, 0.985), (3.30, 0.995), (3.745, 0.975)],
    crowns=[(-0.91, 0.010), (0.0, 0.030), (0.5, 0.020), (1.5, 0.0), (2.78, 0.012), (3.745, 0.014)],
    rails=[(-0.91, 0.55), (0.0, 0.62), (0.50, 0.745), (1.20, 0.640), (1.60, 0.610), (2.32, 0.595), (3.10, 0.615), (3.745, 0.60)],
    cabins=[(-0.91, 0.84), (0.50, 0.830), (1.00, 0.800), (2.00, 0.795), (2.60, 0.775), (3.10, 0.765), (3.745, 0.74)],
    feet=[(-0.91, 0.65), (0.50, 0.945), (1.00, 0.965), (2.00, 1.000), (2.60, 1.025), (3.10, 1.045), (3.745, 0.99)],
    glass_side=[(0.84, 1.95, 0.44, 0.05), (2.00, 2.50, 0.05, -0.16, 0.0, 0.015)], dark_pillar=False, rail_in=0.040, rear_pillar=0.035,
    front_lean=[(0.16, 0.0), (0.30, 0.02), (0.55, 0.0), (0.700, 0.070)], rear_lean=[(0.17, 0.12), (0.36, 0.0), (0.60, 0.0), (1.030, 0.085)],
    wheel_style="multi_spoke", paint_hex="422C62", paint_metallic=0.56, paint_roughness=0.26, accent_hex="C9CDD2", accent_metallic=0.5, rim_hex="7A5E3B", rim_metallic=0.68, rim_roughness=0.30,
)

if __name__ == "__main__":
    run_skin_car("44", "Oni", "Tier_A", SPEC, dress, __file__)
