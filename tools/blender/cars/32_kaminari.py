"""32 Kaminari — Nissan Skyline R34 GT-R, silver-green coupe, rear wing, front splitter, grey wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature R34 GT-R rear wing + thick side endplates
    mb.add_box((0.0, 2.08, 1.140), (1.44, 0.22, 0.044), paint, rot_euler=(0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.68, 2.06, 1.030), (0.048, 0.22, 0.220), paint)
    # Dark front chin splitter & side skirts
    mb.add_box((0.0, -2.14, 0.165), (1.50, 0.16, 0.042), "Trim", mirror_x=False)
    mb.add_box((0.865, 0.04, 0.180), (0.044, 1.78, 0.052), paint)
    # Outer lower bumper intercooler side ducts
    mb.add_box((0.54, -2.14, 0.295), (0.24, 0.06, 0.105), "Grille_Dark", rot_euler=(0.0, 0.0, 0.18))


SPEC = {
    "length": 4.600, "width": 1.785, "height": 1.360, "wheelbase": 2.665, "front_overhang": 0.945,
    "wheel_r": 0.326, "rim_r": 0.228, "tire_w": 0.235, "track_f": 1.54, "track_r": 1.54,
    "arch_r": 0.362, "arch_z": 0.332, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "6_spoke",
    "paint_hex": "9BA48F", "paint_metallic": 0.48, "paint_roughness": 0.30,  # Millennium Jade!
    "rim_hex": "6B7074", "rim_metallic": 0.68, "rim_roughness": 0.28,    # bronze/grey 6-spoke wheels
    "fb_hw": 0.835, "fb_sweep": 0.14, "fb_pow": 1.85, "fb_belly": 0.024,
    "fb_z_bot": 0.175, "fb_z_mid": 0.445, "fb_z_top": 0.640, "fb_upper_cut": 0.54, "fb_upper_pull": 0.06,
    "rb_hw": 0.830, "rb_sweep": 0.12, "rb_pow": 1.92, "rb_belly": 0.020,
    "rb_z_bot": 0.210, "rb_z_mid": 0.525, "rb_z_top": 0.910, "rb_upper_cut": 0.76, "rb_upper_pull": 0.04,
    "a_foot_y": -0.680, "c_foot_y": 1.460, "no_b_pillar": True, "c_pillar_w": 0.185,
    "hood_crown": 0.020, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.620, 0.480],
    "side_profile": [
        (-2.160, 0.175, 0.445, 0.640, 0.825, 0.875, 0.845),
        (-1.355, 0.158, 0.525, 0.800, 0.855, 0.895, 0.865),
        (-0.680, 0.155, 0.540, 0.855, 0.845, 0.892, 0.862),
        ( 0.480, 0.158, 0.558, 0.885, 0.850, 0.895, 0.865),
        ( 1.310, 0.170, 0.575, 0.910, 0.860, 0.898, 0.868),
        ( 2.180, 0.210, 0.525, 0.910, 0.825, 0.870, 0.838),
    ],
    "roof_pts": [
        (-0.040, 1.310, 0.625, -0.065, 1.338),
        ( 0.440, 1.336, 0.635,  0.440, 1.360),
        ( 0.960, 1.315, 0.620,  0.975, 1.338),
    ],
    "grille": {"u_max": 0.42, "z_bot": 0.505, "z_top": 0.620, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.50, "z_bot": 0.220, "z_top": 0.375},
    "headlights": {"kind": "thin_slit", "u0": 0.46, "u1": 0.92, "z_bot": 0.515, "z_top": 0.625},
    "taillights": {"kind": "one_rect", "u0": 0.46, "u1": 0.92, "z_bot": 0.655, "z_top": 0.815},
    "cam_loc": (4.05, -4.35, 1.24), "cam_tgt": (0.0, -0.05, 0.62), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("32", "Kaminari", "Tier_B", SPEC, __file__)
