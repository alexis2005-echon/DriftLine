"""61 Carbonio — Lamborghini Sesto Elemento, dark carbon grey wedge, red hood vents (Accent), black wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature red twin triangular hood vents flanking windshield cowl!
    mb.add_box((0.36, -1.06, 0.706), (0.34, 0.34, 0.022), accent, rot_euler=(0.24, 0.0, -0.18))
    # Huge sharp hexagonal-feel front corner intakes
    mb.add_box((0.46, -2.02, 0.255), (0.46, 0.07, 0.165), "Grille_Dark", rot_euler=(0.0, 0.0, 0.22))
    # Sharp dark side intake scoops
    mb.add_box((0.960, 0.74, 0.500), (0.028, 0.32, 0.320), "Grille_Dark", rot_euler=(-0.18, 0.0, 0.0))
    # Carbon rear GT wing with red endplate accent trim
    mb.add_box((0.0, 2.04, 1.075), (1.58, 0.24, 0.038), "Carbon", rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.79, 2.04, 1.080), (0.026, 0.28, 0.092), accent)
    mb.add_box((0.52, 1.98, 0.960), (0.044, 0.18, 0.220), "Carbon", rot_euler=(0.18, 0.0, 0.0))
    # Lower rear carbon diffuser
    mb.add_box((0.0, 2.08, 0.240), (1.48, 0.10, 0.145), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.260, "width": 1.940, "height": 1.135, "wheelbase": 2.560, "front_overhang": 0.860,
    "wheel_r": 0.332, "rim_r": 0.240, "tire_w": 0.255, "track_f": 1.66, "track_r": 1.68,
    "arch_r": 0.368, "arch_z": 0.340, "sill_z": 0.142,
    "wheel_sides": 16, "wheel_style": "5_spoke",
    "paint_hex": "2E3136", "paint_metallic": 0.24, "paint_roughness": 0.42,  # Matte forged carbon
    "accent_hex": "D6201A", "accent_metallic": 0.20, "accent_roughness": 0.28,  # Red hood vents
    "use_carbon": True,
    "rim_hex": "16181C", "rim_metallic": 0.56, "rim_roughness": 0.32,
    "fb_hw": 0.905, "fb_sweep": 0.24, "fb_pow": 1.72, "fb_belly": 0.016,
    "fb_z_bot": 0.150, "fb_z_mid": 0.350, "fb_z_top": 0.495, "fb_upper_cut": 0.40, "fb_upper_pull": 0.08,
    "rb_hw": 0.920, "rb_sweep": 0.12, "rb_pow": 2.00, "rb_belly": 0.014,
    "rb_z_bot": 0.210, "rb_z_mid": 0.535, "rb_z_top": 0.885, "rb_upper_cut": 0.75, "rb_upper_pull": 0.03,
    "a_foot_y": -1.040, "c_foot_y": 0.860, "no_b_pillar": True, "c_pillar_w": 0.255, "c_win_end_y": 0.580,
    "a_pillar_w": 0.060, "rail_drop": 0.034,
    "hood_crown": 0.008, "deck_crown": 0.010, "side_strip": False,
    "door_handle_ys": [0.340], "shut_line_ys": [-0.880, 0.500],
    "side_profile": [
        (-1.890, 0.150, 0.350, 0.495, 0.895, 0.938, 0.908),
        (-1.270, 0.144, 0.425, 0.655, 0.925, 0.962, 0.932),
        (-0.560, 0.142, 0.460, 0.730, 0.918, 0.958, 0.928),
        ( 0.420, 0.145, 0.495, 0.790, 0.922, 0.962, 0.932),
        ( 1.290, 0.165, 0.540, 0.868, 0.942, 0.976, 0.948),
        ( 2.010, 0.210, 0.535, 0.885, 0.912, 0.952, 0.922),
    ],
    "roof_pts": [
        (-0.220, 1.104, 0.625, -0.240, 1.128),
        ( 0.240, 1.112, 0.632,  0.240, 1.135),
        ( 0.680, 1.070, 0.618,  0.695, 1.095),
    ],
    "headlights": {"kind": "twin_round", "u0": 0.54, "u1": 0.92, "z_bot": 0.400, "z_top": 0.488},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.94, "z_bot": 0.710, "z_top": 0.815},
    "cam_loc": (-4.05, -4.15, 1.48), "cam_tgt": (0.0, -0.05, 0.48), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("61", "Carbonio", "Tier_S", SPEC, __file__)
