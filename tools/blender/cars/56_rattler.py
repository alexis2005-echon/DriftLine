"""56 Rattler: ten-cylinder track weapon, hood as long as the rest, a wing like a picnic table (proportions: 2016 American track car)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import bar, fix_side_window_spike, flat_handles, floor_strips, rounds, run, strip
from skin_builder import oval, shape

L, FO = 4.463, 0.880
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    acc = k.accent
    fix_side_window_spike(k)
    # sides: the gill that sweeps down behind the front wheel, the exhaust in the sill
    k.scoop(s([(0.440, 0.640), (0.600, 0.630), (0.900, 0.310), (0.790, 0.300)]), "side", (0.08, 0.02), cone=0.02)
    rounds(k, "side", [(F + 1.96, 0.245)], 0.040, "Grille_Dark", ring="Rim", n=8)
    # nose (photo): low wide mouth with an upright bar, one broad black band over the car, slots beside it
    k.scoop([(0, 0.300), (0.400, 0.310), (0.480, 0.410), (0.400, 0.478), (0, 0.488)], "front", 0.08)
    bar(k, 0.0, 0.020, 0.300, 0.486, acc, n=1)
    for a, b in ((-0.84, 0.74), (1.43, 2.22), (3.13, 3.50)):
        w0, w1 = (0.240, 0.300) if a < 0 else (0.280, 0.260)
        k.patch(t([(0, a), (w0, a), (w1, b), (0, b)]), "top", acc, off=0.005, cone=0.2)
    for y in (-0.32, -0.12, 0.08):
        k.patch(t([(0.345, y), (0.500, y + 0.05), (0.500, y + 0.11), (0.345, y + 0.07)]), "top", "Grille_Dark", off=0.005, cover=False)
    # lamps (photo): a dark cat's eye that climbs the fender, two projectors, a light line along its lower edge
    k.patch([(0.500, 0.555), (0.600, 0.532), (0.860, 0.570), (0.915, 0.690), (0.850, 0.738), (0.680, 0.672)], "front", "Trim", off=0.004, cone=0.05)
    for x, z, r in ((0.660, 0.608, 0.033), (0.775, 0.650, 0.037)):
        k.patch(oval(x, z, r, r, 6), "front", "Head_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.540, 0.556), (0.620, 0.549), (0.835, 0.585), (0.885, 0.690)], "front", 0.014, "Head_Lamp", off=0.009, cone=0.05)
    for z in (0.300, 0.395):        # dive planes on the corners of the bumper
        q = lambda h: [(0.700, F - 0.72, z + h), (0.790, F - 0.77, z + h), (0.958, F - 0.46, z + 0.055 + h), (0.890, F - 0.44, z + 0.055 + h)]
        k.block(q(0), q(0.014), "Carbon")
    # tail (sheet): half-round lamps, two panes each, a slot under them, a deep diffuser with fins
    k.patch([(0.420, 0.742), (0.850, 0.742), (0.850, 0.800), (0.770, 0.855), (0.620, 0.880), (0.485, 0.865), (0.415, 0.790)], "rear", "Trim", off=0.004, cone=0.05)
    k.patch([(0.445, 0.760), (0.625, 0.760), (0.625, 0.860), (0.498, 0.847), (0.442, 0.787)], "rear", "Tail_Lamp", off=0.009, cone=0.05)
    k.patch([(0.645, 0.760), (0.828, 0.760), (0.828, 0.792), (0.760, 0.836), (0.645, 0.857)], "rear", "Tail_Lamp", off=0.009, cone=0.05)
    k.patch([(0.350, 0.668), (0.830, 0.668), (0.830, 0.700), (0.370, 0.700)], "rear", "Grille_Dark", off=0.004, cone=0.05)
    k.patch([(0, 0.500), (0.260, 0.500), (0.260, 0.620), (0, 0.620)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.150), (0.800, 0.150), (0.800, 0.360), (0.760, 0.400), (0, 0.400)], "rear", "Carbon", off=0.004)
    for x in (0.0, 0.29, 0.58):
        k.box((x, k.y1 - 0.06, 0.215), (0.018, 0.26, 0.19), "Carbon", mirror=x > 0)
    k.wing(F + 3.48, 1.300, 0.93, 0.32, "Carbon", posts=(0.46,), post_y=F + 3.28, plate=0.20, plate_mat="Carbon", tilt=0.10)
    k.splitter(0.11, "Carbon", half=0.86)
    k.skirt(0.026, "Carbon", height=0.07)
    flat_handles(k)
    k.side(2, mirror_z=0.100)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.941, WB=2.510, FO=FO, R=0.348, rim=0.262, T=0.305, sill=0.135, nose=0.560, cowl=(0.80, 0.882), header=(1.42, 1.180), peak=1.240, rhead=(-0.27, 1.205), gend=(0.60, 0.975), tail=0.960,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", flare=0.006, sweep=(0.38, 0.22), front_pow=2.4, rear_pow=2.8, shoulder=0.026, belt_in=0.085, roof_crown=0.052, bow_front=0.24, bow_rear=0.05, crease=34.0,
    profile=[(-0.88, 0.560), (-0.70, 0.650), (-0.50, 0.718), (-0.30, 0.766), (-0.10, 0.804), (0.20, 0.842), (0.50, 0.866), (0.80, 0.882), (1.10, 1.042), (1.42, 1.180), (1.62, 1.228), (1.85, 1.240), (2.05, 1.232), (2.24, 1.205), (2.60, 1.108), (2.90, 1.022), (3.11, 0.972), (3.30, 0.958), (3.583, 0.962)],
    plan=[(-0.88, 0.835), (-0.62, 0.895), (-0.38, 0.930), (0.0, 0.960), (0.45, 0.935), (1.20, 0.905), (1.80, 0.920), (2.30, 0.955), (2.51, 0.964), (2.90, 0.952), (3.25, 0.915), (3.583, 0.855)],
    belts=[(-0.88, 0.520), (-0.62, 0.635), (-0.38, 0.725), (0.0, 0.792), (0.45, 0.785), (1.00, 0.785), (1.80, 0.810), (2.30, 0.872), (2.60, 0.898), (3.10, 0.890), (3.583, 0.875)],
    crowns=[(-0.88, 0.004), (-0.5, 0.030), (0.0, 0.052), (0.5, 0.030), (1.0, 0.008), (1.8, 0.010), (2.51, 0.045), (3.583, 0.020)],
    rails=[(-0.88, 0.50), (-0.2, 0.58), (0.80, 0.680), (1.42, 0.570), (1.85, 0.530), (2.24, 0.515), (3.11, 0.500), (3.583, 0.49)],
    cabins=[(-0.88, 0.76), (0.80, 0.755), (1.40, 0.765), (2.00, 0.745), (2.50, 0.690), (3.11, 0.620), (3.583, 0.61)],
    feet=[(-0.88, 0.51), (0.80, 0.822), (1.40, 0.840), (2.00, 0.872), (2.40, 0.945), (2.80, 0.962), (3.11, 0.945), (3.583, 0.93)],
    glass_side=[(1.10, 2.00, 0.46, 0.02), (2.05, 2.36, 0.02, -0.16)], rear_pillar=0.040, rear_round=0.07, rail_in=0.040, rear_taper=0.03,
    front_lean=[(0.14, 0.02), (0.26, 0.0), (0.42, 0.01), (0.560, 0.07)], rear_lean=[(0.16, 0.08), (0.40, 0.0), (0.60, 0.02), (0.80, 0.05), (0.960, 0.07)],
    wheel_style="multi_spoke", paint_hex="F08C0C", paint_metallic=0.26, paint_roughness=0.24, rim_hex="1B1D21", accent_hex="1A1C20", use_carbon=True,
)

if __name__ == "__main__":
    run("56", "Rattler", SPEC, dress, __file__, slack=0.0030)
