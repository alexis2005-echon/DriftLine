"""73 Vanguard: the highway patrol's V10 wedge: the shape of 51 Picador in dark paint, with carbon splitter, sills and diffuser."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape
from extra_A import bar, blade, disc, fix_side_window_spike, floor_strips, flush_tail, lamp, pipes, ring_lamp, shrink, side_floor, slim, uprights

L, FO = 4.260, 0.964
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # nose: two big angular ducts, lamps slanting up the fender
    k.scoop([(0.370, 0.195), (0.730, 0.200), (0.772, 0.250), (0.757, 0.425), (0.375, 0.355)], "front", 0.07)
    k.patch([(0, 0.150), (0.370, 0.155), (0.370, 0.225), (0, 0.225)], "front", "Trim")
    lamp(k, [(0.592, 0.532), (0.775, 0.546), (0.872, 0.752), (0.738, 0.745)], ("Head_Lamp", [(0.632, 0.552), (0.655, 0.553), (0.728, 0.680), (0.742, 0.728), (0.726, 0.727)]), cone=0.05)
    for x, z, r in ((0.738, 0.618, 0.050), (0.790, 0.697, 0.038)):
        ring_lamp(k, x, z, [(r, "Rim"), (r * 0.66, "Head_Lamp")], "front", 7, cone=0.05, off=0.007)
    k.vent(t([(0.41, -0.18), (0.44, -0.18), (0.505, -0.70)]), view="top")
    # sides: the slash behind the door, the slot over the shoulder
    k.scoop(s([(1.60, 0.330), (1.80, 0.330), (2.10, 0.690), (1.84, 0.680)]), "side", (0.02, 0.10))
    k.splitter(0.045, "Carbon")
    # engine lid: a dark louvred panel each side of the spine
    k.patch(t([(0.085, 2.06), (0.365, 2.02), (0.325, 2.54), (0.060, 2.54)]), "top", "Trim", off=0.006)
    for y in (2.24,):
        k.patch(t([(0.085, y), (0.335, y - 0.01), (0.330, y + 0.045), (0.080, y + 0.055)]), "top", "Grille_Dark", off=0.014, cover=False)
    # tail
    k.patch([(0, 0.605), (0.360, 0.605), (0.390, 0.770), (0, 0.775)], "rear", "Grille_Dark")
    flush_tail(k, [(0.480, 0.600), (0.757, 0.592), (0.730, 0.772), (0.490, 0.784)], [(0.492, 0.655), (0.744, 0.648), (0.720, 0.760), (0.501, 0.771)])
    k.patch([(0.491, 0.612), (0.747, 0.604), (0.745, 0.640), (0.492, 0.647)], "rear", "Rim", off=0.006, cone=0.25, cover=False)
    k.plate(0.370, 0.335, 0.110)
    
    pipes(k, [0.575], 0.415, 0.055, sides=6)
    k.patch([(0, 0.165), (0.740, 0.165), (0.620, 0.295), (0, 0.300)], "rear", "Trim")
    k.lip(0.66, "Carbon", rise=0.022, run=0.12)
    slim(k)
    k.side(2, mirror_z=0.085)
    fix_side_window_spike(k)
    floor_strips(k)
    side_floor(k)


SPEC = shape(
    L=L, W=1.900, WB=2.560, FO=FO, R=0.340, rim=0.262, T=0.270, sill=0.145, nose=0.470, cowl=(-0.16, 0.811), header=(0.76, 1.130), peak=1.172, rhead=(-0.76, 1.112), gend=(-0.48, 1.060), tail=0.925,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.012, sweep=(0.11, 0.11), front_pow=2.4, rear_pow=2.8, shoulder=0.022, belt_in=0.070, roof_crown=0.040, bow_front=0.17, bow_rear=0.0, crease=28.0, tuck=0.03,
    profile=[(-0.964, 0.470), (-0.83, 0.546), (-0.63, 0.660), (-0.43, 0.744), (-0.16, 0.811), (0.07, 0.894), (0.27, 0.978), (0.47, 1.056), (0.76, 1.130), (1.00, 1.162), (1.25, 1.172), (1.55, 1.155), (1.80, 1.112), (2.08, 1.060), (2.47, 1.000), (2.87, 0.944), (3.10, 0.925), (3.296, 0.915)],
    plan=[(-0.964, 0.775), (-0.73, 0.815), (-0.53, 0.886), (-0.33, 0.918), (0.0, 0.923), (1.30, 0.930), (2.56, 0.923), (2.90, 0.920), (3.05, 0.865), (3.17, 0.795), (3.296, 0.760)],
    belts=[(-0.964, 0.435), (-0.50, 0.610), (-0.10, 0.730), (0.40, 0.720), (1.00, 0.745), (1.60, 0.785), (2.20, 0.825), (2.70, 0.840), (3.296, 0.820)],
    crowns=[(-0.964, 0.008), (0.0, 0.030), (0.5, 0.020), (1.5, 0.010), (2.56, 0.030), (3.296, 0.030)],
    rails=[(-0.964, 0.45), (-0.5, 0.56), (-0.16, 0.740), (0.76, 0.610), (1.40, 0.570), (1.80, 0.550), (2.20, 0.510), (3.296, 0.48)],
    cabins=[(-0.964, 0.76), (-0.16, 0.805), (0.20, 0.820), (1.00, 0.790), (1.50, 0.730), (2.14, 0.640), (3.296, 0.60)],
    feet=[(-0.964, 0.43), (-0.16, 0.775), (0.20, 0.785), (0.60, 0.795), (1.40, 0.865), (1.80, 0.900), (2.14, 0.920), (2.80, 0.905), (3.296, 0.865)],
    glass_side=[(0.24, 1.46, 0.58, -0.04), (1.51, 2.10, -0.04, -0.30)], rail_in=0.030, rear_pillar=0.060,
    front_lean=[(0.15, 0.035), (0.24, 0.07), (0.38, 0.01), (0.470, 0.0)], rear_lean=[(0.17, 0.12), (0.34, 0.03), (0.52, 0.0), (0.62, 0.04), (0.915, 0.075)],
    wheel_style="multi_spoke", paint_hex="12161E", paint_metallic=0.60, paint_roughness=0.19, rim_hex="DCE0E6", rim_metallic=0.92, rim_roughness=0.18,
    use_carbon=True, coat_weight=0.95, coat_roughness=0.05,
)

if __name__ == "__main__":
    run_skin_car("73", "Vanguard", "Tier_A", SPEC, dress, __file__)
