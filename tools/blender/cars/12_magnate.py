"""12 Magnate — Chrysler 300C (2006), black sedan, high beltline, big chrome mesh grille."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Big upright bright chrome outer bezel frame around massive mesh grille!
    mb.add_box((0.0, -2.478, 0.755), (0.86, 0.04, 0.036), "Rim", mirror_x=False)
    mb.add_box((0.0, -2.495, 0.388), (0.76, 0.04, 0.032), "Rim", mirror_x=False)
    mb.add_box((0.415, -2.470, 0.575), (0.036, 0.04, 0.38), "Rim")
    # Chrome bumper horizontal accent strips beside grille
    mb.add_box((0.68, -2.38, 0.495), (0.34, 0.03, 0.030), "Rim", rot_euler=(0.0, 0.0, 0.24))
    # Subtle side chrome door moulding strip
    mb.add_box((0.915, 0.05, 0.555), (0.016, 1.98, 0.022), "Rim")
    # Small outer fog light recesses
    mb.add_disc((0.56, -2.40, 0.275), -1.0, 0.048, 8, "Trim", thickness=0.018, rot_z=0.22)
    mb.add_disc((0.56, -2.41, 0.275), -1.0, 0.032, 8, "Head_Lamp", thickness=0.012, rot_z=0.22)


SPEC = {
    "length": 4.999, "width": 1.880, "height": 1.483, "wheelbase": 3.048, "front_overhang": 0.945,
    "wheel_r": 0.363, "rim_r": 0.228, "tire_w": 0.225, "track_f": 1.60, "track_r": 1.61,
    "arch_r": 0.402, "arch_z": 0.370, "sill_z": 0.175,
    "wheel_sides": 16, "wheel_style": "5_spoke",
    "paint_hex": "15171B", "paint_metallic": 0.36, "paint_roughness": 0.28,
    "rim_hex": "D4D7DB", "rim_metallic": 0.80, "rim_roughness": 0.24,
    # Signature high-beltline, slab-sided, chopped-greenhouse 300C!
    "fb_hw": 0.885, "fb_sweep": 0.14, "fb_pow": 1.85, "fb_belly": 0.026,
    "fb_z_bot": 0.195, "fb_z_mid": 0.495, "fb_z_top": 0.785, "fb_upper_cut": 0.70, "fb_upper_pull": 0.05,
    "rb_hw": 0.880, "rb_sweep": 0.12, "rb_pow": 1.90, "rb_belly": 0.024,
    "rb_z_bot": 0.235, "rb_z_mid": 0.560, "rb_z_top": 0.985, "rb_upper_cut": 0.84, "rb_upper_pull": 0.05,
    "a_foot_y": -0.780, "b_pillar_y": 0.280, "c_foot_y": 1.540, "c_pillar_w": 0.210,
    "hood_crown": 0.024, "deck_crown": 0.018, "side_strip": False,
    "door_handle_ys": [0.120, 1.060], "handle_mat": "Rim", "shut_line_ys": [-0.720, 0.280, 1.240],
    "side_profile": [
        (-2.340, 0.195, 0.495, 0.785, 0.880, 0.925, 0.895),
        (-1.555, 0.178, 0.565, 0.915, 0.895, 0.940, 0.912),
        (-0.780, 0.175, 0.585, 0.985, 0.890, 0.940, 0.910),
        ( 0.280, 0.176, 0.600, 1.005, 0.890, 0.940, 0.910),
        ( 1.490, 0.190, 0.615, 1.025, 0.895, 0.938, 0.905),
        ( 2.360, 0.235, 0.560, 0.985, 0.870, 0.915, 0.880),
    ],
    "roof_pts": [
        (-0.080, 1.428, 0.680, -0.105, 1.458),
        ( 0.360, 1.458, 0.692,  0.360, 1.483),
        ( 0.880, 1.442, 0.680,  0.880, 1.468),
        ( 1.220, 1.404, 0.652,  1.245, 1.430),
    ],
    # Massive signature upright mesh grille!
    "grille": {"u_max": 0.45, "z_bot": 0.390, "z_top": 0.755, "mat": "Rim", "slat_mat": "Grille_Dark", "bars_vert": 7},
    "lower_intake": {"u_max": 0.46, "z_bot": 0.230, "z_top": 0.340},
    "headlights": {"kind": "wide_rect", "u0": 0.50, "u1": 0.92, "z_bot": 0.565, "z_top": 0.735},
    "taillights": {"kind": "l_shape", "u0": 0.54, "u1": 0.92, "z_bot": 0.690, "z_top": 0.910},
    "cam_loc": (-4.45, -4.75, 1.28), "cam_tgt": (0.0, -0.10, 0.68), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("12", "Magnate", "Tier_D", SPEC, __file__)
