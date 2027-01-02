"""244 Libeccio: teardrop cabin with a scoop and a shark fin down its back, three round eyes a side, four pipes in one ring (proportions: 2009 Italian V12 special)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import fix_side_window_spike, flat_handles, floor_strips, run, strip
from skin_builder import Vector, oval, shape

L, FO = 4.435, 1.000
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    acc = k.accent
    fix_side_window_spike(k)
    # sides: a red line over the sill, the intake under its rear half
    strip(k, s([(0.440, 0.350), (1.450, 0.420), (2.310, 0.490)]), "side", 0.022, acc, off=0.005)
    k.scoop(s([(1.480, 0.392), (1.640, 0.392), (2.040, 0.215), (1.780, 0.205)]), "side", (0.01, 0.07), cone=0.02)
    # nose: bare carbon wedge down the hood, a mesh mouth on either side of the keel, fins at the corners
    k.patch(t([(0, -0.900), (0.075, -0.880), (0.330, -0.330), (0.430, -0.060), (0, -0.130)]), "top", "Carbon", off=0.005, cone=0.2)
    strip(k, t([(0.090, -0.875), (0.345, -0.325), (0.445, -0.060)]), "top", 0.024, acc, off=0.007)
    k.scoop([(0.050, 0.180), (0.745, 0.182), (0.690, 0.285), (0.400, 0.312), (0.050, 0.320)], "front", 0.07)
    q = lambda h: [(0.740, F - 0.66, 0.300 + h), (0.820, F - 0.70, 0.300 + h), (0.985, F - 0.42, 0.360 + h), (0.900, F - 0.40, 0.360 + h)]
    k.block(q(0), q(0.014), "Carbon")
    # lamps: two large rounds and a small one below, in a dark clover
    k.patch([(0.500, 0.525), (0.530, 0.465), (0.625, 0.410), (0.690, 0.415), (0.790, 0.490), (0.815, 0.560), (0.775, 0.625), (0.700, 0.628), (0.570, 0.598), (0.515, 0.575)], "front", "Trim", off=0.004, cone=0.05)
    for x, z, r, n in ((0.578, 0.528, 0.056, 8), (0.732, 0.556, 0.056, 8), (0.655, 0.452, 0.031, 7)):
        k.patch(oval(x, z, r, r, n), "front", "Rim", off=0.008, cone=0.05, cover=False)
        k.patch(oval(x, z, r * 0.74, r * 0.74, n - 2), "front", "Head_Lamp", off=0.012, cone=0.05, cover=False)
    k.patch(t([(0.745, 0.190), (0.865, 0.190), (0.850, 0.390), (0.765, 0.390)]), "top", "Grille_Dark", off=0.004, cover=False)
    # roof: scoop from the windscreen back, engine under glass, shark fin to the wing
    k.block([(0, F + 0.90, 1.100), (0.215, F + 0.90, 1.085), (0.180, F + 0.93, 1.196), (0, F + 0.93, 1.212)], [(0, F + 1.98, 0.930), (0.110, F + 1.98, 0.930), (0.080, F + 1.94, 1.050), (0, F + 1.94, 1.062)], "Carbon")
    for m in (1, -1):
        k.solid.append([[Vector((m * x, F + y, z)) for x, y, z in ((0, 0.898, 1.122), (0.192, 0.898, 1.108), (0.166, 0.922, 1.184), (0, 0.922, 1.198))][::m], "Grille_Dark", True])
    k.patch(t([(0, 2.020), (0.300, 2.040), (0.235, 2.540), (0, 2.560)]), "top", "Trim", off=0.005, cone=0.2)
    k.patch(t([(0.030, 2.060), (0.270, 2.070), (0.210, 2.510), (0.030, 2.525)]), "top", "Car_Glass", off=0.010, cone=0.2, cover=False)
    d = lambda y: k.at("top", 0.0, F + y)[0].z - 0.02
    k.block([(-0.012, F + 1.92, 0.920), (0.012, F + 1.92, 0.920), (0.012, F + 1.92, 1.050), (-0.012, F + 1.92, 1.050)], [(-0.012, F + 3.16, d(3.16)), (0.012, F + 3.16, d(3.16)), (0.012, F + 3.16, 1.030), (-0.012, F + 3.16, 1.030)], "Carbon", mirror=False)
    # tail: dark recess, three round lamps stacked at each end, mesh, four pipes in a ring
    k.patch([(0, 0.395), (0.800, 0.390), (0.845, 0.500), (0.800, 0.690), (0.720, 0.738), (0, 0.745)], "rear", "Trim", off=0.004, cone=0.05)
    k.patch([(0.135, 0.470), (0.560, 0.500), (0.545, 0.635), (0.135, 0.655)], "rear", "Grille_Dark", off=0.008, cone=0.05, cover=False)
    for x, z, r, n in ((0.672, 0.678, 0.036, 8), (0.702, 0.584, 0.050, 8), (0.738, 0.468, 0.050, 8)):
        k.patch(oval(x, z, r, r, n), "rear", "Rim", off=0.008, cone=0.05, cover=False)
        k.patch(oval(x, z, r * 0.80, r * 0.80, n), "rear", "Tail_Lamp", off=0.012, cone=0.05, cover=False)
    half = lambda r, c=0.580: [(x, z) for x, z in ((0, c - r), (r * 0.60, c - r * 0.80), (r * 0.96, c - r * 0.30), (r * 0.96, c + r * 0.30), (r * 0.60, c + r * 0.80), (0, c + r))]
    k.patch(half(0.122), "rear", "Rim", off=0.014, cover=False)
    k.patch(half(0.106), "rear", "Trim", off=0.018, cover=False)
    for z in (0.543, 0.617):
        k.patch(oval(0.040, z, 0.033, 0.033, 7), "rear", "Rim", off=0.022, cover=False)
        k.patch(oval(0.040, z, 0.024, 0.024, 6), "rear", "Grille_Dark", off=0.026, cover=False)
    k.patch([(0, 0.150), (0.640, 0.150), (0.700, 0.250), (0.620, 0.350), (0, 0.345)], "rear", "Carbon", off=0.004)
    for x in (0.16, 0.40, 0.62):
        k.box((x, k.y1 - 0.12, 0.215), (0.018, 0.22, 0.16), "Carbon")
    k.wing(F + 3.260, 1.110, 0.900, 0.300, "Carbon", posts=(0.300,), post_y=F + 3.130, tilt=0.10, plate=0.15, plate_mat="Carbon")
    k.splitter(0.050, "Carbon", lip=acc)
    k.skirt(0.016, "Carbon", height=0.06)
    flat_handles(k)
    k.side(2, mirror="Carbon", mirror_z=0.150)
    floor_strips(k)


SPEC = shape(
    L=L, W=2.055, WB=2.730, FO=FO, R=0.340, rim=0.262, T=0.300, sill=0.135, nose=0.360, cowl=(0.02, 0.755), header=(0.82, 1.116), peak=1.150, rhead=(-0.86, 0.985), gend=(-0.40, 0.890), tail=0.800,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.004, sweep=(0.32, 0.12), front_pow=1.9, rear_pow=2.6, shoulder=0.026, belt_in=0.085, roof_crown=0.034, bow_front=0.34, bow_rear=0.0, crease=36.0, arch_r=0.362, arch_z=0.330, rear_glass=False,
    profile=[(-1.00, 0.360), (-0.88, 0.430), (-0.68, 0.535), (-0.48, 0.618), (-0.28, 0.680), (0.02, 0.755), (0.22, 0.862), (0.42, 0.960), (0.62, 1.046), (0.82, 1.116), (1.02, 1.146), (1.18, 1.142), (1.42, 1.096), (1.62, 1.042), (1.87, 0.975), (2.10, 0.926), (2.33, 0.888), (2.70, 0.862), (3.05, 0.835), (3.435, 0.800)],
    plan=[(-1.00, 0.820), (-0.62, 0.890), (-0.38, 0.932), (0.0, 0.956), (0.40, 0.966), (0.65, 0.930), (1.15, 0.896), (1.50, 0.930), (1.90, 0.976), (2.30, 1.015), (2.70, 1.023), (3.05, 1.018), (3.20, 0.970), (3.435, 0.885)],
    belts=[(-1.00, 0.335), (-0.62, 0.520), (-0.38, 0.650), (0.0, 0.757), (0.40, 0.705), (0.90, 0.702), (1.50, 0.748), (2.00, 0.805), (2.40, 0.840), (2.73, 0.850), (3.10, 0.830), (3.435, 0.765)],
    crowns=[(-1.00, 0.004), (-0.4, 0.028), (0.0, 0.038), (0.45, 0.008), (1.6, 0.010), (2.2, 0.030), (2.73, 0.050), (3.10, 0.040), (3.435, 0.016)],
    rails=[(-1.00, 0.44), (0.02, 0.560), (0.40, 0.495), (0.82, 0.410), (1.30, 0.400), (1.70, 0.380), (2.00, 0.340), (2.40, 0.290), (2.80, 0.240), (3.435, 0.22)],
    cabins=[(-1.00, 0.72), (0.02, 0.635), (0.50, 0.672), (1.10, 0.678), (1.50, 0.605), (1.85, 0.490), (2.30, 0.380), (2.80, 0.300), (3.435, 0.28)],
    feet=[(-1.00, 0.345), (0.02, 0.752), (0.50, 0.755), (1.00, 0.796), (1.50, 0.862), (1.85, 0.912), (2.30, 0.895), (2.73, 0.888), (3.10, 0.855), (3.435, 0.80)],
    glass_side=[(0.64, 1.46, 0.40, -0.10), (1.52, 1.84, -0.10, -0.24)], rear_pillar=0.045, rear_round=0.03, rail_in=0.034,
    front_lean=[(0.145, 0.02), (0.21, 0.05), (0.30, 0.02), (0.360, 0.0)], rear_lean=[(0.155, 0.09), (0.26, 0.03), (0.40, 0.0), (0.60, 0.06), (0.800, 0.13)],
    wheel_style="multi_spoke", paint_hex="EEF0F2", paint_metallic=0.20, paint_roughness=0.22, rim_hex="A4A9B0", accent_hex="C8141C", use_carbon=True,
)

if __name__ == "__main__":
    run("244", "Libeccio", SPEC, dress, __file__, slack=0.0032)
