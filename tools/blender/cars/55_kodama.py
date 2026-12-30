"""55 Kodama — Lexus LFA, white long-hood GT coupe, black wheels, large side intakes, lip spoiler."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Twin triangular dark lower front intakes flanking wide mouth
    mb.add_box((0.56, -2.08, 0.275), (0.34, 0.06, 0.175), "Grille_Dark", rot_euler=(0.0, 0.0, 0.28))
    # Twin dark hood vents
    mb.add_box((0.28, -1.04, 0.790), (0.14, 0.24, 0.016), "Grille_Dark", rot_euler=(0.12, 0.0, -0.05))
    # Signature large side intakes behind doors + upper shoulder duct
    mb.add_box((0.946, 0.84, 0.440), (0.022, 0.28, 0.260), "Grille_Dark", rot_euler=(-0.16, 0.0, 0.0))
    mb.add_box((0.890, 0.98, 0.840), (0.055, 0.28, 0.085), "Grille_Dark", rot_euler=(0.0, 0.12, -0.06))
    # Small subtle rear lip spoiler + rear lower carbon diffuser
    mb.add_box((0.0, 2.16, 0.895), (1.38, 0.10, 0.028), paint, rot_euler=(0.20, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, 2.19, 0.230), (1.38, 0.10, 0.130), "Carbon", mirror_x=False)
    # LFA signature center triangle triple exhaust
    mb.add_disc((0.0, 2.24, 0.255), 1.0, 0.030, 8, "Rim", thickness=0.04, mirror_x=False)
    mb.add_disc((0.055, 2.24, 0.215), 1.0, 0.028, 8, "Rim", thickness=0.04)


SPEC = {
    "length": 4.505, "width": 1.895, "height": 1.220, "wheelbase": 2.605, "front_overhang": 0.960,
    "wheel_r": 0.335, "rim_r": 0.244, "tire_w": 0.260, "track_f": 1.62, "track_r": 1.64,
    "arch_r": 0.372, "arch_z": 0.344, "sill_z": 0.146,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "E2E6EA", "paint_metallic": 0.18, "paint_roughness": 0.24,
    "use_carbon": True, "roof_mat": "Carbon",
    "rim_hex": "26292E", "rim_metallic": 0.62, "rim_roughness": 0.28,  # dark/black wheels
    "fb_hw": 0.885, "fb_sweep": 0.28, "fb_pow": 1.60, "fb_belly": 0.024,
    "fb_z_bot": 0.155, "fb_z_mid": 0.390, "fb_z_top": 0.560, "fb_upper_cut": 0.45, "fb_upper_pull": 0.10,
    "rb_hw": 0.885, "rb_sweep": 0.20, "rb_pow": 1.76, "rb_belly": 0.022,
    "rb_z_bot": 0.195, "rb_z_mid": 0.510, "rb_z_top": 0.880, "rb_upper_cut": 0.72, "rb_upper_pull": 0.07,
    "a_foot_y": -0.440, "c_foot_y": 1.480, "no_b_pillar": True, "c_pillar_w": 0.220, "c_win_end_y": 1.040,
    "a_pillar_w": 0.064, "rail_drop": 0.038,
    "hood_crown": 0.022, "deck_crown": 0.016, "side_strip": False,
    "door_handle_ys": [0.460], "shut_line_ys": [-0.540, 0.600],
    "side_profile": [
        (-1.972, 0.155, 0.390, 0.560, 0.870, 0.918, 0.886),
        (-1.292, 0.148, 0.465, 0.720, 0.906, 0.948, 0.918),
        (-0.440, 0.146, 0.505, 0.825, 0.896, 0.940, 0.910),
        ( 0.520, 0.148, 0.530, 0.855, 0.900, 0.944, 0.915),
        ( 1.312, 0.165, 0.560, 0.895, 0.922, 0.962, 0.932),
        ( 2.052, 0.195, 0.510, 0.880, 0.878, 0.920, 0.890),
    ],
    "roof_pts": [
        (0.140, 1.180, 0.630, 0.115, 1.206),
        (0.560, 1.196, 0.636, 0.560, 1.220),
        (1.060, 1.150, 0.612, 1.078, 1.178),
    ],
    "lower_intake": {"u_max": 0.44, "z_bot": 0.180, "z_top": 0.335},
    "headlights": {"kind": "twin_round", "u0": 0.52, "u1": 0.92, "z_bot": 0.455, "z_top": 0.545},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.720, "z_top": 0.815},
    "cam_loc": (4.20, -4.35, 1.08), "cam_tgt": (0.0, -0.05, 0.52), "cam_lens": 45.0,
    "diffuser_fins": 5, "coat_weight": 0.92, "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("55", "Kodama", "Tier_S", SPEC, __file__)
