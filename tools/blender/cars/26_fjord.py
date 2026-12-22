"""26 Fjord — Volvo V70 (1998) silver boxy estate wagon, roof rails."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature Volvo V70 longitudinal ROOF RAILS (both sides!)
    mb.add_box((0.555, 0.92, 1.482), (0.036, 1.88, 0.030), "Trim")
    for sy_ft in (0.06, 0.92, 1.78):
        mb.add_box((0.555, sy_ft, 1.448), (0.034, 0.065, 0.056), "Trim")
    # Classic rectangular Volvo bumper trim bar & chrome grille surround
    mb.add_box((0.0, -2.358, 0.728), (0.64, 0.03, 0.022), "Rim", mirror_x=False)
    mb.add_box((0.0, -2.362, 0.568), (0.64, 0.03, 0.022), "Rim", mirror_x=False)
    mb.add_box((0.315, -2.354, 0.648), (0.022, 0.03, 0.180), "Rim")


SPEC = {
    "length": 4.722, "width": 1.761, "height": 1.440, "wheelbase": 2.664, "front_overhang": 0.935,
    "wheel_r": 0.316, "rim_r": 0.204, "tire_w": 0.205, "track_f": 1.52, "track_r": 1.52,
    "arch_r": 0.354, "arch_z": 0.322, "sill_z": 0.165,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "BCC2C6", "paint_metallic": 0.42, "paint_roughness": 0.34,
    "rim_hex": "D6D9DC",
    # Crisp boxy full-length estate wagon!
    "fb_hw": 0.840, "fb_sweep": 0.12, "fb_pow": 1.95, "fb_belly": 0.020,
    "fb_z_bot": 0.185, "fb_z_mid": 0.460, "fb_z_top": 0.735, "fb_upper_cut": 0.65, "fb_upper_pull": 0.04,
    "rb_hw": 0.845, "rb_sweep": 0.08, "rb_pow": 2.05, "rb_belly": 0.016,
    "rb_z_bot": 0.210, "rb_z_mid": 0.515, "rb_z_top": 0.920, "rb_upper_cut": 0.82, "rb_upper_pull": 0.02,
    "a_foot_y": -0.780, "b_pillar_y": 0.260, "c_foot_y": 2.180, "c_pillar_w": 0.180, "c_win_end_y": 1.880,
    "hood_crown": 0.016, "deck_crown": 0.010,
    "door_handle_ys": [0.140, 1.060], "shut_line_ys": [-0.720, 0.260, 1.180],
    "side_profile": [
        (-2.240, 0.185, 0.460, 0.735, 0.830, 0.870, 0.845),
        (-1.426, 0.168, 0.530, 0.835, 0.845, 0.880, 0.858),
        (-0.780, 0.165, 0.545, 0.885, 0.840, 0.880, 0.858),
        ( 0.260, 0.166, 0.558, 0.902, 0.840, 0.880, 0.858),
        ( 1.238, 0.175, 0.570, 0.918, 0.845, 0.880, 0.855),
        ( 2.280, 0.210, 0.515, 0.920, 0.835, 0.870, 0.845),
    ],
    "roof_pts": [
        (-0.180, 1.392, 0.635, -0.205, 1.420),
        ( 0.420, 1.416, 0.642,  0.420, 1.440),
        ( 1.280, 1.410, 0.638,  1.280, 1.434),
        ( 2.020, 1.388, 0.620,  2.040, 1.412),
    ],
    "grille": {"u_max": 0.36, "z_bot": 0.570, "z_top": 0.725, "mat": "Grille_Dark", "slat_mat": "Rim", "bars_vert": 7},
    "lower_intake": {"u_max": 0.52, "z_bot": 0.235, "z_top": 0.345},
    "headlights": {"kind": "twin_round", "u0": 0.44, "u1": 0.92, "z_bot": 0.575, "z_top": 0.715},
    "taillights": {"kind": "stacked_bars", "u0": 0.62, "u1": 0.96, "z_bot": 0.640, "z_top": 0.910},
    "cam_loc": (-4.15, -4.45, 1.24), "cam_tgt": (0.0, -0.05, 0.66), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("26", "Fjord", "Tier_C", SPEC, __file__)
