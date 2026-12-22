"""46 Kabuto — Acura NSX NA1, red mid-engine coupe, black roof (Accent), closed pop-up lights, spanning rear spoiler."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Closed pop-up headlight lid seams flush on the low wedge nose
    mb.add_box((0.56, -1.78, 0.502), (0.26, 0.22, 0.008), "Trim", rot_euler=(0.24, 0.0, 0.06))
    # Integrated rear spoiler spanning the full width of the tail
    mb.add_box((0.0, 2.06, 0.910), (1.58, 0.22, 0.044), paint, rot_euler=(0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.76, 2.04, 0.840), (0.060, 0.24, 0.140), paint)
    # Sculpted side air intake scoops behind the doors
    p_in = interp_prof(0.62, spec["side_profile"])
    ix = p_in[4] - 0.002
    mb.add_box((ix, 0.62, 0.505), (0.036, 0.26, 0.245), paint)
    mb.add_box((ix + 0.014, 0.64, 0.505), (0.020, 0.20, 0.205), "Grille_Dark")
    # Dark thin front chin lip + body-colored side skirts
    mb.add_box((0.0, -2.06, 0.132), (1.48, 0.14, 0.022), "Trim", mirror_x=False)
    mb.add_box((0.865, 0.02, 0.142), (0.040, 1.62, 0.040), paint)


SPEC = {
    "length": 4.425, "width": 1.810, "height": 1.170, "wheelbase": 2.530, "front_overhang": 0.895,
    "wheel_r": 0.308, "rim_r": 0.214, "tire_w": 0.225, "track_f": 1.51, "track_r": 1.54,
    "arch_r": 0.342, "arch_z": 0.312, "sill_z": 0.125,
    "wheel_sides": 15, "wheel_style": "6_spoke",
    "paint_hex": "CE2020", "paint_metallic": 0.30, "paint_roughness": 0.24,
    "accent_hex": "17191D", "accent_roughness": 0.22,  # iconic black NSX canopy roof!
    "rim_hex": "D0D4D8", "rim_metallic": 0.72, "rim_roughness": 0.24,
    "roof_mat": "accent", "a_pillar_accent": True, "c_pillar_accent": True,
    "fb_hw": 0.825, "fb_sweep": 0.28, "fb_pow": 1.54, "fb_belly": 0.032,
    "fb_z_bot": 0.135, "fb_z_mid": 0.340, "fb_z_top": 0.455, "fb_upper_cut": 0.34, "fb_upper_pull": 0.12,
    "rb_hw": 0.830, "rb_sweep": 0.18, "rb_pow": 1.72, "rb_belly": 0.026,
    "rb_z_bot": 0.175, "rb_z_mid": 0.495, "rb_z_top": 0.825, "rb_upper_cut": 0.68, "rb_upper_pull": 0.05,
    "a_foot_y": -0.780, "c_foot_y": 1.060, "no_b_pillar": True, "c_pillar_w": 0.165, "c_win_end_y": 0.740,
    "rail_drop": 0.028, "a_pillar_w": 0.048, "ws_base_sweep": 0.070,
    "hood_crown": 0.008, "deck_crown": 0.010, "side_strip": False,
    "door_handle_ys": [0.320], "shut_line_ys": [-0.660, 0.480],
    "side_profile": [
        (-1.932, 0.135, 0.340, 0.455, 0.815, 0.870, 0.840),
        (-1.318, 0.128, 0.440, 0.628, 0.855, 0.898, 0.868),
        (-0.780, 0.125, 0.470, 0.700, 0.842, 0.892, 0.860),
        ( 0.480, 0.128, 0.505, 0.755, 0.850, 0.898, 0.866),
        ( 1.212, 0.140, 0.545, 0.808, 0.868, 0.908, 0.875),
        ( 2.032, 0.175, 0.495, 0.825, 0.822, 0.870, 0.838),
    ],
    # Very low cab-forward bubble canopy (~1.17 m) with long flat rear deck behind
    "roof_pts": [
        (-0.220, 1.124, 0.558, -0.250, 1.148),
        ( 0.080, 1.148, 0.568,  0.080, 1.170),
        ( 0.360, 1.142, 0.560,  0.365, 1.164),
        ( 0.620, 1.095, 0.538,  0.635, 1.118),
    ],
    "lower_intake": {"u_max": 0.48, "z_bot": 0.178, "z_top": 0.295},
    "headlights": {"kind": "thin_slit", "u0": 0.50, "u1": 0.90, "z_bot": 0.355, "z_top": 0.435},
    "taillights": {"kind": "twin_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.615, "z_top": 0.765},
    "cam_loc": (-3.95, -4.15, 1.08), "cam_tgt": (0.0, -0.05, 0.52), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("46", "Kabuto", "Tier_A", SPEC, __file__)
