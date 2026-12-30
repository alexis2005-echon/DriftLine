"""69 Fenghuang — BYD Yangwang U9 Extreme, red wide EV hypercar, black roof (Accent), swan-neck wing."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Large swan-neck carbon rear wing mounted from top
    mb.add_box((0.0, 2.34, 1.240), (1.76, 0.28, 0.042), "Carbon", rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.88, 2.34, 1.248), (0.028, 0.32, 0.130), "Carbon")
    mb.add_box((0.46, 2.18, 1.075), (0.044, 0.26, 0.310), "Carbon", rot_euler=(-0.16, 0.0, 0.0))
    # Prominent carbon aero side skirts & side blade intakes
    mb.add_box((1.008, 0.72, 0.460), (0.026, 0.40, 0.260), "Carbon", rot_euler=(-0.18, 0.0, 0.0))
    mb.add_box((0.975, 0.02, 0.162), (0.056, 2.12, 0.048), "Carbon")
    # Front carbon splitter & rear lower diffuser
    mb.add_box((0.0, -2.26, 0.155), (1.52, 0.12, 0.026), "Carbon", mirror_x=False)
    mb.add_box((0.0, 2.40, 0.240), (1.68, 0.12, 0.155), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.966, "width": 2.029, "height": 1.295, "wheelbase": 2.900, "front_overhang": 1.020,
    "wheel_r": 0.365, "rim_r": 0.262, "tire_w": 0.275, "track_f": 1.72, "track_r": 1.74,
    "arch_r": 0.402, "arch_z": 0.372, "sill_z": 0.152,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "BC1C28", "paint_metallic": 0.38, "paint_roughness": 0.22,  # Deep metallic crimson
    "accent_hex": "16181C", "accent_metallic": 0.20, "accent_roughness": 0.26,  # Black roof
    "use_carbon": True, "roof_mat": "accent",
    "rim_hex": "22252A", "rim_metallic": 0.62, "rim_roughness": 0.28,
    "fb_hw": 0.940, "fb_sweep": 0.32, "fb_pow": 1.56, "fb_belly": 0.026,
    "fb_z_bot": 0.162, "fb_z_mid": 0.400, "fb_z_top": 0.585, "fb_upper_cut": 0.46, "fb_upper_pull": 0.11,
    "rb_hw": 0.950, "rb_sweep": 0.22, "rb_pow": 1.72, "rb_belly": 0.026,
    "rb_z_bot": 0.210, "rb_z_mid": 0.545, "rb_z_top": 0.935, "rb_upper_cut": 0.76, "rb_upper_pull": 0.08,
    "a_foot_y": -0.920, "c_foot_y": 1.240, "no_b_pillar": True, "c_pillar_w": 0.230, "c_win_end_y": 0.780,
    "a_pillar_w": 0.064, "rail_drop": 0.038,
    "hood_crown": 0.020, "deck_crown": 0.016, "side_strip": False,
    "door_handle_ys": [0.360], "shut_line_ys": [-0.740, 0.540],
    "side_profile": [
        (-2.163, 0.162, 0.400, 0.585, 0.928, 0.978, 0.945),
        (-1.463, 0.155, 0.485, 0.740, 0.968, 1.012, 0.980),
        (-0.560, 0.152, 0.520, 0.815, 0.958, 1.002, 0.972),
        ( 0.540, 0.156, 0.550, 0.860, 0.960, 1.006, 0.975),
        ( 1.437, 0.176, 0.595, 0.925, 0.982, 1.022, 0.990),
        ( 2.263, 0.210, 0.545, 0.935, 0.935, 0.980, 0.948),
    ],
    "roof_pts": [
        (-0.180, 1.254, 0.650, -0.205, 1.280),
        ( 0.340, 1.268, 0.658,  0.340, 1.295),
        ( 0.880, 1.216, 0.630,  0.898, 1.242),
    ],
    "lower_intake": {"u_max": 0.58, "z_bot": 0.180, "z_top": 0.355},
    "headlights": {"kind": "three_square_dots", "u0": 0.54, "u1": 0.93, "z_bot": 0.455, "z_top": 0.565},
    "taillights": {"kind": "twin_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.735, "z_top": 0.855},
    "cam_loc": (-4.55, -4.65, 1.18), "cam_tgt": (0.0, -0.05, 0.54), "cam_lens": 45.0,
    "diffuser_fins": 5, "coat_weight": 0.92, "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("69", "Fenghuang", "Tier_S", SPEC, __file__)
