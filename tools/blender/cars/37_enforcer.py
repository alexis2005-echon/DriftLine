"""37 Enforcer — Dodge Charger (2010) red sedan, sloping C-pillar, crosshair grille."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Iconic bright chrome Dodge CROSSHAIR grille (center vertical + horizontal bar!)
    mb.add_box((0.0, -2.532, 0.625), (0.042, 0.032, 0.245), "Rim", mirror_x=False)
    mb.add_box((0.0, -2.532, 0.625), (0.76, 0.032, 0.036), "Rim", mirror_x=False)
    mb.add_box((0.0, -2.525, 0.742), (0.78, 0.032, 0.026), "Rim", mirror_x=False)
    mb.add_box((0.0, -2.525, 0.508), (0.74, 0.032, 0.026), "Rim", mirror_x=False)
    # Round fog lamps
    mb.add_disc((0.58, -2.44, 0.285), -1.0, 0.046, 8, "Head_Lamp", thickness=0.014, rot_z=0.22)


SPEC = {
    "length": 5.082, "width": 1.892, "height": 1.478, "wheelbase": 3.048, "front_overhang": 0.995,
    "wheel_r": 0.352, "rim_r": 0.222, "tire_w": 0.225, "track_f": 1.60, "track_r": 1.60,
    "arch_r": 0.390, "arch_z": 0.358, "sill_z": 0.175,
    "wheel_sides": 14, "wheel_style": "5_spoke", "fender_swell": False, "bumper_belly_boost": 0.0,
    "paint_hex": "BC1E22", "paint_metallic": 0.34, "paint_roughness": 0.30,
    "rim_hex": "D4D7DA",
    "fb_hw": 0.885, "fb_sweep": 0.18, "fb_pow": 1.80, "fb_belly": 0.028,
    "fb_z_bot": 0.195, "fb_z_mid": 0.485, "fb_z_top": 0.765, "fb_upper_cut": 0.66, "fb_upper_pull": 0.06,
    "rb_hw": 0.880, "rb_sweep": 0.15, "rb_pow": 1.85, "rb_belly": 0.026,
    "rb_z_bot": 0.230, "rb_z_mid": 0.550, "rb_z_top": 0.965, "rb_upper_cut": 0.82, "rb_upper_pull": 0.05,
    "a_foot_y": -0.780, "b_pillar_y": 0.280, "c_foot_y": 1.640, "c_pillar_w": 0.230,
    "hood_crown": 0.024, "deck_crown": 0.016,
    "door_handle_ys": [0.140, 1.060], "shut_line_ys": [-0.720, 0.280, 1.240],
    "side_profile": [
        (-2.360, 0.195, 0.485, 0.765, 0.875, 0.925, 0.895),
        (-1.546, 0.178, 0.555, 0.895, 0.895, 0.942, 0.912),
        (-0.780, 0.175, 0.575, 0.965, 0.890, 0.942, 0.910),
        ( 0.280, 0.176, 0.590, 0.985, 0.890, 0.942, 0.910),
        ( 1.502, 0.190, 0.605, 1.005, 0.895, 0.940, 0.905),
        ( 2.390, 0.230, 0.550, 0.965, 0.870, 0.915, 0.880),
    ],
    "roof_pts": [
        (-0.080, 1.422, 0.675, -0.105, 1.452),
        ( 0.360, 1.452, 0.688,  0.360, 1.478),
        ( 0.920, 1.430, 0.672,  0.925, 1.455),
        ( 1.320, 1.355, 0.635,  1.340, 1.380),
    ],
    "grille": {"u_max": 0.42, "z_bot": 0.510, "z_top": 0.740, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.48, "z_bot": 0.235, "z_top": 0.355},
    "headlights": {"kind": "twin_round", "u0": 0.46, "u1": 0.92, "z_bot": 0.560, "z_top": 0.710},
    "taillights": {"kind": "three_square_dots", "u0": 0.48, "u1": 0.92, "z_bot": 0.695, "z_top": 0.855},
    "cam_loc": (4.45, -4.75, 1.24), "cam_tgt": (0.0, -0.05, 0.66), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("37", "Enforcer", "Tier_B", SPEC, __file__)
