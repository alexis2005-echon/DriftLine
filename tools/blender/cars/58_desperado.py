"""58 Desperado — Saleen S7, red ultra-low long mid-engine supercar, side gill vents, lip spoiler."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Roof-mounted center air scoop
    mb.add_box((0.0, 0.22, 1.045), (0.30, 0.42, 0.056), paint, rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, 0.02, 1.042), (0.24, 0.05, 0.036), "Grille_Dark", mirror_x=False)
    # Signature Saleen S7 side gill vents behind doors (4 dark slanted slats)
    for k in range(4):
        yy = 0.62 + k * 0.095
        mb.add_box((0.985, yy, 0.475), (0.024, 0.046, 0.240), "Grille_Dark", rot_euler=(-0.18, 0.0, 0.0))
    # Lower side sill intake duct ahead of rear wheel
    mb.add_box((0.980, 1.08, 0.265), (0.026, 0.22, 0.125), "Grille_Dark")
    # Hood central cooling vent
    mb.add_box((0.0, -1.32, 0.618), (0.32, 0.22, 0.018), "Grille_Dark", rot_euler=(0.11, 0.0, 0.0), mirror_x=False)
    # Small rear integrated lip spoiler + lower carbon diffuser
    mb.add_box((0.0, 2.30, 0.805), (1.72, 0.14, 0.042), paint, rot_euler=(0.16, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, 2.32, 0.215), (1.62, 0.10, 0.125), "Carbon", mirror_x=False)
    mb.add_box((0.0, -2.14, 0.138), (1.44, 0.12, 0.024), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.774, "width": 1.990, "height": 1.041, "wheelbase": 2.700, "front_overhang": 1.020,
    "wheel_r": 0.335, "rim_r": 0.242, "tire_w": 0.275, "track_f": 1.70, "track_r": 1.72,
    "arch_r": 0.372, "arch_z": 0.342, "sill_z": 0.132,
    "wheel_sides": 16, "wheel_style": "5_spoke",
    "paint_hex": "CC1E1A", "paint_metallic": 0.30, "paint_roughness": 0.22,
    "use_carbon": True,
    "rim_hex": "D4D8DC", "rim_metallic": 0.78, "rim_roughness": 0.18,
    "fb_hw": 0.915, "fb_sweep": 0.32, "fb_pow": 1.54, "fb_belly": 0.022,
    "fb_z_bot": 0.142, "fb_z_mid": 0.335, "fb_z_top": 0.480, "fb_upper_cut": 0.38, "fb_upper_pull": 0.10,
    "rb_hw": 0.935, "rb_sweep": 0.18, "rb_pow": 1.78, "rb_belly": 0.018,
    "rb_z_bot": 0.180, "rb_z_mid": 0.495, "rb_z_top": 0.785, "rb_upper_cut": 0.65, "rb_upper_pull": 0.06,
    "a_foot_y": -0.820, "c_foot_y": 1.080, "no_b_pillar": True, "c_pillar_w": 0.225, "c_win_end_y": 0.640,
    "a_pillar_w": 0.060, "rail_drop": 0.032,
    "hood_crown": 0.018, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.340], "shut_line_ys": [-0.640, 0.500],
    "side_profile": [
        (-2.067, 0.142, 0.335, 0.480, 0.900, 0.948, 0.915),
        (-1.367, 0.135, 0.415, 0.645, 0.945, 0.988, 0.955),
        (-0.560, 0.132, 0.450, 0.705, 0.935, 0.978, 0.946),
        ( 0.480, 0.135, 0.475, 0.745, 0.940, 0.982, 0.950),
        ( 1.333, 0.155, 0.520, 0.800, 0.962, 0.998, 0.968),
        ( 2.207, 0.180, 0.495, 0.785, 0.918, 0.962, 0.932),
    ],
    "roof_pts": [
        (-0.140, 1.008, 0.550, -0.165, 1.032),
        ( 0.260, 1.018, 0.555,  0.260, 1.041),
        ( 0.720, 0.975, 0.530,  0.735, 0.998),
    ],
    "lower_intake": {"u_max": 0.58, "z_bot": 0.162, "z_top": 0.305},
    "headlights": {"kind": "wide_rect", "u0": 0.56, "u1": 0.93, "z_bot": 0.385, "z_top": 0.475},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.630, "z_top": 0.725},
    "cam_loc": (4.45, -4.55, 1.04), "cam_tgt": (0.0, -0.05, 0.44), "cam_lens": 45.0,
    "diffuser_fins": 5, "coat_weight": 0.92, "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("58", "Desperado", "Tier_S", SPEC, __file__)
