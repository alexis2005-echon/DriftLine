"""04 Precinct — Ford Crown Victoria (2005) Police Interceptor."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Heavy-duty police PUSH BAR mounted on front bumper!
    bar_y = -spec["length"] * 0.5 - 0.105
    # Two vertical steel uprights
    mb.add_box((0.365, bar_y, 0.440), (0.068, 0.125, 0.490), "Trim", rot_euler=(-0.10, 0.0, 0.0))
    # Two horizontal crossbars connecting uprights (mirror_x=False spans across X=0)
    mb.add_box((0.0, bar_y - 0.025, 0.615), (0.760, 0.052, 0.048), "Trim", mirror_x=False)
    mb.add_box((0.0, bar_y - 0.015, 0.425), (0.760, 0.052, 0.048), "Trim", mirror_x=False)
    # Mounting braces back to bumper
    mb.add_box((0.365, bar_y + 0.10, 0.540), (0.048, 0.160, 0.042), "Trim")
    mb.add_box((0.365, bar_y + 0.10, 0.340), (0.048, 0.160, 0.042), "Trim")

    # Twin A-pillar police SPOTLIGHTS (both sides, matching photo!)
    mb.add_box((0.835, -0.785, 0.995), (0.032, 0.140, 0.032), "Trim", rot_euler=(0.42, 0.0, 0.0))
    mb.add_box((0.895, -0.855, 1.075), (0.125, 0.115, 0.125), "Trim", rot_euler=(0.0, 0.0, -0.10))
    mb.add_disc((0.895, -0.916, 1.075), -1.0, 0.054, 8, "Head_Lamp", thickness=0.014)


SPEC = {
    "length": 5.385,
    "width": 1.960,
    "height": 1.443,
    "wheelbase": 2.913,
    "front_overhang": 1.050,
    "wheel_r": 0.338,       # 225/60 R16 -> 676 mm OD
    "rim_r": 0.206,
    "tire_w": 0.225,
    "track_f": 1.630,
    "track_r": 1.655,
    "arch_r": 0.376,
    "arch_z": 0.346,
    "sill_z": 0.175,
    "wheel_sides": 12,
    "wheel_style": "steel_hubcap",
    "paint_hex": "14171D",
    "paint_metallic": 0.32,
    "paint_roughness": 0.30,
    "rim_hex": "C6CACD",      # bright silver dog-dish center cap
    "rim_metallic": 0.78,
    "rim_roughness": 0.26,
    "fb_hw": 0.915, "fb_sweep": 0.20, "fb_pow": 1.75, "fb_belly": 0.030,
    "fb_z_bot": 0.205, "fb_z_mid": 0.455, "fb_z_top": 0.700, "fb_upper_cut": 0.56, "fb_upper_pull": 0.09,
    "rb_hw": 0.905, "rb_sweep": 0.18, "rb_pow": 1.80, "rb_belly": 0.030,
    "rb_z_bot": 0.245, "rb_z_mid": 0.525, "rb_z_top": 0.875, "rb_upper_cut": 0.72, "rb_upper_pull": 0.07,
    "a_foot_y": -0.840,
    "b_pillar_y": 0.260,
    "c_foot_y": 1.560,
    "c_pillar_w": 0.190,
    "hood_crown": 0.022,
    "deck_crown": 0.016,
    "door_handle_ys": [0.100, 1.060],
    "shut_line_ys": [-0.760, 0.250, 1.180],
    "side_profile": [
        (-2.480, 0.205, 0.455, 0.700, 0.905, 0.955, 0.925),
        (-1.640, 0.175, 0.530, 0.830, 0.920, 0.980, 0.945),
        (-0.840, 0.175, 0.545, 0.890, 0.915, 0.980, 0.945),
        ( 0.260, 0.178, 0.558, 0.912, 0.915, 0.980, 0.945),
        ( 1.480, 0.190, 0.568, 0.935, 0.915, 0.975, 0.935),
        ( 2.495, 0.245, 0.525, 0.875, 0.880, 0.935, 0.895),
    ],
    "roof_pts": [
        (-0.080, 1.388, 0.705, -0.105, 1.418),
        ( 0.360, 1.418, 0.715,  0.360, 1.443),
        ( 0.820, 1.404, 0.705,  0.820, 1.430),
        ( 1.140, 1.368, 0.680,  1.165, 1.396),
    ],
    "grille": {"u_max": 0.42, "z_bot": 0.500, "z_top": 0.665, "mat": "Grille_Dark", "slat_mat": "Trim", "slats": [0.33, 0.67]},
    "lower_intake": {"u_max": 0.46, "z_bot": 0.255, "z_top": 0.375},
    "headlights": {"kind": "twin_round", "u0": 0.48, "u1": 0.89, "z_bot": 0.525, "z_top": 0.685},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.625, "z_top": 0.785},
    "diffuser_fins": 4,
    "exhaust_tips": [0.46],
    "coat_weight": 0.88,
    "coat_roughness": 0.07,
    "cam_loc": (-4.85, -5.25, 1.38),
    "cam_tgt": (0.0, -0.10, 0.66),
    "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("04", "Precinct", "Tier_F", SPEC, __file__)
