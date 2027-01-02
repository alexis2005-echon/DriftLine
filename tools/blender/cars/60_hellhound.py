"""60 Hellhound: supercharged retro coupe on wide arches, black hood and roof, four halo lamps in one dark band (proportions: widebody muscle coupe)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import arch_lips, deck_lip, fix_side_window_spike, flat_handles, floor_strips, run, sunk
from skin_builder import Vector, oval, shape

L, FO = 5.017, 0.980
F = -L / 2 + FO      # front axle


def dress(k):
    acc = k.accent
    fix_side_window_spike(k)
    # nose (photo): dark band from side to side with the mesh in its middle, wide low mouth, a duct at each corner
    sunk(k, [(0, 0.700), (0.440, 0.700), (0.440, 0.800), (0, 0.805)], "front", 0.05, 0.005)
    k.patch([(0, 0.675), (0.800, 0.675), (0.850, 0.720), (0.850, 0.805), (0.805, 0.838), (0, 0.845)], "front", "Trim", off=0.005, cone=0.05)
    k.scoop([(0, 0.335), (0.560, 0.335), (0.640, 0.410), (0.600, 0.495), (0, 0.500)], "front", 0.07)
    k.scoop([(0.710, 0.370), (0.800, 0.375), (0.835, 0.430), (0.800, 0.490), (0.710, 0.485), (0.680, 0.430)], "front", 0.04)
    # lamps (photo): two rounds a side, each a ring of light with a dark bowl and a small lens in it
    for x in (0.545, 0.735):
        for r, m, o, n in ((0.066, "Head_Lamp", 0.009, 10), (0.049, "Trim", 0.012, 8), (0.026, "Head_Lamp", 0.015, 6)):
            k.patch(oval(x, 0.760, r, r, n), "front", m, off=o, cone=0.05, cover=False)
    k.hood(acc, 0.600, 0.720, y0=F - 0.90)
    for x in (0.285,):        # the two nostrils of the hood
        k.block([(x - 0.120, F - 0.46, 0.965), (x + 0.120, F - 0.46, 0.965), (x + 0.110, F - 0.43, 1.045), (x - 0.110, F - 0.43, 1.045)],
                [(x - 0.080, F + 0.20, 1.000), (x + 0.080, F + 0.20, 1.000), (x + 0.070, F + 0.16, 1.052), (x - 0.070, F + 0.16, 1.052)], acc)
        for m in (1, -1):
            k.solid.append([[Vector((m * x + a * m, F + b, z)) for a, b, z in ((-0.095, -0.457, 0.996), (0.095, -0.457, 0.996), (0.088, -0.441, 1.036), (-0.088, -0.441, 1.036))][::m], "Grille_Dark", True])
    k.roof(acc, inset=-0.015)
    arch_lips(k, 0.408, 0.470, 0.022, n=5, a0=4, a1=176)
    # tail (sheet): one dark band across the car, a racetrack of light at each end
    k.patch([(0, 0.745), (0.800, 0.745), (0.850, 0.790), (0.845, 0.885), (0.790, 0.930), (0, 0.935)], "rear", "Trim", off=0.004, cone=0.05)
    k.patch([(0.320, 0.768), (0.776, 0.768), (0.824, 0.838), (0.768, 0.908), (0.320, 0.912), (0.283, 0.840)], "rear", "Tail_Lamp", off=0.009, cone=0.05, cover=False)
    k.patch([(0.340, 0.800), (0.762, 0.800), (0.786, 0.838), (0.752, 0.876), (0.340, 0.880), (0.318, 0.840)], "rear", "Trim", off=0.014, cone=0.05, cover=False)
    k.patch([(0, 0.470), (0.200, 0.470), (0.235, 0.605), (0, 0.605)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.215), (0.700, 0.215), (0.740, 0.300), (0.690, 0.415), (0, 0.415)], "rear", "Trim", off=0.004)
    k.patch([(0.430, 0.305), (0.650, 0.305), (0.650, 0.388), (0.430, 0.388)], "rear", "Rim", off=0.008, cover=False)
    k.patch([(0.442, 0.317), (0.638, 0.317), (0.638, 0.376), (0.442, 0.376)], "rear", "Grille_Dark", off=0.012, cover=False)
    deck_lip(k, 0.740, acc, rise=0.045, run=0.17)
    k.splitter(0.065, "Trim")
    k.skirt(0.016, "Trim", height=0.05)
    flat_handles(k)
    k.side(2, mirror_z=0.090)
    floor_strips(k)


SPEC = shape(
    L=L, W=2.012, WB=2.946, FO=FO, R=0.366, rim=0.274, T=0.310, sill=0.180, nose=0.872, cowl=(0.54, 1.042), header=(1.18, 1.372), peak=1.450, rhead=(-0.37, 1.414), gend=(0.26, 1.128), tail=1.035,
    belt=(0.9, 0.9, 0.9, 0.9, 0.9), kind="coupe", flare=0.050, sweep=(0.20, 0.11), front_pow=2.0, rear_pow=2.4, shoulder=0.016, belt_in=0.060, roof_crown=0.036, bow_front=0.20, bow_rear=0.05, crease=34.0,
    profile=[(-0.98, 0.872), (-0.78, 0.928), (-0.58, 0.967), (-0.38, 0.998), (-0.08, 1.022), (0.22, 1.038), (0.54, 1.042), (0.82, 1.200), (1.02, 1.305), (1.18, 1.372), (1.42, 1.432), (1.90, 1.450), (2.30, 1.445), (2.576, 1.414), (2.82, 1.330), (3.02, 1.232), (3.206, 1.128), (3.42, 1.106), (3.72, 1.076), (4.037, 1.035)],
    plan=[(-0.98, 0.905), (-0.70, 0.925), (-0.40, 0.938), (0.0, 0.945), (1.00, 0.955), (2.00, 0.955), (2.95, 0.956), (3.55, 0.940), (4.037, 0.895)],
    belts=[(-0.98, 0.835), (-0.70, 0.875), (-0.40, 0.890), (0.0, 0.895), (1.00, 0.895), (2.00, 0.905), (2.50, 0.945), (3.00, 0.965), (3.55, 0.965), (4.037, 0.955)],
    crowns=[(-0.98, 0.004), (-0.4, 0.012), (0.0, 0.014), (0.6, 0.006), (2.0, 0.006), (2.95, 0.014), (4.037, 0.010)],
    rails=[(-0.98, 0.60), (-0.2, 0.68), (0.54, 0.800), (1.18, 0.715), (1.90, 0.685), (2.576, 0.665), (3.206, 0.690), (4.037, 0.67)],
    cabins=[(-0.98, 0.80), (0.54, 0.865), (1.20, 0.870), (2.00, 0.868), (2.55, 0.850), (3.206, 0.800), (4.037, 0.78)],
    feet=[(-0.98, 0.84), (0.54, 0.985), (1.20, 0.992), (2.05, 1.002), (2.50, 1.070), (3.206, 1.082), (4.037, 1.01)],
    glass_side=[(0.88, 2.04, 0.48, -0.05), (2.10, 2.50, -0.05, -0.26)], rear_pillar=0.055, rear_round=0.04, rail_in=0.040,
    front_lean=[(0.19, 0.05), (0.32, 0.06), (0.50, 0.03), (0.60, 0.0), (0.70, 0.05), (0.872, 0.03)], rear_lean=[(0.20, 0.09), (0.33, 0.07), (0.50, 0.03), (0.70, 0.0), (0.85, 0.06), (1.035, 0.08)],
    wheel_style="multi_spoke", paint_hex="1B74C8", paint_metallic=0.34, paint_roughness=0.24, rim_hex="222428", accent_hex="1A1C20",
)

if __name__ == "__main__":
    run("60", "Hellhound", SPEC, dress, __file__, slack=0.0030)
