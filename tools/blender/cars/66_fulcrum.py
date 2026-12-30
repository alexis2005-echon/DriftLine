"""66 Fulcrum — McLaren P1, silver teardrop hypercar, black wheels, large side intakes, low active rear wing."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Large dark sculpted door side intakes
    mb.add_box((0.945, 0.48, 0.455), (0.040, 0.68, 0.240), "Carbon", rot_euler=(-0.10, 0.0, 0.0))
    # Active rear wing in low cruising position on twin struts
    mb.add_box((0.0, 2.18, 0.995), (1.48, 0.24, 0.036), "Carbon", rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.46, 2.14, 0.935), (0.042, 0.14, 0.115), "Carbon")
    # Low carbon front splitter + side skirts + rear diffuser
    mb.add_box((0.0, -2.06, 0.148), (1.38, 0.12, 0.024), "Carbon", mirror_x=False)
    mb.add_box((0.935, 0.02, 0.155), (0.048, 1.92, 0.042), "Carbon")
    mb.add_box((0.0, 2.22, 0.220), (1.52, 0.12, 0.150), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.588, "width": 1.946, "height": 1.188, "wheelbase": 2.670, "front_overhang": 0.985,
    "wheel_r": 0.340, "rim_r": 0.246, "tire_w": 0.275, "track_f": 1.66, "track_r": 1.68,
    "arch_r": 0.376, "arch_z": 0.348, "sill_z": 0.142,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "ADB3B8", "paint_metallic": 0.48, "paint_roughness": 0.22,  # Supernova Silver
    "use_carbon": True, "roof_mat": "Carbon",
    "rim_hex": "1A1C20", "rim_metallic": 0.56, "rim_roughness": 0.32,
    "fb_hw": 0.895, "fb_sweep": 0.32, "fb_pow": 1.50, "fb_belly": 0.028,
    "fb_z_bot": 0.152, "fb_z_mid": 0.370, "fb_z_top": 0.525, "fb_upper_cut": 0.42, "fb_upper_pull": 0.11,
    "rb_hw": 0.915, "rb_sweep": 0.24, "rb_pow": 1.64, "rb_belly": 0.028,
    "rb_z_bot": 0.200, "rb_z_mid": 0.525, "rb_z_top": 0.880, "rb_upper_cut": 0.72, "rb_upper_pull": 0.09,
    "a_foot_y": -0.820, "c_foot_y": 1.080, "no_b_pillar": True, "c_pillar_w": 0.215, "c_win_end_y": 0.660,
    "a_pillar_w": 0.062, "rail_drop": 0.036,
    "hood_crown": 0.020, "deck_crown": 0.018, "side_strip": False,
    "door_handle_ys": [0.320], "shut_line_ys": [-0.660, 0.480],
    "side_profile": [
        (-1.974, 0.152, 0.370, 0.525, 0.885, 0.935, 0.902),
        (-1.309, 0.144, 0.445, 0.680, 0.928, 0.972, 0.940),
        (-0.560, 0.142, 0.480, 0.755, 0.915, 0.958, 0.928),
        ( 0.480, 0.145, 0.510, 0.795, 0.905, 0.948, 0.918),
        ( 1.361, 0.165, 0.555, 0.880, 0.942, 0.980, 0.950),
        ( 2.054, 0.200, 0.525, 0.880, 0.895, 0.938, 0.908),
    ],
    "roof_pts": [
        (-0.140, 1.150, 0.565, -0.165, 1.178),
        ( 0.280, 1.162, 0.572,  0.280, 1.188),
        ( 0.760, 1.116, 0.545,  0.775, 1.142),
    ],
    "lower_intake": {"u_max": 0.62, "z_bot": 0.172, "z_top": 0.335},
    "headlights": {"kind": "twin_round", "u0": 0.54, "u1": 0.92, "z_bot": 0.425, "z_top": 0.515},
    "taillights": {"kind": "three_square_dots", "u0": 0.48, "u1": 0.92, "z_bot": 0.690, "z_top": 0.805},
    "cam_loc": (4.25, -4.35, 1.00), "cam_tgt": (0.0, -0.05, 0.50), "cam_lens": 45.0,
    "diffuser_fins": 5, "coat_weight": 0.92, "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("66", "Fulcrum", "Tier_S", SPEC, __file__)
