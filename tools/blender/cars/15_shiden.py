"""15 Shiden — Honda Civic EK9 (1998) yellow 3-door hatch, roof spoiler, white wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Raised Type R roof wing overhanging rear hatch glass
    mb.add_box((0.0, 1.76, 1.375), (1.16, 0.22, 0.046), paint, rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.55, 1.70, 1.325), (0.042, 0.16, 0.095), paint)
    # Front lip chin flare (tucked flush under bumper) + side skirts
    mb.add_box((0.0, -1.91, 0.175), (1.40, 0.16, 0.044), paint, mirror_x=False)
    mb.add_box((0.815, 0.06, 0.185), (0.040, 1.82, 0.048), paint)


SPEC = {
    "length": 4.180, "width": 1.695, "height": 1.360, "wheelbase": 2.620, "front_overhang": 0.815,
    "wheel_r": 0.298, "rim_r": 0.194, "tire_w": 0.195, "track_f": 1.48, "track_r": 1.47,
    "arch_r": 0.336, "arch_z": 0.304, "sill_z": 0.155,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "F2C81A", "paint_metallic": 0.14, "paint_roughness": 0.30,
    "rim_hex": "F0F2F4", "rim_metallic": 0.16, "rim_roughness": 0.36,  # white wheels!
    "fb_hw": 0.790, "fb_sweep": 0.22, "fb_pow": 1.70, "fb_belly": 0.028,
    "fb_z_bot": 0.170, "fb_z_mid": 0.435, "fb_z_top": 0.625, "fb_upper_cut": 0.49, "fb_upper_pull": 0.10,
    "rb_hw": 0.790, "rb_sweep": 0.18, "rb_pow": 1.80, "rb_belly": 0.026,
    "rb_z_bot": 0.195, "rb_z_mid": 0.510, "rb_z_top": 0.875, "rb_upper_cut": 0.70, "rb_upper_pull": 0.05,
    "a_foot_y": -0.780, "b_pillar_y": 0.340, "c_foot_y": 1.840, "c_pillar_w": 0.230, "c_win_end_y": 1.390,
    "hood_crown": 0.020, "deck_crown": 0.012,
    "door_handle_ys": [0.220], "shut_line_ys": [-0.700, 0.360],
    "side_profile": [
        (-1.870, 0.170, 0.435, 0.625, 0.780, 0.835, 0.805),
        (-1.275, 0.158, 0.505, 0.785, 0.805, 0.848, 0.822),
        (-0.780, 0.155, 0.520, 0.840, 0.802, 0.848, 0.822),
        ( 0.340, 0.156, 0.535, 0.868, 0.802, 0.848, 0.820),
        ( 1.345, 0.168, 0.550, 0.892, 0.805, 0.848, 0.818),
        ( 1.910, 0.195, 0.510, 0.875, 0.785, 0.825, 0.795),
    ],
    "roof_pts": [
        (-0.080, 1.310, 0.600, -0.105, 1.338),
        ( 0.420, 1.336, 0.608,  0.420, 1.360),
        ( 1.120, 1.322, 0.600,  1.120, 1.346),
        ( 1.660, 1.288, 0.580,  1.680, 1.314),
    ],
    "grille": {"u_max": 0.42, "z_bot": 0.520, "z_top": 0.605, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.48, "z_bot": 0.235, "z_top": 0.345},
    "headlights": {"kind": "wide_rect", "u0": 0.46, "u1": 0.90, "z_bot": 0.495, "z_top": 0.618},
    "taillights": {"kind": "thin_slit", "u0": 0.54, "u1": 0.94, "z_bot": 0.625, "z_top": 0.825},
    "cam_loc": (-4.05, -4.15, 1.56), "cam_tgt": (0.0, -0.05, 0.62), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("15", "Shiden", "Tier_C", SPEC, __file__)
