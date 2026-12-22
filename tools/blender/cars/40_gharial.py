"""40 Gharial — Porsche Cayman (2005 / 987) silver mid-engine coupe, side intakes, sloping hatch."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature Cayman round front fenders rising noticeably above the dipped hood!
    f_ys = (-1.78, -1.52, -1.26, -1.00, -0.74, -0.52)
    f_zr = (0.565, 0.705, 0.785, 0.802, 0.790, 0.785)
    f_zi = (0.500, 0.600, 0.655, 0.695, 0.735, 0.768)
    for i in range(len(f_ys) - 1):
        y0, y1 = f_ys[i], f_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        xo0, xo1 = p0[5], p1[5]
        xm0, xm1 = xo0 - 0.145, xo1 - 0.145
        xi0, xi1 = xo0 - 0.295, xo1 - 0.295
        mb.add_quad((xo0, y0, p0[2]), (xo1, y1, p1[2]), (xm1, y1, f_zr[i + 1]), (xm0, y0, f_zr[i]), paint)
        mb.add_quad((xm0, y0, f_zr[i]), (xm1, y1, f_zr[i + 1]), (xi1, y1, f_zi[i + 1]), (xi0, y0, f_zi[i]), paint)
    # Visible sculpted side air intake scoop behind door (flush surround + dark pocket + center vane)
    p_in = interp_prof(0.76, spec["side_profile"])
    ix = p_in[4] - 0.004
    mb.add_box((ix, 0.76, 0.575), (0.034, 0.34, 0.220), paint, rot_euler=(0.0, 0.0, -0.06))
    mb.add_box((ix + 0.014, 0.78, 0.575), (0.018, 0.28, 0.175), "Grille_Dark", rot_euler=(0.0, 0.0, -0.06))
    mb.add_box((ix + 0.020, 0.77, 0.575), (0.014, 0.27, 0.022), paint, rot_euler=(0.0, 0.0, -0.06))
    # Subtle Porsche ducktail lip kicking up at the end of the sloping hatch
    mb.add_quad((0.0, 1.72, 0.855), (0.68, 1.72, 0.848), (0.62, 1.94, 0.892), (0.0, 1.94, 0.902), paint)
    mb.add_quad((0.0, 1.94, 0.902), (0.62, 1.94, 0.892), (0.64, 1.97, 0.822), (0.0, 1.98, 0.830), paint)
    # Outer lower bumper fog light pockets hugging curved bumper
    p_fog = front_pt(0.74, 0.260)
    mb.add_box((p_fog[0], p_fog[1] - 0.014, p_fog[2]), (0.24, 0.04, 0.088), "Grille_Dark", rot_euler=(0.0, 0.0, 0.34))
    mb.add_disc((p_fog[0] + 0.01, p_fog[1] - 0.032, p_fog[2]), -1.0, 0.032, 8, "Head_Lamp", thickness=0.012, rot_z=0.34)


SPEC = {
    "length": 4.341, "width": 1.801, "height": 1.300, "wheelbase": 2.415, "front_overhang": 0.960,
    "wheel_r": 0.324, "rim_r": 0.228, "tire_w": 0.235, "track_f": 1.52, "track_r": 1.54,
    "arch_r": 0.360, "arch_z": 0.330, "sill_z": 0.145,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "B0BAC4", "paint_metallic": 0.50, "paint_roughness": 0.28,
    "rim_hex": "D4D7DA",
    "fb_hw": 0.825, "fb_sweep": 0.38, "fb_pow": 1.40, "fb_belly": 0.045,
    "fb_z_bot": 0.160, "fb_z_mid": 0.355, "fb_z_top": 0.505, "fb_upper_cut": 0.38, "fb_upper_pull": 0.16,
    "rb_hw": 0.835, "rb_sweep": 0.30, "rb_pow": 1.50, "rb_belly": 0.038,
    "rb_z_bot": 0.195, "rb_z_mid": 0.485, "rb_z_top": 0.832, "rb_upper_cut": 0.64, "rb_upper_pull": 0.10,
    "a_foot_y": -0.520, "c_foot_y": 1.720, "no_b_pillar": True, "c_pillar_w": 0.170, "c_win_end_y": 1.240,
    "rail_drop": 0.034, "a_pillar_w": 0.056, "ws_base_sweep": 0.072,
    "hood_crown": -0.015, "deck_crown": 0.022, "side_strip": False,
    "door_handle_ys": [0.380], "shut_line_ys": [-0.480, 0.540],
    "side_profile": [
        (-1.795, 0.160, 0.355, 0.505, 0.818, 0.875, 0.842),
        (-1.210, 0.148, 0.470, 0.720, 0.860, 0.904, 0.872),
        (-0.520, 0.145, 0.495, 0.775, 0.845, 0.892, 0.860),
        ( 0.540, 0.148, 0.535, 0.825, 0.858, 0.906, 0.874),
        ( 1.205, 0.160, 0.585, 0.878, 0.880, 0.922, 0.888),
        ( 1.870, 0.195, 0.485, 0.832, 0.820, 0.870, 0.836),
    ],
    # Smooth sloping Cayman hatch roof falling into ducktail
    "roof_pts": [
        (-0.020, 1.224, 0.585, -0.055, 1.250),
        ( 0.220, 1.268, 0.598,  0.210, 1.294),
        ( 0.460, 1.274, 0.598,  0.460, 1.300),
        ( 0.760, 1.242, 0.585,  0.770, 1.268),
        ( 1.060, 1.180, 0.562,  1.078, 1.206),
        ( 1.340, 1.096, 0.536,  1.365, 1.122),
        ( 1.560, 1.005, 0.508,  1.585, 1.032),
    ],
    "lower_intake": {"u_max": 0.40, "z_bot": 0.205, "z_top": 0.318},
    "headlights": {"kind": "wide_rect", "u0": 0.50, "u1": 0.90, "z_bot": 0.440, "z_top": 0.545},
    "taillights": {"kind": "one_large_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.615, "z_top": 0.775},
    "cam_loc": (-3.95, -4.15, 1.22), "cam_tgt": (0.0, -0.05, 0.58), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("40", "Gharial", "Tier_B", SPEC, __file__)
