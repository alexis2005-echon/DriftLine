"""249 Valborg: low-drag V8 hypercar: wraparound visor, glazed spine and twin fins in place of a wing (proportions: 2020 long-tail hypercar)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import oval, run_skin_car, shape

L, FO = 4.476, 0.930
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # sides: the duct cut into the haunch, with a slit that leads into it
    k.scoop(s([(1.83, 0.285), (1.95, 0.320), (2.08, 0.460), (2.21, 0.640), (1.86, 0.520)]), "side", (0.03, 0.10))
    k.vent(s([(1.42, 0.478), (1.85, 0.500), (1.85, 0.528), (1.42, 0.490)]))
    # the visor: dark A-pillars join windscreen and side glass
    k.patch(t([(0.30, 0.66), (0.48, 0.62), (0.58, 0.20), (0.72, 0.36), (0.77, 0.80), (0.66, 1.05), (0.50, 1.02), (0.42, 0.80), (0.30, 0.74)]), "top", "Trim", off=0.006, cover=False)
    k.patch(t([(0.49, 0.58), (0.60, 0.32), (0.69, 0.44), (0.64, 0.70), (0.50, 0.68)]), "top", "Car_Glass", off=0.010, cover=False)
    # nose: dark lower mask, centre inlet, corner ducts
    k.patch([(0, 0.130), (0.97, 0.130), (0.97, 0.290), (0.76, 0.365), (0.36, 0.300), (0, 0.300)], "front", "Trim", cone=-0.1)
    k.patch([(0, 0.185), (0.34, 0.185), (0.34, 0.275), (0, 0.275)], "front", "Grille_Dark", off=0.013)
    k.patch([(0.57, 0.230), (0.68, 0.230), (0.70, 0.310), (0.58, 0.300)], "front", "Grille_Dark", off=0.013)
    k.eye([(0.740, 0.560), (0.805, 0.560), (0.880, 0.670), (0.880, 0.790), (0.755, 0.695)], (), 0.012)
    k.vent(t([(0.69, -0.27), (0.855, -0.16), (0.855, 0.16), (0.775, 0.26)]), view="top")
    # glazed spine from the roof to the tail, a fin on either side of it
    k.patch(t([(0, 1.00), (0.15, 1.02), (0.175, 1.15), (0.175, 2.95), (0.15, 3.18), (0, 3.20)]), "top", "Trim", cone=0.05)
    for a, b, w0, w1 in ((1.08, 1.65, 0.140, 0.145), (1.88, 2.41, 0.140, 0.120), (2.52, 2.87, 0.095, 0.080)):
        k.patch(t([(0, a), (w0, a), (w1, b), (0, b)]), "top", "Car_Glass", off=0.014, cone=0.05, cover=False)
    lo = lambda y, x: k.at("top", x, F + y)[0].z - 0.01
    k.block([(0.215, F + 2.00, lo(2.00, 0.22)), (0.235, F + 2.00, lo(2.00, 0.22)), (0.265, F + 2.72, lo(2.72, 0.25)), (0.245, F + 2.72, lo(2.72, 0.25))],
            [(0.220, F + 2.06, 1.050), (0.230, F + 2.06, 1.050), (0.280, F + 2.93, 1.050), (0.265, F + 2.93, 1.050)], "Carbon")
    # tail: slim wraparound lamps, tall dark diffuser, one central exhaust
    k.patch([(0, 0.125), (0.74, 0.125), (0.90, 0.300), (0.86, 0.500), (0, 0.520)], "rear", "Trim")
    k.eye([(0.540, 0.667), (0.600, 0.627), (0.895, 0.620), (0.925, 0.660), (0.830, 0.725), (0.670, 0.712)], (), 0.010, rear=True)
    k.tail(None, [(0.40, 0.400), (0.54, 0.400), (0.54, 0.420), (0.40, 0.420)])
    k.grille([(0, 0.130), (0.52, 0.130), (0.60, 0.330), (0, 0.330)], view="rear", upright=(0.13, 0.38), bar_mat="Trim")
    k.tips([0.0], 0.560, 0.075, sides=8)
    k.splitter(0.08, "Carbon", thick=0.018)
    k.skirt(0.010, "Carbon", height=0.04)
    k.side(2, mirror="Carbon", mirror_z=0.10)


SPEC = shape(
    L=L, W=1.970, WB=2.700, FO=FO, R=0.343, rim=0.262, T=0.290, sill=0.125, nose=0.390, cowl=(0.02, 0.765), header=(0.62, 1.050), peak=1.135, rhead=(-0.80, 1.085), gend=(0.50, 0.840), tail=0.680,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.004, sweep=(0.36, 0.13), front_pow=3.4, rear_pow=4.0, shoulder=0.022, belt_in=0.085, roof_crown=0.060, bow_front=0.42, bow_rear=0.0, crease=36.0, rear_glass=False, pillar=0.030,
    profile=[(-0.93, 0.385), (-0.85, 0.440), (-0.65, 0.545), (-0.45, 0.630), (-0.25, 0.700), (0.02, 0.765), (0.25, 0.880), (0.45, 0.982), (0.62, 1.052), (0.85, 1.118), (1.20, 1.140), (1.55, 1.128), (1.90, 1.085), (2.20, 1.030), (2.55, 0.950), (2.95, 0.855), (3.25, 0.770), (3.546, 0.690)],
    plan=[(-0.93, 0.900), (-0.55, 0.975), (-0.25, 0.984), (1.20, 0.964), (2.00, 0.974), (2.60, 0.984), (3.10, 0.955), (3.35, 0.890), (3.546, 0.820)],
    belts=[(-0.93, 0.360), (-0.65, 0.545), (-0.35, 0.690), (0.0, 0.782), (0.35, 0.735), (1.10, 0.765), (1.90, 0.825), (2.70, 0.845), (3.15, 0.800), (3.546, 0.670)],
    crowns=[(-0.93, 0.008), (0.0, 0.016), (0.6, 0.004), (2.0, 0.006), (2.70, 0.020), (3.546, 0.006)],
    rails=[(-0.93, 0.56), (-0.2, 0.62), (0.02, 0.640), (0.62, 0.500), (1.20, 0.455), (1.90, 0.400), (2.70, 0.330), (3.546, 0.30)],
    cabins=[(-0.93, 0.80), (0.02, 0.790), (0.60, 0.735), (1.20, 0.700), (1.90, 0.640), (2.70, 0.520), (3.546, 0.45)],
    feet=[(-0.93, 0.36), (0.02, 0.765), (0.90, 0.780), (1.70, 0.850), (2.20, 0.885), (2.70, 0.860), (3.546, 0.68)],
    glass_side=[(0.82, 1.72, 0.17, -0.02, 0.0, 0.010)], rail_in=0.030,
    front_lean=[(0.125, 0.02), (0.20, 0.0), (0.30, 0.02), (0.385, 0.06)], rear_lean=[(0.13, 0.14), (0.36, 0.04), (0.55, 0.0), (0.69, 0.03)],
    wheel_style="5_spoke", paint_hex="DDE1E4", paint_metallic=0.24, paint_roughness=0.24, rim_hex="B9BDC2", use_carbon=True,
)

if __name__ == "__main__":
    run_skin_car("249", "Valborg", "Tier_S", SPEC, dress, __file__)
