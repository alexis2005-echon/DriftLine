"""68 Nordlys: cab-forward Nordic hypercar under a wraparound visor, dark spine, high wing on long arms (proportions: 2015 Swedish hypercar)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import *
from skin_builder import oval, shape

L, FO = 4.300, 0.930
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    fix_side_window_spike(k)
    # sides: the long dark blade that deepens into the intake ahead of the rear wheel
    k.scoop(s([(0.95, 0.290), (1.80, 0.270), (1.92, 0.330), (2.05, 0.570), (1.62, 0.505)]), "side", (0.005, 0.14), cone=0.02)
    # nose: low mouth either side of the keel, teardrop ducts, two gills at the corner
    k.scoop([(0.035, 0.165), (0.420, 0.165), (0.380, 0.245), (0.160, 0.300), (0.035, 0.300)], "front", 0.07)
    k.scoop([(0.450, 0.350), (0.560, 0.265), (0.720, 0.250), (0.740, 0.300), (0.600, 0.365)], "front", 0.07)
    for z in (0.270, 0.365):
        k.vent(s([(-0.66, z), (-0.42, z + 0.030), (-0.40, z + 0.085), (-0.66, z + 0.045)]), off=0.004)
    # dark spine from the keel over the hood to the visor, two small hood ducts
    k.patch([(0, 0.150), (0.030, 0.150), (0.110, 0.430), (0.110, 0.520), (0, 0.520)], "front", "Carbon", off=0.004, cover=False)
    k.patch(t([(0, -0.90), (0.112, -0.90), (0.200, -0.02), (0, -0.06)]), "top", "Carbon", off=0.009, cover=False)
    k.scoop(t([(0.370, -0.30), (0.460, -0.32), (0.560, -0.08), (0.400, -0.18)]), "top", 0.03)
    # lamps (photo and sheet): almond that leans up the fender, dark inside, one big projector and a light line under it
    k.patch([(0.505, 0.500), (0.620, 0.510), (0.760, 0.560), (0.850, 0.640), (0.845, 0.700), (0.690, 0.680), (0.580, 0.605)], "front", "Trim", off=0.004)
    k.patch(oval(0.700, 0.606, 0.056, 0.046, 8), "front", "Rim", off=0.007, cover=False)
    k.patch(oval(0.700, 0.606, 0.043, 0.035, 8), "front", "Head_Lamp", off=0.010, cover=False)
    strip(k, [(0.545, 0.518), (0.630, 0.530), (0.770, 0.588), (0.832, 0.650)], "front", 0.013, "Head_Lamp", off=0.009)
    # visor: the pillar between windscreen and door glass is dark
    k.patch(s([(0.55, 0.800), (0.86, 0.800), (1.02, 1.010), (0.90, 1.030)]), "side", "Trim", off=0.005, cone=0.1, cover=False)
    # tail (sheet): capsule lamps with a light bar round a dark slot, dark capsule between them, one central exhaust
    flush_tail(k, [(0.495, 0.715), (0.535, 0.660), (0.800, 0.658), (0.845, 0.712), (0.800, 0.770), (0.535, 0.770)], [(0.513, 0.715), (0.545, 0.675), (0.792, 0.673), (0.826, 0.712), (0.792, 0.755), (0.545, 0.755)])
    plate(k, [(0.548, 0.715), (0.568, 0.697), (0.775, 0.695), (0.792, 0.713), (0.775, 0.732), (0.568, 0.733)], "rear", "Trim", off=0.009)
    k.scoop([(0, 0.535), (0.420, 0.535), (0.480, 0.575), (0.480, 0.625), (0.420, 0.660), (0, 0.660)], "rear", 0.04)
    k.patch([(0.590, 0.395), (0.820, 0.400), (0.820, 0.435), (0.590, 0.440)], "rear", "Trim", off=0.005, cover=False)
    k.patch([(0, 0.125), (0.640, 0.125), (0.590, 0.330), (0.300, 0.345), (0.170, 0.390), (0, 0.390)], "rear", "Carbon", off=0.004, cover=False)
    k.patch([(0, 0.265), (0.110, 0.265), (0.150, 0.370), (0, 0.370)], "rear", "Rim", off=0.008, cover=False)
    k.patch([(0, 0.280), (0.100, 0.280), (0.130, 0.355), (0, 0.355)], "rear", "Grille_Dark", off=0.012, cover=False)
    for x in (0.42,):
        k.box((x, k.y1 - 0.14, 0.215), (0.018, 0.18, 0.17), "Carbon")
    # wing on two long arms (photo), ends turned up
    k.wing(F + 3.30, 0.945, 0.84, 0.30, "Carbon", tilt=0.06)
    uprights(k, 0.34, (2.55, 2.95), (3.20, 3.36), 0.940, "Carbon", thick=0.022)
    k.block([(0.82, F + 3.15, 0.935), (0.84, F + 3.15, 0.935), (0.84, F + 3.46, 0.955), (0.82, F + 3.46, 0.955)], [(0.845, F + 3.20, 1.040), (0.865, F + 3.20, 1.040), (0.865, F + 3.46, 1.050), (0.845, F + 3.46, 1.050)], "Carbon")
    k.splitter(0.04, "Carbon")
    k.skirt(0.010, "Carbon", height=0.05)
    flat_handles(k)
    k.side(2, mirror="Carbon", mirror_z=0.090)
    floor_strips(k)


SPEC = shape(
    L=L, W=1.996, WB=2.662, FO=FO, R=0.346, rim=0.276, T=0.300, sill=0.130, nose=0.450, cowl=(-0.04, 0.750), header=(0.66, 1.070), peak=1.125, rhead=(-0.90, 1.085), gend=(-0.06, 0.865), tail=0.740,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="single", flare=0.006, sweep=(0.16, 0.16), front_pow=3.4, rear_pow=3.0, shoulder=0.020, belt_in=0.085, roof_crown=0.034, bow_front=0.50, bow_rear=0.02, crease=36.0, rear_glass=False,
    profile=[(-0.93, 0.440), (-0.82, 0.500), (-0.70, 0.555), (-0.30, 0.690), (-0.04, 0.750), (0.13, 0.855), (0.41, 0.972), (0.66, 1.070), (0.85, 1.108), (1.10, 1.126), (1.40, 1.122), (1.76, 1.085), (2.05, 1.015), (2.30, 0.940), (2.60, 0.866), (3.00, 0.845), (3.37, 0.740)],
    plan=[(-0.93, 0.915), (-0.70, 0.945), (-0.30, 0.980), (0.55, 0.965), (1.20, 0.965), (2.00, 0.985), (2.66, 0.990), (3.10, 0.970), (3.37, 0.900)],
    belts=[(-0.93, 0.410), (-0.78, 0.535), (-0.55, 0.642), (-0.28, 0.718), (0.00, 0.765), (0.30, 0.755), (0.80, 0.755), (1.50, 0.785), (2.10, 0.825), (2.66, 0.838), (3.05, 0.818), (3.37, 0.725)],
    crowns=[(-0.93, 0.004), (-0.4, 0.014), (0.0, 0.018), (0.6, 0.004), (2.0, 0.006), (2.66, 0.010), (3.37, 0.004)],
    rails=[(-0.93, 0.52), (-0.3, 0.60), (-0.04, 0.660), (0.66, 0.620), (1.10, 0.560), (1.76, 0.480), (2.60, 0.400), (3.37, 0.38)],
    cabins=[(-0.93, 0.80), (0.00, 0.780), (0.60, 0.760), (1.20, 0.735), (1.76, 0.690), (2.30, 0.600), (2.90, 0.520), (3.37, 0.50)],
    feet=[(-0.93, 0.42), (0.00, 0.770), (0.60, 0.780), (1.20, 0.800), (1.60, 0.835), (2.10, 0.850), (2.60, 0.850), (3.00, 0.835), (3.37, 0.73)],
    glass_side=[(0.86, 1.58, 0.17, 0.08, 0.030, 0.0)], rail_in=0.040,
    front_lean=[(0.130, 0.0), (0.20, 0.0), (0.33, 0.03), (0.440, 0.07)], rear_lean=[(0.13, 0.10), (0.36, 0.0), (0.56, 0.01), (0.74, 0.05)],
    wheel_style="multi_spoke", paint_hex="D42218", paint_metallic=0.30, paint_roughness=0.20, rim_hex="3A3C41", use_carbon=True,
)


if __name__ == "__main__":
    run("68", "Nordlys", SPEC, dress, __file__, slack=0.0030)
