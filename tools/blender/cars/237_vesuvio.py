"""237 Vesuvio: twin-turbo wedge with a hoop wing (proportions: 1987 Italian mid-engine supercar)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape, oval
from extra_A import bar, blade, disc, fix_side_window_spike, floor_pads, floor_strips, flush_tail, lamp, pipes, popup_rounds, ring_lamp, shrink, side_floor, slim

L, FO = 4.400, 1.129
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # sides: a long duct in the door, a wedge duct before the rear wheel, the black waist line
    k.scoop(s([(1.52, 0.325), (1.92, 0.240), (1.93, 0.410)]), "side", (0.005, 0.07))
    k.patch(s([(0.90, 0.682), (1.74, 0.565), (1.765, 0.650), (1.745, 0.738)]), "side", "Grille_Dark")
    k.vent(s([(0.42, 0.440), (2.06, 0.450), (2.06, 0.466), (0.42, 0.456)]), "Trim")
    for y in (2.95, 3.02, 3.09, 3.16):
        k.vent(s([(y, 0.525), (y + 0.040, 0.525), (y + 0.040, 0.740), (y, 0.740)]))
    # nose: covered lamps in the hood's edge, pop-ups behind them, a wide mouth between two ducts
    k.scoop([(0, 0.200), (0.430, 0.200), (0.495, 0.325), (0, 0.325)], "front", 0.05)
    k.patch([(0.635, 0.200), (0.755, 0.205), (0.790, 0.315), (0.635, 0.318)], "front", "Grille_Dark")
    k.patch([(0, 0.342), (0.860, 0.350), (0.860, 0.368), (0, 0.360)], "front", "Trim", cone=-0.1)
    lamp(k, [(0.555, 0.408), (0.780, 0.408), (0.820, 0.430), (0.825, 0.488), (0.560, 0.500)],
         ("Head_Lamp", [(0.580, 0.420), (0.680, 0.420), (0.680, 0.478), (0.580, 0.482)]), cone=0.02)
    k.patch([(0.697, 0.420), (0.775, 0.420), (0.808, 0.438), (0.810, 0.470), (0.697, 0.476)], "front", "Rim", off=0.006, cone=0.02, cover=False)
    k.popup(0.520, 0.790, F - 0.69, F - 0.43, 0.115, "square")
    # tail: four round lamps in a broad mesh panel, three pipes in the middle
    flush_tail(k, [(0, 0.530), (0.810, 0.530), (0.830, 0.600), (0.795, 0.765), (0, 0.778)], cone=-0.1)
    for x, r in ((0.530, 0.070), (0.700, 0.074)):
        ring_lamp(k, x, 0.658, [(r, "Trim"), (r * 0.90, "Tail_Lamp"), (r * 0.32, "Rim")], n=9, off=0.0065)
    flush_tail(k, [(0, 0.452), (0.930, 0.452), (0.930, 0.470), (0, 0.470)], cone=-0.1)
    k.patch([(0, 0.262), (0.115, 0.262), (0.145, 0.312), (0.115, 0.362), (0, 0.362)], "rear", "Trim")
    pipes(k, [0.0, 0.080], 0.312, 0.034)
    k.patch([(0.215, 0.180), (0.590, 0.180), (0.560, 0.330), (0.190, 0.330)], "rear", "Trim")
    for y in (2.08, 2.22, 2.36, 2.50, 2.64):
        k.patch(t([(0, y), (0.40, y), (0.40, y + 0.045), (0, y + 0.045)]), "top", "Trim", off=0.016, cover=False)
    # the wing: a flat blade whose ends slope down into the fenders
    blade(k, F + 3.135, 1.110, 0.690, 0.27, k.paint, tilt=0.01, thick=0.036)
    bar(k, [(0.845, F + 2.84, 0.825), (0.885, F + 2.84, 0.815), (0.885, F + 3.26, 0.790), (0.845, F + 3.26, 0.800)],
            [(0.660, F + 3.00, 1.094), (0.692, F + 3.00, 1.127), (0.692, F + 3.27, 1.130), (0.660, F + 3.27, 1.097)], k.paint, (False, False))
    slim(k)
    k.side(2)
    fix_side_window_spike(k)
    floor_strips(k)
    side_floor(k)
    floor_pads(k)


SPEC = shape(
    L=L, W=1.970, WB=2.450, FO=FO, R=0.325, rim=0.240, T=0.285, sill=0.125, nose=0.400, cowl=(0.22, 0.832), header=(0.95, 1.095), peak=1.135, rhead=(-0.55, 1.088), gend=(0.40, 0.908), tail=0.835,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.010, sweep=(0.22, 0.05), front_pow=3.0, rear_pow=4.0, shoulder=0.016, belt_in=0.050, roof_crown=0.030, bow_front=0.17, bow_rear=0.10, crease=28.0, tuck=0.03,
    profile=[(-1.129, 0.400), (-1.03, 0.439), (-0.83, 0.528), (-0.63, 0.606), (-0.43, 0.672), (-0.23, 0.728), (0.0, 0.785), (0.22, 0.832), (0.47, 0.911), (0.67, 0.983), (0.95, 1.095), (1.17, 1.128), (1.37, 1.135), (1.57, 1.128), (1.90, 1.088), (2.27, 1.022), (2.57, 0.967), (2.85, 0.908), (3.00, 0.862), (3.271, 0.835)],
    plan=[(-1.129, 0.790), (-0.73, 0.876), (-0.43, 0.945), (-0.03, 0.975), (1.20, 0.972), (2.45, 0.975), (3.00, 0.970), (3.271, 0.955)],
    belts=[(-1.129, 0.372), (-0.83, 0.475), (-0.43, 0.612), (0.0, 0.708), (0.40, 0.735), (1.00, 0.755), (1.60, 0.790), (2.20, 0.820), (2.80, 0.828), (3.271, 0.805)],
    crowns=[(-1.129, 0.006), (0.0, 0.020), (0.6, 0.010), (2.0, 0.0), (2.85, 0.008), (3.271, 0.006)],
    rails=[(-1.129, 0.50), (-0.2, 0.60), (0.22, 0.690), (0.95, 0.540), (1.60, 0.545), (1.90, 0.540), (2.85, 0.600), (3.271, 0.62)],
    cabins=[(-1.129, 0.74), (0.22, 0.730), (0.90, 0.738), (1.60, 0.738), (2.10, 0.710), (2.85, 0.680), (3.271, 0.68)],
    feet=[(-1.129, 0.38), (0.22, 0.770), (0.60, 0.755), (0.90, 0.762), (1.60, 0.800), (2.10, 0.832), (2.85, 0.838), (3.271, 0.812)],
    glass_side=[(0.62, 1.60, 0.38, 0.07), (1.68, 2.10, 0.06, -0.24, 0.0, 0.01)], rail_in=0.035, rear_pillar=0.040,
    front_lean=[(0.125, 0.0), (0.22, 0.03), (0.34, 0.045), (0.400, 0.055)], rear_lean=[(0.145, 0.30), (0.25, 0.04), (0.50, 0.0), (0.835, 0.02)],
    wheel_style="5_spoke", paint_hex="C4161C", paint_metallic=0.12, paint_roughness=0.24, rim_hex="C9CDD1",
)

if __name__ == "__main__":
    run_skin_car("237", "Vesuvio", "Tier_A", SPEC, dress, __file__)
