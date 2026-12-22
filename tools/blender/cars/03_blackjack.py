"""03 Blackjack — Buick Regal (1987) coupe, dark landau roof, chrome bumpers, waterfall grille."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y, offset_xy


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Prominent crisp chrome bumper shelves (using bright metallic Rim material)
    for u0, u1 in ((0.0, 0.52), (0.52, 1.0)):
        mb.add_quad(
            offset_y(front_pt(u0, 0.295), -0.045), offset_y(front_pt(u1, 0.295), -0.045),
            offset_y(front_pt(u1, 0.425), -0.045), offset_y(front_pt(u0, 0.425), -0.045), "Rim"
        )
        # Top flat chrome ledge back to body
        mb.add_quad(
            offset_y(front_pt(u0, 0.425), -0.045), offset_y(front_pt(u1, 0.425), -0.045),
            front_pt(u1, 0.425), front_pt(u0, 0.425), "Rim"
        )
    # Front bumper lower amber turn-signal lamps (clean small rectangles)
    mb.add_box(offset_y(front_pt(0.68, 0.345), -0.052), (0.20, 0.020, 0.042), "Head_Lamp")
    # Chrome rear bumper shelf
    for u0, u1 in ((0.0, 0.52), (0.52, 1.0)):
        mb.add_quad(
            offset_y(rear_pt(u1, 0.310), 0.045), offset_y(rear_pt(u0, 0.310), 0.045),
            offset_y(rear_pt(u0, 0.455), 0.045), offset_y(rear_pt(u1, 0.455), 0.045), "Rim"
        )
        mb.add_quad(
            offset_y(rear_pt(u1, 0.455), 0.045), offset_y(rear_pt(u0, 0.455), 0.045),
            rear_pt(u0, 0.455), rear_pt(u1, 0.455), "Rim"
        )
    # Chrome side rocker strip + subtle dark lower edge
    mb.add_box((0.880, 0.040, 0.255), (0.024, 2.020, 0.075), "Trim")
    mb.add_box((0.886, 0.040, 0.295), (0.018, 2.020, 0.018), "Rim")
    # Subtle vertical chrome strip framing the landau roof edge
    mb.add_box((0.770, 0.590, 1.090), (0.018, 0.028, 0.460), "Rim", rot_euler=(0.24, 0.0, 0.0))


SPEC = {
    "length": 5.095,
    "width": 1.819,
    "height": 1.384,
    "wheelbase": 2.746,
    "front_overhang": 1.155,
    "wheel_r": 0.326,       # 205/70 R14 -> ~643 mm OD
    "rim_r": 0.190,
    "tire_w": 0.205,
    "track_f": 1.545,
    "track_r": 1.545,
    "arch_r": 0.365,
    "arch_z": 0.332,
    "sill_z": 0.195,
    "wheel_sides": 16,
    "wheel_style": "multi_spoke",
    "paint_hex": "7C8284",
    "paint_metallic": 0.48,
    "paint_roughness": 0.34,
    "accent_hex": "1A2027",   # rich dark charcoal landau vinyl rear roof!
    "accent_roughness": 0.86,
    "rim_hex": "DCDFE2",      # bright chrome bumpers, grille, wire wheels
    "rim_metallic": 0.82,
    "rim_roughness": 0.22,
    # Formal boxy G-body coupe!
    "fb_hw": 0.875, "fb_sweep": 0.06, "fb_pow": 2.1, "fb_belly": 0.012,
    "fb_z_bot": 0.275, "fb_z_mid": 0.470, "fb_z_top": 0.725, "fb_upper_cut": 0.65, "fb_upper_pull": 0.03,
    "rb_hw": 0.865, "rb_sweep": 0.05, "rb_pow": 2.1, "rb_belly": 0.012,
    "rb_z_bot": 0.295, "rb_z_mid": 0.510, "rb_z_top": 0.800, "rb_upper_cut": 0.72, "rb_upper_pull": 0.03,
    "a_foot_y": -0.520,
    "c_foot_y": 1.150,
    "b_pillar_y": 0.560,
    "b_pillar_w": 0.085,
    "c_pillar_w": 0.320,
    "landau_from_idx": 0,     # entire vinyl top & thick rear C-pillar in dark accent!
    "ws_base_sweep": 0.02,
    "rw_base_sweep": 0.015,
    "hood_crown": 0.012,
    "deck_crown": 0.010,
    "side_strip": True,
    "side_strip_mat": "Rim",
    "side_strip_z": 0.625,
    "door_handle_ys": [0.420],
    "handle_mat": "Rim",
    "mirror_mat": "Paint_Blackjack",
    "shut_line_ys": [-0.460, 0.520],
    "side_profile": [
        (-2.485, 0.275, 0.470, 0.725, 0.865, 0.895, 0.875),
        (-1.760, 0.220, 0.530, 0.820, 0.870, 0.905, 0.885),
        (-0.520, 0.195, 0.545, 0.865, 0.865, 0.905, 0.885),
        ( 0.560, 0.195, 0.555, 0.872, 0.865, 0.905, 0.885),
        ( 1.250, 0.210, 0.560, 0.862, 0.865, 0.905, 0.882),
        ( 2.495, 0.295, 0.510, 0.800, 0.855, 0.885, 0.855),
    ],
    "roof_pts": [
        (-0.080, 1.350, 0.665, -0.095, 1.374),
        ( 0.480, 1.362, 0.675,  0.480, 1.384),  # start of dark landau roof
        ( 0.980, 1.345, 0.665,  0.985, 1.366),
    ],
    # Iconic vertical waterfall chrome grille!
    "grille": {"u_max": 0.44, "z_bot": 0.445, "z_top": 0.710, "mat": "Grille_Dark", "slat_mat": "Rim", "bars_vert": 10},
    "headlights": {"kind": "twin_round", "u0": 0.49, "u1": 0.94, "z_bot": 0.495, "z_top": 0.680},
    "taillights": {"kind": "stacked_bars", "u0": 0.54, "u1": 0.94, "z_bot": 0.505, "z_top": 0.695},
    "cam_loc": (-4.65, -5.25, 1.18),
    "cam_tgt": (0.0, -0.10, 0.62),
    "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("03", "Blackjack", "Tier_F", SPEC, __file__)
