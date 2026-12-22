"""59 Stampede — Ford Mustang GT 2018, yellow fastback muscle coupe, black wheels, hood vents, lip spoiler."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Twin dark hood vent louvers on long sculpted Mustang hood
    mb.add_box((0.36, -1.32, 0.875), (0.16, 0.28, 0.018), "Grille_Dark", rot_euler=(0.11, 0.0, -0.04))
    # Shark-nose front chin splitter + dark side rocker skirts
    mb.add_box((0.0, -2.20, 0.168), (1.44, 0.12, 0.028), "Trim", mirror_x=False)
    mb.add_box((0.935, 0.02, 0.180), (0.046, 1.96, 0.052), "Trim")
    # Small Mustang Performance Pack rear wing on twin low pedestals
    mb.add_box((0.0, 2.24, 1.028), (1.46, 0.14, 0.032), paint, rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.52, 2.22, 0.990), (0.042, 0.12, 0.068), paint)
    # Rear lower dark diffuser apron
    mb.add_box((0.0, 2.31, 0.245), (1.44, 0.09, 0.135), "Trim", mirror_x=False)


SPEC = {
    "length": 4.788, "width": 1.916, "height": 1.379, "wheelbase": 2.720, "front_overhang": 0.970,
    "wheel_r": 0.345, "rim_r": 0.248, "tire_w": 0.255, "track_f": 1.61, "track_r": 1.64,
    "arch_r": 0.382, "arch_z": 0.352, "sill_z": 0.160,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "F2C616", "paint_metallic": 0.22, "paint_roughness": 0.24,  # Triple Yellow
    "rim_hex": "1A1C20", "rim_metallic": 0.56, "rim_roughness": 0.32,
    "fb_hw": 0.895, "fb_sweep": 0.22, "fb_pow": 1.72, "fb_belly": 0.024,
    "fb_z_bot": 0.178, "fb_z_mid": 0.455, "fb_z_top": 0.720, "fb_upper_cut": 0.58, "fb_upper_pull": 0.07,
    "rb_hw": 0.895, "rb_sweep": 0.16, "rb_pow": 1.82, "rb_belly": 0.022,
    "rb_z_bot": 0.210, "rb_z_mid": 0.555, "rb_z_top": 0.960, "rb_upper_cut": 0.80, "rb_upper_pull": 0.05,
    "a_foot_y": -0.520, "c_foot_y": 1.680, "no_b_pillar": True, "c_pillar_w": 0.225, "c_win_end_y": 1.120,
    "a_pillar_w": 0.068, "rail_drop": 0.044,
    "hood_crown": 0.022, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.420], "shut_line_ys": [-0.520, 0.540],
    "side_profile": [
        (-2.174, 0.178, 0.455, 0.720, 0.885, 0.935, 0.905),
        (-1.424, 0.165, 0.535, 0.848, 0.912, 0.955, 0.925),
        (-0.520, 0.160, 0.565, 0.905, 0.905, 0.950, 0.920),
        ( 0.480, 0.162, 0.590, 0.935, 0.908, 0.954, 0.924),
        ( 1.296, 0.178, 0.618, 0.972, 0.928, 0.968, 0.938),
        ( 2.234, 0.210, 0.555, 0.960, 0.885, 0.932, 0.902),
    ],
    "roof_pts": [
        (0.060, 1.334, 0.665, 0.035, 1.360),
        (0.520, 1.356, 0.672, 0.520, 1.379),
        (1.060, 1.304, 0.648, 1.075, 1.330),
    ],
    "grille": {"u_max": 0.46, "z_bot": 0.425, "z_top": 0.595, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.48, "z_bot": 0.220, "z_top": 0.370},
    "headlights": {"kind": "twin_round", "u0": 0.52, "u1": 0.92, "z_bot": 0.565, "z_top": 0.670},
    "taillights": {"kind": "thin_slit", "u0": 0.48, "u1": 0.92, "z_bot": 0.775, "z_top": 0.885},
    "cam_loc": (4.45, -4.55, 1.24), "cam_tgt": (0.0, -0.05, 0.62), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("59", "Stampede", "Tier_S", SPEC, __file__)
