"""63 Nocturne: the widest, flattest wedge: twelve cylinders under louvres, black jaw, fixed wing (proportions: 2009 V12 track edition)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import fix_side_window_spike, flat_handles, floor_strips, rounds, run, strip, sunk
from skin_builder import oval, shape

L, FO = 4.705, 1.070
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    fix_side_window_spike(k)
    # sides: black blade in front of the rear wheel with the intake in it
    sunk(k, s([(1.990, 0.175), (2.225, 0.180), (2.250, 0.370), (1.930, 0.365)]), "side", (0.01, 0.12), 0.005, cone=0.02)
    k.patch(s([(1.910, 0.140), (2.290, 0.140), (2.290, 0.415), (1.640, 0.405), (1.755, 0.365)]), "side", "Carbon", off=0.005, cone=0.05)
    # nose (photo): black jaw, low in the middle, a big mesh duct at each side
    sunk(k, [(0.400, 0.185), (0.800, 0.185), (0.880, 0.300), (0.860, 0.395), (0.560, 0.370), (0.340, 0.285)], "front", 0.07, 0.005)
    k.patch([(0, 0.135), (0.900, 0.135), (0.935, 0.300), (0.915, 0.430), (0.520, 0.395), (0.260, 0.285), (0, 0.275)], "front", "Carbon", off=0.005, cone=0.05)
    # lamps: a dark four-cornered pane lying on the slope, wide above and narrow below, two projectors, an angled light line
    k.patch([(0.580, 0.495), (0.735, 0.500), (0.870, 0.685), (0.700, 0.685), (0.505, 0.655)], "front", "Trim", off=0.004, cone=0.05)
    for x, z, r in ((0.625, 0.605, 0.036), (0.735, 0.632, 0.036)):
        k.patch(oval(x, z, r, r, 7), "front", "Head_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.598, 0.520), (0.722, 0.524), (0.835, 0.672)], "front", 0.015, "Head_Lamp", off=0.009, cone=0.05)
    # engine cover: dark pane with body-coloured slats
    for y in (2.08, 2.30, 2.52, 2.74):
        k.patch(t([(0, y), (0.520, y), (0.520, y + 0.035), (0, y + 0.035)]), "top", k.paint, off=0.018, cover=False)
    # tail (sheet): a dark pod at each corner, ribbed lamp above, mesh below; mesh band, pipes in a black pocket
    k.patch([(0.430, 0.475), (0.850, 0.480), (0.895, 0.700), (0.850, 0.785), (0.700, 0.830), (0.480, 0.845)], "rear", "Grille_Dark", off=0.004, cone=0.10)
    for a, b in ((0.495, 0.605), (0.620, 0.730), (0.745, 0.860)):
        top = lambda x: 0.826 - max(0.0, x - 0.62) * 0.24
        k.patch([(a, 0.715), (b, 0.720), (b, top(b)), (a, top(a))], "rear", "Tail_Lamp", off=0.009, cone=0.10)
    k.patch([(0, 0.715), (0.420, 0.715), (0.420, 0.785), (0, 0.785)], "rear", "Grille_Dark", off=0.004, cone=0.05)
    k.patch([(0, 0.545), (0.260, 0.545), (0.260, 0.660), (0, 0.660)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.150), (0.860, 0.160), (0.930, 0.300), (0.820, 0.390), (0.190, 0.400), (0.130, 0.495), (0, 0.500)], "rear", "Carbon", off=0.004, cone=0.05)
    rounds(k, "rear", [(0.072, 0.390)], 0.048, "Grille_Dark", ring="Rim", n=8)
    for x in (0.30, 0.56, 0.80):
        k.box((x, k.y1 - 0.13 - (0.07 if x > 0.7 else 0), 0.215), (0.018, 0.20, 0.16), "Carbon")
    k.wing(F + 3.330, 1.080, 0.860, 0.320, "Carbon", posts=(0.560,), post_y=F + 3.230, tilt=0.10, plate=0.07, plate_mat="Carbon")
    k.splitter(0.045, "Carbon")
    k.skirt(0.016, k.paint, height=0.06)
    flat_handles(k)
    k.side(2, mirror="Carbon", mirror_z=0.070)
    floor_strips(k)


SPEC = shape(
    L=L, W=2.058, WB=2.665, FO=FO, R=0.338, rim=0.262, T=0.300, sill=0.125, nose=0.430, cowl=(0.03, 0.800), header=(0.83, 1.085), peak=1.142, rhead=(-0.75, 1.100), gend=(0.18, 0.962), tail=0.850,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.006, sweep=(0.36, 0.20), front_pow=4.0, rear_pow=3.6, shoulder=0.022, belt_in=0.085, roof_crown=0.032, bow_front=0.24, bow_rear=0.0, crease=26.0, arch_r=0.364, arch_z=0.326,
    profile=[(-1.07, 0.430), (-0.92, 0.482), (-0.82, 0.538), (-0.62, 0.630), (-0.42, 0.702), (-0.22, 0.760), (0.03, 0.800), (0.28, 0.893), (0.48, 0.962), (0.68, 1.030), (0.83, 1.085), (0.98, 1.120), (1.28, 1.143), (1.58, 1.138), (1.91, 1.100), (2.28, 1.045), (2.84, 0.962), (3.08, 0.925), (3.30, 0.880), (3.635, 0.850)],
    plan=[(-1.07, 0.865), (-0.70, 0.915), (-0.40, 0.955), (0.0, 0.980), (0.50, 0.980), (1.20, 0.998), (1.90, 1.010), (2.40, 1.022), (2.90, 1.022), (3.25, 0.990), (3.635, 0.945)],
    belts=[(-1.07, 0.405), (-0.70, 0.565), (-0.40, 0.680), (0.0, 0.752), (0.40, 0.748), (1.20, 0.765), (1.90, 0.800), (2.40, 0.842), (2.67, 0.852), (3.10, 0.845), (3.635, 0.805)],
    crowns=[(-1.07, 0.004), (-0.4, 0.016), (0.0, 0.026), (0.5, 0.008), (1.8, 0.008), (2.67, 0.024), (3.635, 0.010)],
    rails=[(-1.07, 0.56), (-0.2, 0.64), (0.03, 0.720), (0.83, 0.590), (1.28, 0.545), (1.91, 0.560), (2.84, 0.555), (3.635, 0.53)],
    cabins=[(-1.07, 0.80), (0.03, 0.770), (0.40, 0.842), (1.00, 0.868), (1.50, 0.860), (2.00, 0.815), (2.67, 0.735), (3.635, 0.64)],
    feet=[(-1.07, 0.41), (0.03, 0.772), (0.40, 0.780), (1.00, 0.806), (1.50, 0.838), (2.00, 0.862), (2.40, 0.890), (2.84, 0.898), (3.635, 0.84)],
    glass_side=[(0.40, 1.45, 0.56, 0.0), (1.51, 2.26, 0.0, -0.30)], rear_pillar=0.045, rear_round=0.02, rail_in=0.036,
    front_lean=[(0.135, 0.0), (0.30, 0.0), (0.38, 0.01), (0.430, 0.04)], rear_lean=[(0.145, 0.10), (0.30, 0.06), (0.48, 0.03), (0.70, 0.11), (0.850, 0.18)],
    wheel_style="multi_spoke", paint_hex="EE7408", paint_metallic=0.32, paint_roughness=0.22, rim_hex="1A1C20", use_carbon=True,
)

if __name__ == "__main__":
    run("63", "Nocturne", SPEC, dress, __file__, slack=0.0030)
