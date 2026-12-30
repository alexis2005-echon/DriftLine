"""31 Kensei — Nissan 350Z, orange coupe, arched roofline, rear hatch."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Subtle silver vertical Z33 door handles
    mb.add_box((0.888, 0.52, 0.785), (0.022, 0.052, 0.140), "Rim")
    # Small outer vertical bumper reflector strips hugging curved bumper
    p_ref = front_pt(0.84, 0.305)
    mb.add_box((p_ref[0], p_ref[1] - 0.014, p_ref[2]), (0.042, 0.024, 0.155), "Grille_Dark", rot_euler=(0.0, 0.0, 0.34))
    # Subtle chin lip & side skirts
    mb.add_box((0.0, -2.01, 0.158), (1.44, 0.14, 0.026), "Trim", mirror_x=False)
    mb.add_box((0.870, 0.02, 0.166), (0.038, 1.72, 0.040), paint)
    # Sculpted rounded front fender haunches (blended cleanly into nose)
    f_ys = (-1.62, -1.36, -1.08, -0.78)
    f_zb = (0.640, 0.728, 0.778, 0.805)
    f_zr = (0.658, 0.752, 0.802, 0.822)
    for i in range(len(f_ys) - 1):
        y0, y1 = f_ys[i], f_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        x0_o, x1_o = p0[5], p1[5]
        x0_m, x1_m = x0_o - 0.13, x1_o - 0.13
        x0_i, x1_i = x0_o - 0.26, x1_o - 0.26
        mb.add_quad((x0_o, y0, f_zb[i]), (x1_o, y1, f_zb[i + 1]), (x1_m, y1, f_zr[i + 1]), (x0_m, y0, f_zr[i]), paint)
        mb.add_quad((x0_m, y0, f_zr[i]), (x1_m, y1, f_zr[i + 1]), (x1_i, y1, f_zb[i + 1] - 0.010), (x0_i, y0, f_zb[i] - 0.010), paint)
    # Sculpted wide rear haunch upper shoulders (kept clear above rear wheel arch, blended flush)
    r_ys = (0.92, 1.18, 1.40, 1.64, 1.84)
    r_dz = (0.006, 0.020, 0.024, 0.016, 0.004)
    r_dx = (0.004, 0.014, 0.018, 0.012, 0.002)
    for i in range(len(r_ys) - 1):
        y0, y1 = r_ys[i], r_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        mb.add_quad(
            (p0[5] + r_dx[i], y0, p0[2] - 0.09),
            (p1[5] + r_dx[i + 1], y1, p1[2] - 0.09),
            (p1[5] - 0.03, y1, p1[2] + r_dz[i + 1]),
            (p0[5] - 0.03, y0, p0[2] + r_dz[i]), paint
        )
    # Short rear antenna stub
    mb.add_box((0.77, 1.64, 0.99), (0.018, 0.020, 0.16), "Trim", rot_euler=(-0.22, 0.0, 0.0), mirror_x=False)


SPEC = {
    "length": 4.310, "width": 1.816, "height": 1.318, "wheelbase": 2.649, "front_overhang": 0.855,
    "wheel_r": 0.332, "rim_r": 0.228, "tire_w": 0.235, "track_f": 1.54, "track_r": 1.56,
    "arch_r": 0.368, "arch_z": 0.338, "sill_z": 0.148,
    "wheel_sides": 16, "wheel_style": "6_spoke",
    "paint_hex": "CC6C24", "paint_metallic": 0.48, "paint_roughness": 0.30,
    "rim_hex": "D4D7DA",
    "fb_hw": 0.832, "fb_sweep": 0.34, "fb_pow": 1.46, "fb_belly": 0.044,
    "fb_z_bot": 0.160, "fb_z_mid": 0.388, "fb_z_top": 0.562, "fb_upper_cut": 0.43, "fb_upper_pull": 0.155,
    "rb_hw": 0.835, "rb_sweep": 0.28, "rb_pow": 1.54, "rb_belly": 0.038,
    "rb_z_bot": 0.195, "rb_z_mid": 0.505, "rb_z_top": 0.845, "rb_upper_cut": 0.66, "rb_upper_pull": 0.10,
    "a_foot_y": -0.560, "c_foot_y": 1.735, "no_b_pillar": True, "c_pillar_w": 0.165, "c_win_end_y": 1.360,
    "rail_drop": 0.036, "a_pillar_w": 0.058,
    "hood_crown": 0.018, "deck_crown": 0.018, "side_strip": False,
    "diffuser_fins": 4, "exhaust_tips": [0.54], "coat_weight": 0.92, "coat_roughness": 0.07,
    "door_handle_ys": [], "shut_line_ys": [-0.460, 0.560],
    "side_profile": [
        (-1.825, 0.160, 0.388, 0.562, 0.822, 0.880, 0.845),
        (-1.300, 0.150, 0.495, 0.745, 0.862, 0.908, 0.875),
        (-0.560, 0.148, 0.525, 0.820, 0.855, 0.900, 0.868),
        ( 0.560, 0.150, 0.550, 0.862, 0.862, 0.912, 0.878),
        ( 1.349, 0.165, 0.585, 0.908, 0.888, 0.946, 0.904),
        ( 1.885, 0.195, 0.505, 0.845, 0.825, 0.878, 0.840),
    ],
    # Continuous arched 7-point Z33 fastback roofline
    "roof_pts": [
        (-0.040, 1.236, 0.608, -0.075, 1.262),
        ( 0.200, 1.276, 0.618,  0.190, 1.302),
        ( 0.440, 1.292, 0.620,  0.440, 1.318),
        ( 0.720, 1.268, 0.610,  0.730, 1.295),
        ( 1.000, 1.210, 0.592,  1.015, 1.238),
        ( 1.260, 1.126, 0.568,  1.280, 1.154),
        ( 1.480, 1.028, 0.542,  1.505, 1.056),
    ],
    "lower_intake": {"u_max": 0.48, "z_bot": 0.205, "z_top": 0.345},
    "headlights": {"kind": "twin_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.455, "z_top": 0.565},
    "taillights": {"kind": "one_rect", "u0": 0.46, "u1": 0.92, "z_bot": 0.630, "z_top": 0.785},
    "cam_loc": (-3.85, -4.05, 1.16), "cam_tgt": (0.0, -0.05, 0.58), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("31", "Kensei", "Tier_B", SPEC, __file__)
