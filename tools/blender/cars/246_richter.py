"""246 Richter: a racing car with number plates: four round eyes, slatted grille, roof scoop, a wing that grows out of the fenders (proportions: 1998 German GT road car)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import fix_side_window_spike, flat_handles, floor_strips, run, strip
from skin_builder import Vector, oval, shape

L, FO = 4.550, 0.910
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    acc = k.accent
    fix_side_window_spike(k)
    # sides: louvred outlet behind the front wheel, a dark rail along the sill
    k.scoop(s([(0.445, 0.160), (0.900, 0.160), (0.800, 0.375), (0.445, 0.385)]), "side", (0.07, 0.01), cone=0.02)
    strip(k, s([(0.860, 0.365), (2.240, 0.400)]), "side", 0.034, "Trim", off=0.005)
    # nose: slatted grille, wide low mouth, indicators and fog lamps at the corners
    k.patch([(0, 0.408), (0.335, 0.418), (0.388, 0.500), (0.395, 0.580), (0, 0.612)], "front", "Rim", off=0.005, cone=0.05)
    k.patch([(0, 0.430), (0.318, 0.440), (0.365, 0.505), (0.368, 0.562), (0, 0.590)], "front", "Grille_Dark", off=0.009, cone=0.05, cover=False)
    for z, x in ((0.468, 0.325), (0.506, 0.350), (0.542, 0.355)):
        k.patch([(0, z), (x, z + 0.003), (x, z + 0.013), (0, z + 0.010)], "front", "Rim", off=0.013, cone=0.05, cover=False)
    k.scoop([(0, 0.212), (0.330, 0.212), (0.450, 0.252), (0.512, 0.320), (0.500, 0.345), (0, 0.345)], "front", 0.07)
    k.patch([(0.560, 0.305), (0.860, 0.318), (0.880, 0.382), (0.585, 0.372)], "front", acc, off=0.005, cone=0.05)
    # lamps: a large and a small round on each side, bright bowls
    for x, z, r, n in ((0.520, 0.512, 0.066, 9), (0.725, 0.530, 0.092, 10)):
        k.patch(oval(x, z, r + 0.014, r + 0.014, n), "front", "Trim", off=0.004, cone=0.05)
        k.patch(oval(x, z, r, r, n), "front", "Rim", off=0.008, cone=0.05, cover=False)
        k.patch(oval(x, z, r * 0.66, r * 0.66, n - 2), "front", "Head_Lamp", off=0.012, cone=0.05, cover=False)
    k.patch(oval(0.675, 0.215, 0.052, 0.052, 8), "front", "Trim", off=0.005, cone=0.05)
    k.patch(oval(0.675, 0.215, 0.036, 0.036, 7), "front", "Head_Lamp", off=0.009, cone=0.05, cover=False)
    # roof scoop
    k.block([(0, F + 0.90, 1.055), (0.160, F + 0.90, 1.050), (0.148, F + 0.92, 1.158), (0, F + 0.92, 1.170)], [(0, F + 1.95, 1.060), (0.150, F + 1.95, 1.060), (0.110, F + 1.80, 1.122), (0, F + 1.80, 1.140)], k.paint)
    for m in (1, -1):
        k.solid.append([[Vector((m * x, F + y, z)) for x, y, z in ((0, 0.896, 1.072), (0.145, 0.896, 1.068), (0.136, 0.914, 1.146), (0, 0.914, 1.156))][::m], "Grille_Dark", True])
    # tail: louvred lamps, slots between round-ended pipes
    k.patch([(0.478, 0.498), (0.860, 0.500), (0.868, 0.610), (0.840, 0.702), (0.600, 0.704), (0.530, 0.655)], "rear", "Trim", off=0.004, cone=0.05)
    for z, a, b in ((0.518, 0.505, 0.848), (0.566, 0.525, 0.860), (0.614, 0.550, 0.858), (0.660, 0.590, 0.838)):
        k.patch([(a, z), (b, z), (b + 0.004, z + 0.030), (a + 0.022, z + 0.030)], "rear", "Tail_Lamp", off=0.009, cone=0.05)
    for z in (0.276, 0.316, 0.356):
        k.patch([(0.205, z), (0.450, z), (0.450, z + 0.022), (0.205, z + 0.022)], "rear", "Grille_Dark", off=0.004, cover=False)
        k.patch([(0.680, z), (0.830, z), (0.830, z + 0.022), (0.680, z + 0.022)], "rear", "Grille_Dark", off=0.004, cone=0.05, cover=False)
    k.patch(oval(0.560, 0.308, 0.066, 0.046, 9), "rear", "Rim", off=0.006, cover=False)
    k.patch(oval(0.560, 0.308, 0.050, 0.032, 8), "rear", "Grille_Dark", off=0.010, cover=False)
    k.patch([(0, 0.505), (0.260, 0.505), (0.260, 0.615), (0, 0.615)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.140), (0.600, 0.140), (0.620, 0.215), (0, 0.225)], "rear", "Carbon", off=0.004)
    # the wing: a broad blade whose ends curve down into the fenders
    k.wing(F + 3.390, 1.000, 0.800, 0.380, k.paint, posts=(), tilt=0.06, thick=0.034)
    a = [(0.770, F + 3.200, 1.000), (0.800, F + 3.200, 1.034), (0.800, F + 3.580, 1.056), (0.770, F + 3.580, 1.022)]
    b = [(0.895, F + 3.060, 0.880), (0.930, F + 3.060, 0.880), (0.930, F + 3.600, 0.915), (0.895, F + 3.600, 0.915)]
    c = [(0.895, F + 2.920, 0.740), (0.925, F + 2.920, 0.740), (0.915, F + 3.560, 0.720), (0.885, F + 3.560, 0.720)]
    k.block(a, b, k.paint)
    k.block(b, c, k.paint)
    k.splitter(0.030, "Carbon")
    k.skirt(0.008, k.paint, height=0.05)
    flat_handles(k)
    k.side(2, mirror_z=0.120)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.950, WB=2.670, FO=FO, R=0.336, rim=0.250, T=0.290, sill=0.125, nose=0.420, cowl=(0.10, 0.772), header=(0.92, 1.056), peak=1.130, rhead=(-0.50, 1.088), gend=(0.31, 0.858), tail=0.785,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.006, sweep=(0.30, 0.07), front_pow=4.4, rear_pow=3.0, shoulder=0.026, belt_in=0.080, roof_crown=0.034, bow_front=0.36, bow_rear=0.04, crease=36.0, arch_r=0.360, arch_z=0.332,
    profile=[(-0.91, 0.420), (-0.74, 0.520), (-0.62, 0.606), (-0.44, 0.672), (-0.24, 0.722), (0.10, 0.772), (0.30, 0.826), (0.46, 0.882), (0.66, 0.962), (0.92, 1.056), (1.15, 1.112), (1.45, 1.130), (1.80, 1.122), (2.17, 1.088), (2.40, 1.032), (2.67, 0.955), (2.98, 0.858), (3.30, 0.805), (3.640, 0.785)],
    plan=[(-0.91, 0.850), (-0.62, 0.885), (-0.36, 0.930), (0.0, 0.962), (0.30, 0.955), (0.55, 0.926), (1.50, 0.928), (2.05, 0.934), (2.35, 0.962), (2.67, 0.962), (3.00, 0.942), (3.35, 0.915), (3.640, 0.890)],
    belts=[(-0.91, 0.385), (-0.62, 0.585), (-0.36, 0.702), (0.0, 0.768), (0.45, 0.730), (1.20, 0.738), (1.90, 0.765), (2.30, 0.825), (2.67, 0.850), (3.10, 0.828), (3.640, 0.752)],
    crowns=[(-0.91, 0.004), (-0.5, 0.030), (0.0, 0.044), (0.45, 0.008), (1.9, 0.008), (2.67, 0.030), (3.640, 0.010)],
    rails=[(-0.91, 0.48), (0.10, 0.545), (0.50, 0.505), (0.92, 0.440), (1.45, 0.415), (2.17, 0.405), (2.98, 0.425), (3.640, 0.42)],
    cabins=[(-0.91, 0.74), (0.10, 0.590), (0.55, 0.640), (1.20, 0.665), (1.80, 0.628), (2.20, 0.570), (2.67, 0.505), (3.640, 0.48)],
    feet=[(-0.91, 0.40), (0.10, 0.765), (0.55, 0.742), (1.20, 0.766), (1.80, 0.798), (2.25, 0.852), (2.67, 0.868), (3.10, 0.838), (3.640, 0.768)],
    glass_side=[(0.66, 1.50, 0.46, 0.02), (1.60, 2.20, 0.03, -0.32)], rear_pillar=0.045, rear_round=0.06, rail_in=0.034,
    front_lean=[(0.135, 0.0), (0.20, 0.03), (0.34, 0.06), (0.420, 0.12)], rear_lean=[(0.145, 0.09), (0.35, 0.07), (0.60, 0.08), (0.785, 0.10)],
    wheel_style="multi_spoke", paint_hex="3A4046", paint_metallic=0.55, paint_roughness=0.22, rim_hex="C2C7CC", accent_hex="E07A12", use_carbon=True,
)

if __name__ == "__main__":
    run("246", "Richter", SPEC, dress, __file__, slack=0.0030)
