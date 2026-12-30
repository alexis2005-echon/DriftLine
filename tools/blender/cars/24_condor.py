"""24 Condor — Plymouth Superbird (1970) orange, long pointed nose cone, VERY tall rear wing, black vinyl roof (Accent), fender scoops."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature Plymouth Superbird VERY TALL angled aero wing!
    mb.add_box((0.0, 2.38, 1.565), (1.64, 0.26, 0.048), paint, rot_euler=(0.04, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.79, 2.28, 1.210), (0.056, 0.32, 0.720), paint, rot_euler=(0.18, 0.0, 0.0))
    # Signature iconic front aerodynamic drooping NOSE CONE extension!
    nb_b = [
        (0.0, -2.28, 0.340), (0.88, -2.20, 0.360),
        (0.86, -2.18, 0.680), (0.0, -2.25, 0.700),
    ]
    nb_f = [
        (0.0, -2.86, 0.345), (0.82, -2.68, 0.365),
        (0.80, -2.62, 0.565), (0.0, -2.80, 0.585),
    ]
    mb.add_tapered_box(nb_b, nb_f, paint)
    # Closed black recessed headlight panels on the drooping nose cone + front under-bumper intake
    mb.add_box((0.46, -2.74, 0.535), (0.52, 0.08, 0.125), "Trim", rot_euler=(0.24, 0.0, 0.20))
    mb.add_box((0.0, -2.845, 0.395), (1.02, 0.045, 0.072), "Grille_Dark", mirror_x=False)
    # Thin black horizontal nose blade strip
    mb.add_box((0.0, -2.87, 0.435), (1.06, 0.048, 0.022), "Trim", mirror_x=False)
    # Signature raised FENDER AIR SCOOPS above front wheels!
    mb.add_box((0.68, -1.52, 0.855), (0.18, 0.44, 0.068), paint, rot_euler=(0.06, 0.0, 0.0))
    mb.add_box((0.68, -1.30, 0.852), (0.14, 0.036, 0.046), "Grille_Dark")


SPEC = {
    "length": 5.200, "width": 1.941, "height": 1.380, "wheelbase": 2.941, "front_overhang": 1.050,
    "wheel_r": 0.345, "rim_r": 0.195, "tire_w": 0.235, "track_f": 1.62, "track_r": 1.62,
    "arch_r": 0.382, "arch_z": 0.352, "sill_z": 0.195,
    "wheel_sides": 14, "wheel_style": "steel_hubcap", "fender_swell": False, "bumper_belly_boost": 0.0,
    "paint_hex": "E44D18", "paint_metallic": 0.16, "paint_roughness": 0.32,
    "accent_hex": "1B1E22", "accent_roughness": 0.86,   # iconic black vinyl roof!
    "roof_mat": "accent", "landau_from_idx": 0,
    "rim_hex": "CFD3D6", "rim_metallic": 0.80, "rim_roughness": 0.24,
    "fb_hw": 0.880, "fb_sweep": 0.10, "fb_pow": 2.0, "fb_belly": 0.018,
    "fb_z_bot": 0.335, "fb_z_mid": 0.515, "fb_z_top": 0.705, "fb_upper_cut": 0.64, "fb_upper_pull": 0.04,
    "rb_hw": 0.895, "rb_sweep": 0.08, "rb_pow": 2.0, "rb_belly": 0.016,
    "rb_z_bot": 0.285, "rb_z_mid": 0.545, "rb_z_top": 0.885, "rb_upper_cut": 0.74, "rb_upper_pull": 0.04,
    "a_foot_y": -0.520, "c_foot_y": 1.480, "no_b_pillar": True, "c_pillar_w": 0.240,
    "hood_crown": 0.018, "deck_crown": 0.012, "side_strip": False,
    "door_handle_ys": [0.540], "handle_mat": "Rim", "mirror_mat": "Rim",
    "shut_line_ys": [-0.460, 0.660],
    "side_profile": [
        (-2.220, 0.335, 0.515, 0.705, 0.875, 0.925, 0.895),
        (-1.550, 0.215, 0.540, 0.825, 0.910, 0.955, 0.925),
        (-0.520, 0.195, 0.555, 0.865, 0.900, 0.955, 0.920),
        ( 0.660, 0.195, 0.575, 0.895, 0.905, 0.960, 0.925),
        ( 1.391, 0.215, 0.590, 0.915, 0.915, 0.965, 0.930),
        ( 2.520, 0.285, 0.545, 0.885, 0.885, 0.935, 0.898),
    ],
    "roof_pts": [
        (0.060, 1.335, 0.680, 0.030, 1.360),
        (0.560, 1.358, 0.690, 0.560, 1.380),
        (1.060, 1.332, 0.672, 1.075, 1.355),
    ],
    # Heads moved onto outer nose cone as crisp thin slits!
    "headlights": {"kind": "none"},
    "taillights": {"kind": "twin_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.565, "z_top": 0.735},
    "cam_loc": (-4.65, -5.25, 1.24), "cam_tgt": (0.0, -0.25, 0.68), "cam_lens": 40.0,
    "extra_fn": lambda mb, spec, fp, rp, p, a, ip: (
        extra(mb, spec, fp, rp, p, a, ip),
        mb.add_box((0.46, -2.79, 0.525), (0.38, 0.026, 0.042), "Head_Lamp", rot_euler=(0.24, 0.0, 0.20)),
    ),
}

if __name__ == "__main__":
    run_car_build("24", "Condor", "Tier_C", SPEC, __file__)
