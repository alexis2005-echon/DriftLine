"""52 Argent — Mercedes SLR McLaren, silver long-nose GT, side gill vents, gullwing roofline."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # F1-inspired pointed nose rib protruding cleanly at center front
    mb.add_box((0.0, -2.23, 0.492), (0.24, 0.24, 0.118), paint, rot_euler=(0.14, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, -2.30, 0.450), (0.16, 0.10, 0.095), "Grille_Dark", rot_euler=(0.10, 0.0, 0.0), mirror_x=False)
    # Prominent twin dark hood vents on long sloping bonnet
    mb.add_box((0.36, -0.66, 0.798), (0.18, 0.28, 0.018), "Grille_Dark", rot_euler=(0.08, 0.0, -0.04))
    # Signature side gill vents behind front wheel arch + bright horizontal strakes
    mb.add_box((0.935, -0.70, 0.535), (0.032, 0.38, 0.220), "Grille_Dark")
    for k in range(3):
        zz = 0.475 + k * 0.060
        mb.add_box((0.946, -0.70, zz), (0.016, 0.36, 0.014), paint)
    # Twin side-exit exhaust pipes in dark lower sill pocket
    mb.add_box((0.918, -0.64, 0.225), (0.036, 0.30, 0.072), "Trim")
    mb.add_box((0.938, -0.71, 0.225), (0.018, 0.068, 0.040), "Rim")
    mb.add_box((0.938, -0.60, 0.225), (0.018, 0.068, 0.040), "Rim")
    # Lower front splitter + rear lower diffuser apron
    mb.add_box((0.0, -2.14, 0.155), (1.36, 0.12, 0.026), "Trim", mirror_x=False)
    mb.add_box((0.0, 2.26, 0.225), (1.40, 0.10, 0.130), "Trim", mirror_x=False)


SPEC = {
    "length": 4.656, "width": 1.908, "height": 1.261, "wheelbase": 2.700, "front_overhang": 1.070,
    "wheel_r": 0.342, "rim_r": 0.246, "tire_w": 0.255, "track_f": 1.63, "track_r": 1.64,
    "arch_r": 0.378, "arch_z": 0.350, "sill_z": 0.148,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "B2B7BC", "paint_metallic": 0.48, "paint_roughness": 0.24,  # Crystal Laurit Silver
    "rim_hex": "D2D6DA", "rim_metallic": 0.74, "rim_roughness": 0.20,
    "fb_hw": 0.880, "fb_sweep": 0.34, "fb_pow": 1.48, "fb_belly": 0.030,
    "fb_z_bot": 0.160, "fb_z_mid": 0.385, "fb_z_top": 0.560, "fb_upper_cut": 0.44, "fb_upper_pull": 0.11,
    "rb_hw": 0.875, "rb_sweep": 0.24, "rb_pow": 1.68, "rb_belly": 0.032,
    "rb_z_bot": 0.200, "rb_z_mid": 0.520, "rb_z_top": 0.875, "rb_upper_cut": 0.72, "rb_upper_pull": 0.09,
    "a_foot_y": -0.140, "c_foot_y": 1.720, "no_b_pillar": True, "c_pillar_w": 0.215, "c_win_end_y": 1.280,
    "a_pillar_w": 0.066, "rail_drop": 0.042,
    "hood_crown": 0.032, "deck_crown": 0.020, "side_strip": False,
    "door_handle_ys": [0.680], "shut_line_ys": [-0.300, 0.760],
    "side_profile": [
        (-1.988, 0.160, 0.385, 0.560, 0.865, 0.916, 0.882),
        (-1.258, 0.150, 0.475, 0.735, 0.910, 0.952, 0.920),
        (-0.140, 0.148, 0.525, 0.840, 0.892, 0.938, 0.908),
        ( 0.760, 0.152, 0.550, 0.865, 0.898, 0.942, 0.912),
        ( 1.442, 0.168, 0.578, 0.898, 0.920, 0.958, 0.930),
        ( 2.088, 0.200, 0.520, 0.875, 0.868, 0.912, 0.882),
    ],
    # Gullwing roofline set far back near rear axle
    "roof_pts": [
        (0.420, 1.206, 0.630, 0.395, 1.236),
        (0.840, 1.234, 0.640, 0.840, 1.261),
        (1.320, 1.186, 0.618, 1.335, 1.214),
    ],
    "lower_intake": {"u_max": 0.62, "z_bot": 0.195, "z_top": 0.335},
    # Exact light layout per prompt
    "headlights": {"kind": "twin_round", "u0": 0.50, "u1": 0.92, "z_bot": 0.440, "z_top": 0.550},
    "taillights": {"kind": "thin_slit", "u0": 0.48, "u1": 0.92, "z_bot": 0.655, "z_top": 0.775},
    "cam_loc": (4.65, -4.55, 1.18), "cam_tgt": (0.0, -0.10, 0.54), "cam_lens": 45.0,
    "diffuser_fins": 5, "coat_weight": 0.92, "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("52", "Argent", "Tier_A", SPEC, __file__)
