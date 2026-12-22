"""49 Duelist — Aston Martin V12 Vantage 2012, silver short GT coupe, hood vents, side strakes."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Four dark V12 hood vent louvers (2 per side, flush along sloping hood)
    mb.add_box((0.29, -1.24, 0.788), (0.19, 0.26, 0.018), "Grille_Dark", rot_euler=(0.155, 0.0, -0.05))
    mb.add_box((0.27, -0.90, 0.840), (0.20, 0.24, 0.018), "Grille_Dark", rot_euler=(0.135, 0.0, -0.05))
    # Signature Aston side fender vent + bright horizontal strake behind front wheel
    mb.add_box((0.928, -0.78, 0.620), (0.024, 0.28, 0.062), "Grille_Dark")
    mb.add_box((0.938, -0.78, 0.622), (0.014, 0.30, 0.014), "Rim")
    # Pronounced muscular rear haunch shoulder contour
    mb.add_box((0.900, 1.32, 0.770), (0.065, 0.82, 0.110), paint, rot_euler=(-0.03, 0.08, -0.04))
    # Subtle lower front splitter + dark side skirt blades
    mb.add_box((0.0, -2.02, 0.160), (1.36, 0.14, 0.026), "Trim", mirror_x=False)
    mb.add_box((0.910, -0.04, 0.168), (0.044, 1.72, 0.040), paint)
    # Compact rear ducktail lip on short rounded tail
    mb.add_box((0.0, 2.08, 0.900), (1.42, 0.12, 0.038), paint, rot_euler=(0.24, 0.0, 0.0), mirror_x=False)
    # Rear lower diffuser apron + twin exhaust tips
    mb.add_box((0.0, 2.13, 0.225), (1.28, 0.09, 0.115), "Trim", mirror_x=False)
    mb.add_disc((0.52, 2.18, 0.225), 1.0, 0.040, 8, "Rim", thickness=0.05)


SPEC = {
    "length": 4.385, "width": 1.865, "height": 1.255, "wheelbase": 2.600, "front_overhang": 0.855,
    "wheel_r": 0.340, "rim_r": 0.244, "tire_w": 0.255, "track_f": 1.59, "track_r": 1.61,
    "arch_r": 0.376, "arch_z": 0.348, "sill_z": 0.152,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "8E9399", "paint_metallic": 0.44, "paint_roughness": 0.26,  # Tungsten Silver
    "rim_hex": "C8CCD2", "rim_metallic": 0.72, "rim_roughness": 0.22,
    "fb_hw": 0.865, "fb_sweep": 0.28, "fb_pow": 1.55, "fb_belly": 0.032,
    "fb_z_bot": 0.165, "fb_z_mid": 0.415, "fb_z_top": 0.620, "fb_upper_cut": 0.49, "fb_upper_pull": 0.11,
    "rb_hw": 0.865, "rb_sweep": 0.24, "rb_pow": 1.65, "rb_belly": 0.032,
    "rb_z_bot": 0.195, "rb_z_mid": 0.505, "rb_z_top": 0.878, "rb_upper_cut": 0.70, "rb_upper_pull": 0.09,
    "a_foot_y": -0.440, "c_foot_y": 1.520, "no_b_pillar": True, "c_pillar_w": 0.205, "c_win_end_y": 1.180,
    "a_pillar_w": 0.068, "rail_drop": 0.042,
    "hood_crown": 0.030, "deck_crown": 0.022, "side_strip": False,
    "door_handle_ys": [0.460], "shut_line_ys": [-0.520, 0.580],
    "side_profile": [
        (-1.912, 0.165, 0.415, 0.620, 0.855, 0.905, 0.870),
        (-1.338, 0.155, 0.495, 0.768, 0.892, 0.935, 0.902),
        (-0.440, 0.152, 0.530, 0.858, 0.878, 0.922, 0.892),
        ( 0.520, 0.155, 0.555, 0.882, 0.882, 0.926, 0.896),
        ( 1.262, 0.168, 0.585, 0.910, 0.905, 0.946, 0.915),
        ( 1.952, 0.195, 0.505, 0.878, 0.855, 0.900, 0.868),
    ],
    # Low curved GT roof set far back over compact cabin
    "roof_pts": [
        (0.140, 1.202, 0.635, 0.115, 1.232),
        (0.560, 1.228, 0.642, 0.560, 1.255),
        (1.060, 1.186, 0.618, 1.078, 1.214),
    ],
    # Iconic wide Aston slatted grille + lower intake
    "grille": {"u_max": 0.54, "z_bot": 0.255, "z_top": 0.445, "mat": "Grille_Dark", "slats": [0.22, 0.42, 0.62, 0.82], "slat_mat": "Rim"},
    "lower_intake": {"u_max": 0.58, "z_bot": 0.178, "z_top": 0.242},
    # Exact light layout per prompt
    "headlights": {"kind": "twin_round", "u0": 0.54, "u1": 0.93, "z_bot": 0.490, "z_top": 0.595},
    "taillights": {"kind": "three_square_dots", "u0": 0.48, "u1": 0.92, "z_bot": 0.660, "z_top": 0.785},
    "cam_loc": (-3.85, -3.95, 1.08), "cam_tgt": (0.0, -0.05, 0.56), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("49", "Duelist", "Tier_A", SPEC, __file__)
