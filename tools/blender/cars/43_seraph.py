"""43 Seraph — Tesla Model X, white SUV, panoramic glass windshield/roof, lower intake only, dark aero wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Taller black lower rocker SUV cladding
    mb.add_box((0.978, 0.04, 0.285), (0.036, 2.04, 0.095), "Trim")
    # Small outer bumper accent blades hugging curved bumper
    p_bl = front_pt(0.76, 0.455)
    mb.add_box((p_bl[0], p_bl[1] - 0.014, p_bl[2]), (0.26, 0.034, 0.030), "Trim", rot_euler=(0.0, 0.0, 0.34))
    # Subtle rear hatch lip edge
    mb.add_box((0.0, 2.38, 1.135), (1.42, 0.10, 0.036), paint, mirror_x=False)
    # Rounded upper nose/fender shoulders (tapered smoothly into nose)
    f_ys = (-1.92, -1.64, -1.36, -1.08)
    f_dl = (0.006, 0.022, 0.020, 0.006)
    for i in range(len(f_ys) - 1):
        y0, y1 = f_ys[i], f_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        mb.add_quad((p0[5], y0, p0[2]), (p1[5], y1, p1[2]), (p1[5] - 0.13, y1, p1[2] + f_dl[i + 1]), (p0[5] - 0.13, y0, p0[2] + f_dl[i]), paint)
        mb.add_quad((p0[5] - 0.13, y0, p0[2] + f_dl[i]), (p1[5] - 0.13, y1, p1[2] + f_dl[i + 1]), (p1[5] - 0.26, y1, p1[2] - 0.006), (p0[5] - 0.26, y0, p0[2] - 0.006), paint)


SPEC = {
    "length": 5.040, "width": 1.999, "height": 1.682, "wheelbase": 2.965, "front_overhang": 0.960,
    "wheel_r": 0.390, "rim_r": 0.264, "tire_w": 0.255, "track_f": 1.70, "track_r": 1.71,
    "arch_r": 0.432, "arch_z": 0.405, "sill_z": 0.245,
    "wheel_sides": 14, "wheel_style": "5_spoke", "fender_swell": False, "bumper_belly_boost": 0.0,
    "paint_hex": "ECEEEB", "paint_metallic": 0.18, "paint_roughness": 0.28,
    "rim_hex": "3A3E42", "rim_metallic": 0.52, "rim_roughness": 0.34,  # dark aero wheels!
    "roof_mat": "Car_Glass",  # panoramic glass windshield running into glass roof!
    "fb_hw": 0.920, "fb_sweep": 0.36, "fb_pow": 1.40, "fb_belly": 0.048,
    "fb_z_bot": 0.265, "fb_z_mid": 0.585, "fb_z_top": 0.900, "fb_upper_cut": 0.72, "fb_upper_pull": 0.16,
    "rb_hw": 0.910, "rb_sweep": 0.30, "rb_pow": 1.50, "rb_belly": 0.040,
    "rb_z_bot": 0.305, "rb_z_mid": 0.680, "rb_z_top": 1.135, "rb_upper_cut": 0.92, "rb_upper_pull": 0.11,
    "a_foot_y": -0.960, "b_pillar_y": 0.240, "c_foot_y": 2.140, "c_pillar_w": 0.185, "c_win_end_y": 1.720,
    "rail_drop": 0.032, "a_pillar_w": 0.052, "ws_base_sweep": 0.080,
    "hood_crown": 0.038, "deck_crown": 0.018, "side_strip": False,
    "diffuser_fins": 4, "coat_weight": 0.88, "coat_roughness": 0.07,
    "door_handle_ys": [0.160, 0.420], "handle_mat": "Trim",
    "shut_line_ys": [-0.820, 0.240, 1.240],
    "side_profile": [
        (-2.160, 0.265, 0.585, 0.900, 0.912, 0.972, 0.938),
        (-1.560, 0.248, 0.675, 1.035, 0.950, 0.998, 0.965),
        (-0.960, 0.245, 0.700, 1.115, 0.945, 0.996, 0.962),
        ( 0.240, 0.248, 0.725, 1.148, 0.948, 0.998, 0.965),
        ( 1.405, 0.262, 0.750, 1.178, 0.955, 0.998, 0.965),
        ( 2.220, 0.305, 0.680, 1.135, 0.905, 0.955, 0.922),
    ],
    # Tall smooth 6-point egg-shaped SUV panoramic glass roof (~1.68 m)
    "roof_pts": [
        (-0.160, 1.565, 0.712, -0.200, 1.595),
        ( 0.180, 1.628, 0.732,  0.175, 1.656),
        ( 0.580, 1.654, 0.736,  0.580, 1.682),
        ( 0.980, 1.626, 0.722,  0.990, 1.654),
        ( 1.380, 1.525, 0.688,  1.400, 1.555),
        ( 1.720, 1.362, 0.642,  1.745, 1.390),
    ],
    # NO upper grille — smooth rounded nose, lower intake only!
    "lower_intake": {"u_max": 0.44, "z_bot": 0.305, "z_top": 0.425},
    "headlights": {"kind": "twin_round", "u0": 0.52, "u1": 0.90, "z_bot": 0.750, "z_top": 0.855},
    "taillights": {"kind": "three_square_dots", "u0": 0.48, "u1": 0.92, "z_bot": 0.900, "z_top": 1.055},
    "cam_loc": (4.45, -4.75, 1.48), "cam_tgt": (0.0, -0.05, 0.82), "cam_lens": 42.0,
    "extra_fn": extra,
    "fill_rail_gap": True,
}

if __name__ == "__main__":
    run_car_build("43", "Seraph", "Tier_B", SPEC, __file__)
