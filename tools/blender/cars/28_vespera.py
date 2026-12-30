"""28 Vespera — Alfa Romeo 4C, blue small mid-engine coupe, side intakes, shield-shaped grille."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Iconic Alfa inverted-triangle SHIELD GRILLE (no badge!)
    mb.add_tri(
        (0.0, -2.012, 0.215), (0.195, -1.978, 0.495), (-0.195, -1.978, 0.495),
        "Grille_Dark", mirror_x=False
    )
    # Outer flanking lower triangular bumper intakes
    mb.add_tri((0.26, -1.96, 0.225), (0.64, -1.84, 0.255), (0.48, -1.88, 0.365), "Grille_Dark")
    # Prominent deep mid-engine SIDE AIR INTAKES behind doors!
    mb.add_box((0.895, 0.54, 0.565), (0.068, 0.32, 0.220), "Grille_Dark", rot_euler=(0.0, 0.0, -0.10))
    # Rear wide fender haunches & subtle ducktail lip
    mb.add_box((0.0, 1.92, 0.815), (1.38, 0.12, 0.044), paint, rot_euler=(-0.20, 0.0, 0.0), mirror_x=False)
    # Optional clean center racing stripe (matching photo!) + chin splitter, skirts & diffuser
    mb.add_box((0.0, -1.16, 0.655), (0.14, 1.24, 0.014), "Rim", rot_euler=(0.20, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0,  0.40, 1.182), (0.14, 0.72, 0.012), "Rim", mirror_x=False)
    mb.add_box((0.0, -1.84, 0.140), (1.42, 0.14, 0.026), "Trim", mirror_x=False)
    mb.add_box((0.875, -0.02, 0.148), (0.042, 1.52, 0.038), "Trim")
    mb.add_box((0.0, 1.92, 0.195), (1.36, 0.10, 0.068), "Grille_Dark", mirror_x=False)
    mb.add_box((0.28, 1.96, 0.195), (0.026, 0.08, 0.072), "Trim")


SPEC = {
    "length": 3.989, "width": 1.864, "height": 1.183, "wheelbase": 2.380, "front_overhang": 0.815,
    "wheel_r": 0.312, "rim_r": 0.220, "tire_w": 0.235, "track_f": 1.60, "track_r": 1.62,
    "arch_r": 0.348, "arch_z": 0.318, "sill_z": 0.125,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "2468C4", "paint_metallic": 0.48, "paint_roughness": 0.28,
    "rim_hex": "D2D5D8",
    "fb_hw": 0.855, "fb_sweep": 0.34, "fb_pow": 1.48, "fb_belly": 0.036,
    "fb_z_bot": 0.145, "fb_z_mid": 0.355, "fb_z_top": 0.515, "fb_upper_cut": 0.38, "fb_upper_pull": 0.15,
    "rb_hw": 0.865, "rb_sweep": 0.24, "rb_pow": 1.62, "rb_belly": 0.030,
    "rb_z_bot": 0.185, "rb_z_mid": 0.485, "rb_z_top": 0.795, "rb_upper_cut": 0.62, "rb_upper_pull": 0.08,
    "a_foot_y": -0.580, "c_foot_y": 1.120, "no_b_pillar": True, "c_pillar_w": 0.240,
    "hood_crown": 0.022, "deck_crown": 0.018, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.460, 0.480],
    "side_profile": [
        (-1.650, 0.145, 0.355, 0.515, 0.845, 0.900, 0.870),
        (-1.179, 0.130, 0.445, 0.690, 0.885, 0.928, 0.895),
        (-0.580, 0.125, 0.470, 0.745, 0.870, 0.915, 0.885),
        ( 0.480, 0.128, 0.525, 0.795, 0.880, 0.928, 0.895),
        ( 1.201, 0.140, 0.575, 0.840, 0.900, 0.932, 0.900),
        ( 1.755, 0.185, 0.485, 0.795, 0.855, 0.900, 0.865),
    ],
    "roof_pts": [
        (0.060, 1.135, 0.585, 0.025, 1.160),
        (0.420, 1.160, 0.598, 0.420, 1.183),
        (0.760, 1.138, 0.578, 0.775, 1.160),
    ],
    "headlights": {"kind": "thin_slit", "u0": 0.50, "u1": 0.90, "z_bot": 0.445, "z_top": 0.555},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.600, "z_top": 0.735},
    "cam_loc": (3.55, -3.75, 1.08), "cam_tgt": (0.0, -0.05, 0.54), "cam_lens": 42.0,
    "diffuser_fins": 5, "coat_weight": 0.92, "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("28", "Vespera", "Tier_C", SPEC, __file__)
