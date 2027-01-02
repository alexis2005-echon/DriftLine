"""64 Supremo: beaked hybrid hypercar with a black canopy, the engine bay under a tapering glass spine (proportions: 2013 Italian hybrid)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import run, fix_side_window_spike, flat_handles, floor_strips, flush_tail, front_lamp, plate, rounds
from skin_builder import oval, shape

L, FO = 4.702, 1.210
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    fix_side_window_spike(k)
    # sides: the deep wedge that opens under the haunch and runs forward along the door
    k.scoop(s([(1.15, 0.325), (2.26, 0.500), (2.22, 0.580), (1.95, 0.755), (1.78, 0.650)]), "side", (0.01, 0.13), cone=0.02)
    # nose: two mouths either side of the beak, each with a turning vane and a slanted outer duct; slot behind the hood flap
    k.scoop([(0.055, 0.205), (0.455, 0.205), (0.440, 0.400), (0.070, 0.400)], "front", 0.09)
    k.scoop([(0.515, 0.205), (0.740, 0.205), (0.640, 0.410), (0.490, 0.400)], "front", 0.07)
    k.patch([(0.455, 0.205), (0.515, 0.205), (0.490, 0.400), (0.440, 0.400)], "front", "Trim", off=0.003, cover=False)
    k.scoop(t([(0, -0.74), (0.17, -0.70), (0.21, -0.56), (0, -0.60)]), "top", 0.05)
    # head lamps (photo): slim triangle that climbs the fender to a point; projector low and inside, light strip up the outer edge
    front_lamp(k, [(0.600, 0.490), (0.790, 0.505), (0.935, 0.690), (0.930, 0.775), (0.860, 0.735)],
               [(0.655, 0.505), (0.735, 0.512), (0.765, 0.560), (0.715, 0.560)], [(0.790, 0.535), (0.815, 0.560), (0.920, 0.700), (0.917, 0.755), (0.895, 0.735)])
    # black canopy: roof and windscreen pillars
    k.roof(k.accent, y0=F + 0.78, y1=F + 1.56, inset=-0.03)
    k.patch(t([(0.515, 0.36), (0.66, 0.28), (0.60, 0.80), (0.47, 0.80)]), "top", k.accent, off=0.005, cone=0.05, cover=False)
    # tail (sheet): one ring lamp each side, mesh across, twin pipes outboard over a carbon diffuser
    k.scoop([(0, 0.480), (0.800, 0.480), (0.850, 0.610), (0, 0.650)], "rear", 0.05)
    c = (0.735, 0.725)
    flush_tail(k, oval(*c, 0.096, 0.088, 10), oval(*c, 0.084, 0.076, 10))
    plate(k, oval(*c, 0.048, 0.044, 8), "rear", "Trim", off=0.009)
    k.patch([(0, 0.150), (0.86, 0.150), (0.90, 0.420), (0.52, 0.430), (0.44, 0.360), (0, 0.360)], "rear", "Carbon", cover=False)
    rounds(k, "rear", [(0.655, 0.345), (0.785, 0.345)], 0.040, "Grille_Dark", ring="Rim")
    k.box((0.28, k.y1 - 0.06, 0.225), (0.018, 0.16, 0.15), "Carbon")
    k.lip(0.70, rise=0.016, run=0.10)
    k.splitter(0.02, "Carbon")
    flat_handles(k)
    k.side(2, mirror_z=0.150)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.992, WB=2.650, FO=FO, R=0.346, rim=0.262, T=0.290, sill=0.135, arch_z=0.328, nose=0.420, cowl=(-0.04, 0.765), header=(0.82, 1.066), peak=1.116, rhead=(-0.78, 1.036), gend=(0.47, 0.826), tail=0.800,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.008, sweep=(0.40, 0.17), front_pow=1.8, rear_pow=2.8, shoulder=0.022, belt_in=0.090, roof_crown=0.038, bow_front=0.34, bow_rear=0.02, crease=36.0,
    profile=[(-1.21, 0.405), (-1.00, 0.498), (-0.71, 0.578), (-0.35, 0.655), (-0.04, 0.735), (0.25, 0.835), (0.55, 0.952), (0.82, 1.060), (1.05, 1.103), (1.28, 1.112), (1.55, 1.090), (1.87, 1.036), (2.25, 0.958), (2.65, 0.880), (3.10, 0.828), (3.49, 0.800)],
    plan=[(-1.21, 0.810), (-0.80, 0.890), (-0.50, 0.945), (-0.25, 0.975), (0.50, 0.960), (1.50, 0.945), (2.20, 0.965), (2.65, 0.988), (3.10, 0.965), (3.49, 0.860)],
    belts=[(-1.21, 0.370), (-0.95, 0.500), (-0.60, 0.645), (-0.30, 0.682), (0.05, 0.730), (0.50, 0.735), (1.10, 0.725), (1.70, 0.775), (2.20, 0.850), (2.65, 0.862), (3.10, 0.825), (3.49, 0.790)],
    crowns=[(-1.21, 0.006), (-0.6, 0.022), (0.0, 0.022), (0.6, 0.006), (2.0, 0.006), (2.65, 0.022), (3.49, 0.004)],
    rails=[(-1.21, 0.48), (-0.3, 0.52), (-0.04, 0.580), (0.82, 0.545), (1.30, 0.500), (1.87, 0.380), (3.12, 0.175), (3.49, 0.16)],
    cabins=[(-1.21, 0.78), (0.0, 0.730), (0.50, 0.700), (1.30, 0.650), (1.80, 0.560), (2.40, 0.450), (3.07, 0.330), (3.49, 0.32)],
    feet=[(-1.21, 0.38), (0.0, 0.775), (0.55, 0.765), (1.00, 0.785), (1.35, 0.825), (1.60, 0.880), (1.90, 0.930), (2.40, 0.890), (3.07, 0.830), (3.49, 0.79)],
    glass_side=[(0.56, 1.62, 0.36, -0.10, 0.0, 0.0)], rear_pillar=0.030, rear_round=0.03, rail_in=0.040,
    front_lean=[(0.135, 0.02), (0.20, 0.0), (0.34, 0.0), (0.405, 0.04)], rear_lean=[(0.14, 0.12), (0.34, 0.02), (0.58, 0.0), (0.80, 0.03)],
    wheel_style="5_spoke", paint_hex="CC1816", paint_metallic=0.28, paint_roughness=0.20, rim_hex="4A4D52", accent_hex="16181C", use_carbon=True,
)

if __name__ == "__main__":
    run("64", "Supremo", SPEC, dress, __file__, slack=0.0022)
