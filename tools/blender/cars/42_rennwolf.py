"""42 Rennwolf — Halvorsen touring coupe (BMW M3 E46 inspired, smooth low-poly remodel).

Sculpted street-coupe base model with accurate E46 coupe proportions:
- Smoothly wrapped front and rear bumper corners (no blocky 90-deg edges)
- Sculpted E46 M3 flared fenders with 9-point smooth wheel arches and subtle arch lips
- Contoured hood with central power dome and rolled fender-top shoulders
- Arched low coupe roofline with watertight glass, slim B-pillar, and Hofmeister kink
- Subtle DriftLine alterations to the split twin grille, dual-projector headlights,
  wrap-around dual-bar taillights, and lower bumper intakes
- Clean Paint_Rennwolf bodywork so all liveries and body kits apply seamlessly
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import (
    MeshBuilder,
    make_materials,
    build_wheel,
    bake_vertex_colors,
    set_smooth_by_crease,
    tri_count,
    setup_render_scene,
    render_from,
    lerp,
    offset_y,
    offset_xy,
)


SPEC = {
    "length": 4.492,
    "width": 1.800,
    "height": 1.345,
    "wheelbase": 2.731,
    "front_overhang": 0.805,
    "wheel_r": 0.330,
    "rim_r": 0.236,
    "tire_w": 0.255,
    "track_f": 1.545,
    "track_r": 1.565,
    "arch_r": 0.366,
    "arch_z": 0.334,
    "sill_z": 0.145,
    "wheel_sides": 16,
    "wheel_style": "multi_spoke",
    "paint_hex": "C2C9D1",
    "paint_metallic": 0.56,
    "paint_roughness": 0.24,
    "coat_weight": 0.94,
    "coat_roughness": 0.06,
    "rim_hex": "D4D8DC",
    "rim_metallic": 0.76,
    "rim_roughness": 0.24,
    "glass_hex": "1B2935",
    "trim_hex": "17181C",
    "cam_loc": (4.35, -4.55, 1.22),
    "cam_tgt": (0.0, -0.02, 0.60),
    "cam_lens": 44.0,
}


def _interp_profile(y, pts):
    if y <= pts[0][0]:
        return pts[0][1:]
    if y >= pts[-1][0]:
        return pts[-1][1:]
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        if a[0] <= y <= b[0]:
            t = (y - a[0]) / max(1e-5, b[0] - a[0])
            return tuple(lerp(a[k], b[k], t) for k in range(1, len(a)))
    return pts[-1][1:]


def _fender_flare(y, y_fa, y_ra):
    """Smooth E46 M3 muscular fender flare over front and rear wheels."""
    df = math.exp(-((y - y_fa) / 0.38) ** 2)
    dr = math.exp(-((y - y_ra) / 0.43) ** 2)
    return 0.032 * df + 0.042 * dr


def build_rennwolf_body(car_name, spec, mats):
    paint = f"Paint_{car_name}"
    mat_order = [paint, "Car_Glass", "Trim", "Grille_Dark", "Rim", "Head_Lamp", "Tail_Lamp"]
    mb = MeshBuilder(mat_order)

    L = spec["length"]
    FO = spec["front_overhang"]
    WB = spec["wheelbase"]
    y_front = -L * 0.5
    y_rear = L * 0.5
    y_fa = y_front + FO
    y_ra = y_fa + WB
    arch_r = spec["arch_r"]
    arch_z = spec["arch_z"]
    z_sill = spec["sill_z"]

    # Smoothly curved front & rear bumper plan/profile surfaces
    fb_hw = 0.825
    fb_z_bot = 0.162
    fb_z_low = 0.315
    fb_z_mid = 0.460
    fb_z_top = 0.640

    rb_hw = 0.818
    rb_z_bot = 0.198
    rb_z_low = 0.370
    rb_z_mid = 0.555
    rb_z_top = 0.848

    def front_pt(u, z):
        x = u * fb_hw
        # Stronger plan-view curve near corners (u^2.1) for sleek rounded E46 nose
        y_plan = y_front + 0.012 + 0.280 * (u ** 2.05)
        t = min(1.0, max(0.0, (z - fb_z_bot) / (fb_z_top - fb_z_bot)))
        y_prof = -0.042 * math.sin(t * math.pi)
        if z > 0.47:
            v = (z - 0.47) / (fb_z_top - 0.47)
            y_prof += 0.115 * (v ** 1.32)
        if z < 0.23:
            v = (0.23 - z) / (0.23 - fb_z_bot)
            y_prof += 0.030 * (v ** 1.25)
        return (x, y_plan + y_prof, z)

    def rear_pt(u, z):
        x = u * rb_hw
        y_plan = y_rear - 0.012 - 0.245 * (u ** 2.05)
        t = min(1.0, max(0.0, (z - rb_z_bot) / (rb_z_top - rb_z_bot)))
        y_prof = 0.032 * math.sin(t * math.pi)
        if z > 0.68:
            v = (z - 0.68) / (rb_z_top - 0.68)
            y_prof -= 0.068 * (v ** 1.3)
        if z < 0.29:
            v = (0.29 - z) / (0.29 - rb_z_bot)
            y_prof -= 0.044 * (v ** 1.25)
        return (x, y_plan + y_prof, z)

    # Base side profile: (y, z_bot, z_mid, z_belt, hw_bot, hw_mid, hw_belt)
    # Tapers cleanly at nose & tail so bumper-to-fender transitions are smooth, not boxy!
    side_prof = [
        (-1.954, 0.162, 0.460, 0.640, 0.818, 0.842, 0.808),
        (-1.760, 0.155, 0.495, 0.725, 0.838, 0.862, 0.828),
        (-1.441, 0.148, 0.520, 0.768, 0.845, 0.868, 0.834),
        (-0.620, 0.145, 0.538, 0.822, 0.836, 0.864, 0.830),
        ( 0.280, 0.148, 0.558, 0.850, 0.836, 0.866, 0.830),
        ( 1.290, 0.160, 0.585, 0.872, 0.848, 0.872, 0.834),
        ( 1.720, 0.178, 0.575, 0.862, 0.835, 0.858, 0.818),
        ( 1.989, 0.198, 0.555, 0.848, 0.812, 0.834, 0.794),
    ]

    # 9-point smooth wheel arches (every 22.5 deg)
    arch_angles = (0, 22.5, 45, 67.5, 90, 112.5, 135, 157.5, 180)
    fa_ys = [y_fa - math.cos(math.radians(a)) * arch_r for a in arch_angles]
    ra_ys = [y_ra - math.cos(math.radians(a)) * arch_r for a in arch_angles]

    y_fb_corner = front_pt(1.0, fb_z_mid)[1]
    y_rb_corner = rear_pt(1.0, rb_z_mid)[1]
    a_foot_y = -0.610
    b_pillar_y = 0.260
    c_foot_y = 1.440

    raw_ys = [y_fb_corner]
    if y_fb_corner < fa_ys[0] - 0.06:
        raw_ys.append(lerp(y_fb_corner, fa_ys[0], 0.50))
    raw_ys.extend(fa_ys)
    for ym in (a_foot_y, -0.180, b_pillar_y, 0.660):
        if fa_ys[-1] + 0.05 < ym < ra_ys[0] - 0.05:
            raw_ys.append(ym)
    raw_ys.extend(ra_ys)
    if ra_ys[-1] + 0.06 < y_rb_corner:
        raw_ys.append(lerp(ra_ys[-1], y_rb_corner, 0.50))
    raw_ys.append(y_rb_corner)

    stations = []
    fa_idx, ra_idx = [], []
    for y in raw_ys:
        zb, zm, zt, hwb, hwm, hwt = _interp_profile(y, side_prof)
        fl = _fender_flare(y, y_fa, y_ra)
        hwb += fl * 0.55
        hwm += fl
        hwt += fl * 0.58
        is_fa = any(abs(y - ay) < 1e-4 for ay in fa_ys)
        is_ra = any(abs(y - ay) < 1e-4 for ay in ra_ys)
        if is_fa:
            dy = y - y_fa
            if abs(dy) < arch_r - 1e-4:
                zb = max(zb, arch_z + math.sqrt(max(0.0, arch_r * arch_r - dy * dy)))
            fa_idx.append(len(stations))
        elif is_ra:
            dy = y - y_ra
            if abs(dy) < arch_r - 1e-4:
                zb = max(zb, arch_z + math.sqrt(max(0.0, arch_r * arch_r - dy * dy)))
            ra_idx.append(len(stations))
        zm = max(zm, zb + 0.032)
        stations.append((y, zb, zm, zt, hwb, hwm, hwt))

    # Align bumper corner stations cleanly to front_pt(1, z) / rear_pt(1, z)
    stations[0] = (y_fb_corner, fb_z_bot, fb_z_mid, fb_z_top, fb_hw, fb_hw + 0.012, fb_hw - 0.022)
    stations[-1] = (y_rb_corner, rb_z_bot, rb_z_mid, rb_z_top, rb_hw, rb_hw + 0.012, rb_hw - 0.024)

    # Smooth rocker undercut between wheels
    for i in range(1, len(stations) - 1):
        if i not in fa_idx and i not in ra_idx:
            y, zb, zm, zt, hwb, hwm, hwt = stations[i]
            stations[i] = (y, zb, zm, zt, hwb - 0.038, hwm, hwt)

    def pt_bot(s):
        return (s[4], s[0], s[1])

    def pt_low(s):
        # Smooth lower body swell (gives rounded automotive rocker-to-door transition)
        x = lerp(s[4], s[5], 0.72) + 0.008
        z = lerp(s[1], s[2], 0.45)
        return (x, s[0], z)

    def pt_mid(s):
        return (s[5], s[0], s[2])

    def pt_sh(i):
        s = stations[i]
        # Rounded upper fender shoulder rolling smoothly into the beltline
        x = lerp(s[5], s[6], 0.45) + 0.010
        z = lerp(s[2], s[3], 0.66)
        if 0 < i < len(stations) - 1:
            x += 0.010 * math.exp(-((s[0] - y_ra) / 0.45) ** 2)
        return (x, s[0], z)

    def pt_belt(s):
        return (s[6], s[0], s[3])

    # 1. Sculpted 4-band side body loft (bot -> low swell -> mid swage -> rounded shoulder -> belt)
    for i in range(len(stations) - 1):
        a, b = stations[i], stations[i + 1]
        mb.add_quad(pt_bot(a), pt_bot(b), pt_low(b), pt_low(a), paint)
        mb.add_quad(pt_low(a), pt_low(b), pt_mid(b), pt_mid(a), paint)
        mb.add_quad(pt_mid(a), pt_mid(b), pt_sh(i + 1), pt_sh(i), paint)
        mb.add_quad(pt_sh(i), pt_sh(i + 1), pt_belt(b), pt_belt(a), paint)

    # 2. Curved front bumper (4 horizontal x 3 vertical bands, seamlessly stitched to stations[0])
    fx_fracs = (0.0, 0.28, 0.56, 0.82, 1.0)
    z_bands_f = (fb_z_bot, fb_z_low, fb_z_mid, fb_z_top)
    s0 = stations[0]
    s0_ring = (pt_bot(s0), pt_low(s0), pt_mid(s0), pt_belt(s0))
    for k in range(len(fx_fracs) - 1):
        u0, u1 = fx_fracs[k], fx_fracs[k + 1]
        for j in range(3):
            zb, zt = z_bands_f[j], z_bands_f[j + 1]
            p00, p10, p11, p01 = front_pt(u0, zb), front_pt(u1, zb), front_pt(u1, zt), front_pt(u0, zt)
            if k == len(fx_fracs) - 2:
                p10 = s0_ring[j]
                p11 = s0_ring[j + 1]
            mb.add_quad(p00, p10, p11, p01, paint)
    # Close tiny triangle between pt_mid(s0), pt_sh(0), pt_belt(s0) on corner
    mb.add_tri(pt_mid(s0), pt_sh(0), pt_belt(s0), paint)

    # 3. Sculpted hood with E46 M3 power dome & rolled fender shoulders
    fb_c0 = front_pt(0.0, fb_z_top)
    fb_c1 = front_pt(0.28, fb_z_top)
    fb_c2 = front_pt(0.56, fb_z_top)
    fb_c3 = front_pt(0.82, fb_z_top)
    fb_co = pt_belt(s0)

    a_prof = _interp_profile(a_foot_y, side_prof)
    a_fl = _fender_flare(a_foot_y, y_fa, y_ra)
    a_foot_out = (a_prof[5] + a_fl * 0.58, a_foot_y, a_prof[2])
    a_foot_ctr = (0.0, a_foot_y - 0.068, a_prof[2] + 0.024)

    hood_ys = [s for s in stations if s[0] < a_foot_y - 0.03]
    hood_rows = [(fb_c0, fb_c1, fb_c2, fb_co)]
    for ss in hood_ys[1:]:
        t = (ss[0] - s0[0]) / max(0.1, a_foot_y - s0[0])
        dome = 0.028 * (math.sin(t * math.pi) ** 0.85)
        zc = lerp(fb_c0[2], a_foot_ctr[2], t ** 0.84) + dome
        yc = lerp(fb_c0[1], a_foot_ctr[1], t)
        x1 = ss[6] * 0.27
        y1 = lerp(yc, ss[0], 0.24)
        z1 = zc - 0.016 * math.sin(t * math.pi)
        x2 = ss[6] * 0.66
        y2 = lerp(yc, ss[0], 0.62)
        z2 = lerp(zc - dome * 0.65, ss[3], 0.42) + 0.014 * math.sin(t * math.pi)
        hood_rows.append(((0.0, yc, zc), (x1, y1, z1), (x2, y2, z2), pt_belt(ss)))
    hood_rows.append((
        a_foot_ctr,
        (a_foot_out[0] * 0.27, lerp(a_foot_ctr[1], a_foot_y, 0.22), lerp(a_foot_ctr[2], a_foot_out[2], 0.14)),
        (a_foot_out[0] * 0.66, lerp(a_foot_ctr[1], a_foot_y, 0.58), lerp(a_foot_ctr[2], a_foot_out[2], 0.44)),
        a_foot_out,
    ))
    for i in range(len(hood_rows) - 1):
        r0, r1 = hood_rows[i], hood_rows[i + 1]
        for k in range(3):
            mb.add_quad(r0[k + 1], r1[k + 1], r1[k], r0[k], paint)
    mb.add_tri(fb_c2, fb_c3, fb_co, paint)

    # 4. Curved rear bumper (4 horizontal x 3 vertical bands, seamlessly stitched to stations[-1])
    rx_fracs = (0.0, 0.30, 0.60, 0.84, 1.0)
    z_bands_r = (rb_z_bot, rb_z_low, rb_z_mid, rb_z_top)
    sl = stations[-1]
    sl_ring = (pt_bot(sl), pt_low(sl), pt_mid(sl), pt_belt(sl))
    for k in range(len(rx_fracs) - 1):
        u0, u1 = rx_fracs[k], rx_fracs[k + 1]
        for j in range(3):
            zb, zt = z_bands_r[j], z_bands_r[j + 1]
            p00, p10, p11, p01 = rear_pt(u0, zb), rear_pt(u1, zb), rear_pt(u1, zt), rear_pt(u0, zt)
            if k == len(rx_fracs) - 2:
                p10 = sl_ring[j]
                p11 = sl_ring[j + 1]
            mb.add_quad(p10, p00, p01, p11, paint)
    mb.add_tri(pt_belt(sl), pt_sh(len(stations) - 1), pt_mid(sl), paint)

    # Sculpted coupe trunk deck with subtle integrated M3 lip
    c_prof = _interp_profile(c_foot_y, side_prof)
    c_fl = _fender_flare(c_foot_y, y_fa, y_ra)
    c_foot_out = (c_prof[5] + c_fl * 0.58, c_foot_y, c_prof[2])
    c_foot_ctr = (0.0, c_foot_y + 0.036, c_prof[2] + 0.022)
    rb_c0 = rear_pt(0.0, rb_z_top)
    rb_c1 = rear_pt(0.30, rb_z_top)
    rb_c2 = rear_pt(0.60, rb_z_top)
    rb_c3 = rear_pt(0.84, rb_z_top)
    rb_co = pt_belt(sl)
    lip_c0 = (0.0, rb_c0[1], rb_c0[2] + 0.015)
    lip_c1 = (rb_c1[0], rb_c1[1], rb_c1[2] + 0.014)
    lip_c2 = (rb_c2[0], rb_c2[1], rb_c2[2] + 0.011)
    c_mid = (c_foot_out[0] * 0.52, lerp(c_foot_ctr[1], c_foot_y, 0.44), lerp(c_foot_ctr[2], c_foot_out[2], 0.34))
    mb.add_quad(c_foot_out, rb_co, lip_c2, c_mid, paint)
    mb.add_quad(c_mid, lip_c2, lip_c1, c_foot_ctr, paint)
    mb.add_tri(c_foot_ctr, lip_c1, lip_c0, paint)
    mb.add_tri(lip_c2, rb_co, rb_c3, paint)
    mb.add_tri(lip_c2, rb_c3, rb_c2, paint)
    mb.add_quad(lip_c0, lip_c1, rb_c1, rb_c0, paint)
    mb.add_quad(lip_c1, lip_c2, rb_c2, rb_c1, paint)

    # 5. Underbody & deep wheel well liners
    arch_set = set(fa_idx[:-1] + ra_idx[:-1])
    arch_depth = 0.24
    for i in range(len(stations) - 1):
        a, b = stations[i], stations[i + 1]
        pa, pb = pt_bot(a), pt_bot(b)
        if i in arch_set:
            ia = (pa[0] - arch_depth, pa[1], z_sill)
            ib = (pb[0] - arch_depth, pb[1], z_sill)
            mb.add_quad((0.0, pa[1], z_sill), (0.0, pb[1], z_sill), ib, ia, "Grille_Dark")
            mb.add_quad(pa, ia, ib, pb, "Trim")
            mb.add_quad(ia, (ia[0], pa[1], z_sill), (ib[0], pb[1], z_sill), ib, "Grille_Dark")
        else:
            mb.add_quad((0.0, pa[1], pa[2]), (0.0, pb[1], pb[2]), pb, pa, "Grille_Dark")
    mb.add_tri(front_pt(0.0, fb_z_bot), pt_bot(s0), (0.0, s0[0], fb_z_bot), "Grille_Dark")
    mb.add_tri(pt_bot(sl), rear_pt(0.0, rb_z_bot), (0.0, sl[0], rb_z_bot), "Grille_Dark")

    # 6. Sleek E46 Coupe Greenhouse — 100% watertight roof, glass & Hofmeister kink
    roof_pts = [
        (-0.015, 1.280, 0.585, -0.052, 1.312),
        ( 0.340, 1.315, 0.602,  0.340, 1.345),
        ( 0.700, 1.302, 0.594,  0.705, 1.334),
        ( 0.975, 1.268, 0.572,  0.998, 1.298),
    ]
    for i in range(len(roof_pts) - 1):
        a, b = roof_pts[i], roof_pts[i + 1]
        pa, pb = (a[2], a[0], a[1]), (b[2], b[0], b[1])
        ca, cb = (0.0, a[3], a[4]), (0.0, b[3], b[4])
        mb.add_quad(pa, pb, cb, ca, paint)

    r_out = [(r[2], r[0], r[1]) for r in roof_pts]
    r0_out, r0_ctr = r_out[0], (0.0, roof_pts[0][3], roof_pts[0][4])
    rl_out, rl_ctr = r_out[-1], (0.0, roof_pts[-1][3], roof_pts[-1][4])

    # Curved Windshield
    a_pil_w = 0.058
    ws_b_mid = (a_foot_out[0] * 0.48, lerp(a_foot_ctr[1], a_foot_out[1], 0.25), lerp(a_foot_ctr[2], a_foot_out[2], 0.24))
    ws_b_in = (a_foot_out[0] - a_pil_w, a_foot_out[1] + 0.002, a_foot_out[2] + 0.004)
    ws_t_mid = (r0_out[0] * 0.48, lerp(r0_ctr[1], r0_out[1], 0.28), lerp(r0_ctr[2], r0_out[2], 0.28))
    ws_t_in = (r0_out[0] - a_pil_w * 0.72, r0_out[1] - 0.004, r0_out[2] - 0.002)
    mb.add_quad(ws_b_mid, a_foot_ctr, r0_ctr, ws_t_mid, "Car_Glass")
    mb.add_quad(ws_b_in, ws_b_mid, ws_t_mid, ws_t_in, "Car_Glass")
    mb.add_quad(a_foot_out, ws_b_in, ws_t_in, r0_out, paint)
    cowl_d = 0.050
    mb.add_quad((ws_b_mid[0], ws_b_mid[1] - cowl_d, ws_b_mid[2] - 0.002),
                (0.0, a_foot_ctr[1] - cowl_d, a_foot_ctr[2] - 0.003), a_foot_ctr, ws_b_mid, "Trim")
    mb.add_quad((ws_b_in[0] + 0.01, ws_b_in[1] - cowl_d, ws_b_in[2] - 0.005),
                (ws_b_mid[0], ws_b_mid[1] - cowl_d, ws_b_mid[2] - 0.002), ws_b_mid, ws_b_in, "Trim")

    # Curved Rear Window
    c_pil_w = 0.160
    rw_b_mid = (c_foot_out[0] * 0.48, lerp(c_foot_ctr[1], c_foot_out[1], 0.28), lerp(c_foot_ctr[2], c_foot_out[2], 0.28))
    rw_b_in = (c_foot_out[0] - c_pil_w * 0.88, c_foot_out[1] - 0.006, c_foot_out[2] + 0.004)
    rw_t_mid = (rl_out[0] * 0.48, lerp(rl_ctr[1], rl_out[1], 0.28), lerp(rl_ctr[2], rl_out[2], 0.28))
    rw_t_in = (rl_out[0] - c_pil_w * 0.48, rl_out[1] + 0.004, rl_out[2] - 0.002)
    mb.add_quad(c_foot_ctr, rw_b_mid, rw_t_mid, rl_ctr, "Car_Glass")
    mb.add_quad(rw_b_mid, rw_b_in, rw_t_in, rw_t_mid, "Car_Glass")
    mb.add_quad(rw_b_in, c_foot_out, rl_out, rw_t_in, paint)

    # Watertight side greenhouse (all quads share exact boundary vertices!)
    def belt_at(y):
        p = _interp_profile(y, side_prof)
        fl = _fender_flare(y, y_fa, y_ra)
        return (p[5] + fl * 0.58, y, p[2])

    b_a = belt_at(a_foot_y)
    b_b0 = belt_at(b_pillar_y - 0.020)
    b_b1 = belt_at(b_pillar_y + 0.022)
    y_kink_bot = 1.135
    b_kink = belt_at(y_kink_bot)
    b_c = belt_at(c_foot_y)

    # Upper painted roof cant rail
    g_top = [(p[0] + 0.010, p[1], p[2] - 0.022) for p in r_out]
    for i in range(len(r_out) - 1):
        mb.add_quad(g_top[i], g_top[i + 1], r_out[i + 1], r_out[i], paint)

    # Lower black window sill trim strip (shared top edge = sill_top)
    def sill_up(pt):
        return (pt[0] - 0.006, pt[1], pt[2] + 0.016)

    s_a = sill_up(b_a)
    s_a_in = (b_a[0] - 0.006, b_a[1] + 0.072, b_a[2] + 0.016)
    s_b0 = sill_up(b_b0)
    s_b1 = sill_up(b_b1)
    s_kink = sill_up(b_kink)

    mb.add_quad(b_a, b_b0, s_b0, s_a, "Trim")
    mb.add_quad(b_b0, b_b1, s_b1, s_b0, "Trim")
    mb.add_quad(b_b1, b_kink, s_kink, s_b1, "Trim")

    # Slim A-pillar side cheek (connects s_a -> s_a_in -> g_top[0] -> r_out[0])
    mb.add_quad(s_a, s_a_in, g_top[0], r_out[0], paint)

    # Front door glass (watertight, outward normal!)
    t_b0 = (g_top[1][0], g_top[1][1] - 0.018, g_top[1][2])
    t_b1 = (g_top[1][0], g_top[1][1] + 0.018, g_top[1][2])
    mb.add_quad(s_a_in, s_b0, t_b0, g_top[0], "Car_Glass")

    # Slim matte-black B-pillar divider
    mb.add_quad(s_b0, s_b1, t_b1, t_b0, "Trim")

    # Rear quarter glass with Hofmeister kink
    q_top_mid = g_top[2]
    q_top_end = (lerp(g_top[2][0], g_top[3][0], 0.84), lerp(g_top[2][1], g_top[3][1], 0.84), lerp(g_top[2][2], g_top[3][2], 0.84))
    kink_elbow = (lerp(s_kink[0], q_top_end[0], 0.32), 1.175, lerp(s_kink[2], q_top_end[2], 0.32))
    mb.add_quad(s_b1, s_kink, q_top_mid, t_b1, "Car_Glass")
    mb.add_quad(s_kink, kink_elbow, q_top_end, q_top_mid, "Car_Glass")

    # Sculpted C-pillar wrapping smoothly around the Hofmeister kink
    mb.add_quad(b_kink, b_c, r_out[3], kink_elbow, paint)
    mb.add_tri(b_kink, kink_elbow, s_kink, paint)
    mb.add_tri(kink_elbow, r_out[3], q_top_end, paint)
    mb.add_tri(q_top_end, r_out[3], g_top[3], paint)

    # 7. Front Fascia Details (DriftLine Halvorsen interpretation of E46 M3)
    # 7a. Twin split hexagonal-kidney grilles flush with curved nose
    g_zb, g_zt = 0.495, 0.598
    p00 = offset_y(front_pt(0.055, g_zb), -0.012)
    p10 = offset_y(front_pt(0.355, g_zb + 0.008), -0.012)
    p11 = offset_y(front_pt(0.355, g_zt - 0.008), -0.012)
    p01 = offset_y(front_pt(0.055, g_zt), -0.012)
    mb.add_quad(p00, p10, p11, p01, "Rim")
    i00 = offset_y(front_pt(0.080, g_zb + 0.013), -0.019)
    i10 = offset_y(front_pt(0.330, g_zb + 0.017), -0.019)
    i11 = offset_y(front_pt(0.330, g_zt - 0.017), -0.019)
    i01 = offset_y(front_pt(0.080, g_zt - 0.013), -0.019)
    mb.add_quad(i00, i10, i11, i01, "Grille_Dark")

    # 7b. Wide lower central air intake (split at u=0.25 to follow bumper curve) + twin side brake ducts
    li_zb, li_zt = 0.195, 0.348
    for ua, ub in ((0.0, 0.25), (0.25, 0.45)):
        ub_t = 0.42 if ub > 0.4 else ub
        mb.add_quad(offset_y(front_pt(ua, li_zb), -0.015), offset_y(front_pt(ub, li_zb), -0.015),
                    offset_y(front_pt(ub_t, li_zt), -0.015), offset_y(front_pt(ua, li_zt), -0.015), "Grille_Dark")
        mb.add_quad(offset_y(front_pt(ua, 0.262), -0.022), offset_y(front_pt(ub_t, 0.262), -0.022),
                    offset_y(front_pt(ub_t, 0.280), -0.022), offset_y(front_pt(ua, 0.280), -0.022), "Trim")
    mb.add_quad(offset_y(front_pt(0.55, 0.208), -0.014), offset_y(front_pt(0.84, 0.224), -0.014),
                offset_y(front_pt(0.81, 0.332), -0.014), offset_y(front_pt(0.55, 0.328), -0.014), "Grille_Dark")

    # 7c. Flush contoured E46-inspired headlights with DriftLine twin lenses + upper brow
    hl_u0, hl_um, hl_u1 = 0.43, 0.69, 0.94
    hl_zb, hl_zt = 0.495, 0.598
    b0 = offset_y(front_pt(hl_u0, hl_zb), -0.013)
    bm = offset_y(front_pt(hl_um, hl_zb - 0.002), -0.015)
    b1 = offset_y(front_pt(hl_u1, hl_zb + 0.014), -0.011)
    t1 = offset_y(front_pt(hl_u1, hl_zt + 0.010), -0.011)
    tm = offset_y(front_pt(hl_um, hl_zt + 0.004), -0.015)
    t0 = offset_y(front_pt(hl_u0, hl_zt - 0.004), -0.013)
    mb.add_quad(b0, bm, tm, t0, "Trim")
    mb.add_quad(bm, b1, t1, tm, "Trim")
    for ua, ub in ((0.46, 0.65), (0.70, 0.89)):
        l00 = offset_y(front_pt(ua, 0.510), -0.021)
        l10 = offset_y(front_pt(ub, 0.516), -0.021)
        l11 = offset_y(front_pt(ub, 0.568), -0.021)
        l01 = offset_y(front_pt(ua, 0.564), -0.021)
        mb.add_quad(l00, l10, l11, l01, "Head_Lamp")
    mb.add_quad(offset_y(front_pt(0.45, 0.576), -0.020), offset_y(front_pt(0.90, 0.588), -0.020),
                offset_y(front_pt(0.90, 0.597), -0.020), offset_y(front_pt(0.45, 0.585), -0.020), "Rim")

    # 8. Rear Fascia Details (Contoured E46-inspired taillights + quad exhausts)
    tl_u0, tl_um, tl_u1 = 0.43, 0.72, 0.94
    tl_zb, tl_zt = 0.652, 0.790
    rb0 = offset_y(rear_pt(tl_u0, tl_zb), 0.014)
    rbm = offset_y(rear_pt(tl_um, tl_zb), 0.016)
    rb1 = offset_y(rear_pt(tl_u1, tl_zb + 0.008), 0.012)
    rt1 = offset_y(rear_pt(tl_u1, tl_zt), 0.012)
    rtm = offset_y(rear_pt(tl_um, tl_zt), 0.016)
    rt0 = offset_y(rear_pt(tl_u0, tl_zt - 0.006), 0.014)
    mb.add_quad(rbm, rb0, rt0, rtm, "Trim")
    mb.add_quad(rb1, rbm, rtm, rt1, "Trim")
    for z_lo, z_hi in ((0.666, 0.704), (0.730, 0.768)):
        mb.add_quad(offset_y(rear_pt(0.72, z_lo), 0.022), offset_y(rear_pt(0.46, z_lo), 0.022),
                    offset_y(rear_pt(0.46, z_hi), 0.022), offset_y(rear_pt(0.72, z_hi), 0.022), "Tail_Lamp")
        mb.add_quad(offset_y(rear_pt(0.92, z_lo + 0.005), 0.018), offset_y(rear_pt(0.72, z_lo), 0.022),
                    offset_y(rear_pt(0.72, z_hi), 0.022), offset_y(rear_pt(0.92, z_hi + 0.005), 0.018), "Tail_Lamp")

    # Recessed rear license plate cove
    mb.add_quad(offset_y(rear_pt(0.24, 0.635), 0.010), offset_y(rear_pt(0.0, 0.635), 0.010),
                offset_y(rear_pt(0.0, 0.758), 0.010), offset_y(rear_pt(0.24, 0.758), 0.010), "Trim")

    # Lower rear dark valance + iconic M3 E46 quad chrome exhaust tips
    mb.add_quad(offset_y(rear_pt(0.56, rb_z_bot + 0.006), 0.010), offset_y(rear_pt(0.0, rb_z_bot + 0.006), 0.010),
                offset_y(rear_pt(0.0, rb_z_bot + 0.120), 0.010), offset_y(rear_pt(0.56, rb_z_bot + 0.120), 0.010), "Grille_Dark")
    for u_tip in (0.28, 0.41):
        p = rear_pt(u_tip, rb_z_bot + 0.065)
        mb.add_disc((p[0], p[1] + 0.040, p[2]), 1.0, 0.035, 8, "Rim", thickness=0.046, mirror_x=True)
        mb.add_disc((p[0], p[1] + 0.042, p[2]), 1.0, 0.023, 8, "Grille_Dark", mirror_x=True)

    # 9. Sculpted side details: M3 fender gills, aero mirrors, flush door handles
    gill_y0, gill_y1 = -0.96, -0.77
    gp0 = _interp_profile(gill_y0, side_prof)
    gp1 = _interp_profile(gill_y1, side_prof)
    gx0 = gp0[4] + _fender_flare(gill_y0, y_fa, y_ra) + 0.007
    gx1 = gp1[4] + _fender_flare(gill_y1, y_fa, y_ra) + 0.007
    mb.add_quad((gx0, gill_y0, 0.650), (gx1, gill_y1, 0.660), (gx1, gill_y1, 0.702), (gx0, gill_y0, 0.692), "Grille_Dark")
    mb.add_quad((gx0 + 0.004, gill_y0 + 0.01, 0.672), (gx1 + 0.004, gill_y1 - 0.01, 0.680),
                (gx1 + 0.004, gill_y1 - 0.01, 0.688), (gx0 + 0.004, gill_y0 + 0.01, 0.680), "Rim")

    # Sculpted teardrop aero side mirrors
    mb.add_tapered_box(
        [(0.83, -0.44, 0.840), (0.98, -0.39, 0.848), (0.97, -0.39, 0.928), (0.84, -0.44, 0.918)],
        [(0.85, -0.55, 0.852), (0.95, -0.51, 0.860), (0.94, -0.51, 0.915), (0.85, -0.55, 0.908)],
        paint,
    )
    mb.add_quad((0.84, -0.39, 0.850), (0.97, -0.39, 0.853), (0.96, -0.39, 0.922), (0.85, -0.39, 0.913), "Trim")

    # Flush door handle
    dh_y = 0.16
    dh_p = _interp_profile(dh_y, side_prof)
    dh_x = dh_p[4] + 0.012
    mb.add_box((dh_x, dh_y, 0.735), (0.020, 0.130, 0.026), paint)

    # Finalize with smooth-by-crease (42 deg keeps curved panels silky smooth!)
    bmesh.ops.remove_doubles(mb.bm, verts=mb.bm.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(mb.bm, faces=mb.bm.faces)
    set_smooth_by_crease(mb.bm, 42.0)
    mesh = bpy.data.meshes.new("Body")
    mb.bm.to_mesh(mesh)
    mb.bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    bake_vertex_colors(mesh, mb.mat_names)
    obj = bpy.data.objects.new("Body", mesh)
    bpy.context.collection.objects.link(obj)
    for mn in mb.mat_names:
        obj.data.materials.append(mats[mn])
    return obj


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    def get_opt(flag):
        if flag in args:
            i = args.index(flag)
            if i + 1 < len(args):
                return args[i + 1]
        return None

    render_path = get_opt("--render")
    rear_path = get_opt("--rear")

    repo_root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
    blend_path = os.path.join(repo_root, "model-sources", "42_Rennwolf.blend")
    glb_path = os.path.join(repo_root, "assets", "cars", "Tier_B", "42_Rennwolf.glb")
    os.makedirs(os.path.dirname(blend_path), exist_ok=True)
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = make_materials("Rennwolf", SPEC)
    body = build_rennwolf_body("Rennwolf", SPEC, mats)

    y_fa = -SPEC["length"] * 0.5 + SPEC["front_overhang"]
    y_ra = y_fa + SPEC["wheelbase"]
    sides = SPEC["wheel_sides"]
    wz = SPEC["wheel_r"] * math.cos(math.pi / sides)
    wx_f = SPEC["track_f"] * 0.5
    wx_r = SPEC["track_r"] * 0.5

    wheels = [
        build_wheel("Wheel_FL", ( wx_f, y_fa, wz), True,  mats, SPEC),
        build_wheel("Wheel_FR", (-wx_f, y_fa, wz), False, mats, SPEC),
        build_wheel("Wheel_RL", ( wx_r, y_ra, wz), True,  mats, SPEC),
        build_wheel("Wheel_RR", (-wx_r, y_ra, wz), False, mats, SPEC),
    ]
    bpy.context.view_layer.update()

    b_tris = tri_count(body)
    w_tris = [tri_count(w) for w in wheels]
    all_objs = [body] + wheels
    xs, ys, zs = [], [], []
    for o in all_objs:
        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            xs.append(wc.x)
            ys.append(wc.y)
            zs.append(wc.z)
    print("=== 42 RENNWOLF (REMODELED PASS 2) ===")
    print(f"Body={b_tris} tris | Wheels={w_tris} | Total={b_tris + sum(w_tris)}")
    print(f"BBox W={max(xs)-min(xs):.3f} L={max(ys)-min(ys):.3f} H={max(zs)-min(zs):.3f} minZ={min(zs):.4f}")

    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    bpy.ops.object.select_all(action="DESELECT")
    for o in all_objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )

    if render_path or rear_path:
        helpers, gmat = setup_render_scene(res_x=960, res_y=600)
        if render_path:
            render_from(SPEC["cam_loc"], SPEC["cam_tgt"], SPEC["cam_lens"], os.path.abspath(render_path))
        if rear_path:
            render_from((3.55, 3.95, 1.22), (0.0, 0.15, 0.64), 44.0, os.path.abspath(rear_path))
        for tmp in helpers:
            bpy.data.objects.remove(tmp, do_unlink=True)
        bpy.data.materials.remove(gmat)


if __name__ == "__main__":
    main()
