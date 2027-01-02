"""65 Sarthe: mid-engine coupe cut by a black side blade, one tall frame of a grille, lamps edged with light (proportions: first-generation mid-engine coupe)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import bar, fix_side_window_spike, flat_handles, floor_strips, rounds, run, strip, sunk
from skin_builder import oval, shape

L, FO = 4.431, 0.940
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    acc = k.accent
    fix_side_window_spike(k)
    # sides: the black blade behind the door, the intake along its front edge
    sunk(k, s([(1.700, 0.430), (1.840, 0.440), (1.985, 0.800), (1.835, 0.800)]), "side", (0.01, 0.10), 0.005, cone=0.02)
    k.patch(s([(1.545, 0.315), (1.900, 0.350), (2.050, 0.430), (2.240, 0.790), (2.200, 0.870), (1.775, 0.870)]), "side", acc, off=0.005, cone=0.05)
    # nose: tall framed grille, slatted ducts under the lamps
    k.scoop([(0, 0.262), (0.275, 0.262), (0.335, 0.370), (0.352, 0.505), (0.320, 0.550), (0, 0.558)], "front", 0.07)
    for z in (0.345, 0.420, 0.495):
        bar(k, 0.0, 0.325, z, z + 0.012, "Trim", n=1)
    k.scoop([(0.410, 0.268), (0.700, 0.280), (0.785, 0.345), (0.800, 0.455), (0.455, 0.440), (0.385, 0.345)], "front", 0.05)
    for z, a in ((0.318, 0.400), (0.378, 0.420)):
        bar(k, a, 0.760, z, z + 0.014, k.paint, n=2)
    # lamps (photo): four-cornered dark pane that widens outwards, two projectors, a seam of light along the lower and outer edge
    k.patch([(0.450, 0.478), (0.835, 0.488), (0.865, 0.635), (0.700, 0.622), (0.510, 0.572)], "front", "Trim", off=0.004, cone=0.05)
    for x, z in ((0.590, 0.546), (0.715, 0.570)):
        k.patch(oval(x, z, 0.036, 0.036, 7), "front", "Head_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.480, 0.492), (0.815, 0.502), (0.840, 0.618)], "front", 0.014, "Head_Lamp", off=0.009, cone=0.05)
    k.patch(t([(0.500, 1.960), (0.545, 1.960), (0.545, 2.700), (0.510, 2.680)]), "top", "Grille_Dark", off=0.012, cover=False)
    # tail (sheet): broad lamps over slatted outlets, paired pipes, deep middle
    k.patch([(0.360, 0.710), (0.790, 0.700), (0.805, 0.785), (0.700, 0.815), (0.430, 0.835), (0.380, 0.800)], "rear", "Trim", off=0.004, cone=0.10)
    k.patch([(0.385, 0.726), (0.585, 0.722), (0.585, 0.806), (0.440, 0.817), (0.400, 0.792)], "rear", "Tail_Lamp", off=0.009, cone=0.10)
    k.patch([(0.600, 0.722), (0.772, 0.717), (0.784, 0.772), (0.695, 0.799), (0.600, 0.805)], "rear", "Tail_Lamp", off=0.009, cone=0.10)
    k.patch([(0.380, 0.515), (0.680, 0.530), (0.760, 0.600), (0.785, 0.692), (0.365, 0.700)], "rear", "Grille_Dark", off=0.004, cone=0.10)
    for z in (0.568, 0.632):
        k.patch([(0.390, z), (0.700, z + 0.006), (0.700, z + 0.018), (0.390, z + 0.012)], "rear", k.paint, off=0.008, cone=0.10, cover=False)
    k.patch([(0, 0.580), (0.240, 0.580), (0.240, 0.700), (0, 0.700)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.165), (0.580, 0.165), (0.520, 0.290), (0.430, 0.340), (0, 0.345)], "rear", "Carbon", off=0.004)
    rounds(k, "rear", [(0.580, 0.400), (0.685, 0.400)], 0.040, "Grille_Dark", ring="Rim", n=8)
    k.splitter(0.03, "Carbon")
    k.skirt(0.010, k.paint, height=0.05)
    flat_handles(k)
    k.side(2, mirror="Carbon", mirror_z=0.090)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.904, WB=2.650, FO=FO, R=0.347, rim=0.268, T=0.265, sill=0.155, nose=0.590, cowl=(0.14, 0.855), header=(0.80, 1.185), peak=1.256, rhead=(-0.72, 1.197), gend=(0.20, 0.952), tail=0.870,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.006, sweep=(0.42, 0.27), front_pow=2.4, rear_pow=3.1, shoulder=0.022, belt_in=0.070, roof_crown=0.036, bow_front=0.28, bow_rear=0.04, crease=34.0, arch_r=0.374, arch_z=0.342,
    profile=[(-0.94, 0.590), (-0.82, 0.632), (-0.62, 0.714), (-0.42, 0.768), (-0.22, 0.812), (0.14, 0.855), (0.28, 0.931), (0.48, 1.038), (0.68, 1.133), (0.80, 1.185), (0.98, 1.229), (1.28, 1.256), (1.58, 1.250), (1.93, 1.197), (2.18, 1.128), (2.58, 1.022), (2.85, 0.952), (3.18, 0.895), (3.491, 0.870)],
    plan=[(-0.94, 0.845), (-0.60, 0.905), (-0.35, 0.935), (0.0, 0.945), (0.50, 0.943), (1.20, 0.945), (2.00, 0.942), (2.65, 0.946), (3.00, 0.940), (3.25, 0.910), (3.491, 0.860)],
    belts=[(-0.94, 0.560), (-0.60, 0.685), (-0.35, 0.745), (0.0, 0.790), (0.45, 0.778), (1.20, 0.790), (1.90, 0.812), (2.30, 0.838), (2.65, 0.852), (3.05, 0.848), (3.491, 0.825)],
    crowns=[(-0.94, 0.004), (-0.4, 0.016), (0.0, 0.022), (0.5, 0.008), (1.8, 0.010), (2.65, 0.030), (3.491, 0.012)],
    rails=[(-0.94, 0.52), (-0.1, 0.62), (0.14, 0.705), (0.80, 0.595), (1.30, 0.560), (1.93, 0.555), (2.85, 0.545), (3.491, 0.53)],
    cabins=[(-0.94, 0.78), (0.14, 0.745), (0.50, 0.775), (1.20, 0.786), (1.85, 0.752), (2.30, 0.705), (2.85, 0.645), (3.491, 0.60)],
    feet=[(-0.94, 0.565), (0.14, 0.838), (0.50, 0.848), (1.20, 0.872), (1.85, 0.898), (2.30, 0.930), (2.65, 0.940), (3.05, 0.925), (3.491, 0.86)],
    glass_side=[(0.58, 1.80, 0.50, 0.06)], rear_pillar=0.050, rear_round=0.03, rail_in=0.040,
    front_lean=[(0.165, 0.02), (0.24, 0.0), (0.38, 0.02), (0.590, 0.05)], rear_lean=[(0.175, 0.09), (0.32, 0.03), (0.48, 0.0), (0.72, 0.06), (0.870, 0.13)],
    wheel_style="multi_spoke", paint_hex="ECEFF2", paint_metallic=0.18, paint_roughness=0.24, rim_hex="3A3D42", accent_hex="1B1D21", use_carbon=True,
)

if __name__ == "__main__":
    run("65", "Sarthe", SPEC, dress, __file__, slack=0.0030)
