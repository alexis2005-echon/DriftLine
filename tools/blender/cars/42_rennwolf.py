"""42 Rennwolf — BMW M3 GTR (E46 race), silver with blue livery (Accent), rear wing, widebody flares, splitter, kidney grille."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import run_car_build, shoulder, lerp


def flush_band(mb, spec, interp_prof, mat, y_mid, length, z_mid, slope, half):
    """A slanted stripe lying 6 mm off the flank."""
    y_ra = -spec["length"] * 0.5 + spec["front_overhang"] + spec["wheelbase"]

    def at(y, z):
        zb, zm, zt, hwb, hwm, hwt = interp_prof(y, spec["side_profile"])
        sx, sz = shoulder(hwm, hwt, zm, zt, y, y_ra)
        ring = [(zb, hwb), (max(zm, zb + 0.035), hwm), (sz, sx), (zt, hwt)]
        z = min(max(z, ring[0][0] + 0.01), zt - 0.01)
        x = hwt
        for (z0, x0), (z1, x1) in zip(ring, ring[1:]):
            if z <= z1:
                x = lerp(x0, x1, (z - z0) / max(1e-4, z1 - z0))
                break
        return (x + 0.007, y, z)

    n = 5
    for i in range(n):
        ya, yb = [y_mid + length * (k / n - 0.5) for k in (i, i + 1)]
        za, zc = [z_mid + (y - y_mid) * slope for y in (ya, yb)]
        mb.add_quad(at(ya, za - half), at(yb, zc - half), at(yb, zc + half), at(ya, za + half), mat)


def extra(mb, spec, front_pt, rear_pt, paint, accent, interp_prof):
    # Blue livery hood stripe & diagonal side livery stripes (Accent_Rennwolf!)
    mb.add_box((0.0, -1.26, 0.808), (0.58, 0.98, 0.032), accent, rot_euler=(0.14, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.36, -1.26, 0.798), (0.20, 0.92, 0.022), paint, rot_euler=(0.14, 0.0, 0.0))
    flush_band(mb, spec, interp_prof, accent, -0.35, 1.10, 0.560, 0.376, 0.078)
    flush_band(mb, spec, interp_prof, accent, 0.48, 0.98, 0.620, 0.400, 0.058)
    # Twin kidney grille
    mb.add_box((0.18, -2.238, 0.560), (0.27, 0.042, 0.148), "Rim", rot_euler=(0.06, 0.0, 0.05))
    mb.add_box((0.18, -2.248, 0.560), (0.22, 0.036, 0.112), "Grille_Dark", rot_euler=(0.06, 0.0, 0.05))
    # Big race GT rear wing on twin black uprights
    mb.add_box((0.0, 2.18, 1.245), (1.58, 0.28, 0.044), "Trim", rot_euler=(0.06, 0.0, 0.0), mirror_x=False)
    mb.add_box((0.62, 2.12, 1.060), (0.044, 0.24, 0.360), "Trim")
    # Widebody upper arch flares + aggressive front splitter
    mb.add_box((0.905, -1.44, 0.680), (0.058, 0.58, 0.062), accent)
    mb.add_box((0.912,  1.29, 0.705), (0.062, 0.60, 0.066), accent)
    mb.add_box((0.0, -2.22, 0.152), (1.76, 0.20, 0.036), paint, mirror_x=False)


SPEC = {
    "length": 4.492, "width": 1.840, "height": 1.350, "wheelbase": 2.731, "front_overhang": 0.805,
    "wheel_r": 0.330, "rim_r": 0.232, "tire_w": 0.255, "track_f": 1.59, "track_r": 1.61,
    "arch_r": 0.366, "arch_z": 0.334, "sill_z": 0.145,
    "wheel_sides": 16, "wheel_style": "multi_spoke",
    "paint_hex": "B8C0C8", "paint_metallic": 0.52, "paint_roughness": 0.28,  # silver base
    "accent_hex": "143884", "accent_metallic": 0.38, "accent_roughness": 0.30,  # iconic blue livery!
    "roof_mat": "accent",
    "rim_hex": "CFD3D6", "rim_metallic": 0.72, "rim_roughness": 0.26,
    "fb_hw": 0.855, "fb_sweep": 0.22, "fb_pow": 1.68, "fb_belly": 0.028,
    "fb_z_bot": 0.165, "fb_z_mid": 0.440, "fb_z_top": 0.650, "fb_upper_cut": 0.52, "fb_upper_pull": 0.08,
    "rb_hw": 0.855, "rb_sweep": 0.18, "rb_pow": 1.78, "rb_belly": 0.026,
    "rb_z_bot": 0.205, "rb_z_mid": 0.520, "rb_z_top": 0.895, "rb_upper_cut": 0.74, "rb_upper_pull": 0.05,
    "a_foot_y": -0.660, "c_foot_y": 1.440, "no_b_pillar": True, "c_pillar_w": 0.185,
    "hood_crown": 0.024, "deck_crown": 0.016, "side_strip": False,
    "diffuser_fins": 5, "exhaust_tips": [0.42, 0.52], "coat_weight": 0.92, "coat_roughness": 0.06,
    "door_handle_ys": [0.220], "shut_line_ys": [-0.600, 0.320],
    "side_profile": [
        (-2.020, 0.165, 0.440, 0.650, 0.845, 0.900, 0.868),
        (-1.440, 0.148, 0.520, 0.790, 0.875, 0.918, 0.885),
        (-0.660, 0.145, 0.535, 0.848, 0.865, 0.912, 0.880),
        ( 0.320, 0.146, 0.550, 0.878, 0.865, 0.912, 0.880),
        ( 1.290, 0.160, 0.565, 0.905, 0.880, 0.922, 0.888),
        ( 2.080, 0.205, 0.520, 0.895, 0.840, 0.885, 0.852),
    ],
    "roof_pts": [
        (-0.040, 1.300, 0.630, -0.065, 1.326),
        ( 0.420, 1.326, 0.640,  0.420, 1.350),
        ( 0.920, 1.306, 0.625,  0.935, 1.330),
    ],
    "lower_intake": {"u_max": 0.46, "z_bot": 0.200, "z_top": 0.355},
    "headlights": {"kind": "thin_slit", "u0": 0.46, "u1": 0.92, "z_bot": 0.520, "z_top": 0.630},
    "taillights": {"kind": "three_square_dots", "u0": 0.48, "u1": 0.92, "z_bot": 0.655, "z_top": 0.815},
    "cam_loc": (4.05, -4.25, 1.22), "cam_tgt": (0.0, -0.05, 0.62), "cam_lens": 42.0,
    "extra_fn": extra,
}

if __name__ == "__main__":
    run_car_build("42", "Rennwolf", "Tier_B", SPEC, __file__)
