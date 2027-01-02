"""47 Ironclad: wide American endurance racer, cabin set far back, plank wing and splitter (proportions: C6-era GT1 car)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape
from extra_A import bar, blade, fix_side_window_spike, floor_strips, lamp, ring_lamp, side_floor, slim, uprights

L, FO = 4.420, 0.930
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # sides: the hollow behind the front wheel, a small one on the haunch
    k.scoop(s([(0.385, 0.270), (0.600, 0.290), (0.640, 0.600), (0.385, 0.545)]), "side", (0.09, 0.01))
    k.vent(s([(3.02, 0.750), (3.22, 0.755), (3.24, 0.795), (3.10, 0.790)]))
    # nose: a wide mouth behind upright bars, a duct in each corner
    k.scoop([(0, 0.190), (0.50, 0.195), (0.50, 0.325), (0, 0.325)], "front", 0.05)
    for x in (0.32, 0.42):
        q = lambda z: [(x - 0.018, k.y0 + 0.05, z), (x + 0.018, k.y0 + 0.055, z), (x + 0.018, k.y0 + 0.10, z), (x - 0.018, k.y0 + 0.10, z)]
        bar(k, q(0.190), q(0.326), k.paint, (False, False))
    k.patch([(0.64, 0.240), (0.83, 0.260), (0.82, 0.370), (0.66, 0.355)], "front", "Grille_Dark")
    # lamps under clear covers along the fender
    lamp(k, [(0.415, 0.545), (0.470, 0.512), (0.610, 0.512), (0.800, 0.590), (0.872, 0.695), (0.720, 0.690), (0.540, 0.625)], cone=0.05)
    for x, z, rx in ((0.560, 0.562, 0.040), (0.705, 0.622, 0.056)):
        ring_lamp(k, x, z, [(rx, "Rim"), (rx * 0.74, "Head_Lamp")], "front", 8, cone=0.05, off=0.007)
    # hood slot, louvres over the front wheels
    k.patch(t([(0, -0.33), (0.20, -0.33), (0.21, -0.27), (0, -0.27)]), "top", "Grille_Dark")
    for y in (-0.02, 0.18, 0.38):
        k.patch(t([(0.62, y - 0.03), (0.80, y - 0.11), (0.80, y - 0.06), (0.62, y + 0.02)]), "top", "Grille_Dark")
    # tail: four round lamps, a deep diffuser
    for x in (0.505, 0.738):
        ring_lamp(k, x, 0.772, [(0.094, "Trim"), (0.078, "Tail_Lamp"), (0.032, "Trim")], n=9, cone=0.35)
    k.patch([(0, 0.480), (0.165, 0.480), (0.165, 0.620), (0, 0.620)], "rear", "Grille_Dark")
    k.patch([(0, 0.140), (0.88, 0.180), (0.790, 0.290), (0.640, 0.340), (0, 0.345)], "rear", "Trim", cone=-0.1)
    for x in (0.215, 0.435):        # strakes: out of the floor, level with the bumper's lower edge at the rear
        bar(k, [(x - 0.012, F + 2.88, 0.135), (x + 0.012, F + 2.88, 0.135), (x + 0.012, F + 3.30, 0.110), (x - 0.012, F + 3.30, 0.110)],
            [(x - 0.012, F + 2.88, 0.165), (x + 0.012, F + 2.88, 0.165), (x + 0.012, F + 3.345, 0.215), (x - 0.012, F + 3.345, 0.215)], "Trim", (True, False))
    blade(k, F + 3.36, 1.165, 0.90, 0.34, "Trim", plate=0.17, tilt=0.10)
    uprights(k, 0.40, (3.24, 3.42), (3.28, 3.44), 1.165, "Trim", thick=0.024)
    k.splitter(0.045, half=0.90, z=0.132, thick=0.030)
    k.skirt(0.030, height=0.05)
    slim(k)
    k.side(2, mirror="Trim")
    fix_side_window_spike(k)
    floor_strips(k)
    side_floor(k)


SPEC = shape(
    L=L, W=1.980, WB=2.686, FO=FO, R=0.348, rim=0.272, T=0.300, sill=0.130, nose=0.460, cowl=(0.52, 0.785), header=(1.30, 1.125), peak=1.194, rhead=(-0.46, 1.166), gend=(0.45, 0.962), tail=0.935,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", flare=0.016, sweep=(0.44, 0.12), front_pow=2.6, rear_pow=3.6, shoulder=0.035, belt_in=0.100, roof_crown=0.050, bow_front=0.22, bow_rear=0.05, crease=30.0, tuck=0.03,
    profile=[(-0.93, 0.480), (-0.87, 0.575), (-0.77, 0.630), (-0.56, 0.700), (-0.27, 0.742), (0.05, 0.778), (0.52, 0.785), (0.73, 0.883), (0.93, 0.972), (1.14, 1.060), (1.30, 1.125), (1.55, 1.178), (1.83, 1.194), (2.226, 1.166), (2.54, 1.117), (2.83, 1.044), (3.136, 0.962), (3.49, 0.935)],
    plan=[(-0.93, 0.870), (-0.40, 0.915), (0.05, 0.920), (0.45, 0.890), (0.85, 0.868), (1.60, 0.888), (2.20, 0.925), (2.60, 0.955), (3.00, 0.940), (3.49, 0.890)],
    belts=[(-0.93, 0.430), (-0.60, 0.590), (-0.20, 0.705), (0.15, 0.750), (0.60, 0.745), (1.20, 0.765), (1.80, 0.810), (2.40, 0.855), (2.80, 0.878), (3.49, 0.872)],
    crowns=[(-0.93, 0.010), (0.0, 0.035), (0.5, 0.020), (1.3, 0.005), (2.60, 0.030), (3.49, 0.030)],
    rails=[(-0.93, 0.48), (-0.1, 0.54), (0.52, 0.735), (1.30, 0.630), (1.70, 0.590), (2.226, 0.560), (2.60, 0.480), (3.136, 0.300), (3.49, 0.29)],
    cabins=[(-0.93, 0.78), (0.52, 0.775), (1.00, 0.755), (1.60, 0.735), (2.10, 0.705), (2.60, 0.600), (3.136, 0.420), (3.49, 0.40)],
    feet=[(-0.93, 0.44), (0.52, 0.765), (1.00, 0.800), (1.60, 0.850), (2.10, 0.890), (2.60, 0.915), (3.136, 0.935), (3.49, 0.90)],
    glass_side=[(0.86, 2.02, 0.52, -0.01), (2.20, 2.92, 0.0, -0.28, 0.0, 0.01)], dark_pillar=False, rail_in=0.035, rear_pillar=0.025,
    front_lean=[(0.14, 0.0), (0.24, 0.0), (0.34, 0.0), (0.460, 0.030)], rear_lean=[(0.16, 0.16), (0.34, 0.14), (0.52, 0.02), (0.72, 0.0), (0.935, 0.025)],
    wheel_style="multi_spoke", paint_hex="D41E20", paint_metallic=0.28, paint_roughness=0.26, rim_hex="E6E8EA", rim_metallic=0.35, rim_roughness=0.30,
)

if __name__ == "__main__":
    run_skin_car("47", "Ironclad", "Tier_A", SPEC, dress, __file__)
