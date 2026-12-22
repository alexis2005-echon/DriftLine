"""10 Touge — Toyota AE86 Trueno hatch, black, gold 5-spoke wheels, closed pop-ups, small ducktail."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Closed pop-up lids on front wedge nose
    mb.add_box((0.52, -1.86, 0.635), (0.28, 0.22, 0.022), paint, rot_euler=(0.14, 0.0, 0.04))
    mb.add_box((0.52, -1.97, 0.625), (0.28, 0.014, 0.014), "Trim", rot_euler=(0.0, 0.0, 0.04))
    # Small subtle ducktail rear lip spoiler on hatchback edge
    mb.add_box((0.0, 1.98, 0.945), (1.36, 0.14, 0.068), paint, rot_euler=(-0.38, 0.0, 0.0), mirror_x=False)
    # Chunky crisp protruding front & rear AE86 bumpers
    mb.add_box((0.0, -2.095, 0.375), (1.58, 0.11, 0.155), paint, mirror_x=False)
    mb.add_box((0.0,  2.095, 0.395), (1.56, 0.11, 0.155), paint, mirror_x=False)
    # Black side skirts & subtle side bumper trim
    mb.add_box((0.802, -0.02, 0.185), (0.040, 1.72, 0.055), "Trim")
    # Classic small rear wiper on hatch glass
    mb.add_box((0.12, 1.48, 1.09), (0.34, 0.016, 0.014), "Trim", rot_euler=(-0.45, 0.0, 0.25), mirror_x=False)


SPEC = {
    "length": 4.210, "width": 1.625, "height": 1.335, "wheelbase": 2.400, "front_overhang": 0.875,
    "wheel_r": 0.289, "rim_r": 0.182, "tire_w": 0.185, "track_f": 1.42, "track_r": 1.41,
    "arch_r": 0.326, "arch_z": 0.296, "sill_z": 0.155,
    "wheel_sides": 15, "wheel_style": "5_spoke",
    "paint_hex": "181B1F", "paint_metallic": 0.34, "paint_roughness": 0.28,
    "rim_hex": "C49A3A", "rim_metallic": 0.72, "rim_roughness": 0.30,  # iconic gold wheels!
    "fb_hw": 0.775, "fb_sweep": 0.06, "fb_pow": 2.1, "fb_belly": 0.018,
    "fb_z_bot": 0.195, "fb_z_mid": 0.450, "fb_z_top": 0.635, "fb_upper_cut": 0.56, "fb_upper_pull": 0.04,
    "rb_hw": 0.770, "rb_sweep": 0.05, "rb_pow": 2.1, "rb_belly": 0.016,
    "rb_z_bot": 0.215, "rb_z_mid": 0.505, "rb_z_top": 0.895, "rb_upper_cut": 0.76, "rb_upper_pull": 0.03,
    "a_foot_y": -0.680, "b_pillar_y": 0.240, "c_foot_y": 1.760, "c_pillar_w": 0.195, "c_win_end_y": 1.240,
    "hood_crown": 0.014, "deck_crown": 0.012,
    "door_handle_ys": [0.100], "shut_line_ys": [-0.620, 0.280],
    "side_profile": [
        (-2.040, 0.195, 0.450, 0.635, 0.760, 0.800, 0.780),
        (-1.230, 0.158, 0.510, 0.790, 0.780, 0.812, 0.795),
        (-0.680, 0.155, 0.520, 0.835, 0.778, 0.812, 0.795),
        ( 0.240, 0.156, 0.530, 0.858, 0.778, 0.812, 0.795),
        ( 1.200, 0.168, 0.545, 0.878, 0.780, 0.812, 0.792),
        ( 2.040, 0.215, 0.505, 0.895, 0.760, 0.795, 0.775),
    ],
    "roof_pts": [
        (-0.080, 1.288, 0.595, -0.105, 1.314),
        ( 0.340, 1.312, 0.605,  0.340, 1.335),
        ( 0.820, 1.295, 0.592,  0.835, 1.318),
    ],
    "lower_intake": {"u_max": 0.46, "z_bot": 0.220, "z_top": 0.320},
    "headlights": {"kind": "thin_slit", "u0": 0.46, "u1": 0.90, "z_bot": 0.510, "z_top": 0.585},
    "taillights": {"kind": "twin_round", "u0": 0.46, "u1": 0.92, "z_bot": 0.625, "z_top": 0.785},
    "cam_loc": (3.95, -4.05, 1.92), "cam_tgt": (0.0, -0.02, 0.60), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("10", "Touge", "Tier_D", SPEC, __file__)
