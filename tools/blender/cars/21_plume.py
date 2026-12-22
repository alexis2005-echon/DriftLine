"""21 Plume — Lotus Elise (2006) yellow small mid-engine coupe with hardtop, side intakes."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Prominent signature dark Elise SIDE AIR INTAKES behind doors!
    mb.add_box((0.848, 0.62, 0.545), (0.048, 0.34, 0.195), "Grille_Dark", rot_euler=(0.0, 0.0, -0.08))
    # Front hood radiator exhaust vents (flush to hood slope!)
    mb.add_box((0.34, -1.24, 0.588), (0.22, 0.20, 0.016), "Grille_Dark", rot_euler=(0.24, 0.0, 0.14))
    # Outer bumper corner dark gill ducts + front chin splitter & side skirts
    mb.add_box((0.52, -1.74, 0.255), (0.19, 0.05, 0.088), "Grille_Dark", rot_euler=(0.0, 0.0, 0.32))
    mb.add_box((0.0, -1.76, 0.142), (1.38, 0.14, 0.026), "Trim", mirror_x=False)
    mb.add_box((0.825, -0.04, 0.155), (0.038, 1.48, 0.036), "Trim")
    # Subtle rear ducktail lip on engine clam
    mb.add_box((0.0, 1.84, 0.805), (1.32, 0.12, 0.042), paint, rot_euler=(-0.22, 0.0, 0.0), mirror_x=False)


SPEC = {
    "length": 3.785, "width": 1.719, "height": 1.143, "wheelbase": 2.300, "front_overhang": 0.720,
    "wheel_r": 0.296, "rim_r": 0.205, "tire_w": 0.205, "track_f": 1.49, "track_r": 1.54,
    "arch_r": 0.334, "arch_z": 0.300, "sill_z": 0.130,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "E8BE18", "paint_metallic": 0.22, "paint_roughness": 0.28,
    "rim_hex": "D2D5D8",
    "fb_hw": 0.785, "fb_sweep": 0.34, "fb_pow": 1.48, "fb_belly": 0.036,
    "fb_z_bot": 0.145, "fb_z_mid": 0.345, "fb_z_top": 0.505, "fb_upper_cut": 0.36, "fb_upper_pull": 0.15,
    "rb_hw": 0.800, "rb_sweep": 0.22, "rb_pow": 1.65, "rb_belly": 0.030,
    "rb_z_bot": 0.185, "rb_z_mid": 0.465, "rb_z_top": 0.785, "rb_upper_cut": 0.60, "rb_upper_pull": 0.08,
    "a_foot_y": -0.580, "c_foot_y": 0.920, "no_b_pillar": True, "c_pillar_w": 0.220, "a_pillar_w": 0.058,
    "hood_crown": 0.022, "deck_crown": 0.018, "side_strip": False,
    "door_handle_ys": [0.320], "shut_line_ys": [-0.460, 0.440],
    "side_profile": [
        (-1.552, 0.145, 0.345, 0.505, 0.780, 0.835, 0.805),
        (-1.172, 0.132, 0.440, 0.680, 0.820, 0.862, 0.835),
        (-0.580, 0.130, 0.465, 0.725, 0.800, 0.850, 0.820),
        ( 0.440, 0.132, 0.515, 0.768, 0.810, 0.860, 0.828),
        ( 1.128, 0.145, 0.555, 0.805, 0.830, 0.875, 0.840),
        ( 1.672, 0.185, 0.465, 0.785, 0.790, 0.835, 0.800),
    ],
    "roof_pts": [
        (0.060, 1.095, 0.555, 0.025, 1.120),
        (0.380, 1.122, 0.568, 0.380, 1.143),
        (0.720, 1.098, 0.550, 0.735, 1.120),
    ],
    "lower_intake": {"u_max": 0.48, "z_bot": 0.185, "z_top": 0.325},
    "headlights": {"kind": "large_round", "u0": 0.50, "u1": 0.88, "z_bot": 0.420, "z_top": 0.560},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.90, "z_bot": 0.585, "z_top": 0.725},
    "cam_loc": (3.35, -3.55, 1.38), "cam_tgt": (0.0, -0.05, 0.52), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("21", "Plume", "Tier_C", SPEC, __file__)
