"""07 Tenjin — Toyota MR2 SW20, teal mid-engine coupe, widebody flares, white wheels, rear wing, closed pop-ups."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Closed pop-up headlight lids (clean rectangular seams on sloping hood)
    mb.add_box((0.54, -1.78, 0.562), (0.28, 0.24, 0.022), paint, rot_euler=(0.24, 0.0, 0.14))
    mb.add_box((0.54, -1.78, 0.574), (0.29, 0.014, 0.014), "Trim", rot_euler=(0.24, 0.0, 0.14))
    # Rear wing (body-coloured mid-height spoiler on twin endplates)
    mb.add_box((0.0, 1.88, 0.960), (1.38, 0.22, 0.040), paint, rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.66, 1.88, 0.895), (0.042, 0.24, 0.150), paint)
    # Iconic SW20 side air intakes behind doors!
    mb.add_box((0.865, 0.64, 0.530), (0.045, 0.34, 0.180), "Grille_Dark")
    mb.add_box((0.878, 0.64, 0.530), (0.026, 0.34, 0.022), paint)
    # Subtle widebody overfender flares framing upper wheel arches (never covering wheels!)
    mb.add_box((0.862, -1.27, 0.675), (0.045, 0.56, 0.052), paint)
    mb.add_box((0.870,  1.13, 0.688), (0.052, 0.58, 0.056), paint)
    # Black front chin splitter + side skirts
    mb.add_box((0.0, -2.01, 0.150), (1.42, 0.22, 0.028), "Trim", mirror_x=False)
    mb.add_box((0.855, -0.05, 0.165), (0.050, 1.56, 0.040), "Trim")
    # Dark rear engine deck louvres behind cockpit
    mb.add_box((0.0, 1.24, 0.872), (0.98, 0.48, 0.022), "Grille_Dark", rot_euler=(-0.05, 0.0, 0.0), mirror_x=False)


SPEC = {
    "length": 4.170, "width": 1.720, "height": 1.240, "wheelbase": 2.400, "front_overhang": 0.815,
    "wheel_r": 0.296, "rim_r": 0.194, "tire_w": 0.215, "track_f": 1.51, "track_r": 1.53,
    "arch_r": 0.334, "arch_z": 0.300, "sill_z": 0.140,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "1E5B68", "paint_metallic": 0.44, "paint_roughness": 0.30,
    "rim_hex": "ECEEF0", "rim_metallic": 0.18, "rim_roughness": 0.38,  # white 5-spoke wheels!
    "fb_hw": 0.780, "fb_sweep": 0.28, "fb_pow": 1.55, "fb_belly": 0.030,
    "fb_z_bot": 0.155, "fb_z_mid": 0.365, "fb_z_top": 0.505, "fb_upper_cut": 0.38, "fb_upper_pull": 0.14,
    "rb_hw": 0.790, "rb_sweep": 0.18, "rb_pow": 1.75, "rb_belly": 0.028,
    "rb_z_bot": 0.195, "rb_z_mid": 0.500, "rb_z_top": 0.825, "rb_upper_cut": 0.65, "rb_upper_pull": 0.06,
    "a_foot_y": -0.580, "c_foot_y": 1.040, "no_b_pillar": True, "c_pillar_w": 0.210, "a_pillar_w": 0.060,
    "hood_crown": 0.020, "deck_crown": 0.016, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.520, 0.460],
    "side_profile": [
        (-1.790, 0.155, 0.365, 0.505, 0.780, 0.835, 0.805),
        (-1.270, 0.142, 0.455, 0.690, 0.815, 0.865, 0.830),
        (-0.580, 0.140, 0.480, 0.810, 0.800, 0.855, 0.822),
        ( 0.460, 0.142, 0.515, 0.840, 0.805, 0.862, 0.828),
        ( 1.130, 0.148, 0.540, 0.858, 0.820, 0.875, 0.838),
        ( 1.900, 0.195, 0.500, 0.825, 0.780, 0.825, 0.790),
    ],
    "roof_pts": [
        (0.080, 1.190, 0.570, 0.045, 1.216),
        (0.380, 1.218, 0.582, 0.380, 1.240),
        (0.740, 1.195, 0.568, 0.755, 1.216),
    ],
    "lower_intake": {"u_max": 0.54, "z_bot": 0.200, "z_top": 0.345},
    # Thin slit BELOW closed pop-up lids!
    "headlights": {"kind": "thin_slit", "u0": 0.48, "u1": 0.88, "z_bot": 0.410, "z_top": 0.468},
    "taillights": {"kind": "twin_round", "u0": 0.44, "u1": 0.90, "z_bot": 0.610, "z_top": 0.770},
    "cam_loc": (3.95, -4.15, 1.58), "cam_tgt": (0.0, -0.02, 0.58), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("07", "Tenjin", "Tier_D", SPEC, __file__)
