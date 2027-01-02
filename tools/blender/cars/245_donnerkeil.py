"""245 Donnerkeil: ten-cylinder supercar with its hard roof on, mesh humps over the engine, a small raised blade (proportions: 2004 German carbon roadster)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import fix_side_window_spike, flat_handles, floor_strips, rounds, run
from skin_builder import oval, shape

L, FO = 4.613, 0.980
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    fix_side_window_spike(k)
    # sides: the intake inside the sweep behind the door, a dark vent low in front of the rear wheel
    k.scoop(s([(1.560, 0.372), (1.740, 0.455), (1.870, 0.650), (1.890, 0.735), (1.720, 0.735)]), "side", (0.01, 0.13), cone=0.02)
    k.patch(s([(1.940, 0.150), (2.245, 0.150), (2.245, 0.245), (2.030, 0.215)]), "side", "Grille_Dark", off=0.004, cover=False)
    # nose: mesh mouth between two big ducts
    k.scoop([(0, 0.222), (0.325, 0.226), (0.375, 0.365), (0, 0.368)], "front", 0.07)
    k.scoop([(0.462, 0.232), (0.580, 0.236), (0.670, 0.282), (0.712, 0.345), (0.702, 0.390), (0.476, 0.386)], "front", 0.06)
    # lamps: a dark leaf that leans outwards up the fender, two round lenses
    k.patch([(0.485, 0.556), (0.680, 0.562), (0.790, 0.630), (0.822, 0.710), (0.775, 0.762), (0.680, 0.776), (0.570, 0.715), (0.500, 0.632)], "front", "Trim", off=0.004, cone=0.05)
    for x, z, r in ((0.625, 0.638, 0.042), (0.735, 0.672, 0.047)):
        k.patch(oval(x, z, r, r, 8), "front", "Rim", off=0.007, cone=0.05, cover=False)
        k.patch(oval(x, z, r * 0.76, r * 0.76, 7), "front", "Head_Lamp", off=0.010, cone=0.05, cover=False)
    # behind the roof: dark slot, then a mesh hump over each bank of cylinders
    k.patch(t([(0, 1.770), (0.470, 1.770), (0.470, 1.930), (0, 1.930)]), "top", "Car_Glass", off=0.006, cone=0.1)
    k.patch(t([(0.050, 2.050), (0.475, 2.050), (0.440, 2.480), (0.300, 2.840), (0.060, 2.930)]), "top", "Grille_Dark", off=0.005, cone=0.1, cover=False)
    # tail: dark wedge lamps, pipes in a long recess, deep diffuser
    k.patch([(0.500, 0.640), (0.800, 0.640), (0.860, 0.690), (0.720, 0.752), (0.540, 0.765)], "rear", "Trim", off=0.004, cone=0.10)
    k.patch([(0.522, 0.654), (0.648, 0.654), (0.648, 0.744), (0.555, 0.751)], "rear", "Tail_Lamp", off=0.009, cone=0.10)
    k.patch([(0.664, 0.654), (0.792, 0.654), (0.830, 0.688), (0.715, 0.738), (0.664, 0.742)], "rear", "Tail_Lamp", off=0.009, cone=0.10)
    k.patch([(0, 0.385), (0.600, 0.385), (0.612, 0.450), (0.570, 0.560), (0, 0.565)], "rear", "Grille_Dark", off=0.004, cone=0.05)
    k.patch([(0, 0.420), (0.250, 0.420), (0.250, 0.530), (0, 0.530)], "rear", "Trim", off=0.008, cover=False)
    rounds(k, "rear", [(0.370, 0.470)], 0.046, "Grille_Dark", ring="Rim", n=9)
    k.patch([(0, 0.155), (0.600, 0.155), (0.690, 0.215), (0.680, 0.330), (0.600, 0.370), (0, 0.366)], "rear", "Carbon", off=0.004)
    for x in (0.16, 0.34, 0.54):
        k.box((x, k.y1 - 0.13, 0.225), (0.018, 0.22, 0.16), "Carbon")
    k.wing(F + 3.190, 0.905, 0.520, 0.200, k.paint, posts=(0.420,), post_y=F + 3.130, tilt=0.14, post_mat="Trim")
    k.splitter(0.045, "Trim")
    k.skirt(0.010, k.paint, height=0.06)
    flat_handles(k)
    k.side(2, mirror_z=0.095)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.921, WB=2.730, FO=FO, R=0.352, rim=0.272, T=0.290, sill=0.140, nose=0.490, cowl=(0.28, 0.848), header=(0.97, 1.142), peak=1.168, rhead=(-1.00, 1.130), gend=(-0.60, 0.955), tail=0.700,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.006, sweep=(0.44, 0.34), front_pow=2.9, rear_pow=3.7, shoulder=0.022, belt_in=0.070, roof_crown=0.034, bow_front=0.34, bow_rear=0.0, crease=36.0, arch_r=0.384, arch_z=0.350, rear_glass=False,
    profile=[(-0.98, 0.490), (-0.87, 0.552), (-0.67, 0.642), (-0.47, 0.716), (-0.27, 0.780), (-0.07, 0.818), (0.28, 0.848), (0.50, 0.930), (0.73, 1.040), (0.97, 1.142), (1.15, 1.164), (1.40, 1.168), (1.73, 1.130), (1.95, 1.010), (2.13, 0.975), (2.45, 0.942), (2.73, 0.928), (3.08, 0.893), (3.28, 0.810), (3.45, 0.745), (3.633, 0.700)],
    plan=[(-0.98, 0.835), (-0.62, 0.875), (-0.37, 0.918), (0.0, 0.936), (0.60, 0.918), (1.50, 0.928), (2.30, 0.950), (2.73, 0.956), (3.05, 0.950), (3.30, 0.905), (3.633, 0.865)],
    belts=[(-0.98, 0.460), (-0.62, 0.625), (-0.37, 0.742), (0.0, 0.802), (0.50, 0.800), (1.20, 0.800), (1.80, 0.828), (2.30, 0.858), (2.73, 0.868), (3.08, 0.835), (3.30, 0.755), (3.633, 0.665)],
    crowns=[(-0.98, 0.004), (-0.4, 0.016), (0.0, 0.022), (0.5, 0.006), (1.8, 0.008), (2.73, 0.020), (3.633, 0.008)],
    rails=[(-0.98, 0.52), (-0.1, 0.62), (0.28, 0.660), (0.97, 0.530), (1.40, 0.500), (1.73, 0.490), (2.13, 0.500), (2.73, 0.500), (3.633, 0.48)],
    cabins=[(-0.98, 0.78), (0.28, 0.692), (0.65, 0.722), (1.60, 0.706), (1.95, 0.675), (2.73, 0.620), (3.633, 0.56)],
    feet=[(-0.98, 0.47), (0.28, 0.840), (0.65, 0.852), (1.10, 0.856), (1.60, 0.880), (1.95, 0.900), (2.45, 0.912), (2.73, 0.905), (3.08, 0.870), (3.633, 0.685)],
    glass_side=[(0.76, 1.64, 0.36, -0.04)], rear_pillar=0.050, rear_round=0.02, rail_in=0.034,
    front_lean=[(0.150, 0.02), (0.22, 0.05), (0.37, 0.02), (0.490, 0.0)], rear_lean=[(0.160, 0.10), (0.35, 0.07), (0.50, 0.03), (0.60, 0.03), (0.700, 0.07)],
    wheel_style="5_spoke", paint_hex="B4B9BD", paint_metallic=0.50, paint_roughness=0.22, rim_hex="B9BEC4", use_carbon=True,
)

if __name__ == "__main__":
    run("245", "Donnerkeil", SPEC, dress, __file__, slack=0.0030)
