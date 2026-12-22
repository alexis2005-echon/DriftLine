"""23 Wildhorse — Ford Mustang GT (2005) light blue fastback coupe."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Subtle rear deck GT wing
    mb.add_box((0.0, 2.22, 0.995), (1.42, 0.18, 0.042), paint, mirror_x=False)
    mb.add_box((0.56, 2.22, 0.945), (0.06, 0.16, 0.105), paint)
    # Recessed inner GT fog lamps inside grille opening (matching photo, no pony emblem!)
    mb.add_disc((0.28, -2.365, 0.625), -1.0, 0.048, 8, "Head_Lamp", thickness=0.016)
    # Small lower corner turn-signal amber bars + subtle chin lip & side skirts
    mb.add_box((0.66, -2.26, 0.445), (0.18, 0.03, 0.036), "Head_Lamp", rot_euler=(0.0, 0.0, 0.16))
    mb.add_box((0.0, -2.28, 0.188), (1.56, 0.14, 0.032), "Trim", mirror_x=False)
    mb.add_box((0.880, 0.02, 0.195), (0.040, 1.92, 0.044), "Trim")


SPEC = {
    "length": 4.765, "width": 1.870, "height": 1.407, "wheelbase": 2.720, "front_overhang": 0.960,
    "wheel_r": 0.340, "rim_r": 0.218, "tire_w": 0.235, "track_f": 1.59, "track_r": 1.60,
    "arch_r": 0.378, "arch_z": 0.348, "sill_z": 0.175,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "5B84A4", "paint_metallic": 0.42, "paint_roughness": 0.32,
    "rim_hex": "A4ABB2", "rim_metallic": 0.72, "rim_roughness": 0.28,
    "fb_hw": 0.870, "fb_sweep": 0.14, "fb_pow": 1.85, "fb_belly": 0.026,
    "fb_z_bot": 0.195, "fb_z_mid": 0.485, "fb_z_top": 0.735, "fb_upper_cut": 0.66, "fb_upper_pull": 0.04,
    "rb_hw": 0.865, "rb_sweep": 0.12, "rb_pow": 1.90, "rb_belly": 0.024,
    "rb_z_bot": 0.225, "rb_z_mid": 0.545, "rb_z_top": 0.935, "rb_upper_cut": 0.78, "rb_upper_pull": 0.04,
    "a_foot_y": -0.480, "c_foot_y": 1.640, "no_b_pillar": True, "c_pillar_w": 0.240,
    "hood_crown": 0.026, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.500], "mirror_mat": "Trim", "shut_line_ys": [-0.420, 0.620],
    "side_profile": [
        (-2.240, 0.195, 0.485, 0.735, 0.860, 0.915, 0.885),
        (-1.422, 0.178, 0.545, 0.840, 0.885, 0.935, 0.905),
        (-0.480, 0.175, 0.560, 0.888, 0.875, 0.930, 0.900),
        ( 0.620, 0.176, 0.575, 0.915, 0.878, 0.932, 0.902),
        ( 1.298, 0.188, 0.590, 0.938, 0.885, 0.935, 0.902),
        ( 2.260, 0.225, 0.545, 0.935, 0.855, 0.905, 0.872),
    ],
    "roof_pts": [
        (0.100, 1.352, 0.640, 0.070, 1.380),
        (0.540, 1.382, 0.652, 0.540, 1.407),
        (1.020, 1.348, 0.630, 1.040, 1.374),
    ],
    "grille": {"u_max": 0.46, "z_bot": 0.545, "z_top": 0.705, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.48, "z_bot": 0.245, "z_top": 0.365},
    "headlights": {"kind": "thin_slit", "u0": 0.50, "u1": 0.92, "z_bot": 0.560, "z_top": 0.680},
    "taillights": {"kind": "one_rect", "u0": 0.48, "u1": 0.92, "z_bot": 0.675, "z_top": 0.840},
    "cam_loc": (-4.25, -4.35, 1.42), "cam_tgt": (0.0, -0.05, 0.64), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("23", "Wildhorse", "Tier_C", SPEC, __file__)
