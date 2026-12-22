"""67 Arachne — Porsche 918 Spyder, white OPEN-TOP roadster, windscreen frame, cockpit, twin roll hoops."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Open-top twin racing bucket seat headrests + black roll hoops behind seats!
    mb.add_box((0.36, 0.44, 0.840), (0.28, 0.16, 0.280), "Trim")
    mb.add_box((0.36, 0.56, 0.960), (0.24, 0.06, 0.260), "Carbon")
    mb.add_box((0.36, 0.68, 1.030), (0.20, 0.18, 0.095), paint, rot_euler=(-0.22, 0.0, 0.0))
    # Sculpted rear engine deck twin humps + top-exit exhausts
    mb.add_box((0.30, 1.18, 0.905), (0.28, 0.82, 0.085), paint, rot_euler=(-0.08, 0.0, 0.0))
    mb.add_disc((0.18, 1.06, 0.962), 1.0, 0.042, 8, "Rim", thickness=0.05)
    # Side vertical air intakes ahead of rear wheels
    mb.add_box((0.946, 0.72, 0.505), (0.030, 0.18, 0.340), "Grille_Dark", rot_euler=(-0.14, 0.0, 0.0))
    # Subtle rear ducktail/deployed wing
    mb.add_box((0.0, 2.12, 0.920), (1.46, 0.18, 0.032), paint, rot_euler=(0.08, 0.0, 0.0), mirror_x=False)
    # Front corner intakes + lower carbon lip
    mb.add_box((0.56, -2.10, 0.275), (0.34, 0.056, 0.135), "Grille_Dark", rot_euler=(0.0, 0.0, 0.26))
    mb.add_box((0.0, -2.06, 0.148), (1.36, 0.12, 0.024), "Carbon", mirror_x=False)


SPEC = {
    "length": 4.643, "width": 1.940, "height": 1.167, "wheelbase": 2.730, "front_overhang": 1.015,
    "wheel_r": 0.345, "rim_r": 0.252, "tire_w": 0.265, "track_f": 1.66, "track_r": 1.68,
    "arch_r": 0.380, "arch_z": 0.352, "sill_z": 0.142,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "DDE2E8", "paint_metallic": 0.22, "paint_roughness": 0.24,
    "use_carbon": True, "open_top": True, "ws_frame_trim": True,
    "ws_top_pts": (-0.080, 1.120, 0.640, -0.110, 1.148),
    "cockpit_z": 0.520,
    "rim_hex": "CFD4DA", "rim_metallic": 0.78, "rim_roughness": 0.20,  # silver wheels
    "fb_hw": 0.900, "fb_sweep": 0.30, "fb_pow": 1.52, "fb_belly": 0.030,
    "fb_z_bot": 0.152, "fb_z_mid": 0.375, "fb_z_top": 0.535, "fb_upper_cut": 0.43, "fb_upper_pull": 0.11,
    "rb_hw": 0.915, "rb_sweep": 0.24, "rb_pow": 1.64, "rb_belly": 0.028,
    "rb_z_bot": 0.195, "rb_z_mid": 0.505, "rb_z_top": 0.860, "rb_upper_cut": 0.70, "rb_upper_pull": 0.09,
    "a_foot_y": -0.680, "c_foot_y": 0.660, "a_pillar_w": 0.062,
    "hood_crown": -0.022, "deck_crown": 0.018, "side_strip": False,
    "door_handle_ys": [0.220], "shut_line_ys": [-0.580, 0.440],
    "side_profile": [
        (-2.022, 0.152, 0.375, 0.535, 0.888, 0.938, 0.905),
        (-1.307, 0.144, 0.455, 0.695, 0.930, 0.974, 0.942),
        (-0.560, 0.142, 0.490, 0.765, 0.918, 0.962, 0.930),
        ( 0.440, 0.144, 0.515, 0.805, 0.915, 0.958, 0.928),
        ( 1.423, 0.162, 0.560, 0.875, 0.942, 0.980, 0.950),
        ( 2.082, 0.195, 0.505, 0.860, 0.895, 0.940, 0.908),
    ],
    "lower_intake": {"u_max": 0.44, "z_bot": 0.172, "z_top": 0.305},
    "headlights": {"kind": "wide_rect", "u0": 0.52, "u1": 0.90, "z_bot": 0.425, "z_top": 0.520},
    "taillights": {"kind": "twin_round", "u0": 0.48, "u1": 0.92, "z_bot": 0.675, "z_top": 0.790},
    "cam_loc": (-4.25, -4.35, 1.32), "cam_tgt": (0.0, -0.05, 0.52), "cam_lens": 45.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("67", "Arachne", "Tier_S", SPEC, __file__)
