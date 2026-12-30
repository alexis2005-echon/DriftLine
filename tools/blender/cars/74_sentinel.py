"""74 Sentinel — Tier S Aero Hyper-Interceptor."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Extended carbon front aero splitter + endplates
    mb.add_box((0.0, -spec["length"] * 0.5 - 0.06, 0.125), (1.98, 0.24, 0.032), "Carbon", mirror_x=False)
    mb.add_box((0.99, -spec["length"] * 0.5 - 0.04, 0.18), (0.025, 0.22, 0.12), "Carbon")
    # Deep side aero tunnels
    mb.add_box((0.99, 0.55, 0.44), (0.08, 0.95, 0.26), "Carbon")
    # High-downforce swan-neck rear wing
    mb.add_box((0.36, 1.98, 1.02), (0.04, 0.18, 0.32), "Carbon")
    mb.add_box((0.0, 2.08, 1.15), (1.84, 0.28, 0.036), "Carbon", rot_euler=(0.10, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.93, 2.08, 1.15), (0.026, 0.34, 0.16), accent)
    # Roof aero intake fin (positioned forward on roof, clear of rear glass decal zone)
    mb.add_box((0.0, 0.52, 1.16), (0.14, 0.44, 0.08), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.66,
    "width": 2.06,
    "height": 1.14,
    "wheelbase": 2.70,
    "front_overhang": 0.98,
    "wheel_r": 0.35,
    "rim_r": 0.25,
    "tire_w": 0.295,
    "track_f": 1.74,
    "track_r": 1.78,
    "arch_r": 0.388,
    "arch_z": 0.358,
    "sill_z": 0.115,
    "wheel_sides": 16,
    "wheel_style": "6_spoke",
    "use_carbon": True,
    "paint_hex": "0F131A",
    "accent_hex": "2E88FF",
    "paint_metallic": 0.65,
    "paint_roughness": 0.17,
    "rim_hex": "E2E6EC",
    "rim_metallic": 0.94,
    "rim_roughness": 0.16,
    "fb_hw": 0.96, "fb_sweep": 0.32, "fb_pow": 1.6, "fb_belly": 0.02,
    "fb_z_bot": 0.135, "fb_z_mid": 0.34, "fb_z_top": 0.54, "fb_upper_cut": 0.42, "fb_upper_pull": 0.13,
    "rb_hw": 0.95, "rb_sweep": 0.24, "rb_pow": 1.7, "rb_belly": 0.022,
    "rb_z_bot": 0.17, "rb_z_mid": 0.46, "rb_z_top": 0.82, "rb_upper_cut": 0.66, "rb_upper_pull": 0.09,
    "a_foot_y": -0.84,
    "b_pillar_y": 0.18,
    "c_foot_y": 1.40,
    "c_pillar_w": 0.22,
    "no_b_pillar": True,
    "hood_crown": 0.012,
    "deck_crown": 0.010,
    "door_handle_ys": [0.12],
    "shut_line_ys": [-0.74, 0.40],
    "side_profile": [
        (-2.18, 0.135, 0.34, 0.54, 0.93, 1.00, 0.94),
        (-1.40, 0.115, 0.40, 0.66, 0.96, 1.03, 0.97),
        (-0.80, 0.115, 0.44, 0.74, 0.96, 1.03, 0.98),
        ( 0.22, 0.115, 0.46, 0.80, 0.97, 1.04, 0.98),
        ( 1.44, 0.130, 0.49, 0.85, 0.98, 1.04, 0.97),
        ( 2.18, 0.170, 0.46, 0.82, 0.93, 0.98, 0.94),
    ],
    "roof_pts": [
        (-0.10, 1.09, 0.63, -0.12, 1.12),
        ( 0.28, 1.12, 0.64,  0.28, 1.14),
        ( 0.74, 1.07, 0.62,  0.74, 1.09),
        ( 1.06, 1.06, 0.58,  1.08, 1.08),
    ],
    "grille": {"u_max": 0.40, "z_bot": 0.22, "z_top": 0.36, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.74, "z_bot": 0.15, "z_top": 0.28},
    "headlights": {"kind": "thin_slit", "u0": 0.50, "u1": 0.93, "z_bot": 0.42, "z_top": 0.51},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.94, "z_bot": 0.66, "z_top": 0.74},
    "diffuser_fins": 7,
    "exhaust_tips": [0.10],
    "coat_weight": 0.96,
    "coat_roughness": 0.04,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("74", "Sentinel", "Tier_S", SPEC, __file__)
