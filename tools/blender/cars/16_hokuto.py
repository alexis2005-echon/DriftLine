"""16 Hokuto — Subaru WRX STI (2004) blue sedan, big hood scoop, tall rear wing, gold wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Big signature STI hood scoop!
    mb.add_box((0.0, -1.24, 0.885), (0.48, 0.44, 0.115), paint, rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, -1.465, 0.878), (0.40, 0.032, 0.082), "Grille_Dark", mirror_x=False)
    # TALL iconic STI rear box wing!
    mb.add_box((0.0, 1.98, 1.245), (1.42, 0.24, 0.048), paint, rot_euler=(0.02, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.68, 1.96, 1.080), (0.052, 0.24, 0.340), paint, rot_euler=(-0.08, 0.0, 0.0))
    # Subtle side skirts & fender blister
    mb.add_box((0.835, 0.0, 0.185), (0.045, 1.72, 0.052), paint)


SPEC = {
    "length": 4.415, "width": 1.740, "height": 1.440, "wheelbase": 2.525, "front_overhang": 0.915,
    "wheel_r": 0.318, "rim_r": 0.214, "tire_w": 0.225, "track_f": 1.49, "track_r": 1.49,
    "arch_r": 0.354, "arch_z": 0.324, "sill_z": 0.165,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "144BB8", "paint_metallic": 0.42, "paint_roughness": 0.30,
    "rim_hex": "C69D3A", "rim_metallic": 0.72, "rim_roughness": 0.28,  # iconic gold STI wheels!
    "fb_hw": 0.815, "fb_sweep": 0.19, "fb_pow": 1.72, "fb_belly": 0.028,
    "fb_z_bot": 0.185, "fb_z_mid": 0.455, "fb_z_top": 0.670, "fb_upper_cut": 0.54, "fb_upper_pull": 0.09,
    "rb_hw": 0.810, "rb_sweep": 0.15, "rb_pow": 1.82, "rb_belly": 0.024,
    "rb_z_bot": 0.220, "rb_z_mid": 0.525, "rb_z_top": 0.920, "rb_upper_cut": 0.76, "rb_upper_pull": 0.05,
    "a_foot_y": -0.740, "b_pillar_y": 0.240, "c_foot_y": 1.480, "c_pillar_w": 0.175,
    "hood_crown": 0.022, "deck_crown": 0.016,
    "door_handle_ys": [0.100, 0.920], "shut_line_ys": [-0.680, 0.240, 1.060],
    "side_profile": [
        (-2.018, 0.185, 0.455, 0.670, 0.805, 0.855, 0.825),
        (-1.292, 0.168, 0.525, 0.805, 0.825, 0.870, 0.840),
        (-0.740, 0.165, 0.540, 0.865, 0.820, 0.870, 0.838),
        ( 0.240, 0.166, 0.555, 0.895, 0.820, 0.870, 0.838),
        ( 1.232, 0.178, 0.570, 0.920, 0.825, 0.870, 0.835),
        ( 2.058, 0.220, 0.525, 0.920, 0.800, 0.845, 0.812),
    ],
    "roof_pts": [
        (-0.080, 1.388, 0.605, -0.105, 1.416),
        ( 0.360, 1.416, 0.618,  0.360, 1.440),
        ( 0.880, 1.396, 0.602,  0.895, 1.422),
    ],
    "grille": {"u_max": 0.42, "z_bot": 0.505, "z_top": 0.645, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.48, "z_bot": 0.230, "z_top": 0.365},
    "headlights": {"kind": "twin_round", "u0": 0.46, "u1": 0.90, "z_bot": 0.520, "z_top": 0.662},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.660, "z_top": 0.835},
    "cam_loc": (-4.05, -4.25, 1.32), "cam_tgt": (0.0, -0.05, 0.66), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("16", "Hokuto", "Tier_C", SPEC, __file__)
