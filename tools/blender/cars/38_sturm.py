"""38 Sturm — BMW M3 E92 GTS, orange coupe, power-dome hood, carbon rear wing, kidney grille, black wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Power-dome hood bulge + twin dark hood vents
    mb.add_box((0.0, -1.28, 0.818), (0.62, 0.92, 0.036), paint, rot_euler=(0.14, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.28, -1.28, 0.832), (0.14, 0.22, 0.016), "Grille_Dark", rot_euler=(0.14, 0.0, 0.0))
    # Signature black carbon twin kidney grille!
    mb.add_box((0.185, -2.295, 0.565), (0.28, 0.042, 0.148), "Trim", rot_euler=(0.06, 0.0, 0.06))
    mb.add_box((0.185, -2.306, 0.565), (0.23, 0.036, 0.114), "Grille_Dark", rot_euler=(0.06, 0.0, 0.06))
    # Carbon GTS rear wing on twin black uprights!
    mb.add_box((0.0, 2.12, 1.185), (1.44, 0.22, 0.042), "Trim", rot_euler=(0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.58, 2.08, 1.050), (0.042, 0.20, 0.270), "Trim")
    # Black front chin splitter + side skirts + M3 fender gills
    mb.add_box((0.0, -2.22, 0.165), (1.54, 0.16, 0.034), "Trim", mirror_x=False)
    mb.add_box((0.880, 0.04, 0.175), (0.042, 1.78, 0.046), paint)
    mb.add_box((0.895, -0.86, 0.675), (0.022, 0.18, 0.052), "Grille_Dark")


SPEC = {
    "length": 4.615, "width": 1.804, "height": 1.418, "wheelbase": 2.761, "front_overhang": 0.855,
    "wheel_r": 0.332, "rim_r": 0.238, "tire_w": 0.245, "track_f": 1.54, "track_r": 1.55,
    "arch_r": 0.368, "arch_z": 0.338, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "EB5412", "paint_metallic": 0.28, "paint_roughness": 0.28,  # Fire Orange!
    "rim_hex": "1C1E22", "rim_metallic": 0.54, "rim_roughness": 0.32,    # black wheels!
    "roof_mat": "Trim",       # carbon roof!
    "fb_hw": 0.840, "fb_sweep": 0.24, "fb_pow": 1.66, "fb_belly": 0.028,
    "fb_z_bot": 0.175, "fb_z_mid": 0.450, "fb_z_top": 0.665, "fb_upper_cut": 0.54, "fb_upper_pull": 0.09,
    "rb_hw": 0.835, "rb_sweep": 0.18, "rb_pow": 1.78, "rb_belly": 0.026,
    "rb_z_bot": 0.210, "rb_z_mid": 0.530, "rb_z_top": 0.920, "rb_upper_cut": 0.76, "rb_upper_pull": 0.06,
    "a_foot_y": -0.680, "c_foot_y": 1.480, "no_b_pillar": True, "c_pillar_w": 0.195,
    "hood_crown": 0.026, "deck_crown": 0.016, "side_strip": False,
    "door_handle_ys": [0.260], "shut_line_ys": [-0.620, 0.360],
    "side_profile": [
        (-2.065, 0.175, 0.450, 0.665, 0.830, 0.885, 0.855),
        (-1.452, 0.158, 0.525, 0.810, 0.860, 0.905, 0.875),
        (-0.680, 0.155, 0.545, 0.868, 0.848, 0.898, 0.868),
        ( 0.360, 0.156, 0.565, 0.905, 0.848, 0.898, 0.868),
        ( 1.309, 0.170, 0.585, 0.935, 0.865, 0.908, 0.875),
        ( 2.125, 0.210, 0.530, 0.920, 0.825, 0.870, 0.838),
    ],
    "roof_pts": [
        (-0.040, 1.365, 0.630, -0.065, 1.394),
        ( 0.440, 1.394, 0.642,  0.440, 1.418),
        ( 0.960, 1.368, 0.622,  0.975, 1.392),
    ],
    "lower_intake": {"u_max": 0.48, "z_bot": 0.215, "z_top": 0.375},
    "headlights": {"kind": "thin_slit", "u0": 0.48, "u1": 0.92, "z_bot": 0.535, "z_top": 0.640},
    "taillights": {"kind": "twin_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.665, "z_top": 0.825},
    "cam_loc": (4.05, -4.25, 1.24), "cam_tgt": (0.0, -0.05, 0.62), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("38", "Sturm", "Tier_B", SPEC, __file__)
