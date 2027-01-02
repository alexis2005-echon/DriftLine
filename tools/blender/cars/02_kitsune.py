"""02 Kitsune: small roadster with its hardtop on (proportions: NB-era roadster)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_F import fix_side_window_spike
from skin_builder import oval, run_skin_car, shape


def dress(k):
    fix_side_window_spike(k)
    # nose: bean lamps laid back on the fender, wide oval mouth, small round fogs
    k.eye([(0.430, 0.605), (0.52, 0.552), (0.69, 0.560), (0.775, 0.620), (0.765, 0.700), (0.63, 0.718), (0.47, 0.680)])
    k.scoop([(0, 0.245), (0.27, 0.250), (0.39, 0.300), (0.36, 0.355), (0.24, 0.390), (0, 0.400)], "front", 0.06)
    k.lamp(oval(0.60, 0.330, 0.052, 0.046, 8), oval(0.60, 0.330, 0.034, 0.030, 7))
    # tail: oval lamps with two round lenses, plate recess in the bumper, one pipe
    k.tail([(0.44, 0.690), (0.50, 0.625), (0.66, 0.615), (0.745, 0.665), (0.740, 0.740), (0.66, 0.775), (0.49, 0.765)], oval(0.655, 0.695, 0.070, 0.056, 8), oval(0.525, 0.697, 0.046, 0.042, 7))
    k.plate(0.500, 0.25, 0.11)
    k.valance(0.285, 0.44)
    k.tips([0.46], 0.255, 0.034)
    k.side(2, mirror_z=0.08)
    k.splitter(0.03, k.paint, half=0.62, thick=0.03)


SPEC = shape(
    L=3.950, W=1.680, WB=2.265, FO=0.790, R=0.300, rim=0.205, T=0.190, sill=0.165, nose=0.560, cowl=(0.52, 0.905), header=(1.10, 1.190), peak=1.235, rhead=(-0.50, 1.175), gend=(-0.03, 0.935), tail=0.870,
    belt=(0.735, 0.790, 0.815, 0.830, 0.745), kind="single", flare=0.022, sweep=(0.33, 0.25), front_pow=2.6, rear_pow=3.0, belt_in=0.060, roof_crown=0.050, bow_front=0.15, bow_rear=0.10, crease=42.0,
    profile=[(-0.79, 0.530), (-0.69, 0.625), (-0.56, 0.712), (-0.36, 0.797), (-0.06, 0.858), (0.30, 0.882), (0.52, 0.905), (0.80, 1.062), (1.10, 1.190), (1.28, 1.228), (1.45, 1.235), (1.62, 1.220), (1.78, 1.170), (2.02, 1.040), (2.235, 0.935), (2.45, 0.922), (2.67, 0.908), (2.90, 0.886), (3.16, 0.868)],
    plan=[(-0.79, 0.735), (-0.50, 0.795), (-0.20, 0.815), (0.10, 0.818), (1.10, 0.806), (2.10, 0.818), (2.45, 0.808), (2.80, 0.785), (3.16, 0.735)],
    belts=[(-0.79, 0.480), (-0.50, 0.640), (-0.15, 0.758), (0.30, 0.790), (0.75, 0.802), (1.60, 0.822), (2.265, 0.840), (2.75, 0.815), (3.16, 0.765)],
    crowns=[(-0.79, 0.014), (-0.05, 0.045), (0.55, 0.012), (1.60, 0.004), (2.265, 0.034), (3.16, 0.020)],
    rails=[(-0.79, 0.44), (-0.10, 0.53), (0.52, 0.640), (1.10, 0.520), (1.45, 0.505), (1.765, 0.490), (2.235, 0.480), (3.16, 0.46)],
    glass_side=[(0.84, 1.68, 0.30, -0.06, 0.0, 0.006)], rear_pillar=0.065, rear_round=0.09, rail_in=0.040,
    front_lean=[(0.165, 0.06), (0.26, 0.0), (0.42, 0.01), (0.53, 0.05)], rear_lean=[(0.20, 0.12), (0.34, 0.01), (0.55, 0.0), (0.72, 0.07), (0.87, 0.11)],
    wheel_style="5_spoke", paint_hex="11449A", paint_metallic=0.46, paint_roughness=0.30, rim_hex="D4D6D8",
)

if __name__ == "__main__":
    run_skin_car("02", "Kitsune", "Tier_F", SPEC, dress, __file__)
