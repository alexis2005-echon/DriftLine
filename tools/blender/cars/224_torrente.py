"""224 Torrente: box-flared rally hatch, four round lamps in one dark mask, tilted roof blade (proportions: early-90s Italian rally hatch)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_C import fix_side_window_spike, one_tip, places
from skin_builder import oval, run_skin_car, shape

L, FO = 3.900, 0.775
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s, t = places(F)
    # the mask: full-width dark panel, fine mesh in the middle, two round lamps each side
    k.patch([(0, 0.560), (0.715, 0.560), (0.725, 0.650), (0.690, 0.750), (0, 0.750)], "front", "Grille_Dark")
    k.patch([(0, 0.742), (0.690, 0.742), (0.690, 0.752), (0, 0.752)], "front", "Rim", off=0.014, cover=False)
    for x in (0.465, 0.630):
        k.patch(oval(x, 0.650, 0.082, 0.080, 10), "front", "Rim", off=0.014)
        k.patch(oval(x, 0.650, 0.070, 0.068, 10), "front", "Head_Lamp", off=0.020)
    k.patch([(0, 0.390), (0.345, 0.390), (0.345, 0.505), (0, 0.505)], "front", "Grille_Dark")
    k.lamp([(0.370, 0.420), (0.725, 0.420), (0.725, 0.505), (0.370, 0.505)], [(0.383, 0.432), (0.600, 0.432), (0.600, 0.493), (0.383, 0.493)])
    k.scoop([(0, 0.260), (0.600, 0.265), (0.600, 0.365), (0, 0.365)], "front", 0.05)
    k.splitter(0.020, k.paint)
    # two rows of hood louvres
    k.patch(t([(0, -0.52), (0.38, -0.52), (0.38, -0.40), (0, -0.40)]), "top", "Grille_Dark")
    k.patch(t([(0, 0.00), (0.42, 0.02), (0.43, 0.15), (0, 0.13)]), "top", "Grille_Dark")
    k.vent(s([(2.20, 0.890), (2.50, 0.890), (2.24, 1.215), (2.18, 1.215)]), "Trim")
    k.vent(s([(0.40, 0.535), (2.10, 0.535), (2.10, 0.546), (0.40, 0.546)]), "Trim", off=0.004)
    k.tail([(0.565, 0.600), (0.775, 0.600), (0.770, 0.720), (0.745, 0.845), (0.595, 0.845)], [(0.580, 0.614), (0.762, 0.614), (0.758, 0.685), (0.584, 0.685)], [(0.585, 0.700), (0.757, 0.700), (0.735, 0.832), (0.606, 0.832)])
    k.patch([(0, 0.690), (0.34, 0.690), (0.36, 0.845), (0, 0.845)], "rear", "Trim")
    k.patch([(0, 0.560), (0.84, 0.560), (0.84, 0.570), (0, 0.570)], "rear", "Trim", off=0.004, cover=False)
    k.valance(0.280, 0.62)
    one_tip(k, 0.60, 0.270, 0.050)
    k.wing(F + 2.50, 1.350, 0.560, 0.190, k.paint, posts=(0.38,), post_y=F + 2.38, tilt=0.30)
    k.side(4)


SPEC = shape(
    L=L, FO=FO, belt=(0.8, 0.8, 0.8, 0.8, 0.8),
    W=1.770, WB=2.480, R=0.305, rim=0.222, T=0.225, sill=0.160, nose=0.755, cowl=(0.28, 0.900), header=(0.97, 1.285), peak=1.345, rhead=(-0.04, 1.300), gend=(0.44, 1.000), tail=0.900,
    kind="sedan", boxy=True, flare=0.030, sweep=(0.10, 0.08), rear_pillar=0.060, bow_front=0.12, end_rise=0.055,
    profile=[(-0.775, 0.745), (-0.50, 0.812), (-0.31, 0.850), (0.0, 0.888), (0.28, 0.900), (0.62, 1.095), (0.97, 1.285), (1.20, 1.325), (1.50, 1.345), (2.00, 1.335), (2.44, 1.300), (2.68, 1.155), (2.92, 1.000), (3.05, 0.930), (3.125, 0.905)],
    plan=[(-0.775, 0.775), (-0.35, 0.838), (0.0, 0.848), (0.40, 0.812), (1.55, 0.808), (2.10, 0.832), (2.48, 0.842), (2.90, 0.825), (3.125, 0.790)],
    belts=[(-0.775, 0.700), (-0.40, 0.778), (0.0, 0.812), (0.50, 0.812), (1.50, 0.828), (2.50, 0.850), (3.00, 0.862), (3.125, 0.862)],
    crowns=[(-0.775, 0.010), (0.0, 0.026), (0.5, 0.006), (2.0, 0.002), (3.125, 0.004)],
    rails=[(-0.775, 0.54), (0.0, 0.64), (0.35, 0.700), (0.97, 0.575), (1.60, 0.560), (2.44, 0.560), (2.92, 0.620), (3.125, 0.62)],
    glass_side=[(0.56, 1.42, 0.45, 0.06), (1.52, 2.14, 0.06, 0.0)], rail_in=0.040,
    front_lean=[(0.20, 0.07), (0.36, 0.03), (0.52, 0.0), (0.56, 0.06), (0.745, 0.09)], rear_lean=[(0.21, 0.06), (0.36, 0.0), (0.55, 0.0), (0.60, 0.05), (0.90, 0.07)],
    wheel_style="multi_spoke", paint_hex="E8B81A", paint_metallic=0.22, paint_roughness=0.30, rim_hex="E2E4E6",
)

if __name__ == "__main__":
    run_skin_car("224", "Torrente", "Tier_C", SPEC, dress, __file__)
