"""238 Branchia: broad-hipped flat-twelve with straked doors (proportions: 1984 Italian mid-engine coupe)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import run_skin_car, shape, oval
from extra_A import bar, blade, disc, fix_side_window_spike, floor_pads, floor_strips, flush_tail, lamp, pipes, popup_rounds, ring_lamp, shrink, side_floor, slim

L, FO = 4.460, 1.068
F = -L / 2 + FO      # front axle


def dress(k):
    s = lambda pts: [(F + y, z) for y, z in pts]
    t = lambda pts: [(x, F + y) for x, y in pts]
    # sides: strakes that start behind the front wheel and run into the big opening before the rear one
    k.scoop(s([(1.50, 0.300), (1.74, 0.300), (1.86, 0.605), (1.50, 0.580)]), "side", (0.015, 0.07))
    for z in (0.325, 0.385, 0.440, 0.495, 0.548):
        k.vent(s([(0.64, z - 0.004), (1.50, z), (1.50, z + 0.026), (0.64, z + 0.018)]))
        bar(k, *[[(0.920 + a, F + 1.46, z + h + 0.026), (0.935 + a, F + 1.46, z + h + 0.026), (0.935 + a + 0.018, F + 1.72 + z * 0.22, z + h + 0.030), (0.920 + a + 0.010, F + 1.72 + z * 0.22, z + h + 0.030)] for a, h in ((0, 0), (0, 0.022))], k.paint, (False, False))
    # nose: a slatted band between two slim lamps, pop-ups behind them
    k.patch([(0, 0.350), (0.770, 0.350), (0.770, 0.476), (0, 0.480)], "front", "Trim", cone=-0.1)
    k.patch([(0, 0.368), (0.400, 0.368), (0.400, 0.462), (0, 0.464)], "front", "Grille_Dark", off=0.014)
    for a, b in ((0.440, 0.640), (0.665, 0.755)):
        k.patch([(a, 0.358), (b, 0.358), (b, 0.418), (a, 0.418)], "front", "Rim", off=0.015, cone=-0.1)
    k.patch([(0, 0.200), (0.700, 0.205), (0.700, 0.262), (0, 0.262)], "front", "Trim")
    k.popup(0.370, 0.695, F - 0.86, F - 0.62, 0.110, "square")
    # tail: black slats from side to side with the lamps behind them
    k.patch([(0, 0.548), (0.880, 0.548), (0.868, 0.722), (0, 0.724)], "rear", "Grille_Dark", off=0.003, cone=-0.1)
    for z in (0.560, 0.602, 0.644, 0.686):
        k.patch([(0.505, z), (0.862, z), (0.860, z + 0.024), (0.505, z + 0.024)], "rear", "Tail_Lamp", off=0.007, cone=-0.1, cover=False)
        k.patch([(0, z + 0.026), (0.480, z + 0.026), (0.480, z + 0.038), (0, z + 0.038)], "rear", "Trim", off=0.007, cover=False)
    k.plate(0.450, 0.285, 0.085)
    k.patch([(0, 0.255), (0.490, 0.262), (0.490, 0.352), (0, 0.352)], "rear", "Trim")
    pipes(k, [0.370, 0.445], 0.308, 0.032)
    # engine lid: louvres round its middle
    k.patch(t([(0, 2.80), (0.500, 2.80), (0.490, 3.05), (0, 3.05)]), "top", "Grille_Dark")
    k.patch(t([(0.360, 2.20), (0.500, 2.20), (0.500, 2.78), (0.360, 2.78)]), "top", "Grille_Dark")
    slim(k)
    k.side(2)
    fix_side_window_spike(k)
    floor_strips(k)
    side_floor(k)
    floor_pads(k)


SPEC = shape(
    L=L, W=1.976, WB=2.550, FO=FO, R=0.325, rim=0.235, T=0.270, sill=0.160, nose=0.520, cowl=(0.22, 0.815), header=(1.05, 1.108), peak=1.150, rhead=(-0.49, 1.090), gend=(-0.40, 1.035), tail=0.778,
    belt=(0.8, 0.8, 0.8, 0.8, 0.8), kind="mid", flare=0.016, sweep=(0.14, 0.07), front_pow=3.4, rear_pow=4.0, shoulder=0.018, belt_in=0.060, roof_crown=0.030, bow_front=0.20, bow_rear=0.0, crease=28.0, tuck=0.03,
    profile=[(-1.068, 0.520), (-0.94, 0.589), (-0.74, 0.656), (-0.54, 0.711), (-0.34, 0.744), (-0.04, 0.785), (0.22, 0.815), (0.36, 0.878), (0.56, 0.950), (0.76, 1.018), (1.05, 1.108), (1.26, 1.144), (1.40, 1.150), (1.66, 1.139), (2.06, 1.090), (2.15, 1.035), (2.36, 0.978), (2.66, 0.906), (2.96, 0.822), (3.08, 0.787), (3.392, 0.778)],
    plan=[(-1.068, 0.735), (-0.74, 0.800), (-0.44, 0.850), (-0.04, 0.881), (0.46, 0.894), (0.96, 0.900), (1.36, 0.919), (1.76, 0.944), (2.10, 0.967), (2.56, 0.955), (3.06, 0.931), (3.392, 0.900)],
    belts=[(-1.068, 0.498), (-0.74, 0.605), (-0.34, 0.722), (0.0, 0.755), (0.50, 0.765), (1.00, 0.752), (1.50, 0.775), (2.10, 0.820), (2.60, 0.820), (3.10, 0.778), (3.392, 0.755)],
    crowns=[(-1.068, 0.006), (0.0, 0.016), (0.6, 0.010), (2.0, 0.0), (2.55, 0.006), (3.392, 0.006)],
    rails=[(-1.068, 0.50), (-0.2, 0.60), (0.22, 0.700), (1.05, 0.545), (1.50, 0.530), (2.05, 0.530), (2.15, 0.530), (2.70, 0.560), (3.392, 0.58)],
    cabins=[(-1.068, 0.70), (0.22, 0.735), (0.90, 0.748), (1.55, 0.750), (2.05, 0.725), (2.60, 0.670), (3.10, 0.640), (3.392, 0.63)],
    feet=[(-1.068, 0.50), (0.22, 0.785), (0.70, 0.768), (1.50, 0.792), (2.05, 0.832), (2.60, 0.832), (3.10, 0.765), (3.392, 0.755)],
    glass_side=[(0.50, 1.53, 0.56, 0.11), (1.58, 2.00, 0.11, -0.02)], rail_in=0.035, rear_pillar=0.030,
    front_lean=[(0.17, 0.01), (0.27, 0.02), (0.33, 0.0), (0.520, 0.01)], rear_lean=[(0.17, 0.36), (0.28, 0.10), (0.42, 0.0), (0.53, 0.06), (0.778, 0.09)],
    track_f=1.470, wheel_style="5_spoke", paint_hex="E6E3DC", paint_metallic=0.05, paint_roughness=0.26, rim_hex="C5C9CE",
)

if __name__ == "__main__":
    run_skin_car("238", "Branchia", "Tier_A", SPEC, dress, __file__)
