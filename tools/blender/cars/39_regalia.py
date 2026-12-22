"""39 Regalia — Aston Martin DB9, silver GT coupe, long hood, fastback."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Iconic side fender strake vent (flush against body)
    mb.add_box((0.928, -0.78, 0.625), (0.020, 0.26, 0.044), "Grille_Dark")
    mb.add_box((0.933, -0.78, 0.625), (0.014, 0.26, 0.013), "Rim")
    # Twin hood vent slats flush on hood slope
    mb.add_box((0.36, -1.16, 0.728), (0.14, 0.34, 0.012), "Grille_Dark", rot_euler=(0.12, 0.0, 0.04))
    # Rounded front fender crowns (tapered smoothly into nose & hood)
    f_ys = (-1.72, -1.42, -1.08, -0.70, -0.28)
    f_dl = (0.004, 0.022, 0.024, 0.018, 0.004)
    for i in range(len(f_ys) - 1):
        y0, y1 = f_ys[i], f_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        mb.add_quad((p0[5], y0, p0[2]), (p1[5], y1, p1[2]), (p1[5] - 0.13, y1, p1[2] + f_dl[i + 1]), (p0[5] - 0.13, y0, p0[2] + f_dl[i]), paint)
        mb.add_quad((p0[5] - 0.13, y0, p0[2] + f_dl[i]), (p1[5] - 0.13, y1, p1[2] + f_dl[i + 1]), (p1[5] - 0.26, y1, p1[2] - 0.008), (p0[5] - 0.26, y0, p0[2] - 0.008), paint)
    # Soft rounded rear haunch upper shoulders (kept clear above rear wheel arch!)
    r_ys = (0.98, 1.28, 1.58, 1.88, 2.04)
    r_dz = (0.006, 0.022, 0.024, 0.014, 0.004)
    r_dx = (0.004, 0.020, 0.022, 0.012, 0.002)
    for i in range(len(r_ys) - 1):
        y0, y1 = r_ys[i], r_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        mb.add_quad((p0[5] + r_dx[i], y0, p0[2] - 0.09), (p1[5] + r_dx[i + 1], y1, p1[2] - 0.09), (p1[5] - 0.04, y1, p1[2] + r_dz[i + 1]), (p0[5] - 0.04, y0, p0[2] + r_dz[i]), paint)


SPEC = {
    "length": 4.710, "width": 1.875, "height": 1.270, "wheelbase": 2.740, "front_overhang": 0.945,
    "wheel_r": 0.336, "rim_r": 0.242, "tire_w": 0.245, "track_f": 1.59, "track_r": 1.60,
    "arch_r": 0.372, "arch_z": 0.342, "sill_z": 0.145,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "B2B8BE", "paint_metallic": 0.54, "paint_roughness": 0.26,
    "rim_hex": "A8AEB4", "rim_metallic": 0.72, "rim_roughness": 0.26,
    "fb_hw": 0.862, "fb_sweep": 0.36, "fb_pow": 1.42, "fb_belly": 0.044,
    "fb_z_bot": 0.162, "fb_z_mid": 0.390, "fb_z_top": 0.558, "fb_upper_cut": 0.42, "fb_upper_pull": 0.16,
    "rb_hw": 0.858, "rb_sweep": 0.32, "rb_pow": 1.48, "rb_belly": 0.040,
    "rb_z_bot": 0.195, "rb_z_mid": 0.488, "rb_z_top": 0.805, "rb_upper_cut": 0.64, "rb_upper_pull": 0.12,
    "a_foot_y": -0.220, "c_foot_y": 1.780, "no_b_pillar": True, "c_pillar_w": 0.165, "c_win_end_y": 1.380,
    "rail_drop": 0.036, "a_pillar_w": 0.056, "ws_base_sweep": 0.075, "cowl_crown": 0.012,
    "hood_crown": 0.020, "deck_crown": 0.018, "side_strip": False,
    "door_handle_ys": [0.580], "shut_line_ys": [-0.200, 0.700],
    "side_profile": [
        (-1.995, 0.162, 0.390, 0.558, 0.852, 0.908, 0.876),
        (-1.410, 0.148, 0.485, 0.718, 0.892, 0.938, 0.902),
        (-0.220, 0.145, 0.520, 0.812, 0.885, 0.932, 0.898),
        ( 0.700, 0.148, 0.542, 0.848, 0.890, 0.936, 0.904),
        ( 1.330, 0.160, 0.570, 0.872, 0.908, 0.950, 0.914),
        ( 2.035, 0.195, 0.488, 0.805, 0.848, 0.900, 0.864),
    ],
    # Gentle smooth 6-point Aston fastback roof falling to short rounded tail
    "roof_pts": [
        (0.280, 1.198, 0.612, 0.250, 1.224),
        (0.560, 1.240, 0.625, 0.560, 1.264),
        (0.860, 1.244, 0.622, 0.865, 1.270),
        (1.140, 1.206, 0.604, 1.155, 1.232),
        (1.380, 1.136, 0.578, 1.400, 1.164),
        (1.580, 1.045, 0.548, 1.605, 1.072),
    ],
    "grille": {"u_max": 0.50, "z_bot": 0.340, "z_top": 0.485, "mat": "Grille_Dark", "y_off": -0.010, "slat_mat": "Rim", "slats": [0.22, 0.44, 0.66, 0.88]},
    "headlights": {"kind": "twin_round", "u0": 0.54, "u1": 0.92, "z_bot": 0.458, "z_top": 0.562},
    "taillights": {"kind": "three_square_dots", "u0": 0.48, "u1": 0.92, "z_bot": 0.615, "z_top": 0.760},
    "cam_loc": (4.15, -4.35, 1.22), "cam_tgt": (0.0, -0.05, 0.58), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("39", "Regalia", "Tier_B", SPEC, __file__)
