"""72 Constable: twin-turbo autobahn pursuit coupe (proportions: modern German sports coupe)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import oval, run_skin_car, shape


def dress(k):
    k.grille([(0, 0.390), (0.34, 0.395), (0.42, 0.560), (0.36, 0.620), (0, 0.630)], "Trim", upright=(0.07, 0.14, 0.21, 0.28))
    k.grille([(0.50, 0.220), (0.84, 0.255), (0.83, 0.450), (0.58, 0.420)])
    k.grille([(0, 0.215), (0.42, 0.215), (0.38, 0.330), (0, 0.330)])
    k.lamp([(0.44, 0.595), (0.74, 0.590), (0.865, 0.670), (0.85, 0.765), (0.50, 0.680)], [(0.49, 0.614), (0.73, 0.611), (0.82, 0.668), (0.81, 0.700), (0.72, 0.652), (0.51, 0.645)])
    k.patch([(0.20, -1.38), (0.34, -1.36), (0.32, -1.16), (0.22, -1.18)], "top", "Grille_Dark")
    k.vent([(-0.98, 0.580), (-0.78, 0.610), (-0.74, 0.700), (-0.94, 0.690)])
    k.tail([(0.42, 0.740), (0.80, 0.720), (0.86, 0.790), (0.84, 0.870), (0.46, 0.865)], [(0.46, 0.762), (0.79, 0.745), (0.825, 0.792), (0.80, 0.838), (0.77, 0.835), (0.77, 0.780), (0.48, 0.792)])
    k.plate(0.600, 0.28)
    k.valance(0.340, 0.68)
    k.tips([0.40, 0.52], 0.280, 0.048)
    k.splitter(0.045)
    k.skirt(0.012)
    k.side(2, mirror="Trim")


SPEC = shape(
    L=4.680, W=1.940, WB=2.740, FO=0.870, R=0.344, rim=0.256, T=0.265, sill=0.150, nose=0.710, cowl=(0.52, 0.950), header=(1.20, 1.270), peak=1.320, rhead=(-0.30, 1.270), gend=(0.54, 1.010), tail=0.960,
    belt=(0.840, 0.880, 0.905, 0.955, 0.910), kind="coupe", flare=0.036, taper=(0.88, 0.88), waist=0.030, sweep=(0.28, 0.20), shoulder=0.022, crown=(0.030, 0.035), creases=[1.94], crease=32.0,
    wheel_style="6_spoke", paint_hex="1A2332", paint_metallic=0.52, paint_roughness=0.22, rim_hex="D4D9E0",
)

if __name__ == "__main__":
    run_skin_car("72", "Constable", "Tier_B", SPEC, dress, __file__)
