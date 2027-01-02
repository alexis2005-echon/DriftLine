"""58 Desperado: very low, very long American mid-engine racer for the road, gills behind the door (proportions: 2000s boutique hypercar)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import deck_lip, fix_side_window_spike, flat_handles, floor_strips, rounds, run
from skin_builder import oval, shape

L, FO = 4.774, 0.970
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    fix_side_window_spike(k)
    # sides: three slanted gills behind the door, two holes in the sill
    for d, w in ((0.0, 0.0), (0.095, 0.0), (0.190, 0.03)):
        k.scoop(s([(1.700 + d, 0.350), (1.755 + d, 0.350), (1.895 + d + w, 0.665), (1.830 + d, 0.665)]), "side", (0.0, 0.05), cone=0.02)
    k.patch(s([(0.540, 0.165), (0.740, 0.165), (0.820, 0.285), (0.610, 0.285)]), "side", "Grille_Dark", off=0.004, cover=False)
    k.patch(s([(1.960, 0.175), (2.150, 0.175), (2.120, 0.285), (1.960, 0.285)]), "side", "Grille_Dark", off=0.004, cover=False)
    # nose: wide low mouth, two-cornered ducts beside it, a small nostril in the hood
    k.scoop([(0, 0.170), (0.500, 0.170), (0.470, 0.285), (0.360, 0.325), (0, 0.332)], "front", 0.08)
    k.scoop([(0.560, 0.235), (0.690, 0.235), (0.815, 0.330), (0.800, 0.390), (0.540, 0.385), (0.480, 0.345)], "front", 0.05)
    k.patch(t([(0, -0.33), (0.090, -0.33), (0.130, -0.25), (0, -0.25)]), "top", "Grille_Dark", off=0.004, cover=False)
    # lamps: a big dark teardrop under clear glass that climbs the fender, three round lights in it
    k.patch([(0.490, 0.500), (0.740, 0.530), (0.890, 0.585), (0.945, 0.655), (0.890, 0.697), (0.740, 0.678), (0.580, 0.632)], "front", "Trim", off=0.004, cone=0.05)
    for x, z, r in ((0.628, 0.562, 0.042), (0.740, 0.590, 0.044), (0.850, 0.632, 0.044)):
        k.patch(oval(x, z, r, r, 7), "front", "Head_Lamp", off=0.009, cone=0.05)
    k.block([(0, F + 0.94, 1.000), (0.125, F + 0.94, 1.000), (0.100, F + 0.96, 1.036), (0, F + 0.96, 1.036)], [(0, F + 1.60, 0.990), (0.100, F + 1.60, 0.990), (0.090, F + 1.42, 1.062), (0, F + 1.42, 1.062)], k.paint)
    k.patch([(0, 1.006), (0.100, 1.006), (0.085, 1.030), (0, 1.030)], "front", "Grille_Dark", off=0.030, cover=False)
    # tail (sheet): two round lamps a side in a dark oval, slats between them, a deep black middle with four pipes
    k.patch([(0.560, 0.632), (0.895, 0.632), (0.905, 0.740), (0.870, 0.770), (0.615, 0.770), (0.560, 0.750)], "rear", "Trim", off=0.004, cone=0.30)
    for x in (0.655, 0.818):
        k.patch(oval(x, 0.705, 0.066, 0.062, 9), "rear", "Rim", off=0.007, cone=0.05)
        k.patch(oval(x, 0.705, 0.052, 0.048, 9), "rear", "Tail_Lamp", off=0.010, cone=0.05)
    k.patch([(0, 0.630), (0.545, 0.630), (0.545, 0.745), (0, 0.750)], "rear", "Grille_Dark", off=0.004)
    k.patch([(0, 0.180), (0.560, 0.180), (0.540, 0.335), (0.450, 0.540), (0.360, 0.572), (0, 0.572)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.370), (0.205, 0.370), (0.205, 0.530), (0, 0.530)], "rear", k.paint, off=0.008, cover=False)
    rounds(k, "rear", [(0.300, 0.420), (0.405, 0.420)], 0.038, "Grille_Dark", ring="Rim", n=7)
    k.scoop([(0.600, 0.375), (0.730, 0.375), (0.870, 0.450), (0.900, 0.560), (0.540, 0.565)], "rear", 0.05)
    deck_lip(k, 0.800, k.paint, rise=0.055, run=0.26, n=3)
    k.splitter(0.05, "Trim")
    k.skirt(0.012, k.paint, height=0.05)
    flat_handles(k)
    k.side(2, mirror_z=0.080)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.990, WB=2.700, FO=FO, R=0.335, rim=0.262, T=0.290, sill=0.125, nose=0.408, cowl=(0.24, 0.745), header=(0.82, 0.975), peak=1.045, rhead=(-0.86, 0.995), gend=(0.22, 0.834), tail=0.832,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.006, sweep=(0.37, 0.12), front_pow=4.2, rear_pow=3.4, shoulder=0.026, belt_in=0.080, roof_crown=0.034, bow_front=0.28, bow_rear=0.02, crease=34.0, arch_r=0.362, arch_z=0.330,
    profile=[(-0.97, 0.408), (-0.78, 0.475), (-0.58, 0.572), (-0.38, 0.650), (-0.18, 0.698), (0.0, 0.724), (0.24, 0.745), (0.42, 0.815), (0.62, 0.898), (0.82, 0.975), (1.02, 1.022), (1.25, 1.046), (1.50, 1.032), (1.84, 0.995), (2.12, 0.942), (2.42, 0.885), (2.65, 0.842), (3.00, 0.833), (3.45, 0.832), (3.804, 0.832)],
    plan=[(-0.97, 0.895), (-0.68, 0.930), (-0.38, 0.968), (0.0, 0.982), (0.45, 0.942), (1.10, 0.948), (1.90, 0.970), (2.50, 0.988), (2.80, 0.988), (3.30, 0.960), (3.804, 0.925)],
    belts=[(-0.97, 0.400), (-0.68, 0.560), (-0.38, 0.690), (0.0, 0.758), (0.45, 0.745), (1.00, 0.742), (1.60, 0.765), (2.10, 0.785), (2.70, 0.800), (3.30, 0.795), (3.804, 0.785)],
    crowns=[(-0.97, 0.004), (-0.5, 0.030), (0.0, 0.036), (0.5, 0.010), (2.0, 0.010), (2.70, 0.020), (3.804, 0.010)],
    rails=[(-0.97, 0.52), (-0.1, 0.60), (0.24, 0.670), (0.82, 0.555), (1.25, 0.530), (1.84, 0.540), (2.65, 0.545), (3.804, 0.50)],
    cabins=[(-0.97, 0.78), (0.24, 0.705), (0.55, 0.728), (1.60, 0.718), (2.10, 0.690), (2.70, 0.650), (3.804, 0.58)],
    feet=[(-0.97, 0.40), (0.24, 0.735), (0.55, 0.748), (1.20, 0.775), (1.70, 0.795), (2.10, 0.815), (2.70, 0.828), (3.804, 0.81)],
    glass_side=[(0.64, 1.62, 0.40, -0.09), (1.67, 2.24, -0.09, -0.44)], rear_pillar=0.045, rear_round=0.03, rail_in=0.040,
    front_lean=[(0.135, 0.04), (0.20, 0.07), (0.36, 0.03), (0.425, 0.05)], rear_lean=[(0.145, 0.09), (0.25, 0.06), (0.45, 0.03), (0.65, 0.0), (0.832, 0.05)],
    wheel_style="5_spoke", paint_hex="CC1E1A", paint_metallic=0.30, paint_roughness=0.22, rim_hex="D4D8DC", use_carbon=True,
)

if __name__ == "__main__":
    run("58", "Desperado", SPEC, dress, __file__, slack=0.0030)
