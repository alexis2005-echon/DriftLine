"""218 Bootlegger: long fastback muscle coupe: full-width dark grille in a chrome loop, rear window sunk between buttresses (proportions: stock 1969 sheet, face and tail of 1970)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from skin_builder import Vector, run_skin_car, shape
from extra_D import along, doors, floor_strips, flush_tail, panes, plate, round_lamp, well

F = -1.6580      # front axle
ZF, ZR = 1.085, 1.085      # heights read from the sheet's front and rear view, brought to the scale of its side view


def dress(k):
    f = lambda *p: [(x, z * ZF) for x, z in p]
    r = lambda *p: [(x, z * ZR) for x, z in p]
    s = lambda *p: along(k, p)
    # sunken rear window and the deck in front of its foot, between the buttresses
    g = lambda y: max(1.245 - 0.60 * (y - F - 2.76), k.zc(F + 3.58) - 0.004)
    well(k, [(0, F + 2.76), (0.49, F + 2.76), (0.50, F + 3.26), (0.50, F + 3.56), (0, F + 3.56)], g, k.paint)
    k.solid.append([[Vector((x, F + y, g(F + y) + 0.006)) for x, y in ((-0.44, 2.79), (0.44, 2.79), (0.44, 3.22), (-0.44, 3.22))], "Car_Glass", False])
    plate(k, f((0, 0.560), (0.840, 0.560), (0.880, 0.690), (0.840, 0.803), (0, 0.803)), "front", "Rim")
    plate(k, f((0, 0.600), (0.810, 0.600), (0.845, 0.690), (0.810, 0.778), (0, 0.778)), "front", "Grille_Dark", off=0.014)
    plate(k, f((0, 0.700), (0.800, 0.700), (0.800, 0.712), (0, 0.712)), "front", "Rim", off=0.020)
    plate(k, f((0.52, 0.635), (0.750, 0.635), (0.750, 0.680), (0.52, 0.680)), "front", "Head_Lamp", off=0.022)
    round_lamp(k, 0.66, 0.425 * ZF, 0.050, n=7)
    k.bumper(0.535, 0.640, out=0.045)
    flush_tail(k, [(0.150, 0.650), (0.865, 0.650), (0.865, 0.772), (0.150, 0.772)], [(0.164, 0.664), (0.501, 0.664), (0.501, 0.758), (0.164, 0.758)], [(0.513, 0.664), (0.851, 0.664), (0.851, 0.758), (0.513, 0.758)])
    k.bumper(0.480, 0.610, rear=True, out=0.014)
    k.plate(0.370, 0.20, 0.11)
    k.tips([0.42], 0.330, 0.042)
    # the two hood recesses and the scoop let into the door
    k.patch([(0.24, F - 0.36), (0.58, F - 0.36), (0.58, F - 0.29), (0.24, F - 0.29)], "top", "Grille_Dark")
    k.scoop(s((0.76, 0.735), (0.99, 0.755), (0.99, 0.895), (0.76, 0.905)), "side", (0.030, 0.006), k.paint)
    k.vent(s((0.755, 0.740), (0.785, 0.740), (0.785, 0.900), (0.755, 0.900)))
    panes(k, [[(1.05, 1.020), (1.95, 1.018), (1.95, 1.270), (1.60, 1.290), (1.30, 1.285)], [(1.99, 1.018), (2.57, 1.040), (2.52, 1.085), (2.18, 1.225), (1.99, 1.265)]])
    doors(k, [[(0.735, 0.38), (0.70, 0.65), (0.72, 0.96)], [(2.02, 0.38), (2.04, 0.70), (2.00, 1.00)]], 1.14, [(1.93, 0.870)], handle_mat="Rim", mirror_mat="Rim", mirror_z=0.10)
    floor_strips(k)


SPEC = shape(
    L=5.258, W=1.948, WB=2.972, FO=0.971, R=0.362, rim=0.215, T=0.235, sill=0.28, nose=0.885, cowl=(0.74, 1.041), header=(1.21, 1.356), peak=1.364,
    rhead=(-0.292, 1.304), gend=(0.648, 0.943), tail=0.85, belt=(0.8, 0.8, 0.8, 0.8, 0.8), flare=0.004,
    roof_mid=F + 1.8, stations=[F + y for y in [0.74, 0.9, 1.21, 1.8, 2.24, 2.68, 3.62]],
    profile=[(-0.971, 0.885), (-0.713, 0.944), (-0.398, 0.98), (0.04, 1.008), (0.66, 1.009), (0.74, 1.041), (1.21, 1.356), (1.26, 1.364), (1.92, 1.356), (2.44, 1.328), (2.68, 1.304), (2.72, 1.3), (3.62, 0.943), (3.787, 0.905), (3.954, 0.882), (4.287, 0.85)],
    plan=[(-0.971, 0.88), (-0.713, 0.904), (-0.398, 0.927), (0, 0.948), (0.44, 0.951), (0.72, 0.936), (2.54, 0.943), (3.22, 0.925), (3.62, 0.9), (3.954, 0.876), (4.287, 0.844)],
    belts=[(-0.971, 0.8), (-0.5, 0.88), (0, 0.92), (0.7, 0.915), (1.5, 0.9), (2.3, 0.915), (2.972, 0.935), (3.6, 0.865), (4.287, 0.8)],
    crowns=[(-0.971, 0.006), (0, 0.014), (0.7, 0.004), (2.272, 0.004), (2.972, 0.014), (4.287, 0.006)],
    rails=[(-0.971, 0.62), (0, 0.68), (0.74, 0.77), (1.21, 0.625), (1.8, 0.61), (2.68, 0.585), (3.2, 0.6), (3.62, 0.63), (4.287, 0.62)],
    cabins=[(-0.971, 0.74), (0.74, 0.81), (1.4, 0.815), (2.2, 0.8), (2.8, 0.77), (3.3, 0.71), (3.62, 0.68), (4.287, 0.66)],
    feet=[(-0.971, 0.815), (0.74, 0.975), (1.4, 0.99), (2.2, 1), (2.8, 1.01), (3.3, 0.95), (3.62, 0.895), (4.287, 0.825)],
    glass_side=[], sweep=(0.052, 0.056), front_pow=1.60, rear_pow=1.60,
    front_lean=[(0.25, 0.64), (0.28, 0.628), (0.35, 0.452), (0.45, 0.152), (0.55, 0.012), (0.65, 0.004), (0.885, 0.052)], rear_lean=[(0.25, 0.25), (0.28, 0.25), (0.35, 0.25), (0.45, 0.05), (0.55, 0.006), (0.65, 0.034), (0.75, 0.034), (0.85, 0.034)],
    wheel_style="5_spoke", paint_hex="141518", paint_metallic=0.34, paint_roughness=0.22, rim_hex="D0D3D6", shoulder=0.014, belt_in=0.05, roof_crown=0.045, bow_front=0.14, bow_rear=0.02, rear_glass=False, crease=34.0,
)

if __name__ == "__main__":
    run_skin_car("218", "Bootlegger", "Tier_D", SPEC, dress, __file__)
