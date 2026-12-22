"""36 Brawler — Chevrolet Camaro ZL1 (5th gen), silver, black hood with centre vent (Accent), low chopped roof, black wheels."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Signature ZL1 black center hood power-dome insert + recessed extractor vent (exact t**0.85 match, proud above hood!)
    import math
    def hood_z(y):
        a_p = interp_prof(spec["a_foot_y"], spec["side_profile"])
        y0, y1 = -2.228, spec["a_foot_y"]
        t = max(0.0, min(1.0, (y - y0) / (y1 - y0)))
        zc = (1.0 - (t ** 0.85)) * spec["fb_z_top"] + (t ** 0.85) * (a_p[2] + 0.014) + spec["hood_crown"] * math.sin(t * math.pi)
        return zc

    ys_h = (-2.08, -1.72, -1.26, -0.70)
    ws_h = (0.30, 0.37, 0.41, 0.42)
    h_lift = (0.022, 0.044, 0.046, 0.024)
    for i in range(len(ys_h) - 1):
        y0, y1 = ys_h[i], ys_h[i + 1]
        z0, z1 = hood_z(y0) + h_lift[i], hood_z(y1) + h_lift[i + 1]
        zb0, zb1 = hood_z(y0) - 0.002, hood_z(y1) - 0.002
        w0, w1 = ws_h[i], ws_h[i + 1]
        mb.add_quad((0.0, y0, z0), (w0 * 0.72, y0, z0 - 0.004), (w1 * 0.72, y1, z1 - 0.004), (0.0, y1, z1), accent)
        mb.add_quad((w0 * 0.72, y0, z0 - 0.004), (w0, y0, zb0), (w1, y1, zb1), (w1 * 0.72, y1, z1 - 0.004), accent)
    # Recessed dark heat-extractor louver panel sitting clearly on top of the black insert
    z_v0, z_v1 = hood_z(-1.86) + 0.045, hood_z(-1.38) + 0.052
    mb.add_quad((0.0, -1.86, z_v0), (0.20, -1.86, z_v0 - 0.003), (0.23, -1.38, z_v1 - 0.003), (0.0, -1.38, z_v1), "Grille_Dark")
    # Muscular rear haunch upper shoulders (clear above rear wheel arch!)
    r_ys = (0.86, 1.16, 1.44, 1.74, 2.02)
    r_dx = (0.008, 0.030, 0.036, 0.024, 0.006)
    r_dz = (0.006, 0.022, 0.026, 0.018, 0.004)
    for i in range(len(r_ys) - 1):
        y0, y1 = r_ys[i], r_ys[i + 1]
        p0, p1 = interp_prof(y0, spec["side_profile"]), interp_prof(y1, spec["side_profile"])
        mb.add_quad(
            (p0[5] + r_dx[i], y0, p0[2] - 0.10),
            (p1[5] + r_dx[i + 1], y1, p1[2] - 0.10),
            (p1[5] - 0.04, y1, p1[2] + r_dz[i + 1]),
            (p0[5] - 0.04, y0, p0[2] + r_dz[i]), paint
        )
    # Aggressive front chin splitter + side skirts + rear lip spoiler
    mb.add_box((0.0, -2.32, 0.172), (1.68, 0.18, 0.036), "Trim", mirror_x=False)
    mb.add_box((0.925, 0.04, 0.182), (0.046, 1.98, 0.048), "Trim")
    mb.add_box((0.0, 2.30, 1.032), (1.52, 0.14, 0.052), paint, mirror_x=False)


SPEC = {
    "length": 4.836, "width": 1.918, "height": 1.338, "wheelbase": 2.852, "front_overhang": 0.985,
    "wheel_r": 0.362, "rim_r": 0.252, "tire_w": 0.265, "track_f": 1.62, "track_r": 1.65,
    "arch_r": 0.398, "arch_z": 0.368, "sill_z": 0.165,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "A9B0B6", "paint_metallic": 0.48, "paint_roughness": 0.30,
    "accent_hex": "16181C", "accent_roughness": 0.50,  # black hood insert!
    "rim_hex": "1C1E22", "rim_metallic": 0.52, "rim_roughness": 0.34,  # black wheels!
    "fb_hw": 0.895, "fb_sweep": 0.21, "fb_pow": 1.72, "fb_belly": 0.030,
    "fb_z_bot": 0.185, "fb_z_mid": 0.495, "fb_z_top": 0.760, "fb_upper_cut": 0.64, "fb_upper_pull": 0.08,
    "rb_hw": 0.895, "rb_sweep": 0.16, "rb_pow": 1.78, "rb_belly": 0.028,
    "rb_z_bot": 0.215, "rb_z_mid": 0.565, "rb_z_top": 1.015, "rb_upper_cut": 0.82, "rb_upper_pull": 0.06,
    "a_foot_y": -0.460, "c_foot_y": 1.660, "no_b_pillar": True, "c_pillar_w": 0.250, "c_win_end_y": 1.240,
    "rail_drop": 0.052, "a_pillar_w": 0.070,
    "hood_crown": 0.022, "deck_crown": 0.016, "side_strip": False,
    "door_handle_ys": [0.460], "shut_line_ys": [-0.420, 0.580],
    "side_profile": [
        (-2.228, 0.185, 0.495, 0.760, 0.885, 0.935, 0.905),
        (-1.433, 0.168, 0.585, 0.925, 0.915, 0.955, 0.922),
        (-0.460, 0.165, 0.610, 0.992, 0.905, 0.952, 0.920),
        ( 0.580, 0.168, 0.630, 1.022, 0.912, 0.960, 0.926),
        ( 1.419, 0.180, 0.655, 1.052, 0.938, 0.994, 0.960),
        ( 2.270, 0.215, 0.565, 1.015, 0.880, 0.932, 0.896),
    ],
    # Very low chopped menacing greenhouse (slit-like side windows!)
    "roof_pts": [
        (0.140, 1.280, 0.665, 0.110, 1.304),
        (0.460, 1.308, 0.678, 0.460, 1.330),
        (0.800, 1.312, 0.675, 0.805, 1.336),
        (1.100, 1.286, 0.658, 1.115, 1.310),
        (1.320, 1.232, 0.636, 1.340, 1.254),
    ],
    "grille": {"u_max": 0.48, "z_bot": 0.585, "z_top": 0.700, "mat": "Grille_Dark"},
    "lower_intake": {"u_max": 0.52, "z_bot": 0.220, "z_top": 0.425},
    "headlights": {"kind": "twin_round", "u0": 0.52, "u1": 0.92, "z_bot": 0.590, "z_top": 0.695},
    "taillights": {"kind": "full_width_bar", "u0": 0.0, "u1": 0.92, "z_bot": 0.735, "z_top": 0.885},
    "cam_loc": (4.35, -4.45, 1.42), "cam_tgt": (0.0, -0.05, 0.64), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("36", "Brawler", "Tier_B", SPEC, __file__)
