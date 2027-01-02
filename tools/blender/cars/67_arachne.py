"""67 Arachne: hybrid spyder with its dark roof panels in, pipes on top of the engine deck, wing raised (proportions: 2013 German hybrid)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import *
from skin_builder import oval, shape

L, FO = 4.643, 1.000
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # engine deck: a dark sunken bay between the fairings, with the two pipes that stand up in it
    well(k, t([(0, 1.98), (0.43, 1.98), (0.41, 3.02), (0, 3.02)]), lambda y: 0.925 - 0.105 * (y - F - 1.98), "Grille_Dark")
    k.box((0.27, F + 2.40, 0.915), (0.130, 0.170, 0.10), "Rim")
    k.solid.append([[Vector(p) for p in ((0.225, F + 2.335, 0.967), (0.315, F + 2.335, 0.967), (0.315, F + 2.465, 0.967), (0.225, F + 2.465, 0.967))], "Grille_Dark", True])
    fix_side_window_spike(k)
    # sides: the curved slit behind the door
    k.scoop(s([(1.815, 0.600), (1.895, 0.600), (1.890, 0.775), (1.825, 0.775)]), "side", 0.06, cone=0.02)
    k.scoop(s([(1.660, 0.270), (1.720, 0.270), (1.895, 0.600), (1.815, 0.600)]), "side", 0.06, cone=0.02)
    # nose: two barred corner intakes, low black centre
    k.scoop([(0.370, 0.355), (0.460, 0.180), (0.680, 0.180), (0.765, 0.260), (0.775, 0.370)], "front", 0.08)
    for z, a, b in ((0.235, 0.440, 0.735), (0.300, 0.410, 0.765)):
        bar(k, a, b, z, z + 0.014, "Trim", out=-0.006)
    k.scoop([(0, 0.150), (0.340, 0.150), (0.290, 0.245), (0, 0.245)], "front", 0.06)
    # lamps (photo and sheet): upright teardrop under clear glass with four square projectors
    k.patch([(0.515, 0.500), (0.600, 0.455), (0.700, 0.470), (0.800, 0.565), (0.825, 0.665), (0.770, 0.692), (0.620, 0.672), (0.535, 0.590)], "front", "Trim", off=0.004)
    for x, z in ((0.630, 0.612), (0.735, 0.618), (0.617, 0.544), (0.714, 0.548)):
        k.patch([(x - 0.040, z - 0.026), (x + 0.032, z - 0.030), (x + 0.040, z + 0.026), (x - 0.032, z + 0.030)], "front", "Head_Lamp", off=0.009, cover=False)
    k.roof("Carbon", y0=F + 0.95, y1=F + 1.84, inset=-0.01)
    # tail (sheet): slim lamps as two floating blades that meet at the corner, mesh crescents below
    flush_tail(k, [(0.400, 0.730), (0.840, 0.700), (0.875, 0.650), (0.855, 0.612), (0.510, 0.625)])
    strip(k, [(0.415, 0.722), (0.830, 0.690), (0.860, 0.655), (0.845, 0.628), (0.540, 0.637)], "rear", 0.019, "Tail_Lamp", off=0.008)
    k.scoop([(0.560, 0.565), (0.600, 0.480), (0.700, 0.450), (0.820, 0.480), (0.860, 0.565)], "rear", 0.04)
    k.patch([(0, 0.130), (0.600, 0.130), (0.540, 0.320), (0, 0.335)], "rear", "Carbon", off=0.004, cover=False)
    for x in (0.18, 0.36):
        k.box((x, k.y1 - 0.15, 0.215), (0.018, 0.18, 0.16), "Carbon")
    # wing raised on two struts, as on the photo
    k.wing(k.y1 - 0.20, 0.975, 0.68, 0.27, k.paint, posts=(0.34,), post_y=k.y1 - 0.34, tilt=0.03, post_mat="Trim")
    k.splitter(0.03, "Carbon")
    flat_handles(k)
    k.side(2, mirror_z=0.080)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.940, WB=2.730, FO=FO, R=0.350, rim=0.276, T=0.280, sill=0.125, nose=0.430, cowl=(0.24, 0.790), header=(1.00, 1.118), peak=1.140, rhead=(-0.95, 1.115), gend=(-0.58, 0.995), tail=0.770,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.006, sweep=(0.37, 0.19), front_pow=2.6, rear_pow=2.7, shoulder=0.020, belt_in=0.085, roof_crown=0.046, bow_front=0.34, bow_rear=0.02, crease=36.0, rear_glass=False,
    profile=[(-1.00, 0.425), (-0.87, 0.532), (-0.54, 0.605), (-0.23, 0.700), (0.24, 0.790), (0.52, 0.905), (0.80, 1.040), (1.00, 1.118), (1.20, 1.142), (1.50, 1.135), (1.78, 1.108), (1.92, 1.070), (2.15, 0.998), (2.30, 0.972), (2.46, 0.915), (2.75, 0.870), (3.10, 0.822), (3.643, 0.770)],
    plan=[(-1.00, 0.895), (-0.63, 0.940), (-0.30, 0.960), (0.50, 0.945), (1.20, 0.932), (2.00, 0.940), (2.50, 0.962), (3.20, 0.950), (3.643, 0.865)],
    belts=[(-1.00, 0.390), (-0.80, 0.538), (-0.54, 0.630), (-0.25, 0.732), (0.00, 0.775), (0.30, 0.760), (0.60, 0.742), (1.20, 0.752), (1.70, 0.772), (2.10, 0.832), (2.60, 0.862), (3.00, 0.838), (3.35, 0.785), (3.643, 0.755)],
    crowns=[(-1.00, 0.004), (-0.4, 0.016), (0.0, 0.020), (0.6, 0.004), (2.0, 0.006), (2.6, 0.012), (3.643, 0.004)],
    rails=[(-1.00, 0.50), (-0.2, 0.56), (0.15, 0.620), (1.00, 0.535), (1.50, 0.515), (1.90, 0.500), (2.30, 0.460), (3.10, 0.440), (3.643, 0.42)],
    cabins=[(-1.00, 0.78), (0.15, 0.735), (0.60, 0.715), (1.20, 0.700), (1.80, 0.675), (2.30, 0.620), (3.00, 0.560), (3.643, 0.54)],
    feet=[(-1.00, 0.40), (0.15, 0.785), (0.60, 0.765), (1.20, 0.775), (1.80, 0.795), (2.15, 0.870), (2.60, 0.872), (3.10, 0.822), (3.643, 0.76)],
    glass_side=[(0.64, 1.70, 0.44, 0.0)], rail_in=0.045,
    front_lean=[(0.125, 0.03), (0.22, 0.0), (0.33, 0.0), (0.425, 0.03)], rear_lean=[(0.13, 0.16), (0.36, 0.02), (0.56, 0.0), (0.77, 0.06)],
    wheel_style="multi_spoke", paint_hex="DDE2E8", paint_metallic=0.22, paint_roughness=0.24, rim_hex="A9AEB5", use_carbon=True,
)


if __name__ == "__main__":
    run("67", "Arachne", SPEC, dress, __file__, slack=0.0022)
