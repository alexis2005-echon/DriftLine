"""35 Hooligan — Ford Focus RS Mk2, lime green 3-door hatch, widebody flares, roof spoiler, hood vents, black wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Big black RS twin-tier roof wing overhanging hatch!
    mb.add_box((0.0, 1.88, 1.485), (1.26, 0.24, 0.046), "Trim", rot_euler=(-0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.58, 1.84, 1.425), (0.048, 0.18, 0.125), "Trim")
    # Twin black hood vents!
    mb.add_box((0.36, -1.26, 0.858), (0.18, 0.28, 0.020), "Grille_Dark", rot_euler=(0.14, 0.0, 0.08))
    # Subtle widebody upper arch flares (clear of wheels!)
    mb.add_box((0.905, -1.29, 0.695), (0.048, 0.56, 0.052), paint)
    mb.add_box((0.905,  1.35, 0.715), (0.048, 0.56, 0.052), paint)
    # Aggressive black side skirts & front splitter
    mb.add_box((0.885, 0.04, 0.185), (0.048, 1.84, 0.052), paint)
    mb.add_box((0.0, -2.06, 0.168), (1.50, 0.14, 0.032), "Trim", mirror_x=False)


SPEC = {
    "length": 4.402, "width": 1.842, "height": 1.484, "wheelbase": 2.640, "front_overhang": 0.910,
    "wheel_r": 0.326, "rim_r": 0.236, "tire_w": 0.235, "track_f": 1.59, "track_r": 1.59,
    "arch_r": 0.362, "arch_z": 0.332, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "6AD414", "paint_metallic": 0.28, "paint_roughness": 0.30,  # Ultimate Green!
    "rim_hex": "1E2024", "rim_metallic": 0.52, "rim_roughness": 0.34,    # black multi-spoke wheels!
    "fb_hw": 0.855, "fb_sweep": 0.24, "fb_pow": 1.65, "fb_belly": 0.030,
    "fb_z_bot": 0.170, "fb_z_mid": 0.455, "fb_z_top": 0.675, "fb_upper_cut": 0.54, "fb_upper_pull": 0.10,
    "rb_hw": 0.850, "rb_sweep": 0.18, "rb_pow": 1.78, "rb_belly": 0.026,
    "rb_z_bot": 0.200, "rb_z_mid": 0.545, "rb_z_top": 0.955, "rb_upper_cut": 0.78, "rb_upper_pull": 0.05,
    "a_foot_y": -0.800, "b_pillar_y": 0.320, "c_foot_y": 1.920, "c_pillar_w": 0.240, "c_win_end_y": 1.460,
    "hood_crown": 0.024, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.240], "shut_line_ys": [-0.720, 0.360],
    "side_profile": [
        (-1.960, 0.170, 0.455, 0.675, 0.845, 0.905, 0.875),
        (-1.291, 0.158, 0.535, 0.825, 0.880, 0.922, 0.892),
        (-0.800, 0.155, 0.555, 0.890, 0.870, 0.918, 0.888),
        ( 0.320, 0.158, 0.575, 0.935, 0.875, 0.920, 0.888),
        ( 1.349, 0.172, 0.595, 0.975, 0.885, 0.925, 0.892),
        ( 2.020, 0.200, 0.545, 0.955, 0.845, 0.892, 0.860),
    ],
    "roof_pts": [
        (-0.080, 1.430, 0.640, -0.105, 1.458),
        ( 0.460, 1.458, 0.650,  0.460, 1.484),
        ( 1.180, 1.442, 0.640,  1.180, 1.468),
        ( 1.720, 1.404, 0.618,  1.740, 1.430),
    ],
    "grille": {"u_max": 0.42, "z_bot": 0.545, "z_top": 0.635, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.56, "z_bot": 0.195, "z_top": 0.440},
    "headlights": {"kind": "twin_round", "u0": 0.46, "u1": 0.92, "z_bot": 0.555, "z_top": 0.668},
    "taillights": {"kind": "one_rect", "u0": 0.56, "u1": 0.94, "z_bot": 0.680, "z_top": 0.920},
    "cam_loc": (4.05, -4.25, 1.34), "cam_tgt": (0.0, -0.05, 0.68), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("35", "Hooligan", "Tier_B", SPEC, __file__)
