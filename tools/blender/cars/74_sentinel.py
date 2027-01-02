"""74 Sentinel: the highway patrol's hyper-interceptor: the shape and lamps of 66 Fulcrum in dark paint, a blue edge on the door blade."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import fix_side_window_spike, flat_handles, floor_strips, run, strip, sunk
from skin_builder import shape

L, FO = 4.568, 1.060
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    fix_side_window_spike(k)
    # sides: the dark blade of the door and the duct it feeds
    sunk(k, s([(1.72, 0.435), (1.93, 0.690), (1.55, 0.680), (1.30, 0.390)]), "side", (0.01, 0.13), 0.007, cone=0.02)
    k.patch(s([(0.37, 0.490), (0.47, 0.450), (0.56, 0.290), (0.72, 0.235), (1.15, 0.250), (1.50, 0.325), (1.74, 0.428), (1.95, 0.690), (1.93, 0.730), (1.60, 0.712), (1.00, 0.635)]), "side", "Carbon", off=0.007)
    strip(k, s([(0.85, 0.612), (1.45, 0.708), (1.92, 0.742)]), "side", 0.020, k.accent, off=0.010)
    # nose: one dark shape runs from the mouth up into the hooked lamps
    sunk(k, [(0, 0.185), (0.40, 0.185), (0.35, 0.305), (0, 0.305)], "front", 0.08, 0.004)
    k.scoop(t([(0.09, -0.76), (0.17, -0.74), (0.33, -0.38), (0.20, -0.50)]), "top", 0.035)
    k.patch([(0, 0.160), (0.50, 0.160), (0.55, 0.260), (0.70, 0.400), (0.870, 0.555), (0.885, 0.690), (0.800, 0.700), (0.640, 0.570), (0.470, 0.475), (0, 0.415)], "front", "Trim", off=0.004, cone=0.05)
    # lamps (photo): a slim lens under the upper edge, a light line along the lower one that hooks up at the outer end
    k.patch([(0.610, 0.568), (0.725, 0.618), (0.850, 0.632), (0.858, 0.680), (0.800, 0.686), (0.690, 0.625)], "front", "Head_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.500, 0.470), (0.700, 0.520), (0.835, 0.590)], "front", 0.017, "Head_Lamp", off=0.009, cone=0.05)
    k.roof("Carbon", y0=F + 0.92, y1=F + 1.80, inset=0.09)
    k.block([(-0.13, F + 1.28, 1.120), (0.13, F + 1.28, 1.120), (0.11, F + 1.30, 1.205), (-0.11, F + 1.30, 1.205)], [(-0.05, F + 1.96, 1.030), (0.05, F + 1.96, 1.030), (0.05, F + 1.96, 1.078), (-0.05, F + 1.96, 1.078)], "Carbon", mirror=False)
    # tail (sheet): mesh from side to side that swells at the corners, ringed outside by one thin line of light
    k.patch([(0, 0.490), (0.580, 0.490), (0.690, 0.400), (0.710, 0.230), (0.800, 0.230), (0.810, 0.440), (0.885, 0.580), (0.875, 0.700), (0.800, 0.735), (0.620, 0.735), (0.450, 0.670), (0, 0.670)], "rear", "Grille_Dark", off=0.004, cone=0.05)
    strip(k, [(0.420, 0.668), (0.620, 0.738), (0.800, 0.738), (0.878, 0.702), (0.888, 0.580), (0.812, 0.440), (0.802, 0.240)], "rear", 0.017, "Tail_Lamp", off=0.009, cone=0.05)
    k.patch([(0, 0.520), (0.110, 0.520), (0.145, 0.625), (0, 0.625)], "rear", "Rim", off=0.008, cover=False)
    k.patch([(0, 0.535), (0.097, 0.535), (0.125, 0.610), (0, 0.610)], "rear", "Grille_Dark", off=0.012, cover=False)
    k.patch([(0, 0.130), (0.64, 0.130), (0.64, 0.370), (0.38, 0.400), (0, 0.350)], "rear", "Carbon", off=0.004, cover=False)
    for x in (0.34, 0.54):
        k.box((x, k.y1 - 0.17, 0.215), (0.018, 0.18, 0.17), "Carbon")
    k.splitter(0.05, "Carbon")
    k.skirt(0.010, "Carbon", height=0.05)
    flat_handles(k)
    k.side(2, mirror="Carbon", mirror_z=0.055)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.946, WB=2.670, FO=FO, R=0.346, rim=0.260, T=0.285, sill=0.135, nose=0.480, cowl=(-0.04, 0.780), header=(0.94, 1.146), peak=1.170, rhead=(-0.62, 1.040), gend=(0.24, 0.835), tail=0.710,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.006, sweep=(0.50, 0.24), front_pow=2.3, rear_pow=2.8, shoulder=0.022, belt_in=0.085, roof_crown=0.036, bow_front=0.34, bow_rear=0.02, crease=36.0,
    profile=[(-1.06, 0.430), (-0.95, 0.540), (-0.80, 0.605), (-0.44, 0.690), (-0.04, 0.780), (0.25, 0.890), (0.55, 1.022), (0.94, 1.146), (1.20, 1.166), (1.45, 1.155), (1.75, 1.100), (2.05, 1.020), (2.45, 0.900), (2.91, 0.835), (3.25, 0.775), (3.508, 0.710)],
    plan=[(-1.06, 0.870), (-0.60, 0.940), (-0.30, 0.962), (0.50, 0.950), (1.20, 0.935), (2.00, 0.950), (2.67, 0.966), (3.10, 0.945), (3.508, 0.840)],
    belts=[(-1.06, 0.400), (-0.85, 0.560), (-0.50, 0.680), (-0.20, 0.765), (0.05, 0.795), (0.45, 0.755), (1.10, 0.765), (1.70, 0.820), (2.30, 0.872), (2.75, 0.878), (3.10, 0.830), (3.508, 0.690)],
    crowns=[(-1.06, 0.004), (-0.4, 0.006), (0.0, 0.010), (0.6, 0.004), (2.0, 0.006), (2.67, 0.014), (3.508, 0.004)],
    rails=[(-1.06, 0.52), (-0.3, 0.60), (-0.04, 0.620), (0.94, 0.550), (1.40, 0.535), (2.05, 0.370), (2.91, 0.270), (3.508, 0.26)],
    cabins=[(-1.06, 0.78), (0.0, 0.740), (0.50, 0.705), (1.30, 0.688), (1.80, 0.590), (2.30, 0.500), (2.91, 0.420), (3.508, 0.40)],
    feet=[(-1.06, 0.41), (0.0, 0.775), (0.50, 0.768), (1.20, 0.800), (1.70, 0.850), (2.05, 0.905), (2.45, 0.890), (2.91, 0.850), (3.508, 0.70)],
    glass_side=[(0.48, 1.50, 0.36, 0.03), (1.55, 2.10, 0.03, -0.20)], rear_pillar=0.050, rear_round=0.04, rail_in=0.040, rear_taper=0.05,
    front_lean=[(0.135, 0.04), (0.20, 0.03), (0.32, 0.02), (0.430, 0.0)], rear_lean=[(0.14, 0.18), (0.36, 0.06), (0.50, 0.0), (0.71, 0.03)],
    wheel_style="6_spoke", paint_hex="0F131A", accent_hex="2E88FF", paint_metallic=0.65, paint_roughness=0.17, rim_hex="E2E6EC", rim_metallic=0.94, rim_roughness=0.16,
    use_carbon=True, coat_weight=0.96, coat_roughness=0.04,
)

if __name__ == "__main__":
    run("74", "Sentinel", SPEC, dress, __file__, slack=0.0022)
