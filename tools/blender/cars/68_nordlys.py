"""68 Nordlys — Koenigsegg Agera, red bubble canopy hypercar, carbon rear wing on posts, black wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature carbon center hood accent strip
    mb.add_box((0.0, -1.46, 0.640), (0.34, 1.02, 0.016), "Carbon", rot_euler=(0.13, 0.0, 0.0), mirror_x=False)
    # Large swept side intake carved behind door
    mb.add_box((0.975, 0.64, 0.420), (0.036, 0.58, 0.230), "Carbon", rot_euler=(-0.12, 0.0, 0.0))
    # Carbon rear wing on twin posts + endplates
    mb.add_box((0.0, 2.08, 1.085), (1.56, 0.24, 0.038), "Carbon", rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.78, 2.08, 1.090), (0.026, 0.28, 0.095), "Carbon")
    mb.add_box((0.50, 2.04, 0.960), (0.044, 0.16, 0.240), "Carbon", rot_euler=(0.12, 0.0, 0.0))
    # Carbon front splitter + side skirts + rear diffuser
    mb.add_box((0.0, -1.96, 0.145), (1.38, 0.12, 0.024), "Carbon", mirror_x=False)
    mb.add_box((0.960, 0.02, 0.152), (0.048, 1.88, 0.042), "Carbon")
    mb.add_box((0.0, 2.12, 0.220), (1.54, 0.10, 0.145), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.293, "width": 1.996, "height": 1.120, "wheelbase": 2.662, "front_overhang": 0.855,
    "wheel_r": 0.340, "rim_r": 0.246, "tire_w": 0.285, "track_f": 1.70, "track_r": 1.72,
    "arch_r": 0.376, "arch_z": 0.348, "sill_z": 0.138,
    "wheel_sides": 16, "wheel_style": "5_spoke",
    "paint_hex": "D42218", "paint_metallic": 0.30, "paint_roughness": 0.20,
    "use_carbon": True,
    "rim_hex": "1A1C20", "rim_metallic": 0.56, "rim_roughness": 0.32,
    "fb_hw": 0.920, "fb_sweep": 0.32, "fb_pow": 1.48, "fb_belly": 0.028,
    "fb_z_bot": 0.148, "fb_z_mid": 0.355, "fb_z_top": 0.505, "fb_upper_cut": 0.40, "fb_upper_pull": 0.10,
    "rb_hw": 0.935, "rb_sweep": 0.24, "rb_pow": 1.62, "rb_belly": 0.028,
    "rb_z_bot": 0.195, "rb_z_mid": 0.505, "rb_z_top": 0.840, "rb_upper_cut": 0.68, "rb_upper_pull": 0.08,
    "a_foot_y": -0.820, "c_foot_y": 1.060, "no_b_pillar": True, "c_pillar_w": 0.215, "c_win_end_y": 0.640,
    "a_pillar_w": 0.060, "rail_drop": 0.032,
    "hood_crown": 0.018, "deck_crown": 0.016, "side_strip": False,
    "door_handle_ys": [0.300], "shut_line_ys": [-0.660, 0.460],
    "side_profile": [
        (-1.827, 0.148, 0.355, 0.505, 0.905, 0.955, 0.922),
        (-1.292, 0.140, 0.430, 0.660, 0.945, 0.992, 0.958),
        (-0.560, 0.138, 0.465, 0.735, 0.935, 0.980, 0.948),
        ( 0.460, 0.140, 0.495, 0.775, 0.928, 0.972, 0.940),
        ( 1.370, 0.160, 0.535, 0.845, 0.962, 1.004, 0.972),
        ( 1.907, 0.195, 0.505, 0.840, 0.918, 0.964, 0.932),
    ],
    "roof_pts": [
        (-0.160, 1.084, 0.575, -0.185, 1.110),
        ( 0.260, 1.096, 0.582,  0.260, 1.120),
        ( 0.740, 1.050, 0.555,  0.755, 1.076),
    ],
    "lower_intake": {"u_max": 0.58, "z_bot": 0.170, "z_top": 0.320},
    "headlights": {"kind": "thin_slit", "u0": 0.54, "u1": 0.92, "z_bot": 0.415, "z_top": 0.500},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.670, "z_top": 0.765},
    "cam_loc": (-4.15, -4.25, 0.96), "cam_tgt": (0.0, -0.05, 0.46), "cam_lens": 45.0,
    "diffuser_fins": 5, "coat_weight": 0.92, "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("68", "Nordlys", "Tier_S", SPEC, __file__)
