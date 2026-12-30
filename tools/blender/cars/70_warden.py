"""70 Warden — Tier D Patrol Interceptor SUV (Explorer-inspired original design)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Heavy-duty front interceptor push bar
    bar_y = -spec["length"] * 0.5 - 0.11
    mb.add_box((0.40, bar_y, 0.58), (0.072, 0.13, 0.56), "Trim", rot_euler=(-0.08, 0.0, 0.0))
    mb.add_box((0.0, bar_y - 0.025, 0.78), (0.84, 0.056, 0.052), "Trim", mirror_x=False)
    mb.add_box((0.0, bar_y - 0.015, 0.56), (0.84, 0.056, 0.052), "Trim", mirror_x=False)
    mb.add_box((0.40, bar_y + 0.10, 0.68), (0.05, 0.16, 0.044), "Trim")
    mb.add_box((0.40, bar_y + 0.10, 0.44), (0.05, 0.16, 0.044), "Trim")
    # Roof utility rails
    mb.add_box((0.62, 0.55, 1.775), (0.042, 2.05, 0.045), "Trim")
    # Twin A-pillar tactical spotlights
    mb.add_box((0.88, -0.82, 1.24), (0.034, 0.14, 0.034), "Trim", rot_euler=(0.38, 0.0, 0.0))
    mb.add_box((0.94, -0.89, 1.32), (0.12, 0.11, 0.12), "Trim", rot_euler=(0.0, 0.0, -0.10))
    mb.add_disc((0.94, -0.95, 1.32), -1.0, 0.052, 8, "Head_Lamp", thickness=0.014)
    # Rear liftgate lip spoiler
    mb.add_box((0.0, 2.36, 1.69), (1.36, 0.16, 0.045), paint, mirror_x=False)


SPEC = {
    "length": 5.04,
    "width": 2.02,
    "height": 1.76,
    "wheelbase": 3.02,
    "front_overhang": 0.90,
    "wheel_r": 0.39,
    "rim_r": 0.24,
    "tire_w": 0.255,
    "track_f": 1.70,
    "track_r": 1.72,
    "arch_r": 0.435,
    "arch_z": 0.40,
    "sill_z": 0.24,
    "wheel_sides": 16,
    "wheel_style": "steel_hubcap",
    "paint_hex": "151922",
    "paint_metallic": 0.38,
    "paint_roughness": 0.28,
    "rim_hex": "C8CDD4",
    "rim_metallic": 0.80,
    "rim_roughness": 0.24,
    "lower_cladding_mat": "Trim",
    "lower_cladding_z": 0.38,
    "fb_hw": 0.95, "fb_sweep": 0.18, "fb_pow": 1.8, "fb_belly": 0.032,
    "fb_z_bot": 0.28, "fb_z_mid": 0.62, "fb_z_top": 0.98, "fb_upper_cut": 0.82, "fb_upper_pull": 0.07,
    "rb_hw": 0.94, "rb_sweep": 0.15, "rb_pow": 1.85, "rb_belly": 0.028,
    "rb_z_bot": 0.31, "rb_z_mid": 0.68, "rb_z_top": 1.12, "rb_upper_cut": 0.96, "rb_upper_pull": 0.06,
    "a_foot_y": -0.88,
    "b_pillar_y": 0.28,
    "c_foot_y": 2.26,
    "c_pillar_w": 0.20,
    "hood_crown": 0.026,
    "deck_crown": 0.012,
    "door_handle_ys": [0.06, 1.10],
    "shut_line_ys": [-0.78, 0.26, 1.24],
    "side_profile": [
        (-2.38, 0.28, 0.62, 0.98, 0.94, 0.99, 0.95),
        (-1.62, 0.24, 0.68, 1.07, 0.96, 1.01, 0.97),
        (-0.88, 0.24, 0.70, 1.13, 0.96, 1.01, 0.98),
        ( 0.28, 0.24, 0.72, 1.15, 0.96, 1.01, 0.98),
        ( 1.48, 0.25, 0.73, 1.16, 0.96, 1.01, 0.97),
        ( 2.38, 0.31, 0.68, 1.12, 0.92, 0.97, 0.93),
    ],
    "roof_pts": [
        (-0.18, 1.70, 0.78, -0.20, 1.73),
        ( 0.50, 1.73, 0.79,  0.50, 1.76),
        ( 1.38, 1.72, 0.78,  1.38, 1.75),
        ( 2.16, 1.66, 0.75,  2.18, 1.69),
    ],
    "grille": {"u_max": 0.46, "z_bot": 0.66, "z_top": 0.94, "mat": "Grille_Dark", "slat_mat": "Rim", "slats": [0.35, 0.65]},
    "lower_intake": {"u_max": 0.48, "z_bot": 0.34, "z_top": 0.49},
    "headlights": {"kind": "thin_slit", "u0": 0.50, "u1": 0.90, "z_bot": 0.78, "z_top": 0.93},
    "taillights": {"kind": "l_shape", "u0": 0.54, "u1": 0.94, "z_bot": 0.86, "z_top": 1.09},
    "diffuser_fins": 4,
    "exhaust_tips": [0.52, 0.66],
    "coat_weight": 0.88,
    "coat_roughness": 0.08,
    "extra_fn": extra,
    "shoulder": False,   # the push bar and lamps leave no room for it under 1800 triangles
}

if __name__ == "__main__":
    run_car_build("70", "Warden", "Tier_D", SPEC, __file__)
