"""30 Ryujin — Mitsubishi Lancer Evo IX, red sedan, hood vents, big rear wing, big lower grille."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Big signature Evo IX hood heat extractor vent
    mb.add_box((0.0, -1.32, 0.805), (0.64, 0.34, 0.022), "Grille_Dark", rot_euler=(0.14, 0.0, 0.0), mirror_x=False)
    # Big Evo IX tall rear box wing with thick side endplates
    mb.add_box((0.0, 2.02, 1.245), (1.42, 0.24, 0.046), paint, rot_euler=(0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.68, 2.00, 1.080), (0.048, 0.26, 0.340), paint, rot_euler=(-0.08, 0.0, 0.0))
    # Subtle side skirts & lower front corner brake ducts
    mb.add_box((0.845, 0.04, 0.185), (0.044, 1.72, 0.052), paint)
    mb.add_box((0.54, -2.06, 0.295), (0.24, 0.06, 0.115), "Grille_Dark", rot_euler=(0.0, 0.0, 0.22))


SPEC = {
    "length": 4.490, "width": 1.770, "height": 1.450, "wheelbase": 2.625, "front_overhang": 0.905,
    "wheel_r": 0.320, "rim_r": 0.218, "tire_w": 0.235, "track_f": 1.52, "track_r": 1.52,
    "arch_r": 0.356, "arch_z": 0.326, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "9E1E1A", "paint_metallic": 0.38, "paint_roughness": 0.30,
    "rim_hex": "9DA1A6", "rim_metallic": 0.68, "rim_roughness": 0.28,
    "fb_hw": 0.825, "fb_sweep": 0.18, "fb_pow": 1.76, "fb_belly": 0.028,
    "fb_z_bot": 0.175, "fb_z_mid": 0.455, "fb_z_top": 0.665, "fb_upper_cut": 0.54, "fb_upper_pull": 0.09,
    "rb_hw": 0.820, "rb_sweep": 0.14, "rb_pow": 1.85, "rb_belly": 0.024,
    "rb_z_bot": 0.215, "rb_z_mid": 0.530, "rb_z_top": 0.935, "rb_upper_cut": 0.78, "rb_upper_pull": 0.05,
    "a_foot_y": -0.760, "b_pillar_y": 0.240, "c_foot_y": 1.540, "c_pillar_w": 0.180,
    "hood_crown": 0.022, "deck_crown": 0.014,
    "door_handle_ys": [0.100, 0.940], "shut_line_ys": [-0.700, 0.240, 1.080],
    "side_profile": [
        (-2.065, 0.175, 0.455, 0.665, 0.815, 0.865, 0.835),
        (-1.340, 0.158, 0.525, 0.805, 0.840, 0.885, 0.855),
        (-0.760, 0.155, 0.540, 0.865, 0.835, 0.885, 0.855),
        ( 0.240, 0.156, 0.555, 0.895, 0.835, 0.885, 0.855),
        ( 1.285, 0.168, 0.575, 0.928, 0.840, 0.885, 0.850),
        ( 2.105, 0.215, 0.530, 0.935, 0.815, 0.860, 0.828),
    ],
    "roof_pts": [
        (-0.080, 1.396, 0.615, -0.105, 1.424),
        ( 0.360, 1.426, 0.628,  0.360, 1.450),
        ( 0.920, 1.404, 0.610,  0.935, 1.430),
    ],
    "grille": {"u_max": 0.42, "z_bot": 0.535, "z_top": 0.648, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.52, "z_bot": 0.215, "z_top": 0.395},
    "headlights": {"kind": "twin_round", "u0": 0.46, "u1": 0.90, "z_bot": 0.535, "z_top": 0.655},
    "taillights": {"kind": "three_square_dots", "u0": 0.48, "u1": 0.92, "z_bot": 0.675, "z_top": 0.835},
    "cam_loc": (-4.05, -4.25, 1.32), "cam_tgt": (0.0, -0.05, 0.66), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("30", "Ryujin", "Tier_B", SPEC, __file__)
