"""19 Hime: 70s long-hood fastback with sugar-scoop lamps and fender mirrors (proportions: S30-era)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_C import fix_side_window_spike, one_tip, places
from skin_builder import oval, run_skin_car, shape

L, FO = 3.960, 0.765      # the body alone: the bumpers stand out of it
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s, t = places(F)
    k.patch(t([(0.53, -0.72), (0.70, -0.66), (0.69, -0.48), (0.62, -0.42), (0.55, -0.48)]), "top", "Trim", cone=0.2)
    k.patch(oval(0.615, 0.605, 0.098, 0.096, 10), "front", "Rim", off=0.010)
    k.lamp(None, oval(0.615, 0.605, 0.080, 0.078, 10))
    k.grille([(0, 0.492), (0.47, 0.492), (0.49, 0.575), (0, 0.590)])
    k.lamp([(0.45, 0.335), (0.67, 0.345), (0.67, 0.400), (0.45, 0.395)], [(0.465, 0.345), (0.655, 0.353), (0.655, 0.392), (0.465, 0.387)])
    k.grille([(0, 0.310), (0.42, 0.315), (0.42, 0.400), (0, 0.400)])
    k.bumper(0.425, 0.475, out=0.055)
    k.bumper(0.420, 0.480, rear=True, out=0.050)
    # tail: one dark panel with a pair of framed lamps
    k.patch([(0, 0.545), (0.68, 0.545), (0.68, 0.690), (0, 0.715)], "rear", "Trim", off=0.006)
    k.tail(None, [(0.33, 0.565), (0.63, 0.565), (0.63, 0.612), (0.33, 0.612)], [(0.33, 0.632), (0.63, 0.630), (0.63, 0.672), (0.33, 0.676)])
    k.patch([(0, 0.560), (0.17, 0.560), (0.17, 0.680), (0, 0.680)], "rear", "Rim", off=0.012)
    one_tip(k, 0.50, 0.300, 0.034)
    k.lip(0.62, rise=0.030, run=0.16)
    # fender mirrors on their stalks
    k.box((0.665, F - 0.02, 0.945), (0.13, 0.07, 0.075), "Trim")
    k.box((0.645, F + 0.00, 0.870), (0.024, 0.030, 0.11), "Trim")
    k.mirror = lambda *a, **kw: None      # none on the doors
    k.side(2, handle="Rim")


SPEC = shape(
    L=L, W=1.640, WB=2.305, FO=FO, R=0.318, rim=0.196, T=0.200, sill=0.190, nose=0.620, cowl=(0.76, 0.882), header=(1.25, 1.212), peak=1.245, rhead=(-0.04, 1.140), gend=(0.62, 0.862), tail=0.735,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="coupe", flare=0.030, sweep=(0.20, 0.12), front_pow=2.8, rear_pow=3.0, belt_in=0.070, bow_front=0.20, bow_rear=0.03, roof_crown=0.045,
    profile=[(-0.765, 0.615), (-0.57, 0.705), (-0.40, 0.775), (-0.08, 0.828), (0.45, 0.868), (0.76, 0.882), (1.00, 1.060), (1.25, 1.212), (1.50, 1.245), (1.78, 1.243), (2.05, 1.200), (2.265, 1.140), (2.60, 1.005), (2.925, 0.862), (3.195, 0.745)],
    plan=[(-0.765, 0.715), (-0.40, 0.752), (0.0, 0.776), (0.90, 0.778), (1.80, 0.775), (2.305, 0.790), (2.80, 0.755), (3.195, 0.715)],
    belts=[(-0.765, 0.560), (-0.45, 0.710), (0.0, 0.775), (0.76, 0.822), (1.50, 0.835), (2.20, 0.845), (2.60, 0.815), (3.195, 0.690)],
    crowns=[(-0.765, 0.015), (0.0, 0.030), (0.8, 0.006), (2.0, 0.004), (2.40, 0.014), (3.195, 0.006)],
    rails=[(-0.765, 0.47), (0.2, 0.50), (0.80, 0.630), (1.25, 0.545), (1.70, 0.535), (2.265, 0.515), (2.925, 0.480), (3.195, 0.47)],
    glass_side=[(1.06, 1.89, 0.34, 0.0), (1.94, 2.25, 0.0, -0.01, 0.010, 0.045)], rear_pillar=0.045, rear_round=0.04,
    front_lean=[(0.20, 0.10), (0.34, 0.03), (0.50, 0.0), (0.62, 0.05)], rear_lean=[(0.22, 0.10), (0.40, 0.02), (0.60, 0.0), (0.74, 0.03)],
    wheel_style="multi_spoke", paint_hex="2449A4", paint_metallic=0.44, paint_roughness=0.30, rim_hex="9BA0A6",
)

if __name__ == "__main__":
    run_skin_car("19", "Hime", "Tier_C", SPEC, dress, __file__)
