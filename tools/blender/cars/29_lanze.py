"""29 Lanze — BMW Z4 (E89), grey roadster with hardtop up, long hood, twin kidney grille."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Iconic wide low E89 TWIN KIDNEY GRILLE (chrome frames + dark slats!)
    for sx_k in (0.195,):
        mb.add_box((sx_k, -2.115, 0.485), (0.31, 0.042, 0.145), "Rim", rot_euler=(0.08, 0.0, 0.08))
        mb.add_box((sx_k, -2.126, 0.485), (0.26, 0.036, 0.112), "Grille_Dark", rot_euler=(0.08, 0.0, 0.08))
    # Signature Z4 side fender vent gill
    mb.add_box((0.885, -0.68, 0.625), (0.022, 0.22, 0.048), "Rim")
    # Crisp outer lower bumper corner air intakes
    mb.add_box((0.56, -1.98, 0.275), (0.26, 0.05, 0.105), "Grille_Dark", rot_euler=(0.0, 0.0, 0.28))


SPEC = {
    "length": 4.239, "width": 1.790, "height": 1.291, "wheelbase": 2.495, "front_overhang": 0.875,
    "wheel_r": 0.318, "rim_r": 0.228, "tire_w": 0.235, "track_f": 1.54, "track_r": 1.56,
    "arch_r": 0.356, "arch_z": 0.324, "sill_z": 0.145,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "70777F", "paint_metallic": 0.52, "paint_roughness": 0.30,
    "rim_hex": "C8CDD2", "rim_metallic": 0.72, "rim_roughness": 0.26,
    "fb_hw": 0.835, "fb_sweep": 0.28, "fb_pow": 1.55, "fb_belly": 0.030,
    "fb_z_bot": 0.165, "fb_z_mid": 0.405, "fb_z_top": 0.575, "fb_upper_cut": 0.45, "fb_upper_pull": 0.12,
    "rb_hw": 0.835, "rb_sweep": 0.22, "rb_pow": 1.65, "rb_belly": 0.028,
    "rb_z_bot": 0.195, "rb_z_mid": 0.495, "rb_z_top": 0.845, "rb_upper_cut": 0.68, "rb_upper_pull": 0.08,
    # Signature extra-long hood, set-back hardtop cockpit!
    "a_foot_y": -0.240, "c_foot_y": 1.460, "no_b_pillar": True, "c_pillar_w": 0.190,
    "hood_crown": 0.026, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.760], "shut_line_ys": [-0.200, 0.880],
    "side_profile": [
        (-1.840, 0.165, 0.405, 0.575, 0.825, 0.880, 0.850),
        (-1.245, 0.148, 0.495, 0.750, 0.860, 0.900, 0.870),
        (-0.240, 0.145, 0.515, 0.825, 0.845, 0.892, 0.862),
        ( 0.880, 0.148, 0.538, 0.858, 0.850, 0.895, 0.865),
        ( 1.250, 0.158, 0.555, 0.872, 0.860, 0.900, 0.868),
        ( 1.900, 0.195, 0.495, 0.845, 0.815, 0.865, 0.832),
    ],
    "roof_pts": [
        (0.280, 1.242, 0.585, 0.250, 1.268),
        (0.640, 1.268, 0.598, 0.640, 1.291),
        (1.020, 1.238, 0.578, 1.035, 1.262),
    ],
    "lower_intake": {"u_max": 0.42, "z_bot": 0.205, "z_top": 0.320},
    "headlights": {"kind": "twin_round", "u0": 0.46, "u1": 0.92, "z_bot": 0.475, "z_top": 0.585},
    "taillights": {"kind": "thin_slit", "u0": 0.46, "u1": 0.92, "z_bot": 0.645, "z_top": 0.785},
    "cam_loc": (3.85, -3.95, 1.26), "cam_tgt": (0.0, -0.05, 0.58), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("29", "Lanze", "Tier_C", SPEC, __file__)
