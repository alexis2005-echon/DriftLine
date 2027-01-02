"""71 Marshal: wide-shouldered V8 highway interceptor (proportions: modern muscle sedan)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import oval, run_skin_car, shape


def dress(k):
    k.grille([(0, 0.560), (0.52, 0.570), (0.56, 0.690), (0, 0.710)], "Trim")
    k.grille([(0, 0.240), (0.58, 0.245), (0.66, 0.450), (0, 0.460)])
    k.lamp([(0.54, 0.600), (0.84, 0.625), (0.925, 0.715), (0.90, 0.800), (0.57, 0.715)], [(0.59, 0.622), (0.83, 0.645), (0.875, 0.705), (0.86, 0.728), (0.80, 0.680), (0.60, 0.655)])
    for z in (0.330, 0.540, 0.720):
        k.box((0, k.y0 - 0.10, z), (0.76, 0.036, 0.036), "Trim", mirror=False)
    k.box((0.36, k.y0 - 0.085, 0.525), (0.042, 0.052, 0.48), "Trim")
    k.patch([(0.16, -1.50), (0.36, -1.48), (0.34, -1.24), (0.18, -1.26)], "top", "Grille_Dark")
    k.vent([(-0.98, 0.560), (-0.84, 0.580), (-0.78, 0.800), (-0.92, 0.800)])
    k.tail([(0, 0.840), (0.86, 0.820), (0.91, 0.880), (0.88, 0.960), (0, 0.970)], [(0, 0.862), (0.85, 0.845), (0.88, 0.882), (0.86, 0.905), (0, 0.895)])
    k.plate(0.660, 0.30)
    k.valance(0.340, 0.66)
    k.tips([0.62], 0.280, 0.052)
    k.side(4, handle="Trim", mirror="Trim")


SPEC = shape(
    L=5.060, W=1.980, WB=3.050, FO=0.950, R=0.358, rim=0.246, T=0.255, sill=0.170, nose=0.800, cowl=(0.56, 1.020), header=(1.30, 1.395), peak=1.450, rhead=(-0.34, 1.395), gend=(0.48, 1.110), tail=1.055,
    belt=(0.930, 0.960, 0.985, 1.050, 1.005), kind="sedan", flare=0.034, taper=(0.91, 0.90), waist=0.030, sweep=(0.22, 0.14), shoulder=0.020, crown=(0.030, 0.035), creases=[1.96], crease=32.0,
    wheel_style="5_spoke", paint_hex="141820", paint_metallic=0.45, paint_roughness=0.25, rim_hex="B6BBC4",
)

if __name__ == "__main__":
    run_skin_car("71", "Marshal", "Tier_C", SPEC, dress, __file__)
