"""13 Baronet — Mercedes 190E (W201), white compact sedan, upright chrome grille, grey lower cladding."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Classic black Mercedes bumper impact strips wrapping front & rear bumpers!
    for u0, u1 in ((0.0, 0.52), (0.52, 1.0)):
        mb.add_quad(
            offset_y(front_pt(u0, 0.345), -0.026), offset_y(front_pt(u1, 0.345), -0.026),
            offset_y(front_pt(u1, 0.435), -0.026), offset_y(front_pt(u0, 0.435), -0.026), "Trim"
        )
        mb.add_quad(
            offset_y(rear_pt(u1, 0.365), 0.026), offset_y(rear_pt(u0, 0.365), 0.026),
            offset_y(rear_pt(u0, 0.455), 0.026), offset_y(rear_pt(u1, 0.455), 0.026), "Trim"
        )
    # Upright chrome radiator grille frame (NO star hood ornament — IP safe!)
    mb.add_box((0.0, -2.212, 0.728), (0.64, 0.04, 0.026), "Rim", mirror_x=False)
    mb.add_box((0.0, -2.222, 0.488), (0.60, 0.04, 0.024), "Rim", mirror_x=False)
    mb.add_box((0.310, -2.208, 0.608), (0.026, 0.04, 0.255), "Rim")
    # Thin chrome center vertical bar inside grille
    mb.add_box((0.0, -2.226, 0.608), (0.018, 0.032, 0.235), "Rim", mirror_x=False)


SPEC = {
    "length": 4.448, "width": 1.690, "height": 1.375, "wheelbase": 2.665, "front_overhang": 0.855,
    "wheel_r": 0.311, "rim_r": 0.190, "tire_w": 0.185, "track_f": 1.46, "track_r": 1.44,
    "arch_r": 0.348, "arch_z": 0.318, "sill_z": 0.175,
    "wheel_sides": 15, "wheel_style": "disc",
    "paint_hex": "E9EBE8", "paint_metallic": 0.14, "paint_roughness": 0.34,
    "accent_hex": "84898C", "accent_metallic": 0.10, "accent_roughness": 0.62,  # iconic grey lower cladding!
    "lower_cladding_mat": "Accent_Baronet", "lower_cladding_z": 0.440,
    "rim_hex": "BFC3C5", "rim_metallic": 0.68, "rim_roughness": 0.30,
    "fb_hw": 0.815, "fb_sweep": 0.08, "fb_pow": 2.0, "fb_belly": 0.016,
    "fb_z_bot": 0.215, "fb_z_mid": 0.455, "fb_z_top": 0.725, "fb_upper_cut": 0.64, "fb_upper_pull": 0.03,
    "rb_hw": 0.810, "rb_sweep": 0.07, "rb_pow": 2.0, "rb_belly": 0.014,
    "rb_z_bot": 0.245, "rb_z_mid": 0.505, "rb_z_top": 0.840, "rb_upper_cut": 0.74, "rb_upper_pull": 0.03,
    "a_foot_y": -0.680, "b_pillar_y": 0.240, "c_foot_y": 1.320, "c_pillar_w": 0.165,
    "hood_crown": 0.014, "deck_crown": 0.012,
    "side_strip": False, "mirror_mat": "Trim", "handle_mat": "Trim",
    "door_handle_ys": [0.100, 0.940], "shut_line_ys": [-0.620, 0.240, 1.080],
    "side_profile": [
        (-2.140, 0.215, 0.455, 0.725, 0.805, 0.840, 0.820),
        (-1.370, 0.180, 0.515, 0.810, 0.815, 0.845, 0.828),
        (-0.680, 0.175, 0.530, 0.855, 0.810, 0.845, 0.828),
        ( 0.240, 0.176, 0.540, 0.870, 0.810, 0.845, 0.828),
        ( 1.295, 0.185, 0.550, 0.878, 0.812, 0.845, 0.825),
        ( 2.140, 0.245, 0.505, 0.840, 0.795, 0.830, 0.805),
    ],
    "roof_pts": [
        (-0.180, 1.330, 0.650, -0.205, 1.356),
        ( 0.340, 1.352, 0.660,  0.340, 1.375),
        ( 0.960, 1.338, 0.648,  0.970, 1.360),
    ],
    "grille": {"u_max": 0.38, "z_bot": 0.490, "z_top": 0.722, "mat": "Grille_Dark", "slat_mat": "Rim", "slats": [0.25, 0.50, 0.75]},
    "lower_intake": {"u_max": 0.44, "z_bot": 0.240, "z_top": 0.315},
    "headlights": {"kind": "twin_round", "u0": 0.42, "u1": 0.92, "z_bot": 0.510, "z_top": 0.685},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.580, "z_top": 0.745},
    "cam_loc": (-4.35, -4.55, 1.38), "cam_tgt": (0.0, -0.05, 0.64), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("13", "Baronet", "Tier_D", SPEC, __file__)
