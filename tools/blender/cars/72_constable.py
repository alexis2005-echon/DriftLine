"""72 Constable — Tier B Autobahn Twin-Turbo Pursuit Sports Coupe."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Sleek front splitter blade
    mb.add_box((0.0, -spec["length"] * 0.5 - 0.03, 0.16), (1.76, 0.16, 0.032), "Trim", mirror_x=False)
    # Side fender vent trim
    mb.add_box((0.94, -0.92, 0.52), (0.025, 0.26, 0.09), "Grille_Dark")
    # Integrated rear ducktail lip spoiler
    mb.add_box((0.0, 2.24, 0.93), (1.50, 0.17, 0.052), paint, rot_euler=(0.18, 0.0, 0.0), mirror_x=False)


SPEC = {
    "length": 4.68,
    "width": 1.94,
    "height": 1.32,
    "wheelbase": 2.74,
    "front_overhang": 0.92,
    "wheel_r": 0.34,
    "rim_r": 0.235,
    "tire_w": 0.255,
    "track_f": 1.64,
    "track_r": 1.66,
    "arch_r": 0.378,
    "arch_z": 0.348,
    "sill_z": 0.15,
    "wheel_sides": 16,
    "wheel_style": "6_spoke",
    "paint_hex": "1A2332",
    "paint_metallic": 0.52,
    "paint_roughness": 0.22,
    "rim_hex": "D4D9E0",
    "rim_metallic": 0.88,
    "rim_roughness": 0.20,
    "fb_hw": 0.91, "fb_sweep": 0.26, "fb_pow": 1.7, "fb_belly": 0.026,
    "fb_z_bot": 0.17, "fb_z_mid": 0.42, "fb_z_top": 0.66, "fb_upper_cut": 0.50, "fb_upper_pull": 0.10,
    "rb_hw": 0.90, "rb_sweep": 0.21, "rb_pow": 1.75, "rb_belly": 0.028,
    "rb_z_bot": 0.20, "rb_z_mid": 0.52, "rb_z_top": 0.88, "rb_upper_cut": 0.72, "rb_upper_pull": 0.08,
    "a_foot_y": -0.74,
    "b_pillar_y": 0.28,
    "c_foot_y": 1.56,
    "c_pillar_w": 0.20,
    "no_b_pillar": False,
    "hood_crown": 0.024,
    "deck_crown": 0.016,
    "door_handle_ys": [0.22],
    "shut_line_ys": [-0.66, 0.52],
    "side_profile": [
        (-2.18, 0.17, 0.42, 0.66, 0.89, 0.95, 0.91),
        (-1.42, 0.15, 0.48, 0.78, 0.92, 0.97, 0.94),
        (-0.74, 0.15, 0.50, 0.84, 0.92, 0.97, 0.94),
        ( 0.28, 0.15, 0.52, 0.88, 0.92, 0.97, 0.94),
        ( 1.40, 0.16, 0.54, 0.91, 0.93, 0.98, 0.93),
        ( 2.18, 0.20, 0.52, 0.88, 0.88, 0.93, 0.89),
    ],
    "roof_pts": [
        (0.02, 1.26, 0.66, 0.00, 1.29),
        (0.42, 1.30, 0.67, 0.42, 1.32),
        (0.86, 1.26, 0.66, 0.86, 1.28),
        (1.18, 1.20, 0.63, 1.20, 1.22),
    ],
    "grille": {"u_max": 0.40, "z_bot": 0.42, "z_top": 0.58, "mat": "Grille_Dark", "bars_vert": 5, "slat_mat": "Rim"},
    "lower_intake": {"u_max": 0.56, "z_bot": 0.21, "z_top": 0.35},
    "headlights": {"kind": "thin_slit", "u0": 0.48, "u1": 0.90, "z_bot": 0.50, "z_top": 0.62},
    "taillights": {"kind": "l_shape", "u0": 0.50, "u1": 0.93, "z_bot": 0.66, "z_top": 0.80},
    "diffuser_fins": 5,
    "exhaust_tips": [0.46, 0.58],
    "coat_weight": 0.92,
    "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("72", "Constable", "Tier_B", SPEC, __file__)
