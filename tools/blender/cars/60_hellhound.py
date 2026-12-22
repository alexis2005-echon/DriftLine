"""60 Hellhound — Dodge Challenger Hellcat Widebody, blue, black hood & roof (Accent), widebody flares."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Twin wide Hellcat snorkel hood scoops on black hood
    mb.add_box((0.28, -1.62, 0.922), (0.28, 0.34, 0.036), "Grille_Dark", rot_euler=(0.06, 0.0, 0.0))
    # Subtle widebody upper shoulder flare strips above the arches (do not cover wheels!)
    mb.add_box((0.978, -1.503, 0.785), (0.048, 0.62, 0.056), paint)
    mb.add_box((0.986,  1.449, 0.805), (0.052, 0.64, 0.058), paint)
    # Front chin splitter + dark side rocker skirts
    mb.add_box((0.0, -2.42, 0.178), (1.76, 0.16, 0.034), "Trim", mirror_x=False)
    mb.add_box((0.960, 0.02, 0.192), (0.048, 2.08, 0.062), "Trim")
    # Black rear Hellcat deck lip spoiler
    mb.add_box((0.0, 2.38, 1.032), (1.64, 0.14, 0.048), "Trim", mirror_x=False)


SPEC = {
    "length": 5.017, "width": 1.994, "height": 1.448, "wheelbase": 2.952, "front_overhang": 1.005,
    "wheel_r": 0.362, "rim_r": 0.252, "tire_w": 0.305, "track_f": 1.68, "track_r": 1.70,
    "arch_r": 0.400, "arch_z": 0.368, "sill_z": 0.170,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "1B74C8", "paint_metallic": 0.34, "paint_roughness": 0.24,  # B5 / Frostbite Blue
    "accent_hex": "1A1C20", "accent_metallic": 0.12, "accent_roughness": 0.48,  # Satin black hood & roof
    "hood_mat": "Accent_Hellhound", "roof_mat": "accent",
    "rim_hex": "222428", "rim_metallic": 0.56, "rim_roughness": 0.32,
    "fb_hw": 0.925, "fb_sweep": 0.12, "fb_pow": 2.00, "fb_belly": 0.022,
    "fb_z_bot": 0.188, "fb_z_mid": 0.520, "fb_z_top": 0.835, "fb_upper_cut": 0.72, "fb_upper_pull": 0.03,
    "rb_hw": 0.925, "rb_sweep": 0.10, "rb_pow": 2.00, "rb_belly": 0.020,
    "rb_z_bot": 0.220, "rb_z_mid": 0.590, "rb_z_top": 1.015, "rb_upper_cut": 0.86, "rb_upper_pull": 0.02,
    "a_foot_y": -0.480, "c_foot_y": 1.640, "no_b_pillar": True, "c_pillar_w": 0.265, "c_win_end_y": 1.180,
    "rail_drop": 0.050, "a_pillar_w": 0.072,
    "hood_crown": 0.012, "deck_crown": 0.010, "side_strip": False,
    "door_handle_ys": [0.420], "shut_line_ys": [-0.420, 0.580],
    "side_profile": [
        (-2.388, 0.188, 0.520, 0.835, 0.915, 0.968, 0.935),
        (-1.503, 0.174, 0.598, 0.938, 0.945, 0.992, 0.958),
        (-0.480, 0.170, 0.625, 0.988, 0.935, 0.982, 0.948),
        ( 0.580, 0.174, 0.640, 1.010, 0.938, 0.985, 0.952),
        ( 1.449, 0.188, 0.660, 1.032, 0.955, 1.000, 0.966),
        ( 2.408, 0.220, 0.590, 1.015, 0.918, 0.965, 0.935),
    ],
    "roof_pts": [
        (0.080, 1.402, 0.700, 0.050, 1.426),
        (0.520, 1.424, 0.710, 0.520, 1.448),
        (1.060, 1.400, 0.696, 1.075, 1.424),
    ],
    "grille": {"u_max": 0.50, "z_bot": 0.645, "z_top": 0.765, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.52, "z_bot": 0.250, "z_top": 0.435},
    "headlights": {"kind": "wide_rect", "u0": 0.50, "u1": 0.92, "z_bot": 0.645, "z_top": 0.765},
    "taillights": {"kind": "twin_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.745, "z_top": 0.895},
    "cam_loc": (-4.55, -4.65, 1.88), "cam_tgt": (0.0, -0.05, 0.66), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("60", "Hellhound", "Tier_S", SPEC, __file__)
