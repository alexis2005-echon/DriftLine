"""57 Thunderhead — Ford GT 2017, yellow, black twin stripes (Accent), flying buttresses, black wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Twin racing stripes nose-to-tail (flush!)
    mb.add_box((0.150, -1.52, 0.630), (0.15, 1.22, 0.014), accent, rot_euler=(0.135, 0.0, 0.0))
    mb.add_box((0.150,  0.24, 1.102), (0.15, 0.84, 0.014), accent)
    mb.add_box((0.150,  1.62, 0.848), (0.15, 0.82, 0.014), accent, rot_euler=(-0.03, 0.0, 0.0))
    # Signature Ford GT FLYING BUTTRESSES bridging rear roof to wide rear fenders with open air channels!
    mb.add_box((0.680, 1.06, 0.965), (0.115, 0.82, 0.068), paint, rot_euler=(-0.22, 0.14, 0.28))
    # Deep recessed intake face under buttress bridge
    mb.add_box((0.620, 0.96, 0.720), (0.14, 0.36, 0.240), "Grille_Dark")
    # Hood central cooling outlet duct
    mb.add_box((0.0, -1.36, 0.670), (0.62, 0.34, 0.022), "Grille_Dark", rot_euler=(0.12, 0.0, 0.0), mirror_x=False)
    # Carbon front splitter + wide aero side skirts + rear diffuser
    mb.add_box((0.0, -2.16, 0.142), (1.46, 0.14, 0.026), "Carbon", mirror_x=False)
    mb.add_box((0.975, 0.00, 0.155), (0.056, 2.02, 0.044), "Carbon")
    mb.add_box((0.0, 2.30, 0.225), (1.62, 0.12, 0.155), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.763, "width": 2.003, "height": 1.110, "wheelbase": 2.710, "front_overhang": 1.015,
    "wheel_r": 0.342, "rim_r": 0.248, "tire_w": 0.265, "track_f": 1.72, "track_r": 1.74,
    "arch_r": 0.376, "arch_z": 0.350, "sill_z": 0.138,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "F0BA14", "paint_metallic": 0.24, "paint_roughness": 0.22,  # Triple Yellow
    "accent_hex": "1A1C20", "accent_metallic": 0.16, "accent_roughness": 0.30,  # Black twin stripes
    "use_carbon": True,
    "rim_hex": "181A1E", "rim_metallic": 0.54, "rim_roughness": 0.30,
    "fb_hw": 0.920, "fb_sweep": 0.30, "fb_pow": 1.56, "fb_belly": 0.022,
    "fb_z_bot": 0.148, "fb_z_mid": 0.350, "fb_z_top": 0.500, "fb_upper_cut": 0.40, "fb_upper_pull": 0.10,
    "rb_hw": 0.940, "rb_sweep": 0.22, "rb_pow": 1.72, "rb_belly": 0.022,
    "rb_z_bot": 0.195, "rb_z_mid": 0.505, "rb_z_top": 0.840, "rb_upper_cut": 0.68, "rb_upper_pull": 0.08,
    "a_foot_y": -0.900, "c_foot_y": 1.040, "no_b_pillar": True, "c_pillar_w": 0.200, "c_win_end_y": 0.680,
    "a_pillar_w": 0.060, "rail_drop": 0.032,
    "hood_crown": 0.012, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.320], "shut_line_ys": [-0.740, 0.480],
    "side_profile": [
        (-2.082, 0.148, 0.350, 0.500, 0.905, 0.955, 0.922),
        (-1.366, 0.140, 0.425, 0.655, 0.948, 0.992, 0.960),
        (-0.560, 0.138, 0.460, 0.725, 0.935, 0.978, 0.946),
        ( 0.480, 0.140, 0.485, 0.765, 0.925, 0.965, 0.935),
        ( 1.344, 0.160, 0.530, 0.840, 0.968, 1.008, 0.978),
        ( 2.162, 0.195, 0.505, 0.840, 0.920, 0.965, 0.935),
    ],
    # Ultra-low narrow teardrop canopy
    "roof_pts": [
        (-0.180, 1.076, 0.545, -0.205, 1.102),
        ( 0.240, 1.086, 0.550,  0.240, 1.110),
        ( 0.720, 1.042, 0.525,  0.735, 1.068),
    ],
    "lower_intake": {"u_max": 0.60, "z_bot": 0.168, "z_top": 0.325},
    "headlights": {"kind": "twin_round", "u0": 0.56, "u1": 0.94, "z_bot": 0.400, "z_top": 0.490},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.675, "z_top": 0.765},
    "cam_loc": (4.35, -4.45, 1.02), "cam_tgt": (0.0, -0.05, 0.46), "cam_lens": 45.0,
    "diffuser_fins": 5, "coat_weight": 0.92, "coat_roughness": 0.06,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("57", "Thunderhead", "Tier_S", SPEC, __file__)
