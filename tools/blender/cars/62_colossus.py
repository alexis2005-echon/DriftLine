"""62 Colossus: low, round, enormously wide grand hypercar: horseshoe mouth, one sweep round the door, open engine between two bright scoops (proportions: Veyron-era)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import fix_side_window_spike, flat_handles, floor_strips, projector, run, sunk
from skin_builder import Vector, oval, shape

L, FO = 4.462, 0.940
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    fix_side_window_spike(k)
    # sides: the deep intake inside the sweep behind the door, fuel cap above it
    k.scoop(s([(1.600, 0.400), (1.880, 0.440), (2.060, 0.600), (2.080, 0.710), (1.960, 0.785), (1.740, 0.785)]), "side", (0.01, 0.12), cone=0.02)
    k.patch([(F + 1.960 + y, 0.965 + z) for y, z in oval(0, 0, 0.065, 0.055, 7)], "side", "Rim", off=0.005, cone=0.05, cover=False)
    # nose: upright horseshoe with a bright frame, long soft-cornered ducts
    sunk(k, [(0, 0.232), (0.095, 0.235), (0.135, 0.285), (0.148, 0.400), (0.130, 0.500), (0.072, 0.556), (0, 0.566)], "front", 0.06, 0.010)
    k.patch([(0, 0.190), (0.115, 0.193), (0.172, 0.255), (0.190, 0.400), (0.168, 0.525), (0.098, 0.598), (0, 0.612)], "front", "Rim", off=0.010, cone=0.05)
    k.scoop([(0.290, 0.248), (0.700, 0.248), (0.775, 0.300), (0.770, 0.360), (0.700, 0.398), (0.330, 0.398), (0.280, 0.330)], "front", 0.05)
    # lamps: a flat bright bowl under clear glass, straight below, one long and two round lenses
    projector(k, [(0.395, 0.542), (0.812, 0.548), (0.818, 0.610), (0.765, 0.655), (0.455, 0.665)], ((0.530, 0.602, 0.036), (0.645, 0.602, 0.032), (0.745, 0.598, 0.026)), n=6)
    # engine in the open, a bright scoop on each side of it
    k.scoop(t([(0, 1.900), (0.270, 1.900), (0.270, 2.560), (0, 2.600)]), "top", 0.07)
    k.box((0, F + 2.230, 1.065), (0.200, 0.520, 0.060), "Rim", mirror=False)
    z = lambda y: k.at("top", 0.420, F + y)[0].z
    a, b, c = z(1.88), z(2.30), z(2.80)
    m0 = [(0.300, F + 1.880, a - 0.03), (0.545, F + 1.880, a - 0.05), (0.520, F + 1.880, 1.195), (0.320, F + 1.880, 1.224)]
    m1 = [(0.300, F + 2.300, b - 0.03), (0.540, F + 2.300, b - 0.05), (0.510, F + 2.300, 1.145), (0.325, F + 2.300, 1.172)]
    m2 = [(0.330, F + 2.800, c - 0.03), (0.500, F + 2.800, c - 0.05), (0.480, F + 2.800, c + 0.002), (0.350, F + 2.800, c + 0.006)]
    k.block(m0, m1, "Rim")
    k.block(m1, m2, "Rim")
    for m in (1, -1):
        k.solid.append([[Vector((m * x, F + 1.872, h)) for x, h in ((0.322, a + 0.012), (0.520, a + 0.000), (0.505, 1.182), (0.335, 1.207))][::m], "Grille_Dark", True])
    # tail (sheet): two round lamps a side, mesh band below them, one broad pipe in the middle
    k.patch([(0.330, 0.700), (0.600, 0.700), (0.640, 0.765), (0.600, 0.832), (0.330, 0.832), (0.300, 0.765)], "rear", "Trim", off=0.004, cone=0.10)
    for x in (0.390, 0.548):
        k.patch(oval(x, 0.766, 0.062, 0.058, 10), "rear", "Tail_Lamp", off=0.008, cone=0.10)
        k.patch(oval(x, 0.766, 0.030, 0.028, 6), "rear", "Trim", off=0.012, cone=0.10, cover=False)
    k.patch([(0, 0.525), (0.560, 0.525), (0.625, 0.560), (0.625, 0.640), (0.560, 0.672), (0, 0.675)], "rear", "Grille_Dark", off=0.004, cone=0.05)
    k.patch([(0, 0.165), (0.620, 0.170), (0.630, 0.435), (0.160, 0.435), (0.130, 0.500), (0, 0.505)], "rear", "Trim", off=0.004, cone=0.05)
    k.patch([(0, 0.270), (0.085, 0.275), (0.112, 0.320), (0.112, 0.430), (0.085, 0.475), (0, 0.480)], "rear", "Rim", off=0.009, cover=False)
    k.patch([(0, 0.320), (0.052, 0.320), (0.066, 0.340), (0.066, 0.425), (0.050, 0.440), (0, 0.440)], "rear", "Grille_Dark", off=0.014, cover=False)
    k.wing(F + 3.300, 1.085, 0.640, 0.270, k.paint, posts=(0.260,), post_y=F + 3.220, tilt=0.06, post_mat="Rim")
    k.splitter(0.02, "Trim")
    k.skirt(0.006, "Trim", height=0.04)
    flat_handles(k)
    k.side(2, handle="Rim", mirror_z=0.090)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.998, WB=2.710, FO=FO, R=0.352, rim=0.268, T=0.300, sill=0.140, nose=0.585, cowl=(0.10, 0.880), header=(0.84, 1.160), peak=1.214, rhead=(-0.90, 1.188), gend=(-0.83, 1.176), tail=0.855,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.006, sweep=(0.40, 0.31), front_pow=2.35, rear_pow=2.6, shoulder=0.026, belt_in=0.080, roof_crown=0.040, bow_front=0.32, bow_rear=0.0, crease=34.0, arch_r=0.386,
    profile=[(-0.94, 0.585), (-0.81, 0.612), (-0.61, 0.705), (-0.41, 0.783), (-0.21, 0.842), (0.10, 0.880), (0.29, 0.962), (0.49, 1.046), (0.69, 1.114), (0.84, 1.160), (1.09, 1.204), (1.40, 1.215), (1.65, 1.206), (1.81, 1.188), (2.10, 1.130), (2.45, 1.065), (2.78, 1.000), (3.10, 0.935), (3.30, 0.900), (3.522, 0.855)],
    plan=[(-0.94, 0.900), (-0.60, 0.955), (-0.40, 0.985), (0.0, 0.992), (0.35, 0.988), (0.60, 0.960), (1.30, 0.950), (2.05, 0.960), (2.40, 0.988), (2.71, 0.992), (3.05, 0.975), (3.522, 0.875)],
    belts=[(-0.94, 0.550), (-0.60, 0.685), (-0.40, 0.770), (0.0, 0.832), (0.45, 0.830), (1.20, 0.815), (1.80, 0.815), (2.30, 0.845), (2.71, 0.858), (3.10, 0.842), (3.522, 0.805)],
    crowns=[(-0.94, 0.004), (-0.4, 0.018), (0.0, 0.028), (0.5, 0.008), (1.8, 0.008), (2.71, 0.030), (3.522, 0.010)],
    rails=[(-0.94, 0.52), (-0.1, 0.62), (0.10, 0.690), (0.84, 0.645), (1.30, 0.625), (1.81, 0.625), (2.71, 0.630), (3.30, 0.620), (3.522, 0.60)],
    cabins=[(-0.94, 0.78), (0.10, 0.730), (0.50, 0.768), (1.00, 0.818), (1.60, 0.850), (2.10, 0.820), (2.71, 0.765), (3.10, 0.710), (3.522, 0.64)],
    feet=[(-0.94, 0.555), (0.10, 0.868), (0.50, 0.876), (1.20, 0.862), (1.70, 0.858), (2.30, 0.915), (2.71, 0.925), (3.10, 0.898), (3.522, 0.83)],
    glass_side=[(0.56, 1.62, 0.44, 0.12)], rear_pillar=0.050, rear_round=0.02, rail_in=0.040,
    front_lean=[(0.150, 0.0), (0.33, 0.0), (0.45, 0.045), (0.585, 0.13)], rear_lean=[(0.16, 0.09), (0.30, 0.04), (0.45, 0.0), (0.60, 0.01), (0.855, 0.09)],
    wheel_style="multi_spoke", paint_hex="14161A", paint_metallic=0.42, paint_roughness=0.20, rim_hex="D6DADF", rim_metallic=0.80, rim_roughness=0.18,
)

if __name__ == "__main__":
    run("62", "Colossus", SPEC, dress, __file__, slack=0.0035)
