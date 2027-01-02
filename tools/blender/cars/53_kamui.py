"""53 Kamui: hybrid mid-engine coupe with floating pillars, a black roof and a row of square eyes (proportions: second-generation hybrid coupe)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import deck_lip, fix_side_window_spike, flat_handles, floor_strips, rounds, run, strip
from skin_builder import shape

L, FO = 4.470, 0.970
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    fix_side_window_spike(k)
    # sides: the black slash behind the door, under the floating pillar
    k.scoop(s([(1.68, 0.600), (1.81, 0.580), (2.22, 0.910), (1.95, 0.885)]), "side", (0.01, 0.12), cone=0.02)
    # nose (photo, newer bumper): wide black mouth, mesh triangles at the corners, hood ducts
    k.scoop([(0, 0.205), (0.340, 0.205), (0.520, 0.455), (0.420, 0.478), (0, 0.478)], "front", 0.08)
    k.scoop([(0.540, 0.215), (0.840, 0.225), (0.895, 0.500)], "front", 0.05)
    k.scoop(t([(0.50, -0.52), (0.60, -0.20), (0.73, -0.06), (0.625, -0.36)]), "top", 0.035)
    # lamps: a slim dark wedge that climbs outwards, six square lenses in a row
    k.patch([(0.500, 0.500), (0.880, 0.540), (0.935, 0.590), (0.950, 0.685), (0.700, 0.625), (0.570, 0.585)], "front", "Trim", off=0.004, cone=0.05)
    lo, hi = lambda x: 0.518 + (x - 0.56) * 0.22, lambda x: 0.566 + (x - 0.56) * 0.24
    for n in range(6):
        a, b = 0.560 + n * 0.060, 0.608 + n * 0.060
        k.patch([(a, lo(a)), (b, lo(b)), (b, hi(b)), (a, hi(a))], "front", "Head_Lamp", off=0.009, cone=0.05)
    k.roof(k.accent)
    # tail (sheet): slanted dark lamps, one lit bar in them and a thin line below
    k.patch([(0.370, 0.745), (0.470, 0.712), (0.800, 0.742), (0.830, 0.845), (0.440, 0.865)], "rear", "Trim", off=0.004, cone=0.05)
    k.patch([(0.405, 0.758), (0.725, 0.790), (0.745, 0.828), (0.440, 0.842)], "rear", "Tail_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.480, 0.728), (0.785, 0.756), (0.808, 0.832)], "rear", 0.014, "Tail_Lamp", off=0.009, cone=0.05)
    k.scoop([(0.565, 0.465), (0.700, 0.312), (0.815, 0.320), (0.800, 0.530)], "rear", 0.05)
    k.patch([(0, 0.345), (0.260, 0.345), (0.260, 0.475), (0, 0.475)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.120), (0.600, 0.120), (0.660, 0.215), (0.580, 0.300), (0, 0.300)], "rear", "Carbon", off=0.004, cover=False)
    rounds(k, "rear", [(0.050, 0.220), (0.150, 0.220)], 0.032, "Grille_Dark", n=6)
    for x in (0.34, 0.50):
        k.box((x, k.y1 - 0.17, 0.180), (0.016, 0.14, 0.11), "Carbon")
    deck_lip(k, 0.76, "Carbon", rise=0.018, run=0.11, n=5)
    k.splitter(0.045, "Carbon")
    k.skirt(0.012, "Carbon", height=0.05)
    flat_handles(k)
    k.side(2, mirror=k.accent, mirror_z=0.085)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.940, WB=2.630, FO=FO, R=0.336, rim=0.256, T=0.265, sill=0.135, nose=0.490, cowl=(0.10, 0.826), header=(0.86, 1.140), peak=1.222, rhead=(-0.77, 1.172), gend=(0.14, 0.972), tail=0.945,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.006, sweep=(0.42, 0.33), front_pow=2.25, rear_pow=2.3, shoulder=0.024, belt_in=0.080, roof_crown=0.036, bow_front=0.24, bow_rear=0.02, crease=34.0,
    profile=[(-0.97, 0.500), (-0.84, 0.602), (-0.64, 0.674), (-0.44, 0.726), (-0.24, 0.774), (0.10, 0.826), (0.36, 0.935), (0.66, 1.068), (0.86, 1.140), (1.10, 1.200), (1.40, 1.222), (1.67, 1.210), (1.86, 1.172), (2.17, 1.108), (2.46, 1.035), (2.77, 0.972), (3.17, 0.938), (3.50, 0.945)],
    plan=[(-0.97, 0.850), (-0.70, 0.910), (-0.374, 0.945), (0.0, 0.962), (0.70, 0.945), (1.50, 0.942), (2.20, 0.950), (2.63, 0.966), (3.00, 0.955), (3.25, 0.930), (3.50, 0.875)],
    belts=[(-0.97, 0.460), (-0.70, 0.610), (-0.374, 0.725), (0.0, 0.775), (0.40, 0.770), (1.20, 0.775), (1.80, 0.805), (2.30, 0.850), (2.63, 0.868), (3.00, 0.860), (3.50, 0.830)],
    crowns=[(-0.97, 0.004), (-0.4, 0.012), (0.0, 0.020), (0.5, 0.008), (1.8, 0.010), (2.63, 0.045), (3.50, 0.030)],
    rails=[(-0.97, 0.50), (-0.20, 0.60), (0.20, 0.735), (0.86, 0.625), (1.40, 0.575), (1.86, 0.550), (2.60, 0.520), (3.50, 0.50)],
    cabins=[(-0.97, 0.78), (0.0, 0.800), (0.50, 0.825), (1.20, 0.825), (1.80, 0.790), (2.30, 0.740), (2.70, 0.700), (3.50, 0.66)],
    feet=[(-0.97, 0.45), (0.0, 0.785), (0.40, 0.820), (1.00, 0.835), (1.80, 0.862), (2.30, 0.930), (2.70, 0.938), (3.50, 0.90)],
    glass_side=[(0.44, 1.62, 0.55, 0.05), (1.66, 1.97, 0.05, 0.14)], rear_pillar=0.040, rail_in=0.040,
    front_lean=[(0.135, 0.02), (0.28, 0.0), (0.42, 0.0), (0.490, 0.03)], rear_lean=[(0.14, 0.14), (0.34, 0.06), (0.55, 0.0), (0.75, 0.05), (0.945, 0.12)],
    wheel_style="5_spoke", paint_hex="EBB414", paint_metallic=0.30, paint_roughness=0.24, rim_hex="1B1D21", accent_hex="1B1D21", use_carbon=True,
)

if __name__ == "__main__":
    run("53", "Kamui", SPEC, dress, __file__, slack=0.0030)
