"""53 Kamui — Acura NSX Type S (2nd gen), yellow, black roof (Accent), black wheels, large side intakes."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Large angular black lower side intake vents flanking centre splitter
    mb.add_box((0.50, -2.14, 0.285), (0.44, 0.07, 0.195), "Grille_Dark", rot_euler=(0.0, 0.0, 0.24))
    mb.add_box((0.0, -2.09, 0.160), (1.44, 0.12, 0.026), "Carbon", mirror_x=False)
    # Sculpted side air intakes carved behind doors + floating black pillar accent
    mb.add_box((0.955, 0.74, 0.560), (0.032, 0.26, 0.380), "Grille_Dark", rot_euler=(-0.18, 0.0, 0.0))
    mb.add_box((0.962, 0.79, 0.660), (0.024, 0.09, 0.250), accent, rot_euler=(-0.18, 0.0, 0.0))
    # Carbon side rocker skirts
    mb.add_box((0.945, 0.00, 0.165), (0.052, 1.88, 0.044), "Carbon")
    # Small carbon rear deck lip + rear diffuser
    mb.add_box((0.0, 2.20, 0.905), (1.42, 0.11, 0.036), "Carbon", rot_euler=(0.18, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, 2.22, 0.235), (1.46, 0.10, 0.145), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.535, "width": 1.940, "height": 1.215, "wheelbase": 2.630, "front_overhang": 0.985,
    "wheel_r": 0.335, "rim_r": 0.244, "tire_w": 0.255, "track_f": 1.66, "track_r": 1.68,
    "arch_r": 0.370, "arch_z": 0.342, "sill_z": 0.146,
    "wheel_sides": 16, "wheel_style": "5_spoke",
    "paint_hex": "EBB414", "paint_metallic": 0.30, "paint_roughness": 0.24,  # Indy Yellow Pearl
    "accent_hex": "1B1D21", "accent_metallic": 0.18, "accent_roughness": 0.30,  # Black roof
    "use_carbon": True, "roof_mat": "accent",
    "rim_hex": "1B1D21", "rim_metallic": 0.55, "rim_roughness": 0.32,
    "fb_hw": 0.905, "fb_sweep": 0.28, "fb_pow": 1.62, "fb_belly": 0.022,
    "fb_z_bot": 0.155, "fb_z_mid": 0.380, "fb_z_top": 0.540, "fb_upper_cut": 0.44, "fb_upper_pull": 0.10,
    "rb_hw": 0.910, "rb_sweep": 0.18, "rb_pow": 1.82, "rb_belly": 0.020,
    "rb_z_bot": 0.205, "rb_z_mid": 0.530, "rb_z_top": 0.895, "rb_upper_cut": 0.74, "rb_upper_pull": 0.06,
    "a_foot_y": -0.960, "c_foot_y": 1.180, "no_b_pillar": True, "c_pillar_w": 0.240, "c_win_end_y": 0.720,
    "a_pillar_w": 0.064, "rail_drop": 0.038,
    "hood_crown": 0.012, "deck_crown": 0.012, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.820, 0.580],
    "side_profile": [
        (-1.988, 0.155, 0.380, 0.540, 0.890, 0.935, 0.905),
        (-1.282, 0.148, 0.455, 0.695, 0.922, 0.962, 0.932),
        (-0.560, 0.146, 0.495, 0.775, 0.918, 0.958, 0.928),
        ( 0.480, 0.150, 0.525, 0.825, 0.925, 0.968, 0.938),
        ( 1.348, 0.170, 0.565, 0.885, 0.942, 0.978, 0.948),
        ( 2.088, 0.205, 0.530, 0.895, 0.902, 0.945, 0.915),
    ],
    "roof_pts": [
        (-0.180, 1.178, 0.640, -0.205, 1.206),
        ( 0.280, 1.190, 0.648,  0.280, 1.215),
        ( 0.820, 1.140, 0.625,  0.835, 1.168),
    ],
    "lower_intake": {"u_max": 0.44, "z_bot": 0.178, "z_top": 0.355},
    "headlights": {"kind": "twin_round", "u0": 0.54, "u1": 0.93, "z_bot": 0.425, "z_top": 0.525},
    "taillights": {"kind": "three_square_dots", "u0": 0.48, "u1": 0.92, "z_bot": 0.700, "z_top": 0.820},
    "cam_loc": (4.20, -4.35, 1.04), "cam_tgt": (0.0, -0.05, 0.52), "cam_lens": 45.0,
    "diffuser_fins": 5, "coat_weight": 0.92, "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("53", "Kamui", "Tier_S", SPEC, __file__)
