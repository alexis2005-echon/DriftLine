"""61 Carbonio: bare-carbon wedge with two red shards at the windscreen, one black slash behind the door (proportions: 2011 Italian track special).
Measures looked up (no sheet): 4.580 x 2.045 x 1.135, wheelbase 2.560. Everything else is by eye from the photo."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import fix_side_window_spike, flat_handles, floor_strips, rounds, run, strip
from skin_builder import oval, shape

L, FO = 4.580, 0.980
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    acc = k.accent
    fix_side_window_spike(k)
    # the two red shards at the foot of the windscreen
    k.patch(t([(0.115, 0.090), (0.150, -0.260), (0.610, 0.285), (0.330, 0.175)]), "top", acc, off=0.005, cone=0.1)
    # sides: the black slash from the end of the window down to the sill
    k.scoop(s([(1.470, 0.250), (1.690, 0.240), (2.090, 0.600), (2.040, 0.840), (1.810, 0.765)]), "side", (0.01, 0.15), cone=0.02)
    # nose (photo): one wide black mouth, from corner to corner under the beak, on a broad lip
    k.scoop([(0, 0.205), (0.600, 0.205), (0.790, 0.255), (0.850, 0.400), (0.560, 0.404), (0, 0.380)], "front", 0.10)
    # lamps (photo): a dark slanted lozenge lying back on the fender, two lenses, an angled light line along its lower edge
    k.patch([(0.560, 0.512), (0.635, 0.494), (0.845, 0.552), (0.950, 0.680), (0.905, 0.712), (0.725, 0.680)], "front", "Trim", off=0.004, cone=0.05)
    for x, z, r in ((0.705, 0.588, 0.040), (0.825, 0.640, 0.040)):
        k.patch(oval(x, z, r, r, 6), "front", "Head_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.595, 0.518), (0.645, 0.509), (0.832, 0.564), (0.920, 0.672)], "front", 0.014, "Head_Lamp", off=0.009, cone=0.05)
    # engine cover: six-cornered openings
    for x, y in ((0.150, 2.380), (0.400, 2.480), (0.150, 2.680), (0.400, 2.800), (0.150, 2.980)):
        k.patch(oval(x, F + y, 0.105, 0.110, 6), "top", "Grille_Dark", off=0.004, cone=0.2, cover=False)
    # tail: open and dark from side to side, two arrows of light
    k.patch([(0, 0.490), (0.700, 0.490), (0.900, 0.590), (0.925, 0.740), (0.820, 0.815), (0, 0.825)], "rear", "Grille_Dark", off=0.004, cone=0.05)
    strip(k, [(0.440, 0.765), (0.640, 0.720), (0.890, 0.765)], "rear", 0.022, "Tail_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.640, 0.708), (0.720, 0.635), (0.885, 0.655)], "rear", 0.022, "Tail_Lamp", off=0.009, cone=0.05)
    rounds(k, "rear", [(0.130, 0.735)], 0.050, "Trim", ring="Rim", n=6)
    k.patch([(0, 0.150), (0.800, 0.150), (0.760, 0.390), (0, 0.400)], "rear", "Carbon", off=0.004, cover=False)
    for x in (0.16, 0.42, 0.66):
        k.box((x, k.y1 - 0.11, 0.235), (0.018, 0.22, 0.18), "Carbon")
    k.wing(F + 3.400, 1.105, 0.900, 0.280, "Carbon", posts=(0.560,), post_y=F + 3.300, tilt=0.10, plate=0.11, plate_mat="Carbon", post_mat=acc)
    k.splitter(0.055, "Carbon")
    k.skirt(0.020, "Carbon", height=0.07)
    flat_handles(k)
    k.side(2, mirror="Carbon", mirror_z=0.110)
    floor_strips(k)


SPEC = shape(
    L=L, W=2.045, WB=2.560, FO=FO, R=0.338, rim=0.262, T=0.290, sill=0.125, nose=0.470, cowl=(0.10, 0.772), header=(0.92, 1.070), peak=1.133, rhead=(-0.80, 1.098), gend=(-0.38, 0.990), tail=0.870,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.008, sweep=(0.46, 0.20), front_pow=1.3, rear_pow=2.4, shoulder=0.016, belt_in=0.090, roof_crown=0.030, bow_front=0.28, bow_rear=0.02, crease=22.0, arch_r=0.368, arch_z=0.333,
    profile=[(-0.98, 0.470), (-0.72, 0.556), (-0.42, 0.638), (-0.15, 0.710), (0.10, 0.772), (0.50, 0.928), (0.92, 1.070), (1.18, 1.120), (1.42, 1.133), (1.76, 1.098), (2.18, 0.990), (2.60, 0.930), (3.10, 0.895), (3.60, 0.870)],
    plan=[(-0.98, 0.880), (-0.60, 0.940), (-0.38, 0.985), (0.0, 1.000), (0.60, 0.945), (1.20, 0.940), (1.80, 0.985), (2.25, 1.008), (2.56, 1.014), (3.10, 1.000), (3.60, 0.945)],
    belts=[(-0.98, 0.440), (-0.60, 0.572), (-0.38, 0.655), (0.0, 0.762), (0.50, 0.745), (1.20, 0.765), (1.80, 0.830), (2.25, 0.872), (2.56, 0.885), (3.10, 0.870), (3.60, 0.845)],
    crowns=[(-0.98, 0.004), (-0.4, 0.020), (0.0, 0.030), (0.5, 0.008), (1.8, 0.008), (2.56, 0.030), (3.60, 0.012)],
    rails=[(-0.98, 0.50), (-0.1, 0.60), (0.10, 0.680), (0.92, 0.575), (1.42, 0.545), (1.76, 0.530), (2.18, 0.500), (2.60, 0.490), (3.60, 0.49)],
    cabins=[(-0.98, 0.78), (0.10, 0.725), (0.60, 0.755), (1.20, 0.745), (1.76, 0.690), (2.18, 0.625), (2.60, 0.590), (3.60, 0.57)],
    feet=[(-0.98, 0.42), (0.10, 0.765), (0.60, 0.775), (1.20, 0.800), (1.76, 0.858), (2.18, 0.895), (2.60, 0.908), (3.60, 0.86)],
    glass_side=[(0.50, 0.82, 0.32, 0.05), (0.86, 1.74, 0.05, -0.14)], rear_pillar=0.050, rear_round=0.03, rail_in=0.040,
    front_lean=[(0.135, 0.0), (0.21, 0.02), (0.36, 0.05), (0.470, 0.0)], rear_lean=[(0.145, 0.09), (0.40, 0.03), (0.50, 0.0), (0.70, 0.03), (0.870, 0.0)],
    wheel_style="5_spoke", paint_hex="2E3136", paint_metallic=0.24, paint_roughness=0.42, accent_hex="D6201A", accent_metallic=0.20, accent_roughness=0.28,
    use_carbon=True, rim_hex="16181C", rim_metallic=0.56, rim_roughness=0.32, coat_weight=0.72, coat_roughness=0.16,
)

if __name__ == "__main__":
    run("61", "Carbonio", SPEC, dress, __file__, slack=0.0026)
