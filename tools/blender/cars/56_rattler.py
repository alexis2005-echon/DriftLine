"""56 Rattler — Dodge Viper ACR, yellow-orange, black twin stripes (Accent), huge rear wing, big splitter."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Twin racing stripes nose-to-tail across hood, roof, and rear deck (flush!)
    mb.add_box((0.145, -1.24, 0.742), (0.15, 1.48, 0.014), accent, rot_euler=(0.150, 0.0, 0.0))
    mb.add_box((0.145,  0.56, 1.236), (0.15, 0.78, 0.014), accent)
    mb.add_box((0.145,  1.66, 0.916), (0.15, 0.68, 0.014), accent, rot_euler=(-0.03, 0.0, 0.0))
    # Huge ACR carbon front splitter + twin side dive-plane canards
    mb.add_box((0.0, -2.10, 0.148), (1.68, 0.20, 0.028), "Carbon", mirror_x=False)
    mb.add_box((0.915, -1.92, 0.340), (0.058, 0.28, 0.020), "Carbon", rot_euler=(0.14, 0.0, -0.18))
    # Long-hood dark cooling vents
    mb.add_box((0.40, -1.32, 0.785), (0.20, 0.32, 0.018), "Grille_Dark", rot_euler=(0.135, 0.0, -0.05))
    # HUGE ACR carbon rear wing on tall twin uprights + endplates
    mb.add_box((0.0, 2.20, 1.265), (1.80, 0.32, 0.044), "Carbon", rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.90, 2.20, 1.265), (0.028, 0.36, 0.165), "Carbon")
    mb.add_box((0.54, 2.12, 1.078), (0.048, 0.20, 0.365), "Carbon", rot_euler=(0.14, 0.0, 0.0))
    # Side-exit exhaust sill vents
    mb.add_box((0.955, 0.76, 0.220), (0.036, 0.34, 0.068), "Trim")
    # Rear lower diffuser
    mb.add_box((0.0, 2.18, 0.235), (1.48, 0.10, 0.140), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.463, "width": 1.941, "height": 1.246, "wheelbase": 2.510, "front_overhang": 0.985,
    "wheel_r": 0.340, "rim_r": 0.244, "tire_w": 0.285, "track_f": 1.66, "track_r": 1.69,
    "arch_r": 0.378, "arch_z": 0.348, "sill_z": 0.146,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "F08C0C", "paint_metallic": 0.26, "paint_roughness": 0.24,  # Header Orange / yellow-orange
    "accent_hex": "1A1C20", "accent_metallic": 0.18, "accent_roughness": 0.32,  # Black twin stripes
    "use_carbon": True,
    "rim_hex": "1B1D21", "rim_metallic": 0.56, "rim_roughness": 0.32,
    "fb_hw": 0.900, "fb_sweep": 0.30, "fb_pow": 1.54, "fb_belly": 0.028,
    "fb_z_bot": 0.155, "fb_z_mid": 0.390, "fb_z_top": 0.560, "fb_upper_cut": 0.44, "fb_upper_pull": 0.11,
    "rb_hw": 0.905, "rb_sweep": 0.24, "rb_pow": 1.68, "rb_belly": 0.028,
    "rb_z_bot": 0.200, "rb_z_mid": 0.515, "rb_z_top": 0.900, "rb_upper_cut": 0.72, "rb_upper_pull": 0.09,
    "a_foot_y": -0.240, "c_foot_y": 1.480, "no_b_pillar": True, "c_pillar_w": 0.220, "c_win_end_y": 1.060,
    "a_pillar_w": 0.064, "rail_drop": 0.038,
    "hood_crown": 0.032, "deck_crown": 0.020, "side_strip": False,
    "door_handle_ys": [0.560], "shut_line_ys": [-0.360, 0.720],
    "side_profile": [
        (-1.932, 0.155, 0.390, 0.560, 0.885, 0.938, 0.905),
        (-1.246, 0.148, 0.475, 0.740, 0.928, 0.972, 0.942),
        (-0.240, 0.146, 0.515, 0.835, 0.916, 0.962, 0.932),
        ( 0.620, 0.148, 0.545, 0.875, 0.922, 0.968, 0.938),
        ( 1.264, 0.168, 0.585, 0.918, 0.946, 0.985, 0.955),
        ( 1.992, 0.200, 0.515, 0.900, 0.892, 0.938, 0.908),
    ],
    "roof_pts": [
        (0.240, 1.202, 0.618, 0.215, 1.230),
        (0.620, 1.222, 0.624, 0.620, 1.246),
        (1.060, 1.168, 0.600, 1.078, 1.196),
    ],
    "lower_intake": {"u_max": 0.58, "z_bot": 0.180, "z_top": 0.345},
    "headlights": {"kind": "twin_round", "u0": 0.52, "u1": 0.92, "z_bot": 0.435, "z_top": 0.535},
    "taillights": {"kind": "stacked_bars", "u0": 0.48, "u1": 0.92, "z_bot": 0.690, "z_top": 0.815},
    "cam_loc": (-4.35, -4.45, 1.80), "cam_tgt": (0.0, 0.05, 0.56), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("56", "Rattler", "Tier_S", SPEC, __file__)
