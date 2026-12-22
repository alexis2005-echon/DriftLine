"""25 Kanzler — Mercedes CLK 500 (2004) black pillarless coupe, black wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Subtle silver/chrome lower door accent strip (matches photo!)
    mb.add_box((0.865, 0.06, 0.465), (0.016, 1.88, 0.018), "Rim")
    # Small outer fog lamps inside lower bumper grille
    mb.add_disc((0.56, -2.18, 0.275), -1.0, 0.042, 8, "Head_Lamp", thickness=0.014, rot_z=0.22)
    # Subtle rear trunk lip spoiler + side skirts & front chin lip
    mb.add_box((0.0, 2.22, 0.945), (1.32, 0.10, 0.036), paint, mirror_x=False)
    mb.add_box((0.825, 0.02, 0.175), (0.038, 1.88, 0.040), paint)
    mb.add_box((0.0, -2.20, 0.172), (1.46, 0.12, 0.028), "Trim", mirror_x=False)


SPEC = {
    "length": 4.638, "width": 1.740, "height": 1.408, "wheelbase": 2.715, "front_overhang": 0.920,
    "wheel_r": 0.320, "rim_r": 0.220, "tire_w": 0.225, "track_f": 1.50, "track_r": 1.49,
    "arch_r": 0.358, "arch_z": 0.326, "sill_z": 0.155,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "17191D", "paint_metallic": 0.36, "paint_roughness": 0.28,
    "rim_hex": "26292E", "rim_metallic": 0.58, "rim_roughness": 0.32,  # black 5-spoke wheels!
    "fb_hw": 0.815, "fb_sweep": 0.24, "fb_pow": 1.68, "fb_belly": 0.030,
    "fb_z_bot": 0.175, "fb_z_mid": 0.440, "fb_z_top": 0.655, "fb_upper_cut": 0.52, "fb_upper_pull": 0.10,
    "rb_hw": 0.810, "rb_sweep": 0.18, "rb_pow": 1.78, "rb_belly": 0.026,
    "rb_z_bot": 0.210, "rb_z_mid": 0.520, "rb_z_top": 0.925, "rb_upper_cut": 0.76, "rb_upper_pull": 0.06,
    "a_foot_y": -0.680, "c_foot_y": 1.560, "pillarless": True, "c_pillar_w": 0.195,
    "hood_crown": 0.024, "deck_crown": 0.016, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.620, 0.500],
    "side_profile": [
        (-2.080, 0.175, 0.440, 0.655, 0.805, 0.855, 0.825),
        (-1.399, 0.158, 0.520, 0.800, 0.825, 0.870, 0.840),
        (-0.680, 0.155, 0.540, 0.865, 0.820, 0.868, 0.838),
        ( 0.500, 0.156, 0.558, 0.900, 0.820, 0.868, 0.838),
        ( 1.316, 0.170, 0.578, 0.930, 0.825, 0.870, 0.835),
        ( 2.138, 0.210, 0.520, 0.925, 0.800, 0.845, 0.812),
    ],
    "roof_pts": [
        (-0.020, 1.352, 0.610, -0.050, 1.380),
        ( 0.460, 1.382, 0.622,  0.460, 1.408),
        ( 1.020, 1.352, 0.605,  1.035, 1.378),
    ],
    "grille": {"u_max": 0.40, "z_bot": 0.510, "z_top": 0.640, "mat": "Grille_Dark", "slat_mat": "Rim", "slats": [0.25, 0.55, 0.85]},
    "lower_intake": {"u_max": 0.50, "z_bot": 0.215, "z_top": 0.340},
    "headlights": {"kind": "wide_rect", "u0": 0.44, "u1": 0.90, "z_bot": 0.520, "z_top": 0.648},
    "taillights": {"kind": "thin_slit", "u0": 0.48, "u1": 0.92, "z_bot": 0.680, "z_top": 0.835},
    "cam_loc": (4.05, -4.35, 1.24), "cam_tgt": (0.0, -0.05, 0.62), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("25", "Kanzler", "Tier_C", SPEC, __file__)
