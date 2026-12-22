"""27 Orbis — Audi TT (2005) yellow rounded coupe, iconic dome roof."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Subtle rear TT ducktail lip spoiler
    mb.add_box((0.0, 1.88, 0.915), (1.38, 0.14, 0.044), paint, rot_euler=(-0.18, 0.0, 0.0), mirror_x=False)
    # Rounded outer bumper corner brake vents + subtle chin lip, side skirts & arch flares
    mb.add_box((0.54, -1.86, 0.275), (0.24, 0.05, 0.085), "Grille_Dark", rot_euler=(0.0, 0.0, 0.30))
    mb.add_box((0.0, -1.88, 0.168), (1.48, 0.14, 0.028), "Trim", mirror_x=False)
    mb.add_box((0.880, 0.02, 0.178), (0.040, 1.56, 0.042), paint)
    mb.add_box((0.885, -1.16, 0.675), (0.038, 0.56, 0.042), paint)
    mb.add_box((0.885,  1.26, 0.688), (0.038, 0.56, 0.042), paint)


SPEC = {
    "length": 4.041, "width": 1.856, "height": 1.346, "wheelbase": 2.429, "front_overhang": 0.855,
    "wheel_r": 0.320, "rim_r": 0.228, "tire_w": 0.225, "track_f": 1.60, "track_r": 1.59,
    "arch_r": 0.358, "arch_z": 0.326, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "F2C212", "paint_metallic": 0.18, "paint_roughness": 0.28,
    "rim_hex": "D4D7DA",
    # Chunky wide rounded Bauhaus bubble coupe!
    "fb_hw": 0.855, "fb_sweep": 0.28, "fb_pow": 1.52, "fb_belly": 0.036,
    "fb_z_bot": 0.175, "fb_z_mid": 0.445, "fb_z_top": 0.655, "fb_upper_cut": 0.50, "fb_upper_pull": 0.12,
    "rb_hw": 0.850, "rb_sweep": 0.26, "rb_pow": 1.55, "rb_belly": 0.034,
    "rb_z_bot": 0.205, "rb_z_mid": 0.525, "rb_z_top": 0.895, "rb_upper_cut": 0.72, "rb_upper_pull": 0.08,
    "a_foot_y": -0.660, "c_foot_y": 1.480, "no_b_pillar": True, "c_pillar_w": 0.260,
    "hood_crown": 0.028, "deck_crown": 0.018, "side_strip": False,
    "door_handle_ys": [0.420], "shut_line_ys": [-0.580, 0.560],
    "side_profile": [
        (-1.740, 0.175, 0.445, 0.655, 0.845, 0.905, 0.875),
        (-1.165, 0.158, 0.525, 0.820, 0.880, 0.928, 0.898),
        (-0.660, 0.155, 0.545, 0.880, 0.875, 0.925, 0.895),
        ( 0.560, 0.156, 0.565, 0.910, 0.875, 0.925, 0.895),
        ( 1.264, 0.168, 0.580, 0.925, 0.885, 0.928, 0.895),
        ( 1.760, 0.205, 0.525, 0.895, 0.840, 0.888, 0.858),
    ],
    # Iconic high semicircular dome roofline!
    "roof_pts": [
        (-0.060, 1.260, 0.625, -0.090, 1.292),
        ( 0.360, 1.320, 0.640,  0.360, 1.346),
        ( 0.780, 1.298, 0.630,  0.790, 1.324),
        ( 1.120, 1.210, 0.595,  1.140, 1.236),
    ],
    # Clean wide Audi grille opening (NO four-rings logo!)
    "grille": {"u_max": 0.44, "z_bot": 0.460, "z_top": 0.625, "mat": "Grille_Dark", "slat_mat": "Trim", "slats": [0.33, 0.66]},
    "lower_intake": {"u_max": 0.44, "z_bot": 0.225, "z_top": 0.340},
    "headlights": {"kind": "thin_slit", "u0": 0.48, "u1": 0.90, "z_bot": 0.510, "z_top": 0.630},
    "taillights": {"kind": "one_rect", "u0": 0.48, "u1": 0.92, "z_bot": 0.655, "z_top": 0.825},
    "cam_loc": (3.75, -3.95, 1.32), "cam_tgt": (0.0, -0.05, 0.60), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("27", "Orbis", "Tier_C", SPEC, __file__)
