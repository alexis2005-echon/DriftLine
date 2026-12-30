"""71 Marshal — Tier C Wide-Shoulder V8 Muscle Highway Interceptor Sedan."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Low-profile interceptor push bar
    bar_y = -spec["length"] * 0.5 - 0.10
    mb.add_box((0.36, bar_y, 0.42), (0.064, 0.115, 0.46), "Trim", rot_euler=(-0.10, 0.0, 0.0))
    mb.add_box((0.0, bar_y - 0.022, 0.58), (0.76, 0.05, 0.045), "Trim", mirror_x=False)
    mb.add_box((0.0, bar_y - 0.012, 0.40), (0.76, 0.05, 0.045), "Trim", mirror_x=False)
    # Aggressive hood power bulge + vent
    mb.add_box((0.0, -1.42, 0.835), (0.58, 0.72, 0.042), paint, mirror_x=False)
    mb.add_box((0.0, -1.78, 0.825), (0.48, 0.06, 0.032), "Grille_Dark", mirror_x=False)
    # Boot lip spoiler
    mb.add_box((0.0, 2.38, 0.96), (1.52, 0.14, 0.048), "Trim", mirror_x=False)


SPEC = {
    "length": 5.06,
    "width": 1.98,
    "height": 1.44,
    "wheelbase": 3.05,
    "front_overhang": 0.98,
    "wheel_r": 0.355,
    "rim_r": 0.23,
    "tire_w": 0.245,
    "track_f": 1.66,
    "track_r": 1.68,
    "arch_r": 0.392,
    "arch_z": 0.36,
    "sill_z": 0.17,
    "wheel_sides": 16,
    "wheel_style": "5_spoke",
    "paint_hex": "141820",
    "paint_metallic": 0.45,
    "paint_roughness": 0.25,
    "rim_hex": "B6BBC4",
    "rim_metallic": 0.85,
    "rim_roughness": 0.22,
    "fb_hw": 0.93, "fb_sweep": 0.22, "fb_pow": 1.75, "fb_belly": 0.03,
    "fb_z_bot": 0.19, "fb_z_mid": 0.46, "fb_z_top": 0.72, "fb_upper_cut": 0.56, "fb_upper_pull": 0.09,
    "rb_hw": 0.92, "rb_sweep": 0.19, "rb_pow": 1.8, "rb_belly": 0.03,
    "rb_z_bot": 0.22, "rb_z_mid": 0.56, "rb_z_top": 0.92, "rb_upper_cut": 0.74, "rb_upper_pull": 0.07,
    "a_foot_y": -0.82,
    "b_pillar_y": 0.26,
    "c_foot_y": 1.62,
    "c_pillar_w": 0.20,
    "hood_crown": 0.025,
    "deck_crown": 0.015,
    "door_handle_ys": [0.06, 1.05],
    "shut_line_ys": [-0.74, 0.26, 1.22],
    "side_profile": [
        (-2.36, 0.19, 0.46, 0.72, 0.91, 0.97, 0.93),
        (-1.55, 0.17, 0.52, 0.82, 0.93, 0.99, 0.96),
        (-0.82, 0.17, 0.54, 0.88, 0.93, 0.99, 0.96),
        ( 0.26, 0.17, 0.56, 0.92, 0.93, 0.99, 0.96),
        ( 1.50, 0.18, 0.59, 0.96, 0.94, 0.99, 0.95),
        ( 2.38, 0.22, 0.56, 0.92, 0.90, 0.95, 0.91),
    ],
    "roof_pts": [
        (-0.08, 1.38, 0.70, -0.10, 1.41),
        ( 0.36, 1.42, 0.71,  0.36, 1.44),
        ( 0.86, 1.40, 0.70,  0.86, 1.42),
        ( 1.22, 1.35, 0.67,  1.25, 1.37),
    ],
    "grille": {"u_max": 0.44, "z_bot": 0.52, "z_top": 0.66, "mat": "Grille_Dark", "slat_mat": "Trim", "slats": [0.5]},
    "lower_intake": {"u_max": 0.54, "z_bot": 0.23, "z_top": 0.38},
    "headlights": {"kind": "wide_rect", "u0": 0.49, "u1": 0.90, "z_bot": 0.54, "z_top": 0.67},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.94, "z_bot": 0.67, "z_top": 0.80},
    "diffuser_fins": 5,
    "exhaust_tips": [0.50, 0.64],
    "coat_weight": 0.90,
    "coat_roughness": 0.07,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("71", "Marshal", "Tier_C", SPEC, __file__)
