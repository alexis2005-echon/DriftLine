"""09 Kaiten — Mazda RX-7 FC, white coupe, RAISED pop-up pods with twin small square lenses, hood scoop, lip spoiler."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, offset_y


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # RAISED pop-up headlight pods (iconic FC3S look!) with TWIN small square emissive lenses per pod!
    for sx_pod in (0.56,):
        # Angled dark housing pod rising above sloping hood
        mb.add_box((sx_pod, -1.78, 0.660), (0.28, 0.24, 0.165), "Trim", rot_euler=(-0.18, 0.0, 0.10))
        # Painted top lid edge
        mb.add_box((sx_pod, -1.76, 0.745), (0.29, 0.26, 0.022), paint, rot_euler=(-0.18, 0.0, 0.10))
        # Twin small square lenses inside raised pod
        mb.add_box((sx_pod - 0.062, -1.902, 0.665), (0.088, 0.026, 0.072), "Head_Lamp", rot_euler=(0.0, 0.0, 0.10))
        mb.add_box((sx_pod + 0.062, -1.890, 0.665), (0.088, 0.026, 0.072), "Head_Lamp", rot_euler=(0.0, 0.0, 0.10))
    # Turbo II HOOD SCOOP (slightly off-center like real FC photo!)
    mb.add_box((0.06, -1.16, 0.818), (0.38, 0.44, 0.048), paint, rot_euler=(0.12, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.06, -1.385, 0.812), (0.34, 0.032, 0.034), "Grille_Dark", mirror_x=False)
    # Rear deck LIP SPOILER
    mb.add_box((0.0, 2.01, 0.905), (1.36, 0.18, 0.052), paint, rot_euler=(0.08, 0.0, 0.0), mirror_x=False)
    # Horizontal bumper moulding trim + amber corner marker strip
    mb.add_box((0.68, -2.02, 0.460), (0.19, 0.032, 0.036), "Head_Lamp", rot_euler=(0.0, 0.0, 0.30))


SPEC = {
    "length": 4.335, "width": 1.690, "height": 1.265, "wheelbase": 2.430, "front_overhang": 0.925,
    "wheel_r": 0.316, "rim_r": 0.204, "tire_w": 0.205, "track_f": 1.47, "track_r": 1.46,
    "arch_r": 0.352, "arch_z": 0.322, "sill_z": 0.165,
    "wheel_sides": 16, "wheel_style": "6_spoke",
    "paint_hex": "EAECEF", "paint_metallic": 0.22, "paint_roughness": 0.30,
    "rim_hex": "D4D7DA",
    "fb_hw": 0.785, "fb_sweep": 0.16, "fb_pow": 1.75, "fb_belly": 0.024,
    "fb_z_bot": 0.185, "fb_z_mid": 0.435, "fb_z_top": 0.590, "fb_upper_cut": 0.48, "fb_upper_pull": 0.09,
    "rb_hw": 0.785, "rb_sweep": 0.12, "rb_pow": 1.90, "rb_belly": 0.020,
    "rb_z_bot": 0.220, "rb_z_mid": 0.515, "rb_z_top": 0.870, "rb_upper_cut": 0.72, "rb_upper_pull": 0.04,
    "a_foot_y": -0.580, "c_foot_y": 1.420, "no_b_pillar": True, "c_pillar_w": 0.210, "a_pillar_w": 0.062,
    "hood_crown": 0.018, "deck_crown": 0.014,
    "side_strip": True, "side_strip_mat": "Paint_Kaiten", "side_strip_z": 0.495,
    "door_handle_ys": [0.460], "shut_line_ys": [-0.520, 0.560],
    "side_profile": [
        (-2.005, 0.185, 0.435, 0.590, 0.780, 0.825, 0.800),
        (-1.240, 0.168, 0.495, 0.735, 0.800, 0.845, 0.820),
        (-0.580, 0.165, 0.510, 0.805, 0.798, 0.845, 0.820),
        ( 0.560, 0.166, 0.525, 0.840, 0.798, 0.845, 0.820),
        ( 1.240, 0.175, 0.540, 0.862, 0.802, 0.845, 0.818),
        ( 2.045, 0.220, 0.515, 0.870, 0.780, 0.820, 0.790),
    ],
    "roof_pts": [
        (0.080, 1.215, 0.565, 0.045, 1.242),
        (0.450, 1.242, 0.578, 0.450, 1.265),
        (0.840, 1.222, 0.565, 0.855, 1.244),
    ],
    "lower_intake": {"u_max": 0.48, "z_bot": 0.240, "z_top": 0.365},
    "headlights": {"kind": "none"},  # drawn as raised pop-up pods in extra()!
    "taillights": {"kind": "twin_round", "u0": 0.48, "u1": 0.90, "z_bot": 0.650, "z_top": 0.810},
    "cam_loc": (4.15, -4.25, 1.28), "cam_tgt": (0.0, -0.05, 0.58), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("09", "Kaiten", "Tier_D", SPEC, __file__)
