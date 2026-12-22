"""22 Highball — Pontiac GTO (2004) silver coupe, twin hood vents, lip spoiler, split grille."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature GTO TWIN HOOD SCOOPS / VENTS!
    mb.add_box((0.28, -1.62, 0.748), (0.24, 0.34, 0.036), paint, rot_euler=(0.14, 0.0, 0.0))
    mb.add_box((0.28, -1.795, 0.742), (0.20, 0.028, 0.026), "Grille_Dark")
    # Signature SPLIT TWIN KIDNEY-LIKE PONTIAC GRILLE!
    mb.add_box((0.205, -2.388, 0.582), (0.29, 0.036, 0.145), "Grille_Dark", rot_euler=(0.06, 0.0, 0.06))
    # Rear deck wing / lip spoiler
    mb.add_box((0.0, 2.26, 1.005), (1.38, 0.18, 0.042), paint, rot_euler=(0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.64, 2.24, 0.960), (0.046, 0.16, 0.095), paint)
    # Round bumper fog lights
    mb.add_disc((0.58, -2.28, 0.295), -1.0, 0.048, 8, "Trim", thickness=0.016, rot_z=0.22)
    mb.add_disc((0.58, -2.29, 0.295), -1.0, 0.030, 8, "Head_Lamp", thickness=0.012, rot_z=0.22)


SPEC = {
    "length": 4.821, "width": 1.842, "height": 1.394, "wheelbase": 2.789, "front_overhang": 0.945,
    "wheel_r": 0.326, "rim_r": 0.218, "tire_w": 0.235, "track_f": 1.56, "track_r": 1.58,
    "arch_r": 0.364, "arch_z": 0.332, "sill_z": 0.165,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "BCC2C8", "paint_metallic": 0.46, "paint_roughness": 0.30,
    "rim_hex": "D4D7DA",
    "fb_hw": 0.855, "fb_sweep": 0.24, "fb_pow": 1.68, "fb_belly": 0.030,
    "fb_z_bot": 0.185, "fb_z_mid": 0.455, "fb_z_top": 0.675, "fb_upper_cut": 0.54, "fb_upper_pull": 0.10,
    "rb_hw": 0.850, "rb_sweep": 0.18, "rb_pow": 1.78, "rb_belly": 0.028,
    "rb_z_bot": 0.215, "rb_z_mid": 0.525, "rb_z_top": 0.925, "rb_upper_cut": 0.76, "rb_upper_pull": 0.06,
    "a_foot_y": -0.780, "c_foot_y": 1.660, "no_b_pillar": True, "c_pillar_w": 0.200,
    "hood_crown": 0.024, "deck_crown": 0.016,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.700, 0.520],
    "side_profile": [
        (-2.170, 0.185, 0.455, 0.675, 0.845, 0.900, 0.868),
        (-1.465, 0.168, 0.530, 0.820, 0.875, 0.920, 0.888),
        (-0.780, 0.165, 0.545, 0.878, 0.868, 0.918, 0.888),
        ( 0.520, 0.168, 0.565, 0.908, 0.868, 0.920, 0.888),
        ( 1.324, 0.180, 0.580, 0.935, 0.872, 0.920, 0.885),
        ( 2.230, 0.215, 0.525, 0.925, 0.840, 0.890, 0.855),
    ],
    "roof_pts": [
        (0.060, 1.342, 0.635, 0.030, 1.370),
        (0.520, 1.370, 0.645, 0.520, 1.394),
        (1.060, 1.342, 0.625, 1.075, 1.368),
    ],
    "lower_intake": {"u_max": 0.48, "z_bot": 0.235, "z_top": 0.365},
    "headlights": {"kind": "twin_round", "u0": 0.46, "u1": 0.90, "z_bot": 0.525, "z_top": 0.655},
    "taillights": {"kind": "stacked_bars", "u0": 0.48, "u1": 0.92, "z_bot": 0.680, "z_top": 0.850},
    "cam_loc": (4.35, -4.55, 1.24), "cam_tgt": (0.0, -0.05, 0.62), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("22", "Highball", "Tier_C", SPEC, __file__)
