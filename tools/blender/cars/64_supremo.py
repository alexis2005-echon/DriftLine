"""64 Supremo — Ferrari LaFerrari, red, black roof (Accent), black wheels, drooping beak nose."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # F1-inspired drooping beak nose rib dividing wide front intakes
    mb.add_box((0.0, -2.26, 0.340), (0.20, 0.22, 0.165), paint, rot_euler=(0.24, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, -2.10, 0.145), (1.46, 0.12, 0.024), "Carbon", mirror_x=False)
    # Sculpted hood outlet duct
    mb.add_box((0.0, -1.52, 0.655), (0.58, 0.28, 0.020), "Grille_Dark", rot_euler=(0.14, 0.0, 0.0), mirror_x=False)
    # Deep side aero intakes carved behind doors
    mb.add_box((0.975, 0.78, 0.500), (0.042, 0.42, 0.300), "Grille_Dark", rot_euler=(-0.18, 0.0, 0.0))
    # Carbon side rocker skirts
    mb.add_box((0.960, 0.02, 0.155), (0.052, 1.98, 0.044), "Carbon")


SPEC = {
    "length": 4.702, "width": 1.992, "height": 1.116, "wheelbase": 2.650, "front_overhang": 1.015,
    "wheel_r": 0.342, "rim_r": 0.248, "tire_w": 0.275, "track_f": 1.70, "track_r": 1.72,
    "arch_r": 0.376, "arch_z": 0.350, "sill_z": 0.138,
    "wheel_sides": 16, "wheel_style": "5_spoke",
    "paint_hex": "CC1816", "paint_metallic": 0.28, "paint_roughness": 0.20,  # Rosso Corsa
    "accent_hex": "16181C", "accent_metallic": 0.20, "accent_roughness": 0.24,  # Black roof
    "use_carbon": True, "roof_mat": "accent",
    "rim_hex": "1E2024", "rim_metallic": 0.58, "rim_roughness": 0.30,
    "fb_hw": 0.915, "fb_sweep": 0.32, "fb_pow": 1.54, "fb_belly": 0.022,
    "fb_z_bot": 0.148, "fb_z_mid": 0.355, "fb_z_top": 0.500, "fb_upper_cut": 0.40, "fb_upper_pull": 0.10,
    "rb_hw": 0.935, "rb_sweep": 0.22, "rb_pow": 1.72, "rb_belly": 0.022,
    "rb_z_bot": 0.195, "rb_z_mid": 0.510, "rb_z_top": 0.855, "rb_upper_cut": 0.68, "rb_upper_pull": 0.08,
    "a_foot_y": -0.880, "c_foot_y": 1.060, "no_b_pillar": True, "c_pillar_w": 0.220, "c_win_end_y": 0.640,
    "a_pillar_w": 0.060, "rail_drop": 0.032,
    "hood_crown": 0.016, "deck_crown": 0.014, "side_strip": False,
    "diffuser_fins": 6, "exhaust_tips": [0.42, 0.54], "coat_weight": 0.94, "coat_roughness": 0.05,
    "door_handle_ys": [0.300], "shut_line_ys": [-0.740, 0.480],
    "side_profile": [
        (-2.031, 0.148, 0.355, 0.500, 0.900, 0.950, 0.918),
        (-1.336, 0.140, 0.430, 0.665, 0.945, 0.990, 0.958),
        (-0.560, 0.138, 0.465, 0.735, 0.932, 0.975, 0.944),
        ( 0.480, 0.142, 0.495, 0.775, 0.922, 0.965, 0.935),
        ( 1.314, 0.162, 0.540, 0.855, 0.962, 1.002, 0.972),
        ( 2.131, 0.195, 0.510, 0.855, 0.918, 0.962, 0.932),
    ],
    "roof_pts": [
        (-0.180, 1.080, 0.565, -0.205, 1.106),
        ( 0.240, 1.092, 0.572,  0.240, 1.116),
        ( 0.720, 1.046, 0.545,  0.735, 1.072),
    ],
    "lower_intake": {"u_max": 0.62, "z_bot": 0.175, "z_top": 0.335},
    "headlights": {"kind": "twin_round", "u0": 0.56, "u1": 0.93, "z_bot": 0.405, "z_top": 0.495},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.680, "z_top": 0.775},
    "cam_loc": (4.35, -4.45, 1.08), "cam_tgt": (0.0, -0.05, 0.46), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("64", "Supremo", "Tier_S", SPEC, __file__)
