"""243 Paragon: three seats, one roof scoop, a narrow tear of a cabin and twelve cylinders (proportions: 1990s British road car of Le Mans fame)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import fix_side_window_spike, flat_handles, floor_strips, projector, rounds, run
from skin_builder import Vector, oval, shape

L, FO = 4.287, 0.960
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    acc = k.accent
    fix_side_window_spike(k)
    # sides: the long channel that starts behind the front wheel and runs down through the door
    k.scoop(s([(0.460, 0.535), (1.000, 0.262), (1.130, 0.285), (0.800, 0.475)]), "side", (0.0, 0.05), mat="Trim", cone=0.02)
    # nose: two oval-ended ducts far out, a slim indicator over each
    k.scoop([(0.325, 0.212), (0.365, 0.165), (0.735, 0.162), (0.785, 0.210), (0.740, 0.262), (0.375, 0.266)], "front", 0.06)
    k.patch([(0.405, 0.343), (0.640, 0.343), (0.660, 0.358), (0.640, 0.374), (0.405, 0.374)], "front", acc, off=0.005, cone=0.05)
    # lamps: an upright bowl under clear glass, wider and higher outside, two round lenses
    projector(k, [(0.425, 0.435), (0.690, 0.452), (0.765, 0.492), (0.820, 0.590), (0.690, 0.606), (0.485, 0.580)], ((0.545, 0.510, 0.040), (0.685, 0.532, 0.044)), n=8)
    # roof: the scoop over the centre seat, a pane on each side of the spine behind it
    k.block([(0, F + 0.96, 1.060), (0.180, F + 0.96, 1.050), (0.155, F + 0.98, 1.128), (0, F + 0.98, 1.138)], [(0, F + 1.60, 1.090), (0.180, F + 1.60, 1.090), (0.155, F + 1.55, 1.140), (0, F + 1.55, 1.148)], k.paint)
    for m in (1, -1):
        k.solid.append([[Vector((m * x, F + y, z)) for x, y, z in ((0, 0.956, 1.085), (0.160, 0.956, 1.078), (0.140, 0.970, 1.118), (0, 0.970, 1.128))][::m], "Grille_Dark", True])
    k.patch(t([(0.225, 1.600), (0.430, 1.640), (0.490, 1.900), (0.520, 2.400), (0.470, 2.500), (0.235, 2.600)]), "top", "Trim", off=0.005, cone=0.1)
    k.patch(t([(0.240, 1.640), (0.415, 1.670), (0.465, 1.900), (0.495, 2.390), (0.455, 2.460), (0.250, 2.555)]), "top", "Car_Glass", off=0.010, cone=0.1, cover=False)
    k.patch(t([(0, 2.870), (0.225, 2.870), (0.225, 3.060), (0, 3.060)]), "top", "Grille_Dark", off=0.004, cover=False)
    # tail: black mesh band with two round lamps at each end, rows of slots, pipes in a dark box
    k.patch([(0, 0.615), (0.630, 0.615), (0.715, 0.650), (0.745, 0.715), (0.715, 0.775), (0.640, 0.797), (0, 0.800)], "rear", "Grille_Dark", off=0.004, cone=0.05)
    k.patch(oval(0.515, 0.708, 0.064, 0.064, 10), "rear", "Tail_Lamp", off=0.009, cone=0.05)
    k.patch(oval(0.655, 0.708, 0.064, 0.064, 10), "rear", "Tail_Lamp", off=0.009, cone=0.05)
    k.patch(oval(0.655, 0.708, 0.036, 0.036, 7), "rear", acc, off=0.013, cone=0.05, cover=False)
    for z in (0.498, 0.550):
        for a, b in ((0.040, 0.355), (0.440, 0.690)):
            k.patch([(a, z - 0.014), (b, z - 0.014), (b, z + 0.014), (a, z + 0.014)], "rear", "Grille_Dark", off=0.004, cone=0.05, cover=False)
    k.patch([(0, 0.160), (0.560, 0.160), (0.470, 0.290), (0.465, 0.425), (0, 0.430)], "rear", "Trim", off=0.004)
    rounds(k, "rear", [(0.145, 0.350), (0.240, 0.350)], 0.036, "Grille_Dark", ring="Rim", n=7)
    k.splitter(0.015, "Trim")
    k.skirt(0.006, k.paint, height=0.04)
    flat_handles(k)
    k.side(2, mirror_z=0.090)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.820, WB=2.718, FO=FO, R=0.325, rim=0.246, T=0.265, sill=0.140, nose=0.345, cowl=(-0.10, 0.690), header=(0.85, 1.058), peak=1.142, rhead=(-1.00, 1.112), gend=(0.02, 0.914), tail=0.885,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.004, sweep=(0.34, 0.15), front_pow=2.8, rear_pow=3.5, shoulder=0.026, belt_in=0.085, roof_crown=0.034, bow_front=0.34, bow_rear=0.0, crease=36.0, arch_r=0.346, arch_z=0.322, rear_glass=False,
    profile=[(-0.96, 0.345), (-0.82, 0.418), (-0.72, 0.464), (-0.52, 0.552), (-0.32, 0.625), (-0.10, 0.690), (0.10, 0.772), (0.30, 0.852), (0.60, 0.965), (0.85, 1.058), (1.10, 1.112), (1.30, 1.136), (1.50, 1.138), (1.72, 1.112), (2.00, 1.072), (2.30, 1.004), (2.55, 0.945), (2.74, 0.914), (3.00, 0.893), (3.327, 0.885)],
    plan=[(-0.96, 0.800), (-0.60, 0.858), (-0.35, 0.895), (0.0, 0.906), (0.50, 0.902), (1.50, 0.904), (2.30, 0.906), (2.718, 0.906), (3.00, 0.898), (3.327, 0.848)],
    belts=[(-0.96, 0.320), (-0.60, 0.495), (-0.35, 0.635), (0.0, 0.730), (0.40, 0.722), (1.00, 0.732), (1.70, 0.762), (2.30, 0.805), (2.718, 0.818), (3.327, 0.808)],
    crowns=[(-0.96, 0.004), (-0.4, 0.030), (0.0, 0.052), (0.5, 0.008), (1.8, 0.008), (2.718, 0.028), (3.327, 0.012)],
    rails=[(-0.96, 0.46), (-0.10, 0.580), (0.40, 0.540), (0.85, 0.455), (1.30, 0.460), (1.72, 0.475), (2.74, 0.500), (3.327, 0.50)],
    cabins=[(-0.96, 0.72), (-0.10, 0.660), (0.50, 0.690), (1.20, 0.695), (1.65, 0.688), (2.05, 0.655), (2.74, 0.580), (3.327, 0.56)],
    feet=[(-0.96, 0.33), (-0.10, 0.715), (0.30, 0.745), (0.60, 0.766), (1.30, 0.812), (1.90, 0.850), (2.30, 0.876), (2.74, 0.876), (3.327, 0.85)],
    glass_side=[(0.54, 1.58, 0.46, -0.12), (1.64, 2.08, -0.12, -0.38)], rear_pillar=0.045, rear_round=0.03, rail_in=0.036,
    front_lean=[(0.150, 0.06), (0.21, 0.02), (0.29, 0.0), (0.345, 0.02)], rear_lean=[(0.160, 0.09), (0.28, 0.07), (0.45, 0.03), (0.62, 0.0), (0.885, 0.04)],
    wheel_style="5_spoke", paint_hex="7F868E", paint_metallic=0.55, paint_roughness=0.24, rim_hex="C9CED4", accent_hex="E07A12", use_carbon=True,
)

if __name__ == "__main__":
    run("243", "Paragon", SPEC, dress, __file__, slack=0.0030)
