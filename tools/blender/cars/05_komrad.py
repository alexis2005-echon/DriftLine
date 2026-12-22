"""05 Komrad — Lada Zhiguli (VAZ-2101 silhouette matching zhiguli.jpg), boxy red sedan, chrome bumpers."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Classic thin chrome front bumper blade + twin vertical bumper overriders (exact photo match!)
    for u0, u1 in ((0.0, 0.52), (0.52, 1.0)):
        mb.add_quad(
            offset_y(front_pt(u0, 0.315), -0.055), offset_y(front_pt(u1, 0.315), -0.055),
            offset_y(front_pt(u1, 0.380), -0.055), offset_y(front_pt(u0, 0.380), -0.055), "Rim"
        )
        mb.add_quad(
            offset_y(front_pt(u0, 0.380), -0.055), offset_y(front_pt(u1, 0.380), -0.055),
            front_pt(u1, 0.380), front_pt(u0, 0.380), "Rim"
        )
    # Twin vertical chrome bumper overriders ("fangs")
    mb.add_box((0.285, -spec["length"] * 0.5 - 0.068, 0.352), (0.044, 0.055, 0.145), "Rim")
    # Classic thin chrome rear bumper blade + overriders
    for u0, u1 in ((0.0, 0.52), (0.52, 1.0)):
        mb.add_quad(
            offset_y(rear_pt(u1, 0.325), 0.055), offset_y(rear_pt(u0, 0.325), 0.055),
            offset_y(rear_pt(u0, 0.390), 0.055), offset_y(rear_pt(u1, 0.390), 0.055), "Rim"
        )
        mb.add_quad(
            offset_y(rear_pt(u1, 0.390), 0.055), offset_y(rear_pt(u0, 0.390), 0.055),
            rear_pt(u0, 0.390), rear_pt(u1, 0.390), "Rim"
        )
    mb.add_box((0.285, spec["length"] * 0.5 + 0.068, 0.362), (0.044, 0.055, 0.140), "Rim")
    # Thin chrome side rocker strip + subtle classic rain-drip rail edge
    mb.add_box((0.772, -0.040, 0.245), (0.016, 1.650, 0.020), "Rim")
    # Chrome wipers
    mb.add_box((0.18, -0.625, 0.878), (0.34, 0.018, 0.014), "Rim", rot_euler=(0.45, 0.0, -0.10), mirror_x=False)
    mb.add_box((-0.18, -0.625, 0.878), (0.34, 0.018, 0.014), "Rim", rot_euler=(0.45, 0.0, -0.10), mirror_x=False)


SPEC = {
    "length": 4.073,
    "width": 1.611,
    "height": 1.440,
    "wheelbase": 2.424,
    "front_overhang": 0.775,
    "wheel_r": 0.295,       # 175/70 R13 -> ~576 mm OD (chunky classic sidewall)
    "rim_r": 0.168,
    "tire_w": 0.175,
    "track_f": 1.380,
    "track_r": 1.370,
    "arch_r": 0.334,
    "arch_z": 0.305,
    "sill_z": 0.195,
    "wheel_sides": 15,
    "wheel_style": "steel_hubcap",
    "paint_hex": "9B241E",
    "paint_metallic": 0.16,
    "paint_roughness": 0.40,
    "rim_hex": "D8DBDE",      # classic bright chrome bumpers, grille, hubcaps
    "rim_metallic": 0.84,
    "rim_roughness": 0.22,
    # Very crisp boxy upright 1970s Fiat/Lada sedan
    "fb_hw": 0.780, "fb_sweep": 0.04, "fb_pow": 2.2, "fb_belly": 0.008,
    "fb_z_bot": 0.285, "fb_z_mid": 0.485, "fb_z_top": 0.708, "fb_upper_cut": 0.65, "fb_upper_pull": 0.02,
    "rb_hw": 0.775, "rb_sweep": 0.04, "rb_pow": 2.2, "rb_belly": 0.008,
    "rb_z_bot": 0.300, "rb_z_mid": 0.515, "rb_z_top": 0.790, "rb_upper_cut": 0.74, "rb_upper_pull": 0.02,
    "a_foot_y": -0.560,
    "b_pillar_y": 0.250,
    "b_pillar_w": 0.062,      # thin classic pillars!
    "a_pillar_w": 0.052,
    "c_pillar_w": 0.105,
    "b_pillar_body": True,    # body-coloured thin pillars!
    "c_foot_y": 1.150,
    "ws_base_sweep": 0.015,
    "rw_base_sweep": 0.010,
    "hood_crown": 0.014,
    "deck_crown": 0.012,
    "side_strip": False,
    "door_handle_ys": [0.120, 0.880],
    "handle_mat": "Rim",
    "mirror_mat": "Rim",      # classic small chrome mirror
    "shut_line_ys": [-0.560, 0.250, 0.980],
    "side_profile": [
        (-1.980, 0.285, 0.495, 0.735, 0.765, 0.795, 0.780),
        (-1.260, 0.215, 0.540, 0.825, 0.770, 0.805, 0.790),
        (-0.600, 0.195, 0.555, 0.865, 0.765, 0.805, 0.790),
        ( 0.250, 0.195, 0.560, 0.870, 0.765, 0.805, 0.790),
        ( 1.150, 0.205, 0.560, 0.862, 0.765, 0.800, 0.785),
        ( 1.980, 0.300, 0.515, 0.790, 0.755, 0.785, 0.765),
    ],
    "roof_pts": [
        (-0.240, 1.395, 0.625, -0.260, 1.420),
        ( 0.260, 1.416, 0.635,  0.260, 1.440),
        ( 0.860, 1.402, 0.625,  0.865, 1.424),
    ],
    # Classic full-width horizontal chrome slat grille
    "grille": {"u_max": 0.50, "z_bot": 0.485, "z_top": 0.680, "mat": "Grille_Dark", "slat_mat": "Rim", "slats": [0.22, 0.44, 0.66, 0.86]},
    "headlights": {"kind": "wide_rect", "u0": 0.54, "u1": 0.94, "z_bot": 0.500, "z_top": 0.675},
    "taillights": {"kind": "one_large_round", "u0": 0.54, "u1": 0.92, "z_bot": 0.495, "z_top": 0.700},
    # Reference photo zhiguli.jpg shows FRONT-LEFT 3/4 (+X, -Y)!
    "cam_loc": (3.95, -4.15, 1.30),
    "cam_tgt": (0.0, -0.05, 0.66),
    "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("05", "Komrad", "Tier_F", SPEC, __file__)
