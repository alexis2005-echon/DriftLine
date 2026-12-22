"""44 Oni — Nissan GT-R R35, dark purple coupe, bronze wheels, small rear wing."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Front chin splitter + dark side skirts
    mb.add_box((0.0, -2.18, 0.158), (1.64, 0.16, 0.032), "Trim", mirror_x=False)
    mb.add_box((0.920, 0.06, 0.168), (0.044, 1.92, 0.046), "Trim")
    # Small R35 rear wing on twin uprights
    mb.add_box((0.0, 2.13, 1.075), (1.42, 0.22, 0.038), paint, rot_euler=(0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.52, 2.10, 0.995), (0.038, 0.16, 0.145), paint)
    # Twin hood NACA ducts
    mb.add_box((0.36, -1.32, 0.818), (0.12, 0.26, 0.014), "Grille_Dark", rot_euler=(0.09, 0.0, 0.0))
    # Subtle fender gill vent behind front wheel arch
    mb.add_box((0.938, -0.84, 0.655), (0.020, 0.20, 0.068), "Grille_Dark")
    # R35 black horizontal bumper bar inside mouth grille
    mb.add_box((0.0, -2.295, 0.425), (0.86, 0.042, 0.072), "Trim", mirror_x=False)
    # Upright C-pillar "shark fin" rear accent shoulder
    r_ys = (1.02, 1.32, 1.62, 1.92)
    for i in range(len(r_ys) - 1):
        y0, y1 = r_ys[i], r_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        mb.add_quad((p0[5] + 0.012, y0, p0[2] - 0.07), (p1[5] + 0.012, y1, p1[2] - 0.07), (p1[5] - 0.02, y1, p1[2] + 0.016), (p0[5] - 0.02, y0, p0[2] + 0.016), paint)


SPEC = {
    "length": 4.655, "width": 1.895, "height": 1.370, "wheelbase": 2.780, "front_overhang": 0.915,
    "wheel_r": 0.352, "rim_r": 0.252, "tire_w": 0.265, "track_f": 1.60, "track_r": 1.62,
    "arch_r": 0.388, "arch_z": 0.358, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "422C52", "paint_metallic": 0.56, "paint_roughness": 0.26,
    "rim_hex": "7A5E3B", "rim_metallic": 0.68, "rim_roughness": 0.30,
    "fb_hw": 0.885, "fb_sweep": 0.20, "fb_pow": 1.72, "fb_belly": 0.030,
    "fb_z_bot": 0.175, "fb_z_mid": 0.455, "fb_z_top": 0.680, "fb_upper_cut": 0.55, "fb_upper_pull": 0.09,
    "rb_hw": 0.880, "rb_sweep": 0.15, "rb_pow": 1.82, "rb_belly": 0.026,
    "rb_z_bot": 0.215, "rb_z_mid": 0.555, "rb_z_top": 0.945, "rb_upper_cut": 0.78, "rb_upper_pull": 0.05,
    "a_foot_y": -0.580, "c_foot_y": 1.680, "no_b_pillar": True, "c_pillar_w": 0.215, "c_win_end_y": 1.240,
    "rail_drop": 0.044, "a_pillar_w": 0.064,
    "hood_crown": 0.018, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.520, 0.500],
    "side_profile": [
        (-2.128, 0.175, 0.455, 0.680, 0.875, 0.928, 0.895),
        (-1.412, 0.158, 0.545, 0.818, 0.910, 0.952, 0.920),
        (-0.580, 0.155, 0.568, 0.885, 0.900, 0.948, 0.915),
        ( 0.500, 0.158, 0.590, 0.918, 0.905, 0.952, 0.920),
        ( 1.368, 0.172, 0.620, 0.952, 0.928, 0.972, 0.935),
        ( 2.178, 0.215, 0.555, 0.945, 0.875, 0.922, 0.888),
    ],
    # Tall chunky R35 roof peaking forward and dropping sharply to high tail
    "roof_pts": [
        (0.060, 1.318, 0.662, 0.030, 1.344),
        (0.380, 1.346, 0.674, 0.380, 1.370),
        (0.760, 1.334, 0.666, 0.765, 1.358),
        (1.080, 1.280, 0.642, 1.095, 1.304),
        (1.360, 1.186, 0.612, 1.385, 1.210),
    ],
    "grille": {"u_max": 0.46, "z_bot": 0.215, "z_top": 0.575, "mat": "Grille_Dark"},
    "headlights": {"kind": "twin_round", "u0": 0.52, "u1": 0.92, "z_bot": 0.555, "z_top": 0.672},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.725, "z_top": 0.865},
    "cam_loc": (-4.15, -4.35, 1.26), "cam_tgt": (0.0, -0.05, 0.64), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("44", "Oni", "Tier_A", SPEC, __file__)
