"""54 Shura: the track-honed big coupe: carbon wing and roof, red-edged lip, two ring lamps a side (proportions: R35-era track edition)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import bar, fix_side_window_spike, flat_handles, floor_strips, rounds, run, strip, sunk
from skin_builder import oval, shape

L, FO = 4.690, 0.930
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    acc = k.accent
    fix_side_window_spike(k)
    # sides: the slit that runs down behind the front wheel, louvres on top of the fender
    k.scoop(s([(0.480, 0.800), (0.600, 0.800), (0.775, 0.420), (0.725, 0.410)]), "side", (0.05, 0.02), cone=0.02)
    for y in (0.10, 0.25):
        k.patch(t([(0.790, y), (0.880, y + 0.02), (0.880, y + 0.085), (0.790, y + 0.065)]), "top", "Trim", off=0.004, cover=False)
    # nose (photo): black mask from lamp to lamp with a slot above and a mesh mouth below, ducts at the corners
    sunk(k, [(0, 0.590), (0.350, 0.590), (0.415, 0.650), (0, 0.655)], "front", 0.05, 0.005)
    sunk(k, [(0, 0.235), (0.485, 0.235), (0.500, 0.420), (0, 0.440)], "front", 0.08, 0.005)
    k.scoop([(0.620, 0.235), (0.835, 0.250), (0.840, 0.450), (0.635, 0.425)], "front", 0.05)
    k.patch([(0, 0.180), (0.560, 0.180), (0.560, 0.480), (0.515, 0.595), (0.440, 0.692), (0, 0.700)], "front", "Carbon", off=0.005, cone=0.05)
    strip(k, [(0.515, 0.215), (0.530, 0.420)], "front", 0.022, acc, off=0.010)
    bar(k, 0.670, 0.820, 0.380, 0.402, "Head_Lamp", n=1)
    k.scoop(t([(0.300, 0.02), (0.325, -0.25), (0.385, -0.25), (0.460, 0.02)]), "top", 0.03)
    # lamps (sheet outline, photo inside): dark wedge up the fender, two projectors, a light line that jumps along the lower edge
    k.patch([(0.555, 0.692), (0.600, 0.620), (0.815, 0.642), (0.872, 0.760), (0.850, 0.875), (0.740, 0.858)], "front", "Trim", off=0.004, cone=0.05)
    for x, z, r in ((0.700, 0.738, 0.040), (0.785, 0.785, 0.036)):
        k.patch(oval(x, z, r, r, 6), "front", "Head_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.592, 0.680), (0.690, 0.672), (0.705, 0.655), (0.800, 0.670), (0.840, 0.750)], "front", 0.014, "Head_Lamp", off=0.009, cone=0.05)
    k.roof("Carbon")
    # tail (sheet): two red rings a side with dark cores, set straight into the paint
    for x, z, r, c in ((0.480, 0.875, 0.078, 0.042), (0.692, 0.893, 0.094, 0.050)):
        k.patch(oval(x, z, r + 0.008, r + 0.008, 10), "rear", "Trim", off=0.003, cone=0.30)
        k.patch(oval(x, z, r, r, 10), "rear", "Tail_Lamp", off=0.006, cone=0.30)
        k.patch(oval(x, z, c, c, 7), "rear", "Trim", off=0.009, cone=0.05, cover=False)
    k.patch([(0, 0.560), (0.300, 0.560), (0.325, 0.735), (0, 0.735)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.170), (0.800, 0.170), (0.800, 0.460), (0, 0.460)], "rear", "Carbon", off=0.004)
    rounds(k, "rear", [(0.585, 0.365), (0.720, 0.365)], 0.046, "Grille_Dark", ring=k.paint, n=6)
    k.wing(F + 3.53, 1.240, 0.83, 0.26, "Carbon", posts=(0.56,), post_y=F + 3.44, plate=0.14, plate_mat="Carbon", tilt=0.10)
    k.splitter(0.07, "Carbon", lip=acc)
    k.skirt(0.020, "Carbon", height=0.08, lip=acc)
    flat_handles(k)
    k.side(2, mirror="Carbon", mirror_z=0.120)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.895, WB=2.780, FO=FO, R=0.360, rim=0.276, T=0.275, sill=0.155, nose=0.715, cowl=(0.53, 1.016), header=(1.22, 1.338), peak=1.396, rhead=(-0.43, 1.336), gend=(0.32, 1.092), tail=1.035,
    belt=(0.9, 0.9, 0.9, 0.9, 0.9), kind="coupe", flare=0.006, sweep=(0.26, 0.25), front_pow=3.1, rear_pow=2.9, shoulder=0.014, belt_in=0.060, roof_crown=0.034, bow_front=0.26, bow_rear=0.05, crease=34.0,
    profile=[(-0.93, 0.715), (-0.79, 0.752), (-0.69, 0.795), (-0.58, 0.832), (-0.39, 0.890), (-0.19, 0.934), (0.11, 0.982), (0.53, 1.016), (0.72, 1.098), (0.92, 1.205), (1.22, 1.338), (1.42, 1.386), (1.62, 1.397), (1.92, 1.390), (2.35, 1.336), (2.62, 1.262), (2.92, 1.160), (3.10, 1.095), (3.30, 1.062), (3.76, 1.035)],
    plan=[(-0.93, 0.865), (-0.67, 0.900), (-0.40, 0.920), (0.0, 0.932), (0.40, 0.936), (0.80, 0.905), (1.40, 0.910), (2.00, 0.928), (2.40, 0.942), (2.80, 0.942), (3.20, 0.935), (3.45, 0.915), (3.76, 0.880)],
    belts=[(-0.93, 0.690), (-0.67, 0.790), (-0.40, 0.850), (0.0, 0.895), (0.50, 0.895), (1.20, 0.905), (2.00, 0.930), (2.80, 0.955), (3.30, 0.980), (3.76, 1.005)],
    crowns=[(-0.93, 0.004), (-0.4, 0.016), (0.0, 0.022), (0.6, 0.006), (2.0, 0.006), (2.78, 0.020), (3.76, 0.020)],
    rails=[(-0.93, 0.55), (-0.3, 0.62), (0.50, 0.735), (0.85, 0.730), (1.22, 0.665), (1.60, 0.625), (2.35, 0.590), (3.10, 0.600), (3.76, 0.58)],
    cabins=[(-0.93, 0.78), (0.50, 0.800), (1.20, 0.815), (2.00, 0.815), (2.60, 0.785), (3.10, 0.760), (3.76, 0.74)],
    feet=[(-0.93, 0.68), (0.0, 0.91), (0.60, 0.980), (1.20, 0.990), (2.00, 1.005), (2.60, 1.025), (3.10, 1.035), (3.76, 1.00)],
    glass_side=[(0.80, 1.96, 0.58, 0.06), (2.00, 2.52, 0.06, -0.16)], rear_pillar=0.045, rear_round=0.04, rail_in=0.040,
    front_lean=[(0.16, 0.03), (0.30, 0.03), (0.50, 0.02), (0.66, 0.04), (0.715, 0.07)], rear_lean=[(0.18, 0.05), (0.45, 0.02), (0.62, 0.0), (0.80, 0.05), (1.035, 0.16)],
    wheel_style="multi_spoke", paint_hex="F0F2F4", paint_metallic=0.14, paint_roughness=0.24, rim_hex="1B1D21", accent_hex="D61E1C", use_carbon=True,
)

if __name__ == "__main__":
    run("54", "Shura", SPEC, dress, __file__, slack=0.0035)
