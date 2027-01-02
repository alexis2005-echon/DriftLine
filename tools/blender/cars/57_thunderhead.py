"""57 Thunderhead: teardrop cabin between flying buttresses, ring lamps on the tail (proportions: 2017 American Le Mans car)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import *
from skin_builder import oval, shape

L, FO = 4.730, 1.050
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    acc = k.accent
    fix_side_window_spike(k)
    # sides: the tall intake in the pontoon
    k.scoop(s([(1.68, 0.470), (1.97, 0.540), (2.13, 0.775), (1.84, 0.785)]), "side", (0.01, 0.17), cone=0.02)
    # nose: wide mesh mouth, dark vanes at the corners, hood ducts
    k.scoop([(0, 0.165), (0.600, 0.165), (0.420, 0.395), (0, 0.400)], "front", 0.08)
    k.scoop([(0.755, 0.205), (0.825, 0.205), (0.800, 0.330), (0.755, 0.420)], "front", 0.05)
    k.scoop(t([(0.240, -0.66), (0.500, -0.55), (0.420, -0.30), (0.240, -0.31)]), "top", 0.045)
    for a, b in ((-0.99, 0.06), (0.92, 2.05), (2.93, 3.64)):      # two stripes, interrupted by the glass
        k.patch(t([(0.030, a), (0.185, a), (0.185, b), (0.030, b)]), "top", acc, off=0.009, cone=0.2, cover=False)
    # flying buttresses: from the edge of the roof down to the haunch, clear of the cabin below them
    bar3 = lambda y, x0, x1, z: [(x0, F + y, z - 0.045), (x1, F + y, z - 0.055), (x1, F + y, z - 0.012), (x0, F + y, z)]
    a, b, c = bar3(1.25, 0.440, 0.545, 1.088), bar3(1.95, 0.480, 0.600, 0.995), bar3(2.62, 0.520, 0.760, 0.890)
    k.block(a, b, k.paint)
    k.block(b, c, k.paint)
    # lamps (photo): broad wedge under glass, all light: a blade above, two chambers below, thin dark bars between
    k.patch([(0.515, 0.560), (0.690, 0.545), (0.860, 0.590), (0.885, 0.690), (0.860, 0.735), (0.720, 0.705), (0.590, 0.635)], "front", "Trim", off=0.004)
    for p in ([(0.545, 0.572), (0.685, 0.560), (0.685, 0.600), (0.590, 0.612)], [(0.702, 0.562), (0.848, 0.602), (0.864, 0.660), (0.702, 0.618)], [(0.625, 0.632), (0.700, 0.636), (0.866, 0.682), (0.850, 0.720), (0.725, 0.690)]):
        k.patch(p, "front", "Head_Lamp", off=0.009)
    # tail (sheet): big ring lamps with a dark core, twin pipes between them, mesh band over a deep diffuser
    c = (0.740, 0.675)
    flush_tail(k, oval(*c, 0.118, 0.108, 12), oval(*c, 0.098, 0.089, 12))
    plate(k, oval(*c, 0.060, 0.054, 8), "rear", "Trim", off=0.009)
    k.patch([(0.395, 0.560), (0.455, 0.600), (0.440, 0.755), (0.410, 0.730)], "rear", "Grille_Dark", off=0.005, cover=False)
    k.scoop([(0, 0.332), (0.660, 0.332), (0.600, 0.450), (0, 0.450)], "rear", 0.05)
    k.patch([(0, 0.130), (0.740, 0.130), (0.690, 0.334), (0, 0.334)], "rear", "Carbon", off=0.004, cover=False)
    rounds(k, "rear", [(0.100, 0.660)], 0.060, "Grille_Dark", ring="Rim")
    k.splitter(0.04, "Carbon")
    k.skirt(0.016, "Carbon", height=0.07)
    flat_handles(k)
    k.side(2, mirror_z=0.090)
    floor_strips(k)


SPEC = shape(
    L=L, W=2.003, WB=2.710, FO=FO, R=0.346, rim=0.276, T=0.285, sill=0.130, nose=0.450, cowl=(0.10, 0.765), header=(0.94, 1.062), peak=1.103, rhead=(-0.68, 1.035), gend=(0.22, 0.862), tail=0.812,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.006, sweep=(0.43, 0.23), front_pow=3.2, rear_pow=3.4, shoulder=0.020, belt_in=0.090, roof_crown=0.034, bow_front=0.36, bow_rear=0.02, crease=36.0,
    profile=[(-1.05, 0.450), (-0.89, 0.535), (-0.49, 0.645), (-0.25, 0.715), (0.10, 0.765), (0.28, 0.822), (0.47, 0.895), (0.72, 0.985), (0.94, 1.062), (1.20, 1.100), (1.45, 1.102), (1.70, 1.085), (2.03, 1.038), (2.35, 0.980), (2.66, 0.915), (2.90, 0.866), (3.30, 0.825), (3.68, 0.812)],
    plan=[(-1.05, 0.880), (-0.60, 0.915), (-0.29, 0.972), (0.60, 0.945), (1.50, 0.950), (2.20, 0.985), (2.80, 0.995), (3.25, 0.955), (3.68, 0.880)],
    belts=[(-1.05, 0.415), (-0.85, 0.530), (-0.49, 0.650), (-0.25, 0.735), (0.00, 0.772), (0.30, 0.765), (0.60, 0.745), (1.20, 0.750), (1.70, 0.780), (2.05, 0.850), (2.60, 0.872), (3.00, 0.848), (3.40, 0.808), (3.68, 0.800)],
    crowns=[(-1.05, 0.004), (-0.4, 0.014), (0.0, 0.020), (0.6, 0.004), (2.0, 0.006), (2.7, 0.014), (3.68, 0.004)],
    rails=[(-1.05, 0.50), (-0.3, 0.57), (0.02, 0.620), (0.94, 0.565), (1.40, 0.500), (2.03, 0.400), (2.90, 0.330), (3.68, 0.32)],
    cabins=[(-1.05, 0.78), (0.02, 0.740), (0.50, 0.718), (1.20, 0.670), (1.70, 0.575), (2.03, 0.510), (2.90, 0.450), (3.68, 0.44)],
    feet=[(-1.05, 0.42), (0.02, 0.785), (0.50, 0.780), (1.20, 0.790), (1.60, 0.820), (2.00, 0.830), (2.55, 0.800), (3.00, 0.815), (3.68, 0.80)],
    glass_side=[(0.56, 1.60, 0.56, 0.04), (1.65, 1.88, 0.03, -0.12)], rear_pillar=0.045, rear_round=0.03, rail_in=0.040,
    front_lean=[(0.130, 0.10), (0.20, 0.08), (0.36, 0.04), (0.450, 0.0)], rear_lean=[(0.14, 0.14), (0.34, 0.04), (0.52, 0.0), (0.812, 0.04)],
    wheel_style="multi_spoke", paint_hex="F0BA14", paint_metallic=0.24, paint_roughness=0.22, rim_hex="2A2C31", accent_hex="1A1C20", use_carbon=True,
)


if __name__ == "__main__":
    run("57", "Thunderhead", SPEC, dress, __file__, slack=0.0036)
