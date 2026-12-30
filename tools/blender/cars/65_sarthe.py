"""65 Sarthe — Audi R8 Le Mans quattro (1st gen), white, black side blade (Accent), single-frame grille."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature Audi R8 dark vertical side blade behind the doors!
    mb.add_box((0.946, 0.62, 0.620), (0.036, 0.32, 0.560), accent, rot_euler=(-0.10, 0.0, 0.0))
    # Prominent twin corner front bumper intakes flanking single-frame grille
    mb.add_box((0.56, -2.06, 0.295), (0.34, 0.058, 0.175), "Grille_Dark", rot_euler=(0.0, 0.0, 0.24))
    # Small carbon lower front lip & rear diffuser
    mb.add_box((0.0, -2.02, 0.158), (1.36, 0.12, 0.024), "Carbon", mirror_x=False)
    mb.add_box((0.0, 2.16, 0.230), (1.44, 0.10, 0.140), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.431, "width": 1.904, "height": 1.249, "wheelbase": 2.650, "front_overhang": 0.905,
    "wheel_r": 0.338, "rim_r": 0.244, "tire_w": 0.255, "track_f": 1.62, "track_r": 1.65,
    "arch_r": 0.374, "arch_z": 0.346, "sill_z": 0.148,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "ECEFF2", "paint_metallic": 0.18, "paint_roughness": 0.24,  # Ibis White
    "accent_hex": "1B1D21", "accent_metallic": 0.18, "accent_roughness": 0.34,  # Black side blade
    "use_carbon": True,
    "rim_hex": "1C1E22", "rim_metallic": 0.56, "rim_roughness": 0.30,
    "fb_hw": 0.885, "fb_sweep": 0.28, "fb_pow": 1.56, "fb_belly": 0.028,
    "fb_z_bot": 0.160, "fb_z_mid": 0.415, "fb_z_top": 0.595, "fb_upper_cut": 0.47, "fb_upper_pull": 0.10,
    "rb_hw": 0.895, "rb_sweep": 0.20, "rb_pow": 1.72, "rb_belly": 0.026,
    "rb_z_bot": 0.205, "rb_z_mid": 0.535, "rb_z_top": 0.905, "rb_upper_cut": 0.74, "rb_upper_pull": 0.08,
    "a_foot_y": -0.780, "c_foot_y": 1.320, "no_b_pillar": True, "c_pillar_w": 0.215, "c_win_end_y": 0.820,
    "a_pillar_w": 0.066, "rail_drop": 0.042,
    "hood_crown": 0.022, "deck_crown": 0.016, "side_strip": False,
    "door_handle_ys": [0.280], "shut_line_ys": [-0.660, 0.440],
    "side_profile": [
        (-1.935, 0.160, 0.415, 0.595, 0.875, 0.922, 0.890),
        (-1.310, 0.152, 0.490, 0.745, 0.910, 0.952, 0.922),
        (-0.560, 0.148, 0.520, 0.815, 0.905, 0.948, 0.918),
        ( 0.440, 0.150, 0.545, 0.855, 0.910, 0.954, 0.922),
        ( 1.340, 0.168, 0.580, 0.905, 0.930, 0.970, 0.940),
        ( 2.015, 0.205, 0.535, 0.905, 0.885, 0.930, 0.900),
    ],
    "roof_pts": [
        (-0.120, 1.202, 0.640, -0.145, 1.228),
        ( 0.340, 1.222, 0.648,  0.340, 1.249),
        ( 0.860, 1.168, 0.620,  0.878, 1.196),
    ],
    # Large iconic Audi single-frame grille
    "grille": {"u_max": 0.44, "z_bot": 0.205, "z_top": 0.495, "mat": "Grille_Dark"},
    "headlights": {"kind": "twin_round", "u0": 0.50, "u1": 0.92, "z_bot": 0.460, "z_top": 0.565},
    "taillights": {"kind": "three_square_dots", "u0": 0.48, "u1": 0.92, "z_bot": 0.700, "z_top": 0.820},
    "cam_loc": (-4.05, -4.15, 1.04), "cam_tgt": (0.0, -0.05, 0.52), "cam_lens": 45.0,
    "diffuser_fins": 5, "coat_weight": 0.92, "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("65", "Sarthe", "Tier_S", SPEC, __file__)
