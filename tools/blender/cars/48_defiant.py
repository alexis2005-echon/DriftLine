"""48 Defiant: two-tonne retro muscle coupe: inset mouth, flat deck (proportions: 2008 big muscle coupe)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape
from extra_A import fix_side_window_spike, floor_strips, lamp, ring_lamp, side_floor, slim

L, FO = 5.023, 0.966
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # nose: one dark inset band with two lamps a side and a framed grille
    k.patch([(0, 0.575), (0.800, 0.570), (0.870, 0.620), (0.870, 0.690), (0.810, 0.742), (0, 0.758)], "front", "Trim", cone=-0.1)
    k.patch([(0, 0.605), (0.455, 0.605), (0.455, 0.715), (0, 0.722)], "front", "Grille_Dark", off=0.012)
    # a bright frame round each half of the grille, two ring lamps a side: lit ring, dark bowl, lit middle
    k.patch([(0.025, 0.615), (0.440, 0.615), (0.440, 0.710), (0.025, 0.713)], "front", k.accent, off=0.016)
    k.patch([(0.037, 0.627), (0.428, 0.627), (0.428, 0.698), (0.037, 0.701)], "front", "Grille_Dark", off=0.020)
    for x, r in ((0.562, 0.068), (0.747, 0.074)):
        ring_lamp(k, x, 0.662, [(r, k.accent), (r * 0.88, "Head_Lamp"), (r * 0.66, "Trim"), (r * 0.40, "Head_Lamp")], "front", 9, cone=-0.1, off=0.011)
    k.scoop([(0, 0.325), (0.420, 0.325), (0.470, 0.375), (0.445, 0.435), (0, 0.445)], "front", 0.05)
    ring_lamp(k, 0.630, 0.325, [(0.050, "Trim"), (0.028, "Head_Lamp")], "front", 7, cone=-0.05)
    k.patch(t([(0.33, -0.25), (0.39, -0.15), (0.56, -0.01), (0.54, -0.11)]), "top", "Grille_Dark")
    k.shut(s([(-0.66, 0.800), (-0.49, 0.400)]))
    k.vent(s([(-0.56, 0.590), (-0.41, 0.590), (-0.41, 0.640), (-0.56, 0.640)]), "Trim")
    k.vent(s([(0.42, 0.175), (2.54, 0.175), (2.54, 0.225), (0.42, 0.225)]), "Trim")
    # tail (the later car of the photo): split in two, each half a red frame like the ones in the grille
    lamp(k, [(0, 0.632), (0.795, 0.632), (0.865, 0.690), (0.868, 0.755), (0.810, 0.818), (0, 0.824)],
         ("Tail_Lamp", [(0.050, 0.655), (0.785, 0.655), (0.838, 0.700), (0.838, 0.752), (0.795, 0.800), (0.050, 0.805)]),
         ("Trim", [(0.084, 0.688), (0.770, 0.688), (0.800, 0.712), (0.800, 0.745), (0.777, 0.768), (0.084, 0.772)]), view="rear", cone=-0.1)
    k.plate(0.375, 0.190, 0.145)
    k.patch([(0, 0.190), (0.66, 0.190), (0.66, 0.300), (0, 0.300)], "rear", "Trim", off=0.014, cone=-0.9)
    k.patch([(0.305, 0.270), (0.620, 0.270), (0.640, 0.370), (0.290, 0.370)], "rear", k.accent, off=0.018, cone=-0.5)
    k.patch([(0.322, 0.284), (0.605, 0.284), (0.620, 0.354), (0.308, 0.354)], "rear", "Grille_Dark", off=0.022, cone=-0.5)
    k.lip(0.72, "Trim", rise=0.030, run=0.14)
    k.splitter(0.045, thick=0.035)
    slim(k)
    k.side(2)
    fix_side_window_spike(k)
    floor_strips(k)
    side_floor(k)


SPEC = shape(
    L=L, W=1.960, WB=2.946, FO=FO, R=0.352, rim=0.290, T=0.260, sill=0.180, nose=0.790, cowl=(0.48, 0.970), header=(1.20, 1.280), peak=1.340, rhead=(-0.35, 1.307), gend=(0.22, 1.050), tail=0.940,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", flare=0.004, sweep=(0.20, 0.11), front_pow=2.4, rear_pow=3.2, shoulder=0.012, belt_in=0.045, roof_crown=0.050, bow_front=0.20, bow_rear=-0.02, crease=30.0, tuck=0.04,
    profile=[(-0.966, 0.790), (-0.85, 0.835), (-0.65, 0.883), (-0.35, 0.928), (-0.05, 0.950), (0.48, 0.970), (0.65, 1.022), (0.85, 1.122), (1.05, 1.217), (1.20, 1.280), (1.45, 1.328), (1.90, 1.340), (2.30, 1.336), (2.596, 1.307), (2.85, 1.217), (3.05, 1.128), (3.166, 1.050), (3.35, 1.033), (3.65, 1.006), (4.057, 0.940)],
    plan=[(-0.966, 0.905), (-0.50, 0.930), (0.0, 0.946), (0.60, 0.960), (1.50, 0.967), (2.50, 0.976), (3.20, 0.967), (3.60, 0.945), (4.057, 0.900)],
    belts=[(-0.966, 0.745), (-0.60, 0.805), (0.0, 0.845), (0.70, 0.862), (2.00, 0.880), (2.50, 0.925), (2.946, 0.950), (3.60, 0.930), (4.057, 0.880)],
    crowns=[(-0.966, 0.010), (0.0, 0.030), (0.5, 0.030), (1.5, 0.0), (2.946, 0.020), (4.057, 0.014)],
    rails=[(-0.966, 0.62), (-0.1, 0.70), (0.48, 0.790), (1.20, 0.710), (1.70, 0.690), (2.596, 0.690), (3.166, 0.760), (4.057, 0.74)],
    cabins=[(-0.966, 0.87), (0.48, 0.885), (1.00, 0.880), (2.40, 0.880), (3.166, 0.860), (4.057, 0.83)],
    feet=[(-0.966, 0.75), (0.48, 0.905), (1.00, 0.925), (2.00, 0.940), (2.45, 1.000), (3.166, 1.000), (4.057, 0.90)],
    glass_side=[(0.84, 2.07, 0.58, -0.07), (2.12, 2.52, -0.07, -0.28)], rail_in=0.045, rear_pillar=0.050, rear_taper=0.06,
    front_lean=[(0.20, 0.14), (0.38, 0.03), (0.54, 0.0), (0.66, 0.05), (0.790, 0.045)], rear_lean=[(0.20, 0.16), (0.40, 0.08), (0.64, 0.0), (0.80, 0.03), (0.940, 0.060)],
    wheel_style="multi_spoke", paint_hex="CF221E", paint_metallic=0.24, paint_roughness=0.26, accent_hex="C9CDD2", accent_metallic=0.6, rim_hex="1C1E22",
)

if __name__ == "__main__":
    run_skin_car("48", "Defiant", "Tier_A", SPEC, dress, __file__)
