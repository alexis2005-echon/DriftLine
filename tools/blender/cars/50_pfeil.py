"""50 Pfeil — Porsche 911 GT3 (997), dark grey rear-engine coupe, big rear wing, grey wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Subtle sculpted front fender humps flanking the low recessed hood (flush, not blocky!)
    mb.add_box((0.685, -1.34, 0.692), (0.24, 0.86, 0.056), paint, rot_euler=(0.165, 0.0, -0.03))
    # GT3 nose upper cooling vent slit tucked flush ahead of hood
    mb.add_box((0.0, -2.06, 0.545), (0.68, 0.05, 0.026), "Grille_Dark", rot_euler=(0.24, 0.0, 0.0), mirror_x=False)
    # Wide flared rear haunches
    mb.add_box((0.885, 1.12, 0.695), (0.068, 0.86, 0.140), paint, rot_euler=(-0.02, 0.06, -0.04))
    # Big GT3 rear wing on swept uprights
    mb.add_box((0.0, 2.04, 1.072), (1.36, 0.24, 0.042), paint, rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.68, 2.04, 1.080), (0.026, 0.28, 0.088), "Trim")
    mb.add_box((0.50, 1.98, 0.960), (0.046, 0.22, 0.220), paint, rot_euler=(0.18, 0.0, 0.0))
    # Front GT3 lower lip splitter + corner bumper intake vents tucked flush
    mb.add_box((0.0, -2.05, 0.156), (1.36, 0.14, 0.028), "Trim", mirror_x=False)
    mb.add_box((0.53, -2.02, 0.268), (0.30, 0.05, 0.112), "Grille_Dark", rot_euler=(0.0, 0.0, 0.28))
    # Center twin exhaust tips + rear lower diffuser trim
    mb.add_box((0.0, 2.18, 0.215), (0.98, 0.08, 0.105), "Trim", mirror_x=False)
    mb.add_disc((0.09, 2.22, 0.225), 1.0, 0.036, 8, "Rim", thickness=0.05)


SPEC = {
    "length": 4.460, "width": 1.852, "height": 1.280, "wheelbase": 2.355, "front_overhang": 1.005,
    "wheel_r": 0.335, "rim_r": 0.242, "tire_w": 0.245, "track_f": 1.56, "track_r": 1.60,
    "arch_r": 0.370, "arch_z": 0.342, "sill_z": 0.148,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "4B4F54", "paint_metallic": 0.42, "paint_roughness": 0.26,  # Meteor Grey
    "rim_hex": "7C8086", "rim_metallic": 0.68, "rim_roughness": 0.26,    # grey wheels
    "fb_hw": 0.855, "fb_sweep": 0.29, "fb_pow": 1.55, "fb_belly": 0.034,
    "fb_z_bot": 0.160, "fb_z_mid": 0.390, "fb_z_top": 0.560, "fb_upper_cut": 0.44, "fb_upper_pull": 0.12,
    "rb_hw": 0.865, "rb_sweep": 0.25, "rb_pow": 1.62, "rb_belly": 0.036,
    "rb_z_bot": 0.195, "rb_z_mid": 0.495, "rb_z_top": 0.840, "rb_upper_cut": 0.66, "rb_upper_pull": 0.10,
    "a_foot_y": -0.680, "c_foot_y": 1.720, "no_b_pillar": True, "c_pillar_w": 0.185, "c_win_end_y": 1.020,
    "a_pillar_w": 0.064, "rail_drop": 0.040,
    "hood_crown": -0.030, "deck_crown": 0.018, "side_strip": False,
    "door_handle_ys": [0.320], "shut_line_ys": [-0.600, 0.440],
    "side_profile": [
        (-1.940, 0.160, 0.390, 0.560, 0.840, 0.892, 0.858),
        (-1.225, 0.150, 0.470, 0.720, 0.878, 0.922, 0.888),
        (-0.680, 0.148, 0.505, 0.802, 0.865, 0.910, 0.878),
        ( 0.280, 0.150, 0.535, 0.845, 0.870, 0.916, 0.886),
        ( 1.130, 0.165, 0.575, 0.895, 0.906, 0.946, 0.918),
        ( 1.980, 0.195, 0.495, 0.840, 0.855, 0.902, 0.868),
    ],
    # Iconic continuous 911 roofline sloping smoothly down toward the rear bumper
    "roof_pts": [
        (-0.140, 1.215, 0.618, -0.170, 1.244),
        ( 0.280, 1.252, 0.625,  0.280, 1.280),
        ( 0.820, 1.175, 0.605,  0.835, 1.202),
        ( 1.320, 1.028, 0.578,  1.335, 1.052),
    ],
    "lower_intake": {"u_max": 0.46, "z_bot": 0.185, "z_top": 0.335},
    # Exact light layout per prompt
    "headlights": {"kind": "wide_rect", "u0": 0.52, "u1": 0.90, "z_bot": 0.440, "z_top": 0.545},
    "taillights": {"kind": "twin_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.630, "z_top": 0.760},
    "cam_loc": (-4.10, -4.25, 1.92), "cam_tgt": (0.0, -0.05, 0.56), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("50", "Pfeil", "Tier_A", SPEC, __file__)
