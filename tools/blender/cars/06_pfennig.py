"""06 Pfennig — VW Golf Mk4 (1999) 3-door hatchback with roof spoiler."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y, offset_xy


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature Golf Mk4 body-coloured roof spoiler overhanging rear hatch!
    mb.add_box((0.0, 1.720, 1.405), (1.160, 0.220, 0.052), paint, rot_euler=(-0.10, 0.0, 0.0), mirror_x=False)
    # Dark lower front chin lip spoiler (exact match to golf mkiv.jpg!)
    for u0, u1 in ((0.0, 0.52), (0.52, 1.0)):
        mb.add_quad(
            offset_y(front_pt(u0, 0.175), -0.022), offset_y(front_pt(u1, 0.175), -0.022),
            offset_y(front_pt(u1, 0.240), -0.018), offset_y(front_pt(u0, 0.240), -0.018), "Trim"
        )
    # Small outer bumper lower vents
    mb.add_quad(
        offset_xy(front_pt(0.54, 0.255), 0.0, -0.016), offset_xy(front_pt(0.84, 0.265), 0.008, -0.014),
        offset_xy(front_pt(0.86, 0.340), 0.008, -0.014), offset_xy(front_pt(0.56, 0.335), 0.0, -0.016), "Grille_Dark"
    )
    # Subtle rear roof antenna stub
    mb.add_box((0.0, 1.240, 1.462), (0.020, 0.024, 0.052), "Trim", rot_euler=(-0.45, 0.0, 0.0), mirror_x=False)
    # Twin windshield wipers
    mb.add_box((0.22, -0.760, 0.905), (0.40, 0.020, 0.014), "Trim", rot_euler=(0.45, 0.0, -0.14), mirror_x=False)
    mb.add_box((-0.20, -0.760, 0.905), (0.40, 0.020, 0.014), "Trim", rot_euler=(0.45, 0.0, -0.12), mirror_x=False)


SPEC = {
    "length": 4.149,
    "width": 1.735,
    "height": 1.444,
    "wheelbase": 2.511,
    "front_overhang": 0.875,
    "wheel_r": 0.312,       # 205/55 R16 -> ~632 mm OD
    "rim_r": 0.203,
    "tire_w": 0.205,
    "track_f": 1.505,
    "track_r": 1.490,
    "arch_r": 0.348,
    "arch_z": 0.318,
    "sill_z": 0.155,
    "wheel_sides": 15,
    "wheel_style": "5_spoke",
    "paint_hex": "A7B0B8",
    "paint_metallic": 0.46,
    "paint_roughness": 0.32,
    "rim_hex": "D2D5D8",
    "fb_hw": 0.810, "fb_sweep": 0.20, "fb_pow": 1.75, "fb_belly": 0.026,
    "fb_z_bot": 0.180, "fb_z_mid": 0.460, "fb_z_top": 0.675, "fb_upper_cut": 0.56, "fb_upper_pull": 0.07,
    "rb_hw": 0.815, "rb_sweep": 0.16, "rb_pow": 1.85, "rb_belly": 0.022,
    "rb_z_bot": 0.205, "rb_z_mid": 0.530, "rb_z_top": 0.905, "rb_upper_cut": 0.74, "rb_upper_pull": 0.04,
    # Upright iconic Golf Mk4 3-door hatch silhouette!
    "a_foot_y": -0.780,
    "b_pillar_y": 0.360,
    "c_foot_y": 1.850,
    "c_pillar_w": 0.250,
    "c_win_end_y": 1.380,
    "hood_crown": 0.020,
    "deck_crown": 0.012,
    "door_handle_ys": [0.240],
    "shut_line_ys": [-0.720, 0.380],
    "side_strip_z": 0.540,
    "side_profile": [
        (-1.870, 0.180, 0.460, 0.675, 0.805, 0.855, 0.825),
        (-1.200, 0.160, 0.540, 0.825, 0.825, 0.868, 0.838),
        (-0.780, 0.155, 0.550, 0.885, 0.820, 0.868, 0.838),
        ( 0.360, 0.158, 0.565, 0.920, 0.820, 0.868, 0.838),
        ( 1.400, 0.175, 0.580, 0.945, 0.825, 0.868, 0.832),
        ( 1.910, 0.205, 0.530, 0.905, 0.805, 0.845, 0.815),
    ],
    "roof_pts": [
        (-0.080, 1.388, 0.610, -0.105, 1.418),
        ( 0.420, 1.418, 0.620,  0.420, 1.444),
        ( 1.160, 1.404, 0.612,  1.160, 1.430),
        ( 1.720, 1.366, 0.592,  1.740, 1.394),
    ],
    # Classic 3-slat horizontal Mk4 grille (no VW emblem!)
    "grille": {"u_max": 0.46, "z_bot": 0.525, "z_top": 0.655, "mat": "Grille_Dark", "slat_mat": "Paint_Pfennig", "slats": [0.35, 0.70]},
    "lower_intake": {"u_max": 0.48, "z_bot": 0.250, "z_top": 0.340},
    "headlights": {"kind": "thin_slit", "u0": 0.50, "u1": 0.90, "z_bot": 0.530, "z_top": 0.665},
    "taillights": {"kind": "twin_round", "u0": 0.56, "u1": 0.94, "z_bot": 0.640, "z_top": 0.820},
    "cam_loc": (-3.85, -4.05, 1.42),
    "cam_tgt": (0.0, -0.05, 0.68),
    "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("06", "Pfennig", "Tier_F", SPEC, __file__)
