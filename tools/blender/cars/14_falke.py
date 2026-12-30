"""14 Falke — BMW M3 E46, bright blue coupe, power-dome hood, twin kidney grille."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature M3 E46 POWER-DOME hood bulge (sleek sculpted height)
    mb.add_box((0.0, -1.28, 0.798), (0.60, 0.88, 0.032), paint, rot_euler=(0.14, 0.0, 0.0), mirror_x=False)
    # TWIN KIDNEY GRILLE (dark interior + chrome outer frames separated by body-colour center!)
    for sx_k in (0.175,):
        mb.add_box((sx_k, -2.238, 0.562), (0.27, 0.040, 0.148), "Rim", rot_euler=(0.06, 0.0, 0.05))
        mb.add_box((sx_k, -2.248, 0.562), (0.22, 0.036, 0.112), "Grille_Dark", rot_euler=(0.06, 0.0, 0.05))
    # Iconic front fender side gills (chrome + dark inset)
    mb.add_box((0.892, -0.84, 0.680), (0.022, 0.185, 0.056), "Grille_Dark")
    mb.add_box((0.898, -0.84, 0.680), (0.014, 0.165, 0.014), "Rim")
    # Subtle rear trunk lip spoiler
    mb.add_box((0.0, 2.15, 0.915), (1.36, 0.10, 0.036), paint, mirror_x=False)
    # Round fog lights inside outer bumper vents
    mb.add_disc((0.58, -2.14, 0.275), -1.0, 0.045, 8, "Trim", thickness=0.016, rot_z=0.28)
    mb.add_disc((0.58, -2.15, 0.275), -1.0, 0.030, 8, "Head_Lamp", thickness=0.012, rot_z=0.28)


SPEC = {
    "length": 4.492, "width": 1.780, "height": 1.372, "wheelbase": 2.731, "front_overhang": 0.805,
    "wheel_r": 0.330, "rim_r": 0.228, "tire_w": 0.225, "track_f": 1.51, "track_r": 1.53,
    "arch_r": 0.366, "arch_z": 0.334, "sill_z": 0.155,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "0F7AB8", "paint_metallic": 0.44, "paint_roughness": 0.28,
    "rim_hex": "CFD3D6", "rim_metallic": 0.72, "rim_roughness": 0.26,
    "fb_hw": 0.830, "fb_sweep": 0.24, "fb_pow": 1.65, "fb_belly": 0.028,
    "fb_z_bot": 0.175, "fb_z_mid": 0.445, "fb_z_top": 0.650, "fb_upper_cut": 0.52, "fb_upper_pull": 0.08,
    "rb_hw": 0.825, "rb_sweep": 0.18, "rb_pow": 1.78, "rb_belly": 0.024,
    "rb_z_bot": 0.210, "rb_z_mid": 0.520, "rb_z_top": 0.895, "rb_upper_cut": 0.74, "rb_upper_pull": 0.05,
    "a_foot_y": -0.660, "b_pillar_y": 0.260, "c_foot_y": 1.440, "c_pillar_w": 0.185, "c_win_end_y": 1.120,
    "hood_crown": 0.024, "deck_crown": 0.016, "side_strip": False,
    "diffuser_fins": 4, "exhaust_tips": [0.46, 0.56], "coat_weight": 0.90, "coat_roughness": 0.07,
    "door_handle_ys": [0.220], "shut_line_ys": [-0.600, 0.320],
    "side_profile": [
        (-2.020, 0.175, 0.445, 0.650, 0.820, 0.875, 0.845),
        (-1.440, 0.158, 0.520, 0.790, 0.845, 0.895, 0.865),
        (-0.660, 0.155, 0.535, 0.848, 0.835, 0.885, 0.858),
        ( 0.260, 0.156, 0.550, 0.878, 0.835, 0.885, 0.858),
        ( 1.290, 0.168, 0.565, 0.905, 0.850, 0.898, 0.865),
        ( 2.080, 0.210, 0.520, 0.895, 0.815, 0.860, 0.828),
    ],
    "roof_pts": [
        (-0.040, 1.320, 0.625, -0.065, 1.348),
        ( 0.420, 1.348, 0.635,  0.420, 1.372),
        ( 0.920, 1.328, 0.620,  0.935, 1.352),
    ],
    "lower_intake": {"u_max": 0.44, "z_bot": 0.220, "z_top": 0.355},
    "headlights": {"kind": "thin_slit", "u0": 0.46, "u1": 0.92, "z_bot": 0.525, "z_top": 0.635},
    "taillights": {"kind": "one_rect", "u0": 0.50, "u1": 0.92, "z_bot": 0.655, "z_top": 0.815},
    "cam_loc": (4.35, -4.55, 1.26), "cam_tgt": (0.0, -0.05, 0.62), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("14", "Falke", "Tier_D", SPEC, __file__)
