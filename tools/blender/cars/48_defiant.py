"""48 Defiant — Dodge Challenger 2008, red boxy retro muscle coupe, hood scoop, black wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Classic twin dark hood scoop vents proud on flat wide hood
    mb.add_box((0.30, -1.48, 0.946), (0.20, 0.34, 0.022), "Grille_Dark", rot_euler=(0.07, 0.0, 0.0))
    # Front chin spoiler + dark side rocker cladding
    mb.add_box((0.0, -2.44, 0.178), (1.72, 0.20, 0.038), "Trim", mirror_x=False)
    mb.add_box((0.935, 0.04, 0.195), (0.046, 2.08, 0.065), "Trim")
    # Small black rear deck lip spoiler
    mb.add_box((0.0, 2.38, 1.032), (1.56, 0.14, 0.046), "Trim", mirror_x=False)


SPEC = {
    "length": 5.023, "width": 1.923, "height": 1.450, "wheelbase": 2.946, "front_overhang": 1.005,
    "wheel_r": 0.362, "rim_r": 0.252, "tire_w": 0.255, "track_f": 1.63, "track_r": 1.64,
    "arch_r": 0.398, "arch_z": 0.368, "sill_z": 0.172,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "CF221E", "paint_metallic": 0.24, "paint_roughness": 0.26,
    "rim_hex": "1C1E22", "rim_metallic": 0.52, "rim_roughness": 0.34,  # black wheels!
    "fb_hw": 0.905, "fb_sweep": 0.12, "fb_pow": 2.00, "fb_belly": 0.022,
    "fb_z_bot": 0.190, "fb_z_mid": 0.525, "fb_z_top": 0.840, "fb_upper_cut": 0.72, "fb_upper_pull": 0.03,
    "rb_hw": 0.905, "rb_sweep": 0.10, "rb_pow": 2.00, "rb_belly": 0.020,
    "rb_z_bot": 0.220, "rb_z_mid": 0.590, "rb_z_top": 1.015, "rb_upper_cut": 0.86, "rb_upper_pull": 0.02,
    "a_foot_y": -0.480, "c_foot_y": 1.640, "no_b_pillar": True, "c_pillar_w": 0.265, "c_win_end_y": 1.180,
    "rail_drop": 0.050, "a_pillar_w": 0.072,
    "hood_crown": 0.012, "deck_crown": 0.010, "side_strip": False,
    "door_handle_ys": [0.420], "shut_line_ys": [-0.420, 0.580],
    "side_profile": [
        (-2.391, 0.190, 0.525, 0.840, 0.895, 0.945, 0.915),
        (-1.506, 0.175, 0.600, 0.940, 0.915, 0.955, 0.925),
        (-0.480, 0.172, 0.625, 0.990, 0.910, 0.955, 0.925),
        ( 0.580, 0.175, 0.640, 1.012, 0.912, 0.958, 0.928),
        ( 1.440, 0.188, 0.660, 1.032, 0.922, 0.964, 0.935),
        ( 2.411, 0.220, 0.590, 1.015, 0.895, 0.942, 0.912),
    ],
    # Low boxy retro greenhouse above high flat beltline
    "roof_pts": [
        (0.080, 1.404, 0.695, 0.050, 1.428),
        (0.520, 1.426, 0.706, 0.520, 1.450),
        (1.060, 1.402, 0.692, 1.075, 1.426),
    ],
    # Classic full-width horizontal recessed Challenger grille
    "grille": {"u_max": 0.50, "z_bot": 0.645, "z_top": 0.765, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.52, "z_bot": 0.250, "z_top": 0.435},
    "headlights": {"kind": "wide_rect", "u0": 0.50, "u1": 0.92, "z_bot": 0.645, "z_top": 0.765},
    "taillights": {"kind": "twin_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.745, "z_top": 0.895},
    "cam_loc": (-4.45, -4.65, 1.38), "cam_tgt": (0.0, -0.05, 0.68), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("48", "Defiant", "Tier_A", SPEC, __file__)
