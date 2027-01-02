"""201 Kamome: tiny mid-engined kei wedge with gullwing doors, glass canopy and a dark lower body (proportions: 1992 kei sports car)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import oval, run_skin_car, shape
from extra_F import fix_side_window_spike, rounds

L, FO = 3.275, 0.565
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s = lambda pts: [(F + y, z) for y, z in pts]
    # dark lower body all round
    k.patch(s([(-0.60, 0.100), (2.75, 0.100), (2.75, 0.600), (2.20, 0.600), (1.92, 0.405), (-0.60, 0.405)]), "side", k.accent, off=0.004, cone=0.1)
    k.patch([(0, 0.100), (0.75, 0.100), (0.75, 0.405), (0, 0.405)], "front", k.accent, off=0.004, cone=-0.1)
    k.patch([(0, 0.100), (0.75, 0.100), (0.75, 0.600), (0, 0.600)], "rear", k.accent, off=0.004, cone=-0.1)
    # intake louvres behind the door
    k.vent(s([(1.58, 0.485), (1.82, 0.485), (1.90, 0.675), (1.67, 0.675)]))
    for z in (0.520, 0.560, 0.600, 0.640):
        x = (z - 0.485) * 0.44
        k.vent(s([(1.58 + x, z), (1.825 + x, z), (1.832 + x, z + 0.012), (1.587 + x, z + 0.012)]), k.paint, off=0.016)
    # nose: round lamps sunk in the fenders, bonnet scoop, amber slots and a mouth in the dark bumper
    rounds(k, "front", [(0.425, 0.505)], 0.082, "Head_Lamp", "Trim", 9)
    k.patch([(0, F - 0.10), (0.20, F - 0.08), (0.22, F - 0.03), (0, F - 0.03)], "top", "Grille_Dark")
    k.patch([(0.33, 0.325), (0.53, 0.325), (0.53, 0.375), (0.33, 0.375)], "front", "Trim", cone=-0.1, off=0.012)
    k.grille([(0, 0.205), (0.32, 0.205), (0.29, 0.290), (0, 0.290)])
    # tail: dark panel with paired round lamps, grilles beside the plate
    k.patch([(0, 0.635), (0.62, 0.635), (0.60, 0.770), (0, 0.770)], "rear", "Trim")
    rounds(k, "rear", [(0.545, 0.702), (0.395, 0.702)], 0.056, "Tail_Lamp", None, 8)
    k.grille([(0.20, 0.405), (0.47, 0.415), (0.47, 0.535), (0.20, 0.545)], view="rear", bars=(0.450, 0.495), bar_mat="Trim")
    k.plate(0.410, 0.17, 0.130)
    k.valance(0.270, 0.50)
    k.tips([0.34], 0.235, 0.030)
    # canopy: dark frame, two glass roof panels
    k.roof("Trim", inset=-0.012)
    h, r = k.s["header"], k.s["rear_header"]
    k.patch([(0.045, h + 0.06), (0.40, h + 0.06), (0.40, r - 0.10), (0.045, r - 0.10)], "top", "Car_Glass", off=0.009)
    k.wing(F + 2.57, 0.965, 0.52, 0.20, k.accent, posts=(0.47,), post_y=F + 2.52, tilt=0.20, thick=0.030)
    k.side(2, mirror="Trim", mirror_z=0.07)


SPEC = shape(
    L=L, W=1.395, WB=2.235, FO=FO, R=0.268, rim=0.180, T=0.160, sill=0.175, nose=0.440, cowl=(0.23, 0.785), header=(0.93, 1.108), peak=1.142, rhead=(-0.60, 1.132), gend=(-0.06, 0.900), tail=0.830,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.008, sweep=(0.16, 0.08), front_pow=3.0, rear_pow=3.4, shoulder=0.012, belt_in=0.050, roof_crown=0.050, bow_front=0.22, bow_rear=0.05, crease=34.0,
    profile=[(-0.565, 0.430), (-0.50, 0.520), (-0.38, 0.610), (-0.18, 0.692), (0.05, 0.748), (0.23, 0.785), (0.53, 0.955), (0.93, 1.108), (1.15, 1.136), (1.40, 1.142), (1.635, 1.132), (1.96, 1.010), (2.175, 0.900), (2.40, 0.868), (2.71, 0.830)],
    plan=[(-0.565, 0.650), (-0.25, 0.680), (0.0, 0.690), (1.10, 0.688), (2.235, 0.690), (2.71, 0.675)],
    belts=[(-0.565, 0.400), (-0.35, 0.560), (0.0, 0.655), (0.45, 0.705), (1.60, 0.732), (2.235, 0.760), (2.71, 0.780)],
    crowns=[(-0.565, 0.010), (0.0, 0.026), (0.50, 0.006), (1.50, 0.002), (2.235, 0.010), (2.71, 0.008)],
    rails=[(-0.565, 0.40), (0.0, 0.46), (0.23, 0.560), (0.93, 0.440), (1.30, 0.440), (1.635, 0.430), (2.175, 0.500), (2.71, 0.50)],
    glass_side=[(0.52, 1.56, 0.44, -0.02)], pillar=0.045, rear_pillar=0.045, rail_in=0.030,
    front_lean=[(0.175, 0.0), (0.38, 0.0), (0.43, 0.02)], rear_lean=[(0.24, 0.05), (0.40, 0.01), (0.60, 0.0), (0.66, 0.02), (0.83, 0.05)],
    wheel_style="multi_spoke", paint_hex="C8221D", paint_metallic=0.35, paint_roughness=0.30, rim_hex="C4C8CB", accent_hex="3E4145",
)

if __name__ == "__main__":
    run_skin_car("201", "Kamome", "Tier_F", SPEC, dress, __file__)
