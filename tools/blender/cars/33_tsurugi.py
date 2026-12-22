"""33 Tsurugi — Acura Integra DC2 Type R, white 3-door coupe, rear wing, bronze wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Type R rear wing on twin side legs
    mb.add_box((0.0, 2.04, 1.075), (1.36, 0.20, 0.042), paint, rot_euler=(0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.64, 2.02, 0.985), (0.044, 0.20, 0.180), paint)
    # Front chin lip + side skirts
    mb.add_box((0.0, -2.04, 0.172), (1.42, 0.16, 0.042), paint, mirror_x=False)
    mb.add_box((0.815, 0.04, 0.178), (0.040, 1.72, 0.048), paint)


SPEC = {
    "length": 4.380, "width": 1.695, "height": 1.330, "wheelbase": 2.570, "front_overhang": 0.920,
    "wheel_r": 0.304, "rim_r": 0.204, "tire_w": 0.195, "track_f": 1.48, "track_r": 1.48,
    "arch_r": 0.340, "arch_z": 0.310, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "ECEEE9", "paint_metallic": 0.16, "paint_roughness": 0.30,
    "rim_hex": "6B563A", "rim_metallic": 0.65, "rim_roughness": 0.32,  # bronze wheels!
    "fb_hw": 0.785, "fb_sweep": 0.20, "fb_pow": 1.75, "fb_belly": 0.026,
    "fb_z_bot": 0.170, "fb_z_mid": 0.425, "fb_z_top": 0.595, "fb_upper_cut": 0.48, "fb_upper_pull": 0.10,
    "rb_hw": 0.785, "rb_sweep": 0.16, "rb_pow": 1.82, "rb_belly": 0.024,
    "rb_z_bot": 0.200, "rb_z_mid": 0.515, "rb_z_top": 0.875, "rb_upper_cut": 0.72, "rb_upper_pull": 0.06,
    "a_foot_y": -0.700, "c_foot_y": 1.560, "no_b_pillar": True, "c_pillar_w": 0.210,
    "hood_crown": 0.018, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.620, 0.480],
    "side_profile": [
        (-1.990, 0.170, 0.425, 0.595, 0.775, 0.830, 0.800),
        (-1.270, 0.156, 0.495, 0.770, 0.805, 0.848, 0.822),
        (-0.700, 0.155, 0.515, 0.825, 0.802, 0.848, 0.822),
        ( 0.480, 0.156, 0.535, 0.865, 0.802, 0.848, 0.820),
        ( 1.300, 0.168, 0.555, 0.892, 0.805, 0.848, 0.818),
        ( 2.030, 0.200, 0.515, 0.875, 0.785, 0.825, 0.795),
    ],
    "roof_pts": [
        (-0.020, 1.280, 0.585, -0.045, 1.306),
        ( 0.460, 1.306, 0.595,  0.460, 1.330),
        ( 0.960, 1.282, 0.578,  0.975, 1.306),
    ],
    "grille": {"u_max": 0.36, "z_bot": 0.520, "z_top": 0.585, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.50, "z_bot": 0.225, "z_top": 0.355},
    "headlights": {"kind": "wide_rect", "u0": 0.42, "u1": 0.90, "z_bot": 0.495, "z_top": 0.585},
    "taillights": {"kind": "twin_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.650, "z_top": 0.810},
    "cam_loc": (-3.95, -4.15, 1.20), "cam_tgt": (0.0, -0.05, 0.60), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("33", "Tsurugi", "Tier_B", SPEC, __file__)
