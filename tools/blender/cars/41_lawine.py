"""41 Lawine — Audi RS4 Avant, silver/grey wagon, roof rails, large honeycomb grille, grey wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Sleek black longitudinal roof rails
    mb.add_box((0.575, 0.92, 1.452), (0.036, 1.82, 0.028), "Trim")
    for sy_ft in (0.08, 0.92, 1.76):
        mb.add_box((0.575, sy_ft, 1.422), (0.034, 0.065, 0.048), "Trim")
    # Dark aggressive lower corner intake scoops
    mb.add_box((0.58, -2.14, 0.285), (0.28, 0.06, 0.145), "Grille_Dark", rot_euler=(0.0, 0.0, 0.26))
    # Subtle side skirts + front splitter lip
    mb.add_box((0.890, 0.06, 0.175), (0.042, 1.82, 0.048), paint)
    mb.add_box((0.0, -2.20, 0.168), (1.54, 0.12, 0.028), "Trim", mirror_x=False)


SPEC = {
    "length": 4.586, "width": 1.816, "height": 1.415, "wheelbase": 2.651, "front_overhang": 0.915,
    "wheel_r": 0.330, "rim_r": 0.238, "tire_w": 0.245, "track_f": 1.56, "track_r": 1.56,
    "arch_r": 0.366, "arch_z": 0.336, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "9DA3A8", "paint_metallic": 0.44, "paint_roughness": 0.30,  # Nardo/silver grey
    "rim_hex": "4A4E52", "rim_metallic": 0.65, "rim_roughness": 0.30,    # dark grey wheels!
    "fb_hw": 0.845, "fb_sweep": 0.20, "fb_pow": 1.72, "fb_belly": 0.028,
    "fb_z_bot": 0.175, "fb_z_mid": 0.450, "fb_z_top": 0.675, "fb_upper_cut": 0.56, "fb_upper_pull": 0.08,
    "rb_hw": 0.845, "rb_sweep": 0.14, "rb_pow": 1.85, "rb_belly": 0.024,
    "rb_z_bot": 0.205, "rb_z_mid": 0.525, "rb_z_top": 0.925, "rb_upper_cut": 0.78, "rb_upper_pull": 0.04,
    "a_foot_y": -0.780, "b_pillar_y": 0.260, "c_foot_y": 2.120, "c_pillar_w": 0.185, "c_win_end_y": 1.820,
    "hood_crown": 0.020, "deck_crown": 0.012,
    "door_handle_ys": [0.140, 1.040], "mirror_mat": "Trim", "shut_line_ys": [-0.720, 0.260, 1.180],
    "side_profile": [
        (-2.093, 0.175, 0.450, 0.675, 0.835, 0.895, 0.865),
        (-1.378, 0.158, 0.530, 0.815, 0.865, 0.910, 0.880),
        (-0.780, 0.155, 0.545, 0.875, 0.860, 0.908, 0.878),
        ( 0.260, 0.158, 0.560, 0.900, 0.860, 0.908, 0.878),
        ( 1.273, 0.170, 0.575, 0.922, 0.865, 0.910, 0.880),
        ( 2.153, 0.205, 0.525, 0.925, 0.840, 0.885, 0.855),
    ],
    "roof_pts": [
        (-0.140, 1.365, 0.640, -0.165, 1.392),
        ( 0.440, 1.390, 0.650,  0.440, 1.415),
        ( 1.240, 1.384, 0.645,  1.240, 1.408),
        ( 1.940, 1.360, 0.620,  1.960, 1.384),
    ],
    # Large single-frame honeycomb grille (NO four-rings logo!)
    "grille": {"u_max": 0.46, "z_bot": 0.255, "z_top": 0.645, "mat": "Grille_Dark"},
    "headlights": {"kind": "twin_round", "u0": 0.50, "u1": 0.92, "z_bot": 0.540, "z_top": 0.655},
    "taillights": {"kind": "stacked_bars", "u0": 0.54, "u1": 0.94, "z_bot": 0.655, "z_top": 0.855},
    "cam_loc": (-4.05, -4.35, 1.26), "cam_tgt": (0.0, -0.05, 0.64), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("41", "Lawine", "Tier_B", SPEC, __file__)
