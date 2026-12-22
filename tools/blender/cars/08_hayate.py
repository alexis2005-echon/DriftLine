"""08 Hayate — Honda Civic EG6 (1992) white 3-door hatch with black side stripe."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Subtle EG6 roof lip spoiler overhanging hatch glass
    mb.add_box((0.0, 1.660, 1.320), (1.140, 0.160, 0.042), paint, rot_euler=(-0.10, 0.0, 0.0), mirror_x=False)
    # Dark front lip chin spoiler
    mb.add_box((0.0, -1.945, 0.180), (1.420, 0.180, 0.042), "Trim", mirror_x=False)
    # Lower black side skirt
    mb.add_box((0.805, 0.040, 0.195), (0.036, 1.780, 0.045), "Trim")
    # Slatted wide lower bumper grille bars (iconic EG6!)
    mb.add_box((0.0, -2.015, 0.285), (0.640, 0.022, 0.016), paint, mirror_x=False)
    mb.add_box((0.0, -2.015, 0.330), (0.640, 0.022, 0.016), paint, mirror_x=False)
    # Outer bumper corner dark vents
    mb.add_box((0.54, -1.94, 0.305), (0.19, 0.04, 0.072), "Grille_Dark", rot_euler=(0.0, 0.0, 0.30))


SPEC = {
    "length": 4.070, "width": 1.695, "height": 1.350, "wheelbase": 2.570, "front_overhang": 0.785,
    "wheel_r": 0.296, "rim_r": 0.190, "tire_w": 0.195, "track_f": 1.48, "track_r": 1.47,
    "arch_r": 0.334, "arch_z": 0.302, "sill_z": 0.155,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "ECEEF0", "paint_metallic": 0.18, "paint_roughness": 0.32,
    "rim_hex": "C8CCCF",
    "fb_hw": 0.790, "fb_sweep": 0.24, "fb_pow": 1.68, "fb_belly": 0.030,
    "fb_z_bot": 0.175, "fb_z_mid": 0.425, "fb_z_top": 0.595, "fb_upper_cut": 0.46, "fb_upper_pull": 0.11,
    "rb_hw": 0.790, "rb_sweep": 0.18, "rb_pow": 1.78, "rb_belly": 0.026,
    "rb_z_bot": 0.195, "rb_z_mid": 0.500, "rb_z_top": 0.860, "rb_upper_cut": 0.68, "rb_upper_pull": 0.05,
    "a_foot_y": -0.780, "b_pillar_y": 0.320, "c_foot_y": 1.800, "c_pillar_w": 0.230, "c_win_end_y": 1.350,
    "hood_crown": 0.022, "deck_crown": 0.012,
    "side_strip": True, "side_strip_mat": "Trim", "side_strip_z": 0.465,  # iconic black EG6 side stripe!
    "door_handle_ys": [0.180], "shut_line_ys": [-0.680, 0.340],
    "side_profile": [
        (-1.795, 0.175, 0.425, 0.595, 0.780, 0.835, 0.805),
        (-1.250, 0.158, 0.495, 0.770, 0.805, 0.848, 0.822),
        (-0.780, 0.155, 0.515, 0.825, 0.802, 0.848, 0.822),
        ( 0.320, 0.156, 0.530, 0.855, 0.802, 0.848, 0.820),
        ( 1.320, 0.168, 0.545, 0.880, 0.805, 0.848, 0.818),
        ( 1.855, 0.195, 0.500, 0.860, 0.785, 0.825, 0.795),
    ],
    "roof_pts": [
        (-0.080, 1.300, 0.600, -0.105, 1.328),
        ( 0.420, 1.325, 0.608,  0.420, 1.350),
        ( 1.080, 1.312, 0.600,  1.080, 1.336),
        ( 1.610, 1.280, 0.578,  1.630, 1.306),
    ],
    "lower_intake": {"u_max": 0.42, "z_bot": 0.230, "z_top": 0.380},
    "headlights": {"kind": "twin_round", "u0": 0.48, "u1": 0.90, "z_bot": 0.470, "z_top": 0.590},
    "taillights": {"kind": "stacked_bars", "u0": 0.52, "u1": 0.92, "z_bot": 0.620, "z_top": 0.800},
    "cam_loc": (4.05, -4.15, 1.32), "cam_tgt": (0.0, -0.02, 0.62), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("08", "Hayate", "Tier_D", SPEC, __file__)
