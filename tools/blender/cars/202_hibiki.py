"""202 Hibiki: high-revving mid-engined kei roadster with its fabric top up (proportions: 1991 kei roadster)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import oval, run_skin_car, shape
from extra_F import fix_side_window_spike, soft_top

L, FO = 3.300, 0.550
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s = lambda pts: [(F + y, z) for y, z in pts]
    soft_top(k, k.accent, F + 1.64, F + 1.52)
    # the D-shaped intake behind the door and its crease along the door
    k.scoop(s([(1.66, 0.385), (1.755, 0.480), (1.785, 0.640), (1.735, 0.672), (1.690, 0.640)]), "side", (0.05, 0.015), wall=k.paint)
    k.vent(s([(0.42, 0.318), (1.90, 0.318), (1.90, 0.328), (0.42, 0.328)]), "Trim", off=0.004)
    # nose: lamps wrap the corners and taper inward, two slotted rows of intakes beside the plate
    k.eye([(0.30, 0.440), (0.655, 0.438), (0.660, 0.556), (0.57, 0.562), (0.36, 0.518)], (0.575,))
    for z in (0.278, 0.345):
        k.patch([(0, z), (0.49, z), (0.505, z + 0.028), (0.47, z + 0.052), (0, z + 0.052)], "front", "Grille_Dark")
    k.patch([(0, 0.272), (0.165, 0.272), (0.165, 0.425), (0, 0.425)], "front", "Trim", off=0.014)
    # tail: wide lamps, body panel between them, slots beside the plate
    k.tail([(0.285, 0.628), (0.630, 0.618), (0.645, 0.690), (0.600, 0.752), (0.285, 0.752)], [(0.300, 0.642), (0.420, 0.640), (0.420, 0.738), (0.300, 0.738)], [(0.435, 0.640), (0.616, 0.633), (0.628, 0.690), (0.592, 0.738), (0.435, 0.738)])
    for z in (0.398, 0.462):
        k.patch([(0.21, z), (0.50, z), (0.515, z + 0.024), (0.49, z + 0.046), (0.21, z + 0.046)], "rear", "Grille_Dark")
    k.plate(0.365, 0.18, 0.165)
    k.valance(0.285, 0.44)
    k.tips([0.40], 0.245, 0.030)
    k.side(2, mirror_z=0.07)


SPEC = shape(
    L=L, W=1.395, WB=2.280, FO=FO, R=0.262, rim=0.175, T=0.155, sill=0.180, nose=0.470, cowl=(0.28, 0.812), header=(0.89, 1.142), peak=1.178, rhead=(-0.55, 1.142), gend=(-0.10, 0.902), tail=0.790,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.008, sweep=(0.20, 0.08), front_pow=2.8, rear_pow=3.6, shoulder=0.014, belt_in=0.055, roof_crown=0.045, bow_front=0.17, bow_rear=0.04,
    profile=[(-0.55, 0.465), (-0.48, 0.555), (-0.35, 0.632), (-0.08, 0.725), (0.28, 0.812), (0.60, 0.985), (0.89, 1.142), (1.04, 1.170), (1.30, 1.178), (1.50, 1.176), (1.73, 1.142), (1.95, 1.030), (2.18, 0.902), (2.50, 0.872), (2.62, 0.838), (2.75, 0.780)],
    plan=[(-0.55, 0.640), (-0.28, 0.676), (0.0, 0.688), (1.20, 0.688), (2.280, 0.690), (2.55, 0.680), (2.75, 0.655)],
    belts=[(-0.55, 0.440), (-0.35, 0.560), (0.0, 0.650), (0.45, 0.705), (1.20, 0.740), (1.80, 0.772), (2.280, 0.790), (2.75, 0.720)],
    crowns=[(-0.55, 0.010), (0.0, 0.026), (0.50, 0.006), (1.50, 0.002), (2.280, 0.012), (2.75, 0.010)],
    rails=[(-0.55, 0.40), (0.0, 0.47), (0.28, 0.560), (0.89, 0.460), (1.30, 0.455), (1.73, 0.450), (2.18, 0.520), (2.75, 0.50)],
    glass_side=[(0.56, 1.62, 0.42, -0.12)], pillar=0.045, rear_pillar=0.085, rear_round=0.06, rail_in=0.035,
    front_lean=[(0.18, 0.04), (0.26, 0.0), (0.38, 0.0), (0.465, 0.02)], rear_lean=[(0.26, 0.05), (0.38, 0.0), (0.62, 0.0), (0.79, 0.045)],
    wheel_style="5_spoke", paint_hex="E6BD18", paint_metallic=0.22, paint_roughness=0.28, rim_hex="AEB3B7", accent_hex="26272A",
)

if __name__ == "__main__":
    run_skin_car("202", "Hibiki", "Tier_F", SPEC, dress, __file__)
