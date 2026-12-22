"""54 Shura — Nissan GT-R R35 Nismo, white, red accent lip/skirts (Accent), carbon rear wing, black wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Big carbon front splitter + signature Nismo red accent stripe along bottom edge
    mb.add_box((0.0, -2.19, 0.165), (1.60, 0.15, 0.032), "Carbon", mirror_x=False)
    mb.add_box((0.0, -2.25, 0.158), (1.62, 0.04, 0.022), accent, mirror_x=False)
    # Dark vertical bumper mask + side red intake cheek trim
    mb.add_box((0.40, -2.26, 0.365), (0.05, 0.06, 0.260), accent)
    # Carbon side skirts with red Nismo lower stripe
    mb.add_box((0.930, 0.00, 0.175), (0.048, 1.98, 0.050), "Carbon")
    mb.add_box((0.946, 0.00, 0.160), (0.022, 1.96, 0.022), accent)
    # Twin hood vents + front fender louver vent
    mb.add_box((0.34, -1.42, 0.858), (0.16, 0.24, 0.018), "Grille_Dark", rot_euler=(0.09, 0.0, 0.0))
    mb.add_box((0.935, -1.04, 0.720), (0.026, 0.22, 0.065), "Carbon")
    # Big carbon Nismo rear GT wing on twin uprights
    mb.add_box((0.0, 2.18, 1.155), (1.52, 0.24, 0.042), "Carbon", rot_euler=(0.05, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.76, 2.18, 1.162), (0.026, 0.28, 0.092), "Carbon")
    mb.add_box((0.48, 2.12, 1.048), (0.046, 0.18, 0.210), "Carbon", rot_euler=(0.14, 0.0, 0.0))
    # Rear diffuser + red lower accent strip
    mb.add_box((0.0, 2.28, 0.235), (1.52, 0.10, 0.135), "Carbon", mirror_x=False)
    mb.add_box((0.0, 2.33, 0.185), (1.52, 0.03, 0.024), accent, mirror_x=False)


SPEC = {
    "length": 4.690, "width": 1.895, "height": 1.370, "wheelbase": 2.780, "front_overhang": 0.945,
    "wheel_r": 0.348, "rim_r": 0.252, "tire_w": 0.265, "track_f": 1.62, "track_r": 1.64,
    "arch_r": 0.386, "arch_z": 0.356, "sill_z": 0.156,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "F0F2F4", "paint_metallic": 0.14, "paint_roughness": 0.24,
    "accent_hex": "D61E1C", "accent_metallic": 0.20, "accent_roughness": 0.30,  # Nismo red stripe
    "use_carbon": True, "roof_mat": "Carbon",
    "rim_hex": "1B1D21", "rim_metallic": 0.56, "rim_roughness": 0.32,
    "fb_hw": 0.890, "fb_sweep": 0.20, "fb_pow": 1.78, "fb_belly": 0.024,
    "fb_z_bot": 0.175, "fb_z_mid": 0.455, "fb_z_top": 0.720, "fb_upper_cut": 0.58, "fb_upper_pull": 0.06,
    "rb_hw": 0.890, "rb_sweep": 0.16, "rb_pow": 1.85, "rb_belly": 0.022,
    "rb_z_bot": 0.210, "rb_z_mid": 0.560, "rb_z_top": 0.965, "rb_upper_cut": 0.80, "rb_upper_pull": 0.05,
    "a_foot_y": -0.680, "c_foot_y": 1.660, "no_b_pillar": True, "c_pillar_w": 0.215, "c_win_end_y": 1.180,
    "a_pillar_w": 0.068, "rail_drop": 0.044,
    "hood_crown": 0.016, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.620, 0.480],
    "side_profile": [
        (-2.145, 0.175, 0.455, 0.720, 0.880, 0.928, 0.898),
        (-1.400, 0.162, 0.530, 0.840, 0.905, 0.948, 0.918),
        (-0.680, 0.156, 0.560, 0.895, 0.898, 0.942, 0.912),
        ( 0.420, 0.160, 0.585, 0.925, 0.902, 0.948, 0.918),
        ( 1.380, 0.178, 0.615, 0.962, 0.918, 0.962, 0.930),
        ( 2.185, 0.210, 0.560, 0.965, 0.882, 0.928, 0.898),
    ],
    "roof_pts": [
        (-0.080, 1.326, 0.665, -0.105, 1.352),
        ( 0.440, 1.348, 0.672,  0.440, 1.370),
        ( 0.980, 1.300, 0.648,  0.995, 1.326),
    ],
    "grille": {"u_max": 0.46, "z_bot": 0.400, "z_top": 0.565, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.48, "z_bot": 0.215, "z_top": 0.375},
    "headlights": {"kind": "three_square_dots", "u0": 0.52, "u1": 0.92, "z_bot": 0.575, "z_top": 0.685},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.785, "z_top": 0.890},
    "cam_loc": (4.35, -4.55, 1.24), "cam_tgt": (0.0, -0.05, 0.62), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("54", "Shura", "Tier_S", SPEC, __file__)
