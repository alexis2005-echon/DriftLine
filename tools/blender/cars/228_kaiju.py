"""228 Kaiju: blunt-nosed turbo coupe with four round tail lamps (proportions: R32-era)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import oval, run_skin_car, shape
from extra_B import bar, fix_side_window_spike, flat_handles, floor_strips, flush_tail, front_lamp, pipes, seam, uprights

L, FO = 4.545, 0.945
F = -L / 2 + FO      # front axle; side and top places below count from it


def dress(k):
    floor_strips(k)
    fix_side_window_spike(k)
    k.grille([(0, 0.560), (0.285, 0.562), (0.305, 0.655), (0, 0.660)], "Trim")
    bar(k, 0, 0.29, 0.602, 0.614, "Rim")
    front_lamp(k, [(0.305, 0.555), (0.660, 0.555), (0.785, 0.578), (0.670, 0.660), (0.325, 0.658)])
    k.scoop([(0, 0.255), (0.330, 0.255), (0.350, 0.455), (0, 0.455)], "front", 0.05)
    k.patch([(0.525, 0.290), (0.670, 0.290), (0.690, 0.395), (0.525, 0.395)], "front", "Grille_Dark")
    flush_tail(k, oval(0.430, 0.735, 0.080, 0.078, 10), oval(0.430, 0.735, 0.066, 0.064, 9))
    flush_tail(k, oval(0.640, 0.735, 0.074, 0.074, 10), oval(0.640, 0.735, 0.060, 0.060, 9))
    k.plate(0.415, 0.20, 0.130)
    seam(k, [(0, 0.625), (0.77, 0.625)])
    k.patch([(0, 0.205), (0.640, 0.205), (0.620, 0.325), (0, 0.325)], "rear", "Grille_Dark")
    pipes(k, [0.440], 0.275, 0.052)
    uprights(k, 0.600, (3.10, 3.37), (3.25, 3.44), 1.050, k.paint)
    k.wing(F + 3.345, 1.058, 0.66, 0.24, k.paint, tilt=0.14)
    k.splitter(0.006, z=0.166, thick=0.050)
    k.skirt(0.006, k.paint)
    flat_handles(k)
    k.side(2)


SPEC = shape(
    L=L, FO=FO, belt=(0.8,) * 5,
    W=1.755, WB=2.615, R=0.318, rim=0.232, T=0.235, sill=0.180, nose=0.620, cowl=(0.46, 0.905), header=(1.10, 1.248), peak=1.308, rhead=(-0.345, 1.272), gend=(0.335, 0.978), tail=0.915,
    flare=0.004, sweep=(0.24, 0.08), front_pow=2.6, rear_pow=3.0, shoulder=0.040, belt_in=0.130, rail_in=0.040, creases=[F + 2.97], rear_pillar=0.05, rear_round=0.08, end_rise=0.040,
    profile=[(-0.945, 0.620), (-0.82, 0.672), (-0.70, 0.718), (-0.44, 0.785), (0.0, 0.855), (0.46, 0.905), (0.89, 1.135), (1.10, 1.248), (1.35, 1.295), (1.70, 1.308), (2.05, 1.300), (2.27, 1.272), (2.60, 1.140), (2.97, 0.968), (3.20, 0.955), (3.42, 0.938), (3.60, 0.915)],
    plan=[(-0.945, 0.785), (-0.68, 0.828), (-0.36, 0.864), (-0.20, 0.873), (0.30, 0.873), (0.62, 0.846), (1.90, 0.845), (2.15, 0.864), (2.48, 0.873), (2.76, 0.873), (2.98, 0.865), (3.29, 0.835), (3.60, 0.775)],
    belts=[(-0.945, 0.575), (-0.50, 0.690), (0.0, 0.765), (0.60, 0.828), (1.50, 0.862), (2.40, 0.892), (3.00, 0.905), (3.60, 0.860)],
    crowns=[(-0.945, 0.008), (0.0, 0.020), (0.6, 0.006), (2.0, 0.0), (3.60, 0.010)],
    rails=[(-0.945, 0.46), (0.0, 0.60), (0.46, 0.690), (1.10, 0.540), (1.70, 0.510), (2.27, 0.500), (2.88, 0.640), (3.60, 0.61)],
    glass_side=[(0.68, 1.88, 0.56, -0.10), (1.95, 2.40, -0.10, -0.38)],
    front_lean=[(0.18, 0.080), (0.30, 0.044), (0.40, 0.0), (0.50, 0.025), (0.62, 0.090)], rear_lean=[(0.20, 0.110), (0.30, 0.067), (0.40, 0.022), (0.60, 0.0), (0.66, 0.045), (0.80, 0.067), (0.915, 0.105)],
    wheel_style="5_spoke", paint_hex="565B62", paint_metallic=0.50, paint_roughness=0.28, rim_hex="C9CCD0",
)

if __name__ == "__main__":
    run_skin_car("228", "Kaiju", "Tier_B", SPEC, dress, __file__)
