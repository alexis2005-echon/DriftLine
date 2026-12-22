"""19 Hime — Nissan Fairlady 240Z (S30), blue long-hood fastback, fender mirrors, chrome bumpers."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Iconic JDM FENDER MIRRORS mounted forward over front wheels!
    mb.add_box((0.68, -1.42, 0.775), (0.022, 0.026, 0.145), "Trim", rot_euler=(-0.18, 0.0, 0.0))
    mb.add_disc((0.68, -1.40, 0.855), 1.0, 0.048, 8, "Trim", thickness=0.040)
    # Thin chrome front & rear bumpers
    for u0, u1 in ((0.0, 0.52), (0.52, 1.0)):
        mb.add_quad(
            offset_y(front_pt(u0, 0.340), -0.048), offset_y(front_pt(u1, 0.340), -0.048),
            offset_y(front_pt(u1, 0.405), -0.048), offset_y(front_pt(u0, 0.405), -0.048), "Rim"
        )
        mb.add_quad(
            offset_y(rear_pt(u1, 0.365), 0.048), offset_y(rear_pt(u0, 0.365), 0.048),
            offset_y(rear_pt(u0, 0.430), 0.048), offset_y(rear_pt(u1, 0.430), 0.048), "Rim"
        )
    # Front chin spoiler lip (tucked flush under bumper) + small subtle rear ducktail lip
    mb.add_box((0.0, -1.91, 0.215), (1.34, 0.16, 0.088), paint, mirror_x=False)
    mb.add_box((0.0, 1.98, 0.835), (1.26, 0.12, 0.055), paint, rot_euler=(-0.35, 0.0, 0.0), mirror_x=False)
    # Subtle overfender arch trim lip above front & rear wheels
    mb.add_box((0.802, -1.24, 0.655), (0.040, 0.54, 0.042), paint)
    mb.add_box((0.802,  1.06, 0.665), (0.040, 0.54, 0.042), paint)


SPEC = {
    "length": 4.115, "width": 1.630, "height": 1.305, "wheelbase": 2.305, "front_overhang": 0.820,
    "wheel_r": 0.304, "rim_r": 0.184, "tire_w": 0.195, "track_f": 1.40, "track_r": 1.40,
    "arch_r": 0.340, "arch_z": 0.310, "sill_z": 0.165,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "2449A4", "paint_metallic": 0.44, "paint_roughness": 0.30,
    "rim_hex": "9BA0A6", "rim_metallic": 0.72, "rim_roughness": 0.28,
    "fb_hw": 0.760, "fb_sweep": 0.12, "fb_pow": 1.95, "fb_belly": 0.018,
    "fb_z_bot": 0.235, "fb_z_mid": 0.460, "fb_z_top": 0.630, "fb_upper_cut": 0.52, "fb_upper_pull": 0.08,
    "rb_hw": 0.755, "rb_sweep": 0.10, "rb_pow": 2.00, "rb_belly": 0.018,
    "rb_z_bot": 0.255, "rb_z_mid": 0.505, "rb_z_top": 0.810, "rb_upper_cut": 0.68, "rb_upper_pull": 0.06,
    # Signature extra-long hood, swept fastback S30 roofline!
    "a_foot_y": -0.220, "c_foot_y": 1.620, "no_b_pillar": True, "c_pillar_w": 0.185,
    "fender_mirrors": True,
    "hood_crown": 0.032, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.620], "handle_mat": "Rim", "shut_line_ys": [-0.180, 0.720],
    "side_profile": [
        (-1.935, 0.235, 0.460, 0.630, 0.750, 0.790, 0.768),
        (-1.240, 0.175, 0.520, 0.750, 0.775, 0.812, 0.788),
        (-0.220, 0.165, 0.530, 0.800, 0.765, 0.805, 0.782),
        ( 0.720, 0.168, 0.545, 0.822, 0.770, 0.810, 0.788),
        ( 1.065, 0.175, 0.555, 0.832, 0.775, 0.812, 0.788),
        ( 1.955, 0.255, 0.505, 0.810, 0.745, 0.785, 0.758),
    ],
    "roof_pts": [
        (0.240, 1.258, 0.560, 0.215, 1.282),
        (0.580, 1.282, 0.568, 0.580, 1.305),
        (0.960, 1.248, 0.552, 0.980, 1.272),
    ],
    "grille": {"u_max": 0.50, "z_bot": 0.430, "z_top": 0.555, "mat": "Grille_Dark"},
    "headlights": {"kind": "wide_rect", "u0": 0.54, "u1": 0.94, "z_bot": 0.485, "z_top": 0.618},
    "taillights": {"kind": "twin_round", "u0": 0.44, "u1": 0.90, "z_bot": 0.540, "z_top": 0.720},
    "cam_loc": (3.75, -3.95, 1.22), "cam_tgt": (0.0, -0.05, 0.58), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("19", "Hime", "Tier_C", SPEC, __file__)
