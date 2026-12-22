"""02 Kitsune — Mazda MX-5 NB (1999) with hardtop fitted."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y, offset_xy


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Subtle side skirt lip & crisp front bumper lower chin flare
    mb.add_box((0.836, 0.020, 0.195), (0.045, 1.560, 0.040), paint)
    # Small round fog light recesses at outer lower bumper corners (matching photo)
    for uf in (0.64,):
        p = offset_xy(front_pt(uf, 0.305), 0.008, -0.016)
        mb.add_disc(p, -1.0, 0.042, 8, "Grille_Dark", thickness=0.016, rot_z=0.32)
    # Subtle twin windshield wiper blades
    mb.add_box((0.20, -0.355, 0.808), (0.36, 0.020, 0.014), "Trim", rot_euler=(0.45, 0.0, -0.14), mirror_x=False)
    mb.add_box((-0.20, -0.355, 0.808), (0.36, 0.020, 0.014), "Trim", rot_euler=(0.45, 0.0, -0.12), mirror_x=False)
    # Small amber-style side bumper corner reflector markers (dark trim / paint-safe)
    mb.add_box((0.778, -1.690, 0.360), (0.016, 0.120, 0.032), "Head_Lamp", rot_euler=(0.0, 0.0, 0.25))


SPEC = {
    "length": 3.950,
    "width": 1.680,
    "height": 1.220,
    "wheelbase": 2.265,
    "front_overhang": 0.815,
    "wheel_r": 0.289,       # 185/60 R14 -> 578 mm OD
    "rim_r": 0.180,
    "tire_w": 0.185,
    "track_f": 1.445,
    "track_r": 1.460,
    "arch_r": 0.326,
    "arch_z": 0.296,
    "sill_z": 0.140,
    "wheel_sides": 15,
    "wheel_style": "5_spoke",
    "paint_hex": "11449A",
    "paint_metallic": 0.46,
    "paint_roughness": 0.30,
    "rim_hex": "D4D6D8",
    # Curved low rounded NB nose & stubby roadster tail
    "fb_hw": 0.755, "fb_sweep": 0.32, "fb_pow": 1.52, "fb_belly": 0.038,
    "fb_z_bot": 0.160, "fb_z_mid": 0.365, "fb_z_top": 0.525, "fb_upper_cut": 0.39, "fb_upper_pull": 0.15,
    "rb_hw": 0.755, "rb_sweep": 0.24, "rb_pow": 1.60, "rb_belly": 0.034,
    "rb_z_bot": 0.195, "rb_z_mid": 0.490, "rb_z_top": 0.785, "rb_upper_cut": 0.62, "rb_upper_pull": 0.09,
    # Long low roadster hood -> hardtop bubble cabin -> short curvy deck
    "a_foot_y": -0.360,
    "c_foot_y": 1.040,
    "no_b_pillar": True,
    "c_pillar_w": 0.185,
    "a_pillar_w": 0.064,
    "hood_crown": 0.042,
    "deck_crown": 0.022,
    "side_strip": False,
    "door_handle_ys": [0.580],
    "shut_line_ys": [-0.300, 0.780],
    "side_profile": [
        (-1.675, 0.165, 0.380, 0.560, 0.760, 0.815, 0.780),
        (-1.160, 0.148, 0.460, 0.720, 0.790, 0.840, 0.810),
        (-0.360, 0.140, 0.470, 0.788, 0.775, 0.835, 0.805),
        ( 0.580, 0.142, 0.485, 0.812, 0.778, 0.840, 0.808),
        ( 1.105, 0.148, 0.510, 0.835, 0.790, 0.845, 0.812),
        ( 1.720, 0.195, 0.490, 0.785, 0.745, 0.795, 0.755),
    ],
    "roof_pts": [
        # Hardtop rounded dome peaking at 1.220 m
        (0.180, 1.170, 0.555, 0.145, 1.198),
        (0.450, 1.196, 0.565, 0.450, 1.220),
        (0.750, 1.172, 0.550, 0.755, 1.196),
        (0.920, 1.115, 0.520, 0.945, 1.140),
    ],
    # Iconic NB smiling wide mouth lower intake (no upper grille!)
    "lower_intake": {"u_max": 0.58, "z_bot": 0.215, "z_top": 0.355},
    "headlights": {"kind": "wide_rect", "u0": 0.50, "u1": 0.85, "z_bot": 0.435, "z_top": 0.522},
    "taillights": {"kind": "stacked_bars", "u0": 0.46, "u1": 0.88, "z_bot": 0.595, "z_top": 0.745},
    "cam_loc": (-3.55, -3.75, 1.24),
    "cam_tgt": (0.0, -0.05, 0.56),
    "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("02", "Kitsune", "Tier_F", SPEC, __file__)
