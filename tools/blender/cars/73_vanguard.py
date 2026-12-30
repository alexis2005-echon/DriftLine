"""73 Vanguard — Tier A Mid-Engine V10 Pursuit Supercar (also Heat 3 chase unit)."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Carbon front aero splitter
    mb.add_box((0.0, -spec["length"] * 0.5 - 0.04, 0.14), (1.90, 0.20, 0.03), "Carbon", mirror_x=False)
    # Sculpted side air intake scoops
    mb.add_box((0.97, 0.72, 0.56), (0.06, 0.62, 0.28), "Grille_Dark")
    # Low-slung twin-strut rear GT wing
    for sx in (0.42,):
        mb.add_box((sx, 2.02, 0.96), (0.045, 0.16, 0.24), "Carbon")
    mb.add_box((0.0, 2.06, 1.09), (1.68, 0.24, 0.034), "Carbon", rot_euler=(0.08, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.85, 2.06, 1.09), (0.024, 0.28, 0.12), paint)


SPEC = {
    "length": 4.54,
    "width": 2.02,
    "height": 1.18,
    "wheelbase": 2.66,
    "front_overhang": 0.96,
    "wheel_r": 0.345,
    "rim_r": 0.245,
    "tire_w": 0.275,
    "track_f": 1.70,
    "track_r": 1.74,
    "arch_r": 0.382,
    "arch_z": 0.352,
    "sill_z": 0.125,
    "wheel_sides": 16,
    "wheel_style": "multi_spoke",
    "use_carbon": True,
    "paint_hex": "12161E",
    "paint_metallic": 0.60,
    "paint_roughness": 0.19,
    "rim_hex": "DCE0E6",
    "rim_metallic": 0.92,
    "rim_roughness": 0.18,
    "fb_hw": 0.94, "fb_sweep": 0.30, "fb_pow": 1.65, "fb_belly": 0.022,
    "fb_z_bot": 0.145, "fb_z_mid": 0.36, "fb_z_top": 0.56, "fb_upper_cut": 0.44, "fb_upper_pull": 0.12,
    "rb_hw": 0.93, "rb_sweep": 0.22, "rb_pow": 1.75, "rb_belly": 0.024,
    "rb_z_bot": 0.18, "rb_z_mid": 0.48, "rb_z_top": 0.84, "rb_upper_cut": 0.68, "rb_upper_pull": 0.08,
    "a_foot_y": -0.82,
    "b_pillar_y": 0.16,
    "c_foot_y": 1.50,
    "c_pillar_w": 0.22,
    "no_b_pillar": True,
    "hood_crown": 0.014,
    "deck_crown": 0.012,
    "door_handle_ys": [0.10],
    "shut_line_ys": [-0.72, 0.36],
    "side_profile": [
        (-2.12, 0.145, 0.36, 0.56, 0.91, 0.98, 0.93),
        (-1.35, 0.125, 0.42, 0.68, 0.95, 1.01, 0.96),
        (-0.78, 0.125, 0.45, 0.76, 0.95, 1.01, 0.97),
        ( 0.20, 0.125, 0.47, 0.81, 0.96, 1.02, 0.97),
        ( 1.38, 0.140, 0.50, 0.86, 0.96, 1.02, 0.96),
        ( 2.12, 0.180, 0.48, 0.84, 0.91, 0.96, 0.92),
    ],
    "roof_pts": [
        (-0.08, 1.13, 0.64, -0.10, 1.16),
        ( 0.30, 1.16, 0.65,  0.30, 1.18),
        ( 0.72, 1.11, 0.63,  0.72, 1.13),
        ( 1.04, 1.02, 0.58,  1.06, 1.04),
    ],
    "grille": {"u_max": 0.38, "z_bot": 0.24, "z_top": 0.40, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.68, "z_bot": 0.16, "z_top": 0.29},
    "headlights": {"kind": "thin_slit", "u0": 0.52, "u1": 0.92, "z_bot": 0.44, "z_top": 0.53},
    "taillights": {"kind": "thin_slit", "u0": 0.44, "u1": 0.93, "z_bot": 0.65, "z_top": 0.74},
    "diffuser_fins": 6,
    "exhaust_tips": [0.22, 0.35],
    "coat_weight": 0.95,
    "coat_roughness": 0.05,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("73", "Vanguard", "Tier_A", SPEC, __file__)
