"""11 Outlaw — Chevrolet Camaro RS '67-'68, light blue coupe, long hood, chrome bumpers."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Classic thin chrome front & rear bumpers!
    for u0, u1 in ((0.0, 0.52), (0.52, 1.0)):
        mb.add_quad(
            offset_y(front_pt(u0, 0.315), -0.055), offset_y(front_pt(u1, 0.315), -0.055),
            offset_y(front_pt(u1, 0.388), -0.055), offset_y(front_pt(u0, 0.388), -0.055), "Rim"
        )
        mb.add_quad(
            offset_y(front_pt(u0, 0.388), -0.055), offset_y(front_pt(u1, 0.388), -0.055),
            front_pt(u1, 0.388), front_pt(u0, 0.388), "Rim"
        )
        mb.add_quad(
            offset_y(rear_pt(u1, 0.335), 0.055), offset_y(rear_pt(u0, 0.335), 0.055),
            offset_y(rear_pt(u0, 0.408), 0.055), offset_y(rear_pt(u1, 0.408), 0.055), "Rim"
        )
        mb.add_quad(
            offset_y(rear_pt(u1, 0.408), 0.055), offset_y(rear_pt(u0, 0.408), 0.055),
            rear_pt(u0, 0.408), rear_pt(u1, 0.408), "Rim"
        )
    # Chrome rocker moulding strip + subtle vent chrome frame
    mb.add_box((0.885, 0.02, 0.255), (0.018, 1.98, 0.026), "Rim")
    # Subtle hood center ridge & cowl vent strip (brings body into 800-1500 tri range cleanly)
    mb.add_box((0.0, -1.25, 0.848), (0.14, 1.48, 0.024), paint, rot_euler=(0.08, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.0, -0.58, 0.862), (0.98, 0.14, 0.016), "Grille_Dark", mirror_x=False)
    # Front chin valance & chrome roof drip rails
    mb.add_box((0.0, -2.26, 0.245), (1.56, 0.14, 0.044), paint, mirror_x=False)
    mb.add_box((0.635, 0.58, 1.258), (0.018, 0.88, 0.018), "Rim")
    # Classic small ducktail rear lip on deck
    mb.add_box((0.0, 2.24, 0.858), (1.44, 0.14, 0.050), paint, rot_euler=(-0.35, 0.0, 0.0), mirror_x=False)


SPEC = {
    "length": 4.689, "width": 1.836, "height": 1.293, "wheelbase": 2.692, "front_overhang": 0.990,
    "wheel_r": 0.324, "rim_r": 0.184, "tire_w": 0.205, "track_f": 1.54, "track_r": 1.53,
    "arch_r": 0.362, "arch_z": 0.330, "sill_z": 0.185,
    "wheel_sides": 15, "wheel_style": "multi_spoke",
    "paint_hex": "4A86B8", "paint_metallic": 0.42, "paint_roughness": 0.30,
    "rim_hex": "DCE0E3", "rim_metallic": 0.84, "rim_roughness": 0.22,
    # Iconic long-hood, short-deck Coke-bottle pony car!
    "fb_hw": 0.850, "fb_sweep": 0.16, "fb_pow": 1.90, "fb_belly": 0.022,
    "fb_z_bot": 0.245, "fb_z_mid": 0.460, "fb_z_top": 0.695, "fb_upper_cut": 0.62, "fb_upper_pull": 0.04,
    "rb_hw": 0.845, "rb_sweep": 0.12, "rb_pow": 2.00, "rb_belly": 0.018,
    "rb_z_bot": 0.275, "rb_z_mid": 0.505, "rb_z_top": 0.825, "rb_upper_cut": 0.72, "rb_upper_pull": 0.04,
    "a_foot_y": -0.340, "b_pillar_y": 0.460, "c_foot_y": 1.380, "c_pillar_w": 0.220, "no_b_pillar": True,
    "hood_crown": 0.028, "deck_crown": 0.014, "side_strip": False,
    "door_handle_ys": [0.460], "handle_mat": "Rim", "mirror_mat": "Rim",
    "shut_line_ys": [-0.300, 0.580],
    "side_profile": [
        (-2.170, 0.245, 0.460, 0.695, 0.840, 0.890, 0.865),
        (-1.350, 0.195, 0.530, 0.815, 0.870, 0.918, 0.895),
        (-0.340, 0.185, 0.535, 0.855, 0.855, 0.905, 0.880),
        ( 0.580, 0.185, 0.555, 0.875, 0.865, 0.918, 0.892),
        ( 1.340, 0.195, 0.565, 0.885, 0.875, 0.922, 0.895),
        ( 2.210, 0.275, 0.505, 0.825, 0.835, 0.880, 0.850),
    ],
    "roof_pts": [
        (0.140, 1.245, 0.625, 0.115, 1.272),
        (0.560, 1.270, 0.635, 0.560, 1.293),
        (1.020, 1.240, 0.618, 1.035, 1.262),
    ],
    # Full-width dark recessed RS grille!
    "grille": {"u_max": 0.48, "z_bot": 0.470, "z_top": 0.660, "mat": "Grille_Dark", "slat_mat": "Rim", "slats": [0.50]},
    "headlights": {"kind": "wide_rect", "u0": 0.50, "u1": 0.92, "z_bot": 0.485, "z_top": 0.648},
    "taillights": {"kind": "one_large_round", "u0": 0.52, "u1": 0.92, "z_bot": 0.540, "z_top": 0.740},
    "cam_loc": (4.45, -4.75, 1.24), "cam_tgt": (0.0, -0.05, 0.60), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("11", "Outlaw", "Tier_D", SPEC, __file__)
