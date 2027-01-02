"""69 Fenghuang: four-motor electric hypercar: claws of light, black canopy with a fin down its back, swan-neck wing (proportions: 2024 electric hypercar).
Measures looked up (no sheet): 4.966 x 2.029 x 1.295, wheelbase 2.900. Everything else is by eye from the photo."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extra_S import fix_side_window_spike, flat_handles, floor_strips, run, strip
from skin_builder import oval, shape

L, FO = 4.966, 1.010
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    acc = k.accent
    fix_side_window_spike(k)
    k.roof(acc, inset=-0.015)
    # no rear window: a dark spine from the roof to the tail, a fin on it
    k.patch(t([(0, 2.160), (0.440, 2.160), (0.340, 3.300), (0, 3.420)]), "top", acc, off=0.005, cone=0.2)
    z = lambda y: k.at("top", 0.0, F + y)[0].z
    k.block([(-0.012, F + 2.10, z(2.10) - 0.03), (0.012, F + 2.10, z(2.10) - 0.03), (0.012, F + 2.10, z(2.10) + 0.006), (-0.012, F + 2.10, z(2.10) + 0.006)],
            [(-0.012, F + 3.56, z(3.56) - 0.03), (0.012, F + 3.56, z(3.56) - 0.03), (0.012, F + 3.50, z(3.56) + 0.110), (-0.012, F + 3.50, z(3.56) + 0.110)], "Carbon", mirror=False)
    # sides: a dark slash from the window down to the sill, the intake behind it
    k.patch(s([(1.400, 0.300), (1.590, 0.300), (1.990, 0.850), (1.850, 0.850)]), "side", "Carbon", off=0.005, cone=0.05)
    k.scoop(s([(1.820, 0.350), (2.190, 0.370), (2.230, 0.600), (2.080, 0.690), (1.990, 0.640)]), "side", (0.01, 0.13), cone=0.02)
    # nose: low wide mouth on a big carbon lip
    k.scoop([(0, 0.205), (0.600, 0.205), (0.740, 0.290), (0.560, 0.345), (0, 0.372)], "front", 0.08)
    # lamps (photo): a claw: slim dark wedge above, one thick line of light down the outer end and back inwards below
    k.patch([(0.430, 0.555), (0.640, 0.570), (0.830, 0.620), (0.915, 0.765), (0.690, 0.685)], "front", "Trim", off=0.004, cone=0.05)
    strip(k, [(0.450, 0.573), (0.690, 0.662), (0.868, 0.732)], "front", 0.013, "Head_Lamp", off=0.009, cone=0.05)
    k.patch(oval(0.765, 0.645, 0.034, 0.028, 6), "front", "Head_Lamp", off=0.009, cone=0.05)
    strip(k, [(0.500, 0.432), (0.790, 0.468), (0.858, 0.560), (0.900, 0.735)], "front", 0.056, "Trim", off=0.004, cone=0.05)
    strip(k, [(0.515, 0.434), (0.785, 0.470), (0.853, 0.562), (0.893, 0.720)], "front", 0.038, "Head_Lamp", off=0.009, cone=0.05)
    # tail: one line of light from side to side with a hook at each end
    k.patch([(0, 0.745), (0.700, 0.735), (0.820, 0.600), (0.900, 0.620), (0.915, 0.790), (0.840, 0.870), (0, 0.875)], "rear", "Trim", off=0.004, cone=0.05)
    strip(k, [(0, 0.815), (0.760, 0.808), (0.868, 0.745), (0.858, 0.635)], "rear", 0.026, "Tail_Lamp", off=0.009, cone=0.05)
    k.patch([(0, 0.510), (0.270, 0.510), (0.270, 0.630), (0, 0.630)], "rear", "Trim", off=0.004)
    k.patch([(0, 0.165), (0.840, 0.170), (0.860, 0.300), (0.720, 0.430), (0, 0.430)], "rear", "Carbon", off=0.004, cone=0.05)
    for x in (0.0, 0.34, 0.62):
        k.box((x, k.y1 - 0.13, 0.250), (0.018, 0.22, 0.18), "Carbon", mirror=x > 0)
    # the wing hangs from two necks that reach over it
    k.wing(F + 3.800, 1.255, 0.900, 0.280, "Carbon", posts=(), tilt=0.10, plate=0.13, plate_mat="Rim")
    a, b = 0.400, 0.424
    neck = lambda y0, y1, z0, z1: [(a, F + y0, z0), (b, F + y0, z0), (b, F + y1, z1), (a, F + y1, z1)]
    k.block(neck(3.260, 3.460, 0.960, 0.960), neck(3.440, 3.560, 1.290, 1.330), "Carbon")
    k.block([(a, F + 3.440, 1.290), (b, F + 3.440, 1.290), (b, F + 3.440, 1.345), (a, F + 3.440, 1.345)], [(a, F + 3.820, 1.262), (b, F + 3.820, 1.262), (b, F + 3.820, 1.302), (a, F + 3.820, 1.302)], "Carbon")
    k.splitter(0.075, "Carbon")
    k.skirt(0.022, "Carbon", height=0.07)
    flat_handles(k)
    k.side(2, mirror_z=0.110)
    floor_strips(k)


SPEC = shape(
    L=L, W=2.029, WB=2.900, FO=FO, R=0.360, rim=0.284, T=0.290, sill=0.145, nose=0.545, cowl=(0.08, 0.880), header=(0.96, 1.230), peak=1.295, rhead=(-0.84, 1.240), gend=(-0.77, 1.226), tail=0.950,
    belt=(0.9, 0.9, 0.9, 0.9, 0.9), kind="mid", flare=0.006, sweep=(0.44, 0.24), front_pow=2.1, rear_pow=2.5, shoulder=0.020, belt_in=0.090, roof_crown=0.036, bow_front=0.32, bow_rear=0.0, crease=30.0,
    profile=[(-1.01, 0.545), (-0.80, 0.642), (-0.50, 0.745), (-0.20, 0.822), (0.08, 0.880), (0.50, 1.060), (0.96, 1.230), (1.22, 1.280), (1.50, 1.295), (1.80, 1.280), (2.06, 1.240), (2.40, 1.165), (2.85, 1.070), (3.30, 0.995), (3.70, 0.960), (3.956, 0.950)],
    plan=[(-1.01, 0.870), (-0.65, 0.930), (-0.40, 0.970), (0.0, 0.998), (0.60, 0.955), (1.30, 0.942), (2.00, 0.968), (2.50, 1.000), (2.90, 1.008), (3.35, 0.990), (3.956, 0.905)],
    belts=[(-1.01, 0.515), (-0.65, 0.665), (-0.40, 0.760), (0.0, 0.840), (0.50, 0.825), (1.30, 0.830), (2.00, 0.872), (2.50, 0.925), (2.90, 0.942), (3.40, 0.925), (3.956, 0.890)],
    crowns=[(-1.01, 0.004), (-0.4, 0.024), (0.0, 0.036), (0.5, 0.008), (2.0, 0.008), (2.90, 0.036), (3.956, 0.012)],
    rails=[(-1.01, 0.52), (-0.1, 0.62), (0.08, 0.700), (0.96, 0.600), (1.50, 0.570), (2.06, 0.555), (2.85, 0.500), (3.956, 0.52)],
    cabins=[(-1.01, 0.78), (0.08, 0.740), (0.60, 0.775), (1.30, 0.782), (2.00, 0.738), (2.50, 0.665), (3.30, 0.600), (3.956, 0.60)],
    feet=[(-1.01, 0.52), (0.08, 0.872), (0.60, 0.885), (1.30, 0.908), (2.00, 0.945), (2.50, 0.978), (2.90, 0.985), (3.40, 0.960), (3.956, 0.92)],
    glass_side=[(0.58, 1.70, 0.50, 0.02), (1.76, 2.36, 0.02, -0.30)], rear_pillar=0.050, rear_round=0.02, rail_in=0.040,
    front_lean=[(0.155, 0.0), (0.28, 0.0), (0.42, 0.03), (0.545, 0.05)], rear_lean=[(0.165, 0.09), (0.40, 0.03), (0.60, 0.0), (0.78, 0.03), (0.950, 0.06)],
    wheel_style="multi_spoke", paint_hex="BC1C28", paint_metallic=0.38, paint_roughness=0.22, rim_hex="A9AFB6", accent_hex="16181C", use_carbon=True,
)

if __name__ == "__main__":
    run("69", "Fenghuang", SPEC, dress, __file__, slack=0.0030)
