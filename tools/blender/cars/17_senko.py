"""17 Senko — Mazda RX-7 FD, dark green coupe, RAISED pop-up pods with twin small square lenses, hoop rear wing."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # RAISED pop-up headlight pods (iconic FD3S look!) with TWIN small square lenses!
    mb.add_box((0.55, -1.72, 0.642), (0.27, 0.25, 0.145), "Trim", rot_euler=(-0.16, 0.0, 0.16))
    mb.add_box((0.55, -1.70, 0.718), (0.28, 0.26, 0.022), paint, rot_euler=(-0.16, 0.0, 0.16))
    mb.add_box((0.490, -1.845, 0.645), (0.082, 0.026, 0.068), "Head_Lamp", rot_euler=(0.0, 0.0, 0.16))
    mb.add_box((0.608, -1.825, 0.645), (0.082, 0.026, 0.068), "Head_Lamp", rot_euler=(0.0, 0.0, 0.16))
    # Front bumper lower chin lip spoiler (tucked flush under bumper)
    mb.add_box((0.0, -1.95, 0.158), (1.42, 0.16, 0.032), "Trim", mirror_x=False)
    # Hoop rear wing!
    mb.add_box((0.0, 1.88, 0.990), (1.38, 0.20, 0.040), paint, rot_euler=(0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.66, 1.86, 0.915), (0.048, 0.20, 0.160), paint, rot_euler=(0.0, -0.22, 0.0))
    # Subtle side fender vent behind front wheel
    mb.add_box((0.865, -0.78, 0.420), (0.024, 0.22, 0.140), "Grille_Dark")


SPEC = {
    "length": 4.290, "width": 1.750, "height": 1.230, "wheelbase": 2.425, "front_overhang": 0.900,
    "wheel_r": 0.312, "rim_r": 0.205, "tire_w": 0.225, "track_f": 1.48, "track_r": 1.48,
    "arch_r": 0.348, "arch_z": 0.318, "sill_z": 0.145,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "1B3633", "paint_metallic": 0.46, "paint_roughness": 0.28,
    "rim_hex": "CED2D5",
    "fb_hw": 0.800, "fb_sweep": 0.30, "fb_pow": 1.50, "fb_belly": 0.034,
    "fb_z_bot": 0.160, "fb_z_mid": 0.375, "fb_z_top": 0.520, "fb_upper_cut": 0.38, "fb_upper_pull": 0.14,
    "rb_hw": 0.800, "rb_sweep": 0.24, "rb_pow": 1.60, "rb_belly": 0.032,
    "rb_z_bot": 0.195, "rb_z_mid": 0.485, "rb_z_top": 0.815, "rb_upper_cut": 0.64, "rb_upper_pull": 0.08,
    "a_foot_y": -0.520, "c_foot_y": 1.380, "no_b_pillar": True, "c_pillar_w": 0.220, "a_pillar_w": 0.062,
    "hood_crown": 0.026, "deck_crown": 0.018, "side_strip": False,
    "door_handle_ys": [0.460], "shut_line_ys": [-0.460, 0.560],
    "side_profile": [
        (-1.845, 0.160, 0.375, 0.520, 0.790, 0.845, 0.815),
        (-1.245, 0.148, 0.460, 0.715, 0.825, 0.875, 0.842),
        (-0.520, 0.145, 0.485, 0.790, 0.810, 0.865, 0.835),
        ( 0.560, 0.146, 0.515, 0.828, 0.815, 0.872, 0.840),
        ( 1.180, 0.155, 0.535, 0.845, 0.825, 0.878, 0.842),
        ( 1.905, 0.195, 0.485, 0.815, 0.785, 0.835, 0.798),
    ],
    "roof_pts": [
        (0.120, 1.180, 0.575, 0.085, 1.206),
        (0.460, 1.206, 0.585, 0.460, 1.230),
        (0.840, 1.182, 0.568, 0.855, 1.206),
    ],
    "lower_intake": {"u_max": 0.56, "z_bot": 0.205, "z_top": 0.365},
    "headlights": {"kind": "none"},  # raised pop-up pods in extra()!
    "taillights": {"kind": "three_square_dots", "u0": 0.44, "u1": 0.90, "z_bot": 0.610, "z_top": 0.770},
    "cam_loc": (-3.85, -4.15, 1.22), "cam_tgt": (0.0, -0.05, 0.56), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("17", "Senko", "Tier_C", SPEC, __file__)
