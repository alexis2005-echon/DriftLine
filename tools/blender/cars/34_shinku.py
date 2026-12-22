"""34 Shinku — Honda S2000 with hardtop fitted, silver long-hood roadster."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Outer bumper corner brake ducts hugging curved bumper + subtle side skirts
    p_duct = front_pt(0.76, 0.255)
    mb.add_box((p_duct[0], p_duct[1] - 0.014, p_duct[2]), (0.18, 0.04, 0.088), "Grille_Dark", rot_euler=(0.0, 0.0, 0.34))
    mb.add_box((0.835, 0.08, 0.160), (0.036, 1.62, 0.036), paint)
    mb.add_box((0.0, -1.91, 0.152), (1.36, 0.12, 0.024), "Trim", mirror_x=False)
    # Subtle rounded front fender crowns (tapered flush into hood)
    f_ys = (-1.48, -1.24, -0.96, -0.68)
    f_dl = (0.004, 0.020, 0.018, 0.006)
    for i in range(len(f_ys) - 1):
        y0, y1 = f_ys[i], f_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        mb.add_quad((p0[5], y0, p0[2]), (p1[5], y1, p1[2]), (p1[5] - 0.12, y1, p1[2] + f_dl[i + 1]), (p0[5] - 0.12, y0, p0[2] + f_dl[i]), paint)
        mb.add_quad((p0[5] - 0.12, y0, p0[2] + f_dl[i]), (p1[5] - 0.12, y1, p1[2] + f_dl[i + 1]), (p1[5] - 0.24, y1, p1[2] - 0.006), (p0[5] - 0.24, y0, p0[2] - 0.006), paint)


SPEC = {
    "length": 4.135, "width": 1.750, "height": 1.280, "wheelbase": 2.400, "front_overhang": 0.855,
    "wheel_r": 0.312, "rim_r": 0.208, "tire_w": 0.215, "track_f": 1.49, "track_r": 1.51,
    "arch_r": 0.348, "arch_z": 0.318, "sill_z": 0.142,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "9BA3AA", "paint_metallic": 0.50, "paint_roughness": 0.28,
    "rim_hex": "D4D7DA",
    "fb_hw": 0.798, "fb_sweep": 0.34, "fb_pow": 1.45, "fb_belly": 0.042,
    "fb_z_bot": 0.155, "fb_z_mid": 0.365, "fb_z_top": 0.505, "fb_upper_cut": 0.39, "fb_upper_pull": 0.14,
    "rb_hw": 0.800, "rb_sweep": 0.28, "rb_pow": 1.55, "rb_belly": 0.036,
    "rb_z_bot": 0.190, "rb_z_mid": 0.455, "rb_z_top": 0.745, "rb_upper_cut": 0.59, "rb_upper_pull": 0.10,
    "a_foot_y": -0.140, "c_foot_y": 1.320, "no_b_pillar": True, "c_pillar_w": 0.175, "c_win_end_y": 1.060,
    "rail_drop": 0.034, "a_pillar_w": 0.056, "ws_base_sweep": 0.070, "cowl_crown": 0.010,
    "hood_crown": 0.012, "deck_crown": 0.012, "side_strip": False,
    "door_handle_ys": [0.660], "shut_line_ys": [-0.100, 0.800],
    "side_profile": [
        (-1.735, 0.155, 0.365, 0.505, 0.790, 0.845, 0.815),
        (-1.212, 0.145, 0.445, 0.660, 0.830, 0.875, 0.842),
        (-0.140, 0.142, 0.470, 0.730, 0.820, 0.868, 0.836),
        ( 0.800, 0.145, 0.495, 0.762, 0.828, 0.876, 0.844),
        ( 1.188, 0.155, 0.515, 0.778, 0.838, 0.880, 0.848),
        ( 1.790, 0.190, 0.455, 0.745, 0.790, 0.836, 0.802),
    ],
    # Low, small, compact teardrop hardtop set well back (~1.278 m peak)
    "roof_pts": [
        (0.280, 1.204, 0.548, 0.255, 1.228),
        (0.490, 1.244, 0.562, 0.485, 1.266),
        (0.700, 1.252, 0.560, 0.700, 1.278),
        (0.900, 1.222, 0.545, 0.910, 1.246),
        (1.070, 1.160, 0.518, 1.090, 1.184),
    ],
    "lower_intake": {"u_max": 0.46, "z_bot": 0.198, "z_top": 0.322},
    "headlights": {"kind": "large_round", "u0": 0.48, "u1": 0.90, "z_bot": 0.422, "z_top": 0.520},
    "taillights": {"kind": "stacked_bars", "u0": 0.48, "u1": 0.92, "z_bot": 0.560, "z_top": 0.702},
    "cam_loc": (3.75, -3.95, 1.22), "cam_tgt": (0.0, -0.05, 0.56), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("34", "Shinku", "Tier_B", SPEC, __file__)
