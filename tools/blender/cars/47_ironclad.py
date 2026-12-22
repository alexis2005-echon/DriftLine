"""47 Ironclad — Chevrolet Corvette C6.R (race), red, big rear wing on posts, large splitter, wide flares, white wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Large race carbon front splitter + side skirts
    mb.add_box((0.0, -2.06, 0.130), (1.80, 0.24, 0.030), "Trim", mirror_x=False)
    mb.add_box((0.960, 0.02, 0.140), (0.060, 1.88, 0.042), "Trim")
    # Big C6.R carbon rear wing on twin posts with endplates
    mb.add_box((0.0, 2.22, 1.215), (1.82, 0.28, 0.040), "Trim", rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.90, 2.22, 1.205), (0.028, 0.34, 0.210), "Trim")
    mb.add_box((0.46, 2.12, 1.045), (0.038, 0.18, 0.320), "Trim")
    # Recessed dark hood radiator extractor vent
    mb.add_box((0.0, -1.48, 0.728), (0.58, 0.44, 0.022), "Grille_Dark", rot_euler=(0.08, 0.0, 0.0), mirror_x=False)
    # Raised front fender peaks over front wheel arches
    f_ys = (-1.82, -1.52, -1.22, -0.88, -0.52)
    f_dl = (0.008, 0.032, 0.044, 0.032, 0.008)
    for i in range(len(f_ys) - 1):
        y0, y1 = f_ys[i], f_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        mb.add_quad((p0[5], y0, p0[2]), (p1[5], y1, p1[2]), (p1[5] - 0.15, y1, p1[2] + f_dl[i + 1]), (p0[5] - 0.15, y0, p0[2] + f_dl[i]), paint)
        mb.add_quad((p0[5] - 0.15, y0, p0[2] + f_dl[i]), (p1[5] - 0.15, y1, p1[2] + f_dl[i + 1]), (p1[5] - 0.30, y1, p1[2] - 0.010), (p0[5] - 0.30, y0, p0[2] - 0.010), paint)
    # Wide rear race fender shoulder flares
    r_ys = (0.86, 1.18, 1.48, 1.82)
    r_dx = (0.008, 0.030, 0.032, 0.010)
    for i in range(len(r_ys) - 1):
        y0, y1 = r_ys[i], r_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        mb.add_quad((p0[5] + r_dx[i], y0, p0[2] - 0.09), (p1[5] + r_dx[i + 1], y1, p1[2] - 0.09), (p1[5] - 0.03, y1, p1[2] + 0.020), (p0[5] - 0.03, y0, p0[2] + 0.020), paint)


SPEC = {
    "length": 4.476, "width": 1.996, "height": 1.245, "wheelbase": 2.686, "front_overhang": 0.875,
    "wheel_r": 0.334, "rim_r": 0.238, "tire_w": 0.295, "track_f": 1.66, "track_r": 1.70,
    "arch_r": 0.368, "arch_z": 0.338, "sill_z": 0.130,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "D41E20", "paint_metallic": 0.28, "paint_roughness": 0.26,
    "rim_hex": "E6E8EA", "rim_metallic": 0.35, "rim_roughness": 0.30,  # white race wheels!
    "fb_hw": 0.925, "fb_sweep": 0.28, "fb_pow": 1.54, "fb_belly": 0.034,
    "fb_z_bot": 0.145, "fb_z_mid": 0.385, "fb_z_top": 0.560, "fb_upper_cut": 0.43, "fb_upper_pull": 0.12,
    "rb_hw": 0.930, "rb_sweep": 0.16, "rb_pow": 1.78, "rb_belly": 0.026,
    "rb_z_bot": 0.185, "rb_z_mid": 0.515, "rb_z_top": 0.885, "rb_upper_cut": 0.72, "rb_upper_pull": 0.05,
    "a_foot_y": -0.260, "c_foot_y": 1.680, "no_b_pillar": True, "c_pillar_w": 0.180, "c_win_end_y": 1.240,
    "rail_drop": 0.032, "a_pillar_w": 0.056,
    "hood_crown": 0.012, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [], "shut_line_ys": [-0.200, 0.720],
    "side_profile": [
        (-1.958, 0.145, 0.385, 0.560, 0.915, 0.972, 0.938),
        (-1.363, 0.132, 0.485, 0.720, 0.955, 0.998, 0.965),
        (-0.260, 0.130, 0.505, 0.790, 0.935, 0.985, 0.952),
        ( 0.720, 0.132, 0.535, 0.835, 0.945, 0.995, 0.962),
        ( 1.323, 0.148, 0.565, 0.885, 0.970, 1.015, 0.980),
        ( 2.078, 0.185, 0.515, 0.885, 0.918, 0.968, 0.932),
    ],
    # Short set-back cabin with fastback to squared tail
    "roof_pts": [
        (0.240, 1.196, 0.625, 0.210, 1.222),
        (0.560, 1.220, 0.632, 0.560, 1.245),
        (0.920, 1.198, 0.618, 0.930, 1.224),
        (1.260, 1.116, 0.590, 1.285, 1.142),
        (1.520, 1.010, 0.560, 1.545, 1.036),
    ],
    "lower_intake": {"u_max": 0.52, "z_bot": 0.185, "z_top": 0.345},
    "headlights": {"kind": "twin_round", "u0": 0.50, "u1": 0.90, "z_bot": 0.465, "z_top": 0.575},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.660, "z_top": 0.805},
    "cam_loc": (-4.15, -4.35, 1.14), "cam_tgt": (0.0, -0.05, 0.56), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("47", "Ironclad", "Tier_A", SPEC, __file__)
