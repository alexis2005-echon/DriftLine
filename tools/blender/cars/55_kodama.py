"""55 Kodama: front-engine V10 halo car, tight as a drum, duct behind the door, three pipes in a triangle (proportions: 2010 carbon supercar)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import fix_side_window_spike, flat_handles, floor_strips, rounds, run, seam, strip
from skin_builder import oval, shape

L, FO = 4.505, 0.970
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    fix_side_window_spike(k)
    # sides: the duct low behind the door, the dark ear at the end of the window
    k.scoop(s([(1.72, 0.240), (1.87, 0.240), (2.08, 0.510), (1.95, 0.515)]), "side", (0.01, 0.10), cone=0.02)
    k.patch(s([(1.90, 0.872), (2.12, 0.885), (2.11, 0.935), (2.00, 0.975)]), "side", "Grille_Dark", off=0.011, cone=0.05, cover=False)
    # nose (photo): mesh mouth, three-cornered ducts, the slot under the hood's edge, hood slits
    k.scoop([(0, 0.205), (0.400, 0.205), (0.440, 0.350), (0, 0.375)], "front", 0.08)
    k.scoop([(0.560, 0.405), (0.770, 0.230), (0.835, 0.235), (0.840, 0.460)], "front", 0.05)
    k.patch([(0, 0.556), (0.360, 0.572), (0.400, 0.590), (0, 0.574)], "front", "Trim", off=0.004, cone=0.05)
    k.scoop(t([(0.255, -0.18), (0.265, 0.03), (0.390, 0.12), (0.365, -0.04)]), "top", 0.03)
    # lamps (photo): a dark three-cornered lens lying back on the fender, two projectors and a blade of light along the top
    k.patch([(0.490, 0.568), (0.735, 0.556), (0.850, 0.600), (0.880, 0.708), (0.660, 0.668)], "front", "Trim", off=0.004, cone=0.05)
    for x, z, r in ((0.645, 0.604, 0.031), (0.755, 0.622, 0.040)):
        k.patch(oval(x, z, r, r, 6), "front", "Head_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.585, 0.630), (0.680, 0.659), (0.855, 0.692)], "front", 0.014, "Head_Lamp", off=0.009, cone=0.05)
    k.roof("Carbon")
    # tail: slim dark lamps with three round lights, wrapped round the corner, tall mesh outlets under them
    k.patch([(0.480, 0.858), (0.545, 0.778), (0.840, 0.778), (0.855, 0.858)], "rear", "Trim", off=0.004, cone=0.05)
    for x in (0.590, 0.680, 0.770):
        k.patch(oval(x, 0.818, 0.036, 0.032, 7), "rear", "Tail_Lamp", off=0.009, cone=0.05)
    k.scoop([(0.600, 0.450), (0.800, 0.450), (0.830, 0.745), (0.570, 0.745)], "rear", 0.05)
    k.patch([(0, 0.530), (0.250, 0.530), (0.250, 0.650), (0, 0.650)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.155), (0.720, 0.155), (0.720, 0.270), (0.480, 0.410), (0, 0.410)], "rear", "Carbon", off=0.004)
    rounds(k, "rear", [(0.058, 0.345), (0.0, 0.245)], 0.040, "Grille_Dark", ring="Rim", n=8)
    seam(k, [(0, 0.872), (0.470, 0.872)])
    k.splitter(0.03, "Trim")
    k.skirt(0.010, k.paint, height=0.06)
    flat_handles(k)
    k.side(2, mirror_z=0.110)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.895, WB=2.605, FO=FO, R=0.342, rim=0.264, T=0.270, sill=0.135, nose=0.590, cowl=(0.47, 0.872), header=(1.24, 1.155), peak=1.202, rhead=(-0.375, 1.158), gend=(0.58, 0.944), tail=0.915,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", flare=0.006, sweep=(0.35, 0.27), front_pow=2.6, rear_pow=3.2, shoulder=0.022, belt_in=0.075, roof_crown=0.034, bow_front=0.22, bow_rear=0.04, crease=34.0,
    profile=[(-0.97, 0.590), (-0.82, 0.642), (-0.72, 0.690), (-0.52, 0.750), (-0.32, 0.794), (-0.12, 0.826), (0.20, 0.856), (0.47, 0.872), (0.68, 0.950), (0.98, 1.066), (1.24, 1.155), (1.45, 1.194), (1.68, 1.203), (1.95, 1.192), (2.23, 1.158), (2.58, 1.089), (2.88, 1.017), (3.185, 0.944), (3.38, 0.917), (3.535, 0.915)],
    plan=[(-0.97, 0.835), (-0.67, 0.885), (-0.38, 0.915), (0.0, 0.935), (0.60, 0.925), (1.40, 0.920), (2.10, 0.930), (2.605, 0.940), (3.00, 0.925), (3.25, 0.905), (3.535, 0.860)],
    belts=[(-0.97, 0.560), (-0.67, 0.640), (-0.35, 0.740), (0.0, 0.785), (0.50, 0.790), (1.20, 0.795), (2.00, 0.825), (2.605, 0.862), (3.10, 0.868), (3.535, 0.868)],
    crowns=[(-0.97, 0.004), (-0.4, 0.014), (0.0, 0.020), (0.6, 0.006), (1.9, 0.010), (2.605, 0.045), (3.535, 0.016)],
    rails=[(-0.97, 0.52), (-0.3, 0.60), (0.47, 0.710), (1.24, 0.610), (1.70, 0.570), (2.23, 0.560), (3.185, 0.550), (3.535, 0.54)],
    cabins=[(-0.97, 0.76), (0.47, 0.780), (1.00, 0.800), (1.60, 0.790), (2.00, 0.770), (2.50, 0.725), (3.185, 0.670), (3.535, 0.66)],
    feet=[(-0.97, 0.55), (0.0, 0.80), (0.72, 0.832), (1.20, 0.848), (1.90, 0.872), (2.30, 0.940), (2.80, 0.950), (3.185, 0.920), (3.535, 0.90)],
    glass_side=[(0.78, 1.88, 0.50, 0.10), (1.92, 2.42, 0.10, -0.10, 0.03, 0.02)], rear_pillar=0.035, rear_round=0.04, rail_in=0.036,
    front_lean=[(0.14, 0.02), (0.30, 0.05), (0.45, 0.04), (0.590, 0.09)], rear_lean=[(0.155, 0.06), (0.34, 0.03), (0.50, 0.0), (0.70, 0.06), (0.915, 0.09)],
    wheel_style="multi_spoke", paint_hex="E2E6EA", paint_metallic=0.18, paint_roughness=0.24, rim_hex="4A4E55", use_carbon=True,
)

if __name__ == "__main__":
    run("55", "Kodama", SPEC, dress, __file__, slack=0.0030)
