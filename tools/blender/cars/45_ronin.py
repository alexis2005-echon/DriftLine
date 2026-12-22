"""45 Ronin — Honda Civic Type R FK8, white 5-door fastback hatch, carbon wing, red accent lip, black wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Aggressive front chin splitter with signature FK8 RED accent lip
    mb.add_box((0.0, -2.12, 0.165), (1.62, 0.16, 0.030), "Trim", mirror_x=False)
    mb.add_box((0.0, -2.20, 0.165), (1.58, 0.036, 0.018), accent, mirror_x=False)
    # Dark side skirts with red accent pinstripe
    mb.add_box((0.910, 0.04, 0.175), (0.048, 1.88, 0.050), "Trim")
    mb.add_box((0.935, 0.04, 0.165), (0.016, 1.86, 0.016), accent)
    # Hood scoop vent
    mb.add_box((0.0, -1.58, 0.785), (0.42, 0.24, 0.042), "Grille_Dark", rot_euler=(0.14, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, -1.50, 0.798), (0.44, 0.18, 0.026), paint, rot_euler=(0.14, 0.0, 0.0), mirror_x=False)
    # Outer front bumper brake vents
    p_v = front_pt(0.76, 0.305)
    mb.add_box((p_v[0], p_v[1] - 0.014, p_v[2]), (0.20, 0.045, 0.155), "Grille_Dark", rot_euler=(0.0, 0.0, 0.30))
    # Front fender vertical vent blade behind front wheel arch
    mb.add_box((0.928, -0.84, 0.625), (0.022, 0.075, 0.220), "Grille_Dark")
    # Big Type R carbon rear wing with tall sculpted endplates
    mb.add_box((0.0, 2.08, 1.245), (1.46, 0.24, 0.038), "Trim", rot_euler=(0.05, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.72, 2.06, 1.155), (0.036, 0.28, 0.240), paint, rot_euler=(-0.10, 0.0, 0.0))
    mb.add_box((0.52, 2.05, 1.135), (0.032, 0.16, 0.210), "Trim")
    # Wide flared fender upper lips
    f_ys = (-1.62, -1.32, -1.02)
    for i in range(len(f_ys) - 1):
        y0, y1 = f_ys[i], f_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        mb.add_quad((p0[5], y0, p0[2] - 0.06), (p1[5], y1, p1[2] - 0.06), (p1[5] - 0.03, y1, p1[2] + 0.018), (p0[5] - 0.03, y0, p0[2] + 0.018), paint)


SPEC = {
    "length": 4.557, "width": 1.877, "height": 1.434, "wheelbase": 2.700, "front_overhang": 0.960,
    "wheel_r": 0.340, "rim_r": 0.246, "tire_w": 0.245, "track_f": 1.59, "track_r": 1.60,
    "arch_r": 0.376, "arch_z": 0.346, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "ECECE6", "paint_metallic": 0.16, "paint_roughness": 0.26,
    "accent_hex": "D62822", "accent_roughness": 0.36,  # signature FK8 red lip!
    "rim_hex": "1A1C20", "rim_metallic": 0.50, "rim_roughness": 0.32,
    "fb_hw": 0.875, "fb_sweep": 0.26, "fb_pow": 1.58, "fb_belly": 0.034,
    "fb_z_bot": 0.175, "fb_z_mid": 0.440, "fb_z_top": 0.655, "fb_upper_cut": 0.50, "fb_upper_pull": 0.12,
    "rb_hw": 0.865, "rb_sweep": 0.22, "rb_pow": 1.66, "rb_belly": 0.028,
    "rb_z_bot": 0.215, "rb_z_mid": 0.570, "rb_z_top": 0.985, "rb_upper_cut": 0.80, "rb_upper_pull": 0.06,
    "a_foot_y": -0.780, "b_pillar_y": 0.220, "c_foot_y": 1.980, "c_pillar_w": 0.175, "c_win_end_y": 1.480,
    "rail_drop": 0.038, "a_pillar_w": 0.058,
    "hood_crown": 0.022, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.180, 1.020], "shut_line_ys": [-0.680, 0.220, 1.160],
    "side_profile": [
        (-2.018, 0.175, 0.440, 0.655, 0.865, 0.918, 0.885),
        (-1.318, 0.158, 0.530, 0.805, 0.905, 0.948, 0.915),
        (-0.780, 0.155, 0.560, 0.870, 0.892, 0.938, 0.906),
        ( 0.220, 0.158, 0.590, 0.925, 0.895, 0.940, 0.908),
        ( 1.382, 0.175, 0.625, 0.980, 0.918, 0.958, 0.924),
        ( 2.058, 0.215, 0.570, 0.985, 0.862, 0.912, 0.878),
    ],
    # Long low fastback hatch roof sloping cleanly into the tail
    "roof_pts": [
        (-0.080, 1.368, 0.655, -0.115, 1.398),
        ( 0.280, 1.406, 0.668,  0.280, 1.434),
        ( 0.680, 1.394, 0.660,  0.690, 1.422),
        ( 1.080, 1.334, 0.635,  1.095, 1.362),
        ( 1.440, 1.224, 0.600,  1.465, 1.250),
        ( 1.740, 1.085, 0.565,  1.765, 1.112),
    ],
    "grille": {"u_max": 0.48, "z_bot": 0.505, "z_top": 0.625, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.50, "z_bot": 0.205, "z_top": 0.365},
    "headlights": {"kind": "twin_round", "u0": 0.50, "u1": 0.92, "z_bot": 0.520, "z_top": 0.625},
    "taillights": {"kind": "three_square_dots", "u0": 0.48, "u1": 0.92, "z_bot": 0.720, "z_top": 0.865},
    "cam_loc": (-4.05, -4.25, 1.24), "cam_tgt": (0.0, -0.05, 0.66), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("45", "Ronin", "Tier_A", SPEC, __file__)
