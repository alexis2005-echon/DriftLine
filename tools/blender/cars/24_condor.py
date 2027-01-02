"""24 Condor: winged 70s stock-car special: needle nose, towering wing, black roof (proportions: 1970 aero muscle)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_C import fix_side_window_spike, places
from skin_builder import run_skin_car, shape

L, FO = 5.613, 1.345
F = -L / 2 + FO      # front axle


def dress(k):
    fix_side_window_spike(k)
    s, t = places(F)
    # nose cone: two black lamp panels split by a body-colour keel, slim grille under them
    k.patch(t([(0.060, -1.285), (0.300, -1.235), (0.560, -1.070), (0.690, -0.860), (0.560, -0.840), (0.060, -0.930)]), "top", "Trim", cone=0.05)
    k.patch([(0, 0.405), (0.58, 0.405), (0.60, 0.430), (0, 0.430)], "front", "Grille_Dark", cone=-0.1)
    k.popup(0.32, 0.54, F - 1.09, F - 0.88, 0.13, "round", "Trim")
    k.lamp(None, [(0.40, 0.372), (0.56, 0.374), (0.56, 0.398), (0.40, 0.396)])
    k.roof(k.accent, y0=SPEC["header"] - 0.03, y1=SPEC["rear_header"] + 0.01)
    k.patch(t([(0.475, 2.55), (0.545, 2.55), (0.585, 3.08), (0.515, 3.06)]), "top", k.accent, off=0.006, cover=False)
    k.vent(s([(1.96, 1.300), (2.57, 1.030), (3.06, 1.040), (2.56, 1.320)]), k.accent, off=0.005)
    # fender-top scoops over the front wheels
    k.block([(0.60, F - 0.30, 0.84), (0.83, F - 0.30, 0.82), (0.83, F + 0.05, 0.86), (0.60, F + 0.05, 0.88)], [(0.62, F - 0.12, 0.950), (0.81, F - 0.12, 0.940), (0.81, F + 0.05, 0.960), (0.62, F + 0.05, 0.968)], k.paint)
    # the false scoops in the rear quarters
    for z in (0.580, 0.790):
        k.vent(s([(2.12, z), (2.32, z - 0.012), (2.54, z), (2.32, z + 0.012)]), "Trim", off=0.004)
    k.vent(s([(2.29, 0.600), (2.33, 0.600), (2.33, 0.770), (2.29, 0.770)]))
    k.tail([(0.440, 0.620), (0.850, 0.620), (0.850, 0.785), (0.440, 0.785), (0.400, 0.735), (0.400, 0.670)], [(0.450, 0.636), (0.835, 0.636), (0.835, 0.690), (0.420, 0.690)], [(0.420, 0.712), (0.835, 0.712), (0.835, 0.768), (0.450, 0.768)])
    k.bumper(0.375, 0.560, rear=True, out=0.045)
    k.box((0, k.y1 + 0.052, 0.460), (0.34, 0.010, 0.15), "Trim", mirror=False)
    k.tips([0.42], 0.362, 0.034)
    y = F + 4.13
    k.wing(y, 1.590, 0.870, 0.21, k.paint, tilt=0.06)
    k.block([(0.770, F + 3.42, 0.93), (0.825, F + 3.42, 0.91), (0.825, F + 3.94, 0.90), (0.770, F + 3.94, 0.92)], [(0.835, F + 4.03, 1.585), (0.880, F + 4.03, 1.585), (0.880, F + 4.235, 1.595), (0.835, F + 4.235, 1.595)], k.paint)
    k.side(2, handle="Rim", mirror="Rim")


SPEC = shape(
    L=L, W=1.941, WB=2.941, FO=FO, R=0.352, rim=0.214, T=0.235, sill=0.220, end_rise=0.150, nose=0.600, cowl=(0.62, 0.955), header=(1.11, 1.312), peak=1.350, rhead=(-0.40, 1.315), gend=(0.20, 1.050), tail=0.925,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.010, sweep=(0.28, 0.10), front_pow=2.4, rear_pow=3.0, shoulder=0.016, belt_in=0.060, bow_front=0.14, bow_rear=0.05, roof_crown=0.045,
    stations=[F - 0.74, F + 0.62, F + 0.80, F + 1.11, F + 1.65, F + 2.10, F + 2.54, F + 3.14],
    profile=[(-1.345, 0.610), (-1.20, 0.705), (-0.90, 0.812), (-0.50, 0.878), (0.0, 0.915), (0.62, 0.955), (0.86, 1.145), (1.11, 1.312), (1.50, 1.345), (1.90, 1.350), (2.30, 1.340), (2.54, 1.315), (2.85, 1.190), (3.14, 1.050), (3.45, 0.980), (3.95, 0.962), (4.268, 0.925)],
    plan=[(-1.345, 0.660), (-0.90, 0.850), (-0.35, 0.945), (0.30, 0.960), (2.00, 0.950), (2.94, 0.958), (3.60, 0.940), (4.268, 0.895)],
    belts=[(-1.345, 0.565), (-0.90, 0.735), (-0.35, 0.835), (0.30, 0.880), (0.70, 0.900), (1.60, 0.905), (2.50, 0.960), (3.20, 0.940), (4.268, 0.875)],
    rails=[(-1.345, 0.36), (-0.5, 0.52), (0.2, 0.60), (0.65, 0.670), (1.11, 0.575), (1.80, 0.550), (2.54, 0.530), (3.14, 0.570), (4.268, 0.60)],
    glass_side=[(0.90, 2.56, 0.28, -0.60, 0.030, 0.0)], rear_pillar=0.045, rear_round=0.06,
    front_lean=[(0.36, 0.05), (0.46, 0.02), (0.54, 0.0), (0.61, 0.03)], rear_lean=[(0.36, 0.06), (0.50, 0.0), (0.80, 0.02), (0.925, 0.06)],
    wheel_style="steel_hubcap", paint_hex="E44D18", paint_metallic=0.16, paint_roughness=0.32, rim_hex="CFD3D6", accent_hex="1B1E22",
)

if __name__ == "__main__":
    run_skin_car("24", "Condor", "Tier_C", SPEC, dress, __file__)
