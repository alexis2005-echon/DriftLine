"""18 Umbra — Mitsubishi Eclipse GSX (1999) silver liftback coupe, hoop rear wing."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature high curved hoop rear wing!
    mb.add_box((0.0, 1.88, 1.135), (1.36, 0.22, 0.048), paint, rot_euler=(0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.64, 1.86, 1.005), (0.055, 0.22, 0.265), paint, rot_euler=(0.0, -0.24, 0.0))
    # Subtle side skirts & hood power bulge (driver side turbo hump!)
    mb.add_box((0.825, 0.05, 0.195), (0.042, 1.72, 0.055), paint)
    mb.add_box((0.28, -1.16, 0.805), (0.36, 0.68, 0.032), paint, rot_euler=(0.14, 0.0, 0.0), mirror_x=False)


SPEC = {
    "length": 4.390, "width": 1.695, "height": 1.300, "wheelbase": 2.470, "front_overhang": 0.960,
    "wheel_r": 0.308, "rim_r": 0.212, "tire_w": 0.215, "track_f": 1.49, "track_r": 1.49,
    "arch_r": 0.344, "arch_z": 0.314, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "B2BCC4", "paint_metallic": 0.46, "paint_roughness": 0.30,
    "rim_hex": "C4C9CE",
    "fb_hw": 0.785, "fb_sweep": 0.26, "fb_pow": 1.60, "fb_belly": 0.032,
    "fb_z_bot": 0.165, "fb_z_mid": 0.420, "fb_z_top": 0.600, "fb_upper_cut": 0.46, "fb_upper_pull": 0.12,
    "rb_hw": 0.790, "rb_sweep": 0.22, "rb_pow": 1.68, "rb_belly": 0.032,
    "rb_z_bot": 0.195, "rb_z_mid": 0.515, "rb_z_top": 0.885, "rb_upper_cut": 0.70, "rb_upper_pull": 0.08,
    "a_foot_y": -0.640, "c_foot_y": 1.460, "no_b_pillar": True, "c_pillar_w": 0.240,
    "hood_crown": 0.022, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.440], "shut_line_ys": [-0.560, 0.560],
    "side_profile": [
        (-1.935, 0.165, 0.420, 0.600, 0.775, 0.830, 0.800),
        (-1.235, 0.156, 0.495, 0.765, 0.805, 0.848, 0.820),
        (-0.640, 0.155, 0.515, 0.828, 0.800, 0.848, 0.820),
        ( 0.560, 0.156, 0.538, 0.865, 0.802, 0.848, 0.820),
        ( 1.235, 0.168, 0.558, 0.892, 0.805, 0.848, 0.818),
        ( 1.975, 0.195, 0.515, 0.885, 0.780, 0.825, 0.790),
    ],
    "roof_pts": [
        (0.060, 1.250, 0.575, 0.030, 1.276),
        (0.420, 1.276, 0.585, 0.420, 1.300),
        (0.840, 1.252, 0.568, 0.855, 1.274),
    ],
    "lower_intake": {"u_max": 0.50, "z_bot": 0.215, "z_top": 0.385},
    "headlights": {"kind": "wide_rect", "u0": 0.46, "u1": 0.90, "z_bot": 0.505, "z_top": 0.595},
    "taillights": {"kind": "twin_round", "u0": 0.46, "u1": 0.92, "z_bot": 0.650, "z_top": 0.800},
    "cam_loc": (-4.05, -4.15, 1.18), "cam_tgt": (0.0, -0.05, 0.58), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("18", "Umbra", "Tier_C", SPEC, __file__)
