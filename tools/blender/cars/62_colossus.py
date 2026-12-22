"""62 Colossus — Bugatti Veyron, black rounded wide hypercar, silver wheels, horseshoe grille, twin roof scoops."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Iconic silver horseshoe front grille surround (no logo!)
    mb.add_box((0.0, -2.23, 0.365), (0.40, 0.048, 0.355), "Rim", mirror_x=False)
    mb.add_box((0.0, -2.245, 0.365), (0.31, 0.042, 0.295), "Grille_Dark", mirror_x=False)
    # Wide twin lower front bumper intakes flanking the horseshoe
    mb.add_box((0.50, -2.07, 0.268), (0.44, 0.050, 0.140), "Grille_Dark", rot_euler=(0.0, 0.0, 0.22))
    # Signature twin silver roof air scoops behind bubble cabin!
    mb.add_box((0.26, 0.92, 1.185), (0.19, 0.56, 0.095), "Rim", rot_euler=(-0.10, 0.0, 0.0))
    mb.add_box((0.26, 0.64, 1.198), (0.14, 0.05, 0.068), "Grille_Dark")
    # Sweeping dark C-shape side intake behind doors
    mb.add_box((0.990, 0.68, 0.515), (0.032, 0.28, 0.380), "Grille_Dark", rot_euler=(-0.16, 0.0, 0.0))
    mb.add_box((0.998, 0.62, 0.515), (0.020, 0.04, 0.380), "Rim", rot_euler=(-0.16, 0.0, 0.0))
    # Rear lower carbon diffuser + big center exhaust
    mb.add_box((0.0, 2.20, 0.240), (1.58, 0.10, 0.140), "Carbon", mirror_x=False)
    mb.add_box((0.0, 2.25, 0.255), (0.32, 0.04, 0.095), "Rim", mirror_x=False)


SPEC = {
    "length": 4.462, "width": 1.998, "height": 1.204, "wheelbase": 2.710, "front_overhang": 0.895,
    "wheel_r": 0.350, "rim_r": 0.250, "tire_w": 0.295, "track_f": 1.72, "track_r": 1.74,
    "arch_r": 0.386, "arch_z": 0.358, "sill_z": 0.145,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "14161A", "paint_metallic": 0.42, "paint_roughness": 0.20,  # Deep glossy black
    "use_carbon": True,
    "rim_hex": "D6DADF", "rim_metallic": 0.80, "rim_roughness": 0.18,
    "fb_hw": 0.925, "fb_sweep": 0.30, "fb_pow": 1.48, "fb_belly": 0.036,
    "fb_z_bot": 0.158, "fb_z_mid": 0.395, "fb_z_top": 0.580, "fb_upper_cut": 0.45, "fb_upper_pull": 0.11,
    "rb_hw": 0.935, "rb_sweep": 0.28, "rb_pow": 1.54, "rb_belly": 0.036,
    "rb_z_bot": 0.200, "rb_z_mid": 0.525, "rb_z_top": 0.885, "rb_upper_cut": 0.72, "rb_upper_pull": 0.10,
    "a_foot_y": -0.680, "c_foot_y": 1.380, "no_b_pillar": True, "c_pillar_w": 0.240, "c_win_end_y": 0.880,
    "a_pillar_w": 0.068, "rail_drop": 0.042,
    "hood_crown": 0.028, "deck_crown": 0.022, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.560, 0.520],
    "side_profile": [
        (-1.931, 0.158, 0.395, 0.580, 0.915, 0.972, 0.935),
        (-1.336, 0.148, 0.470, 0.735, 0.955, 1.005, 0.968),
        (-0.560, 0.145, 0.510, 0.825, 0.945, 0.996, 0.960),
        ( 0.520, 0.148, 0.535, 0.855, 0.948, 1.000, 0.965),
        ( 1.374, 0.168, 0.575, 0.900, 0.968, 1.016, 0.980),
        ( 1.951, 0.200, 0.525, 0.885, 0.922, 0.975, 0.940),
    ],
    "roof_pts": [
        (-0.100, 1.158, 0.655, -0.130, 1.188),
        ( 0.360, 1.178, 0.665,  0.360, 1.204),
        ( 0.880, 1.132, 0.635,  0.900, 1.162),
    ],
    "headlights": {"kind": "thin_slit", "u0": 0.50, "u1": 0.90, "z_bot": 0.465, "z_top": 0.560},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.700, "z_top": 0.805},
    "cam_loc": (-4.15, -4.25, 1.08), "cam_tgt": (0.0, -0.05, 0.52), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("62", "Colossus", "Tier_S", SPEC, __file__)
