"""234 Daimyo: long-nosed twin-turbo coupe, six round tail lamps, a tall hoop wing (proportions: 1993 turbo coupe)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape, oval
from extra_A import bar, blade, disc, fix_side_window_spike, floor_strips, flush_tail, lamp, pipes, ring_lamp, round_lamp, shrink, side_floor, slim, uprights

L, FO = 4.514, 0.955
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # nose: rounded wedge lamps, a slot mouth between two corner ducts, black chin
    k.scoop([(0, 0.305), (0.350, 0.305), (0.415, 0.350), (0.385, 0.420), (0, 0.425)], "front", 0.05)
    k.patch([(0.555, 0.335), (0.630, 0.345), (0.695, 0.460), (0.690, 0.485), (0.570, 0.480)], "front", "Grille_Dark")
    lamp(k, [(0.300, 0.595), (0.335, 0.542), (0.700, 0.545), (0.724, 0.605), (0.690, 0.662), (0.620, 0.700), (0.410, 0.702), (0.340, 0.665)],
         ("Rim", [(0.312, 0.596), (0.341, 0.553), (0.470, 0.553), (0.470, 0.690), (0.413, 0.690), (0.349, 0.657)]), cone=0.05)
    for x, r in ((0.542, 0.058), (0.652, 0.050)):
        ring_lamp(k, x, 0.615, [(r, "Rim"), (r * 0.70, "Head_Lamp")], "front", 8, cone=0.05, off=0.007)
    k.patch([(0.580, 0.436), (0.683, 0.438), (0.684, 0.476), (0.580, 0.472)], "front", "Rim", off=0.012)
    k.patch([(0, 0.140), (0.84, 0.150), (0.84, 0.235), (0, 0.225)], "front", "Trim", cone=-0.1)
    k.splitter(0.040)
    # sides: the small ear behind the door, dark sill
    k.vent(s([(1.90, 0.300), (1.99, 0.390), (2.045, 0.420), (2.030, 0.480), (1.975, 0.460)]))
    k.vent(s([(0.42, 0.160), (2.18, 0.160), (2.18, 0.215), (0.42, 0.215)]), "Trim")
    # tail: dark pods with three round reds and a white one
    flush_tail(k, [(0.180, 0.800), (0.200, 0.750), (0.620, 0.748), (0.665, 0.790), (0.600, 0.856), (0.225, 0.858)], *[oval(x, 0.802, 0.046, 0.043, 8) for x in (0.363, 0.466, 0.569)], cone=-0.1)
    k.patch(oval(0.262, 0.802, 0.040, 0.043, 7), "rear", "Rim", off=0.006, cone=-0.1, cover=False)
    k.plate(0.500, 0.400, 0.180)
    k.patch([(0, 0.215), (0.580, 0.215), (0.580, 0.300), (0, 0.300)], "rear", "Trim")
    n = len(k.solid)
    pipes(k, [0.500], 0.265, 0.056, sides=8)
    for e in k.solid[n:]:       # one pipe, on one side only
        e[2] = False
    # wing: one tall hoop, its broad feet on the edge of the deck
    k.wing(F + 3.34, 1.195, 0.560, 0.23, k.paint, tilt=0.08, thick=0.032)
    k.block([(0.625, F + 3.00, 0.930), (0.655, F + 3.00, 0.920), (0.655, F + 3.30, 0.880), (0.625, F + 3.30, 0.890)],
            [(0.555, F + 3.225, 1.180), (0.585, F + 3.225, 1.180), (0.585, F + 3.455, 1.225), (0.555, F + 3.455, 1.225)], k.paint)
    slim(k)
    k.side(2)
    fix_side_window_spike(k)
    floor_strips(k)
    side_floor(k)


SPEC = shape(
    L=L, W=1.830, WB=2.550, FO=FO, R=0.332, rim=0.240, T=0.250, sill=0.155, nose=0.530, cowl=(0.50, 0.892), header=(1.26, 1.216), peak=1.278, rhead=(-0.44, 1.243), gend=(0.50, 0.990), tail=0.900,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", flare=0.010, sweep=(0.38, 0.16), front_pow=3.4, rear_pow=3.8, shoulder=0.018, belt_in=0.065, roof_crown=0.050, bow_front=0.24, bow_rear=0.05, crease=32.0, tuck=0.03,
    profile=[(-0.955, 0.530), (-0.90, 0.572), (-0.80, 0.639), (-0.60, 0.735), (-0.40, 0.797), (-0.10, 0.850), (0.20, 0.877), (0.50, 0.892), (0.70, 0.967), (0.90, 1.061), (1.10, 1.150), (1.26, 1.216), (1.50, 1.272), (1.65, 1.278), (1.90, 1.267), (2.11, 1.243), (2.40, 1.178), (2.70, 1.105), (2.90, 1.045), (3.05, 0.990), (3.30, 0.935), (3.559, 0.900)],
    plan=[(-0.955, 0.800), (-0.50, 0.845), (-0.30, 0.882), (0.0, 0.898), (0.80, 0.894), (1.60, 0.885), (2.00, 0.895), (2.50, 0.905), (2.88, 0.893), (3.10, 0.840), (3.30, 0.775), (3.559, 0.720)],
    belts=[(-0.955, 0.490), (-0.70, 0.610), (-0.30, 0.705), (0.10, 0.735), (0.80, 0.750), (1.60, 0.770), (2.20, 0.795), (2.55, 0.800), (3.10, 0.800), (3.559, 0.780)],
    crowns=[(-0.955, 0.010), (-0.2, 0.045), (0.5, 0.045), (1.5, 0.02), (2.55, 0.045), (3.559, 0.040)],
    rails=[(-0.955, 0.42), (-0.1, 0.55), (0.50, 0.700), (1.26, 0.580), (1.65, 0.545), (2.11, 0.530), (2.60, 0.560), (3.05, 0.500), (3.559, 0.48)],
    cabins=[(-0.955, 0.70), (0.50, 0.775), (1.60, 0.775), (1.95, 0.750), (2.30, 0.700), (3.05, 0.610), (3.559, 0.58)],
    feet=[(-0.955, 0.49), (0.50, 0.850), (1.00, 0.862), (1.90, 0.885), (2.30, 0.905), (3.05, 0.905), (3.559, 0.84)],
    glass_side=[(0.80, 1.90, 0.52, 0.02), (1.97, 2.25, 0.02, -0.06, 0.01, 0.02)], rail_in=0.040, rear_pillar=0.045, rear_round=0.08,
    front_lean=[(0.16, 0.03), (0.24, 0.04), (0.40, 0.02), (0.530, 0.0)], rear_lean=[(0.20, 0.10), (0.36, 0.0), (0.70, 0.0), (0.78, 0.07), (0.900, 0.110)],
    wheel_style="5_spoke", paint_hex="D9541E", paint_metallic=0.30, paint_roughness=0.25, rim_hex="C4C8CD",
)

if __name__ == "__main__":
    run_skin_car("234", "Daimyo", "Tier_A", SPEC, dress, __file__)
