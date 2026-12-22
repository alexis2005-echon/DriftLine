"""63 Nocturne — Lamborghini Murcielago SV, orange low wedge, big rear wing, black wheels, engine slats."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Big aggressive SV lower front intakes
    mb.add_box((0.50, -2.14, 0.270), (0.50, 0.06, 0.175), "Grille_Dark", rot_euler=(0.0, 0.0, 0.20))
    mb.add_box((0.0, -2.18, 0.155), (1.76, 0.14, 0.026), "Carbon", mirror_x=False)
    # Iconic large vertical side intake scoops behind doors + upper shoulder vent
    mb.add_box((1.015, 0.88, 0.440), (0.042, 0.36, 0.260), "Grille_Dark", rot_euler=(-0.16, 0.0, 0.0))
    mb.add_box((0.955, 0.94, 0.855), (0.065, 0.32, 0.090), "Grille_Dark", rot_euler=(0.0, 0.10, 0.0))
    # Louvered dark engine-cover slats on wide flat rear deck
    for i in range(5):
        yy = 1.06 + i * 0.165
        zz = 0.885 + i * 0.008
        mb.add_box((0.0, yy, zz), (0.86, 0.072, 0.024), "Grille_Dark", rot_euler=(0.07, 0.0, 0.0), mirror_x=False)
    # Big SV carbon rear wing on twin uprights
    mb.add_box((0.0, 2.24, 1.125), (1.78, 0.26, 0.040), "Carbon", rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.89, 2.24, 1.132), (0.026, 0.30, 0.105), "Carbon")
    mb.add_box((0.56, 2.18, 1.002), (0.046, 0.18, 0.240), "Carbon", rot_euler=(0.14, 0.0, 0.0))
    # Rear lower diffuser
    mb.add_box((0.0, 2.26, 0.235), (1.62, 0.10, 0.150), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.705, "width": 2.058, "height": 1.135, "wheelbase": 2.665, "front_overhang": 1.030,
    "wheel_r": 0.338, "rim_r": 0.246, "tire_w": 0.285, "track_f": 1.74, "track_r": 1.78,
    "arch_r": 0.376, "arch_z": 0.346, "sill_z": 0.140,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "EE7408", "paint_metallic": 0.32, "paint_roughness": 0.22,  # Arancio Atlas
    "use_carbon": True,
    "rim_hex": "1A1C20", "rim_metallic": 0.56, "rim_roughness": 0.32,
    "fb_hw": 0.950, "fb_sweep": 0.24, "fb_pow": 1.74, "fb_belly": 0.018,
    "fb_z_bot": 0.150, "fb_z_mid": 0.355, "fb_z_top": 0.500, "fb_upper_cut": 0.40, "fb_upper_pull": 0.08,
    "rb_hw": 0.965, "rb_sweep": 0.12, "rb_pow": 2.00, "rb_belly": 0.014,
    "rb_z_bot": 0.205, "rb_z_mid": 0.530, "rb_z_top": 0.885, "rb_upper_cut": 0.75, "rb_upper_pull": 0.03,
    "a_foot_y": -1.040, "c_foot_y": 0.980, "no_b_pillar": True, "c_pillar_w": 0.265, "c_win_end_y": 0.620,
    "a_pillar_w": 0.062, "rail_drop": 0.034,
    "hood_crown": 0.008, "deck_crown": 0.010, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.880, 0.540],
    "side_profile": [
        (-2.112, 0.150, 0.355, 0.500, 0.942, 0.986, 0.955),
        (-1.322, 0.144, 0.425, 0.655, 0.975, 1.015, 0.985),
        (-0.560, 0.140, 0.460, 0.730, 0.968, 1.010, 0.980),
        ( 0.480, 0.144, 0.495, 0.790, 0.972, 1.015, 0.984),
        ( 1.342, 0.165, 0.540, 0.868, 0.992, 1.028, 0.998),
        ( 2.232, 0.205, 0.530, 0.885, 0.958, 1.002, 0.972),
    ],
    "roof_pts": [
        (-0.200, 1.104, 0.650, -0.220, 1.128),
        ( 0.280, 1.112, 0.658,  0.280, 1.135),
        ( 0.780, 1.070, 0.638,  0.795, 1.095),
    ],
    "headlights": {"kind": "twin_round", "u0": 0.54, "u1": 0.92, "z_bot": 0.405, "z_top": 0.492},
    "taillights": {"kind": "three_square_dots", "u0": 0.50, "u1": 0.94, "z_bot": 0.710, "z_top": 0.825},
    "cam_loc": (4.45, -4.55, 1.04), "cam_tgt": (0.0, -0.05, 0.48), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("63", "Nocturne", "Tier_S", SPEC, __file__)
