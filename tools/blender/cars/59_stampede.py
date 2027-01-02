"""59 Stampede: modern fastback pony car, scowling slim lamps, three bars of light a side at the back (proportions: S550-era, later face)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import bar, deck_lip, fix_side_window_spike, flat_handles, floor_strips, rounds, run, strip
from skin_builder import oval, shape

L, FO = 4.789, 0.950
F = -L / 2 + FO      # front axle


def dress(k):
    t = lambda pts: [(x, F + y) for x, y in pts]
    fix_side_window_spike(k)
    # nose (photo): six-cornered mesh mouth, low second mouth, a light bar over a slanted duct at each corner
    k.scoop([(0, 0.520), (0.410, 0.520), (0.525, 0.605), (0.495, 0.705), (0.400, 0.742), (0, 0.750)], "front", 0.07)
    bar(k, 0.0, 0.500, 0.628, 0.645, "Trim", n=2)
    k.scoop([(0, 0.275), (0.400, 0.275), (0.470, 0.390), (0, 0.395)], "front", 0.06)
    k.scoop([(0.735, 0.270), (0.790, 0.270), (0.860, 0.440), (0.745, 0.440)], "front", 0.04)
    k.patch([(0.580, 0.458), (0.862, 0.462), (0.865, 0.512), (0.590, 0.502)], "front", "Trim", off=0.004, cone=0.05)
    k.patch([(0.600, 0.470), (0.850, 0.474), (0.852, 0.499), (0.606, 0.490)], "front", "Head_Lamp", off=0.009, cone=0.05)
    k.patch(t([(0.410, -0.26), (0.570, -0.20), (0.600, -0.10), (0.440, -0.15)]), "top", "Grille_Dark", off=0.004, cover=False)
    # lamps (photo): a slim dark scowl, low and pointed inside; three slanted bars, a projector, a line along the lower edge
    k.patch([(0.535, 0.742), (0.625, 0.662), (0.865, 0.672), (0.905, 0.765), (0.800, 0.788), (0.640, 0.762)], "front", "Trim", off=0.004, cone=0.05)
    for x in (0.625, 0.667, 0.709):
        k.patch([(x + 0.012, 0.692), (x + 0.034, 0.692), (x + 0.014, 0.752), (x - 0.008, 0.752)], "front", "Head_Lamp", off=0.009, cone=0.05)
    k.patch(oval(0.805, 0.730, 0.040, 0.034, 7), "front", "Head_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.640, 0.676), (0.855, 0.685), (0.885, 0.752)], "front", 0.011, "Head_Lamp", off=0.009, cone=0.05)
    # tail (sheet): dark lamps with three upright bars each
    k.patch([(0.425, 0.705), (0.745, 0.705), (0.785, 0.790), (0.755, 0.895), (0.440, 0.905)], "rear", "Trim", off=0.004, cone=0.05)
    for x in (0.452, 0.556, 0.660):
        k.patch([(x, 0.722), (x + 0.070, 0.722), (x + 0.092, 0.800), (x + 0.078, 0.885), (x + 0.006, 0.888), (x + 0.020, 0.800)], "rear", "Tail_Lamp", off=0.009, cone=0.05)
    k.patch([(0, 0.500), (0.260, 0.500), (0.260, 0.640), (0, 0.640)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.215), (0.700, 0.215), (0.800, 0.265), (0.720, 0.405), (0, 0.415)], "rear", "Trim", off=0.004)
    rounds(k, "rear", [(0.500, 0.300), (0.625, 0.300)], 0.043, "Grille_Dark", ring=k.paint, n=8)
    deck_lip(k, 0.760, k.paint, rise=0.030, run=0.14)
    k.splitter(0.045, "Trim")
    k.skirt(0.012, "Trim", height=0.05)
    flat_handles(k)
    k.side(2, mirror_z=0.090)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.916, WB=2.720, FO=FO, R=0.350, rim=0.272, T=0.265, sill=0.165, nose=0.770, cowl=(0.54, 1.008), header=(1.26, 1.318), peak=1.378, rhead=(-0.30, 1.293), gend=(0.47, 1.064), tail=0.975,
    belt=(0.9, 0.9, 0.9, 0.9, 0.9), kind="coupe", flare=0.006, sweep=(0.40, 0.29), front_pow=3.6, rear_pow=3.0, shoulder=0.018, belt_in=0.065, roof_crown=0.034, bow_front=0.24, bow_rear=0.05, crease=34.0, arch_r=0.392,
    profile=[(-0.95, 0.770), (-0.87, 0.800), (-0.67, 0.874), (-0.47, 0.930), (-0.17, 0.976), (0.13, 0.998), (0.54, 1.008), (0.73, 1.070), (0.93, 1.178), (1.13, 1.270), (1.26, 1.318), (1.48, 1.366), (1.73, 1.379), (2.03, 1.361), (2.42, 1.293), (2.73, 1.212), (3.00, 1.127), (3.19, 1.064), (3.43, 1.000), (3.60, 0.978), (3.839, 0.975)],
    plan=[(-0.95, 0.865), (-0.62, 0.905), (-0.40, 0.935), (0.0, 0.950), (0.80, 0.912), (1.50, 0.906), (2.10, 0.912), (2.60, 0.952), (3.00, 0.950), (3.35, 0.915), (3.839, 0.845)],
    belts=[(-0.95, 0.735), (-0.62, 0.810), (-0.40, 0.850), (0.0, 0.880), (0.50, 0.875), (1.20, 0.870), (2.00, 0.885), (2.70, 0.915), (3.30, 0.920), (3.839, 0.915)],
    crowns=[(-0.95, 0.004), (-0.4, 0.016), (0.0, 0.020), (0.6, 0.008), (2.0, 0.008), (2.72, 0.022), (3.839, 0.012)],
    rails=[(-0.95, 0.55), (-0.2, 0.62), (0.54, 0.725), (1.26, 0.640), (1.73, 0.605), (2.42, 0.580), (3.19, 0.530), (3.839, 0.52)],
    cabins=[(-0.95, 0.76), (0.54, 0.785), (1.20, 0.790), (2.00, 0.780), (2.60, 0.745), (3.19, 0.700), (3.839, 0.68)],
    feet=[(-0.95, 0.74), (0.54, 0.945), (1.20, 0.958), (2.00, 0.972), (2.50, 0.990), (3.00, 1.005), (3.45, 0.985), (3.839, 0.94)],
    glass_side=[(0.82, 2.06, 0.58, 0.07), (2.12, 2.62, 0.07, -0.13)], rear_pillar=0.045, rear_round=0.05, rail_in=0.040,
    front_lean=[(0.175, 0.03), (0.28, 0.01), (0.47, 0.0), (0.60, 0.05), (0.770, 0.03)], rear_lean=[(0.185, 0.09), (0.30, 0.05), (0.42, 0.0), (0.66, 0.02), (0.80, 0.09), (0.975, 0.14)],
    wheel_style="multi_spoke", paint_hex="F2C616", paint_metallic=0.22, paint_roughness=0.24, rim_hex="1A1C20",
)

if __name__ == "__main__":
    run("59", "Stampede", SPEC, dress, __file__, slack=0.0030)
