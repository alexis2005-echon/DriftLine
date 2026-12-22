"""20 Cuneo — Lancia Stratos (1974) red short wedge, wraparound windshield, rear louvres, gold wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature Stratos black rear deck louvres & roof-top black aero spoiler!
    mb.add_box((0.0, 0.68, 1.118), (1.06, 0.14, 0.036), "Trim", mirror_x=False)
    for k in range(4):
        ly = 0.92 + k * 0.14
        lz = 0.945 - k * 0.025
        mb.add_box((0.0, ly, lz), (0.98, 0.075, 0.022), "Grille_Dark", rot_euler=(-0.18, 0.0, 0.0), mirror_x=False)
    # Sharp aggressive rear ducktail edge
    mb.add_box((0.0, 1.80, 0.768), (1.42, 0.16, 0.048), "Trim", rot_euler=(-0.38, 0.0, 0.0), mirror_x=False)
    # Iconic front hood mesh vents + subtle black front chin lip & side ducts
    mb.add_box((0.0, -1.16, 0.548), (0.64, 0.42, 0.018), "Grille_Dark", rot_euler=(0.24, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, -1.72, 0.168), (1.42, 0.14, 0.028), "Trim", mirror_x=False)
    mb.add_box((0.835, 0.52, 0.520), (0.032, 0.22, 0.160), "Grille_Dark")
    mb.add_box((0.835, -0.05, 0.160), (0.036, 1.42, 0.038), "Trim")
    mb.add_box((0.0, 1.80, 0.215), (1.42, 0.08, 0.052), "Trim", mirror_x=False)


SPEC = {
    "length": 3.710, "width": 1.750, "height": 1.110, "wheelbase": 2.180, "front_overhang": 0.850,
    "wheel_r": 0.298, "rim_r": 0.185, "tire_w": 0.235, "track_f": 1.49, "track_r": 1.52,
    "arch_r": 0.336, "arch_z": 0.304, "sill_z": 0.135,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "D42818", "paint_metallic": 0.18, "paint_roughness": 0.30,
    "rim_hex": "B69044", "rim_metallic": 0.68, "rim_roughness": 0.32,  # iconic gold Stratos wheels!
    # Extreme ultra-low sharp wedge nose!
    "fb_hw": 0.800, "fb_sweep": 0.26, "fb_pow": 1.55, "fb_belly": 0.042,
    "fb_z_bot": 0.165, "fb_z_mid": 0.295, "fb_z_top": 0.395, "fb_upper_cut": 0.30, "fb_upper_pull": 0.16,
    "rb_hw": 0.835, "rb_sweep": 0.12, "rb_pow": 1.90, "rb_belly": 0.020,
    "rb_z_bot": 0.200, "rb_z_mid": 0.495, "rb_z_top": 0.725, "rb_upper_cut": 0.60, "rb_upper_pull": 0.04,
    "a_foot_y": -0.680, "c_foot_y": 0.900, "no_b_pillar": True,
    "a_pillar_w": 0.038,      # thin wraparound-look A-pillars!
    "c_pillar_w": 0.260,
    "hood_crown": 0.018, "deck_crown": 0.012, "side_strip": False,
    "door_handle_ys": [0.220], "shut_line_ys": [-0.520, 0.340],
    "side_profile": [
        (-1.620, 0.165, 0.295, 0.395, 0.790, 0.840, 0.815),
        (-1.005, 0.140, 0.420, 0.590, 0.830, 0.875, 0.845),
        (-0.680, 0.135, 0.460, 0.675, 0.820, 0.870, 0.840),
        ( 0.340, 0.138, 0.490, 0.740, 0.825, 0.875, 0.845),
        ( 1.175, 0.150, 0.515, 0.765, 0.840, 0.885, 0.855),
        ( 1.735, 0.200, 0.495, 0.725, 0.820, 0.860, 0.835),
    ],
    "roof_pts": [
        (-0.080, 1.072, 0.530, -0.145, 1.094),
        ( 0.260, 1.088, 0.540,  0.260, 1.110),
        ( 0.580, 1.068, 0.525,  0.590, 1.090),
    ],
    "lower_intake": {"u_max": 0.44, "z_bot": 0.190, "z_top": 0.290},
    "headlights": {"kind": "thin_slit", "u0": 0.48, "u1": 0.90, "z_bot": 0.295, "z_top": 0.365},
    "taillights": {"kind": "one_rect", "u0": 0.48, "u1": 0.92, "z_bot": 0.520, "z_top": 0.670},
    "cam_loc": (-3.65, -3.95, 1.08), "cam_tgt": (0.0, -0.05, 0.50), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("20", "Cuneo", "Tier_C", SPEC, __file__)
