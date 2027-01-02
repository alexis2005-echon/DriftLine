"""Tactical Armored SWAT Vehicle (Heat 3 roadblocks) — Blender 5.x bpy.

Modeled after a modern heavy-duty tactical armored truck (BearCat / Gurkha class):
faceted ballistic armor hull, sloped power-dome hood, integrated split ballistic
windshield, flush-inset armored side viewports (no floating decals/slabs), open
hexagonal wheel arches with bolted armor flares, heavy ram bullbar & skid plate,
tactical running boards, twin rear armored doors, and low-profile roof hatch/rails.

Coordinate convention:
  Blender: -Y front, +Y rear, +Z up, +X left, -X right (1 unit = 1 metre).
  VehicleModels._glb_special bakes all surfaces to flat vertex colors using
  mat.albedo_color (Head* -> headlights, Tail* -> taillights) and mounts the
  flashing LED lightbar at y = -0.55, z = max_z - 0.05.
"""
import math
import os
import sys
import bpy

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "cars"))
from car_builder import MeshBuilder, hex_to_rgba, make_materials, tri_count

# Key dimensions (metres)
FRONT_AXLE_Y = -1.78
REAR_AXLE_Y = 1.56
WHEEL_R = 0.50
WHEEL_SIDES = 14
ARCH_R = 0.61
ARCH_Z = 0.52
SILL_Z = 0.54
BELT_Z = 1.54
ROOF_Z = 2.40

EXTRA_MATS = {
    "Armor_Dark": ("1B212C", 0.65, 0.20),
    "Steel":      ("4E5766", 0.42, 0.55),
    "Amber":      ("F5A21B", 0.30, 0.00),
    "Stripe":     ("A6B4C8", 0.45, 0.15),
}


def lerp3(a, b, t):
    return (
        a[0] + (b[0] - a[0]) * t,
        a[1] + (b[1] - a[1]) * t,
        a[2] + (b[2] - a[2]) * t,
    )


def add_quad_facing(mb, p0, p1, p2, p3, normal, mat_name, mirror_x=True):
    """Adds a quad oriented so its face normal agrees with `normal`."""
    u = (p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2])
    v = (p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2])
    cx = u[1] * v[2] - u[2] * v[1]
    cy = u[2] * v[0] - u[0] * v[2]
    cz = u[0] * v[1] - u[1] * v[0]
    if cx * normal[0] + cy * normal[1] + cz * normal[2] < 0.0:
        return mb.add_quad(p0, p3, p2, p1, mat_name, mirror_x=mirror_x)
    return mb.add_quad(p0, p1, p2, p3, mat_name, mirror_x=mirror_x)


def inset_panel(mb, q, margins, frame_mat, inner_mat, normal, depth_vec=(0.0, 0.0, 0.0), mirror_x=True):
    """Subdivides quad q (p0, p1, p2, p3) into a 4-piece outer frame and an optional
    recessed inner pane, oriented outward along `normal`. Zero overlapping faces."""
    a, b, c, d = q
    le, ri, bo, to = margins

    def at(u, v):
        return lerp3(lerp3(a, b, u), lerp3(d, c, u), v)

    outer = (at(le, bo), at(1.0 - ri, bo), at(1.0 - ri, 1.0 - to), at(le, 1.0 - to))
    for k in range(4):
        n = (k + 1) % 4
        add_quad_facing(mb, q[k], q[n], outer[n], outer[k], normal, frame_mat, mirror_x=mirror_x)

    dx, dy, dz = depth_vec
    if abs(dx) > 1e-5 or abs(dy) > 1e-5 or abs(dz) > 1e-5:
        inner = tuple((p[0] + dx, p[1] + dy, p[2] + dz) for p in outer)
        cx = sum(p[0] for p in outer) * 0.25
        cy = sum(p[1] for p in outer) * 0.25
        cz = sum(p[2] for p in outer) * 0.25
        for k in range(4):
            n = (k + 1) % 4
            mx = 0.5 * (outer[k][0] + outer[n][0])
            my = 0.5 * (outer[k][1] + outer[n][1])
            mz = 0.5 * (outer[k][2] + outer[n][2])
            # Frame reveal faces inward toward the pane center
            inward = (cx - mx, cy - my, cz - mz)
            add_quad_facing(mb, outer[k], outer[n], inner[n], inner[k], inward, "Trim", mirror_x=mirror_x)
        add_quad_facing(mb, inner[0], inner[1], inner[2], inner[3], normal, inner_mat, mirror_x=mirror_x)
    else:
        add_quad_facing(mb, outer[0], outer[1], outer[2], outer[3], normal, inner_mat, mirror_x=mirror_x)


def add_oct_arch_fender(mb, cy, arch_r, inner_x, outer_x, flare_w, flare_t, body_mat, flare_mat):
    """Builds an open trapezoidal/hexagonal armored wheel-arch cutout + bolted flare
    around axle `cy` on the +X side (mirrored automatically to -X)."""
    # 5 angular stations around the wheel arch (from front bottom to rear bottom)
    # Using an angled tactical trapezoid/octagon profile (very BearCat / armored truck)
    angles_deg = [180.0, 140.0, 112.0, 68.0, 40.0, 0.0]
    r_in = arch_r
    r_out = arch_r + flare_w

    def pts(r, x):
        out = []
        for deg in angles_deg:
            rad = math.radians(deg)
            y = cy + math.cos(rad) * r
            z = max(SILL_Z, ARCH_Z + math.sin(rad) * r * 0.96)
            out.append((x, y, z))
        return out

    # Wheel well inner liner (dark cavity behind the wheel)
    well_in = pts(r_in, inner_x)
    well_out = pts(r_in, outer_x)
    for i in range(len(angles_deg) - 1):
        mb.add_quad(well_in[i], well_in[i + 1], well_out[i + 1], well_out[i], "Trim")
    # Backplate of wheel well so you can't see through the chassis
    mb.add_quad(
        (inner_x, cy - r_in, SILL_Z),
        (inner_x, cy + r_in, SILL_Z),
        (inner_x, cy + r_in * 0.7, ARCH_Z + r_in * 0.96),
        (inner_x, cy - r_in * 0.7, ARCH_Z + r_in * 0.96),
        "Trim",
    )

    # Bolted armor fender flare wrapping outside the wheel arch
    fl_in_back = pts(r_in, outer_x - 0.01)
    fl_in_front = pts(r_in, outer_x + flare_t)
    fl_out_front = pts(r_out, outer_x + flare_t * 0.78)
    fl_out_back = pts(r_out, outer_x - 0.02)

    for i in range(len(angles_deg) - 1):
        # Outer lip face
        mb.add_quad(fl_in_front[i], fl_in_front[i + 1], fl_out_front[i + 1], fl_out_front[i], flare_mat)
        # Beveled top/outer rim of flare
        mb.add_quad(fl_out_front[i], fl_out_front[i + 1], fl_out_back[i + 1], fl_out_back[i], flare_mat)
        # Underside lip facing the tire
        mb.add_quad(fl_in_back[i], fl_in_back[i + 1], fl_in_front[i + 1], fl_in_front[i], "Trim")
    # Cap front & rear ends of the flare
    for e in (0, len(angles_deg) - 1):
        mb.add_quad(fl_in_back[e], fl_in_front[e], fl_out_front[e], fl_out_back[e], flare_mat)

    return fl_out_back  # outer contour on body side


def build_tactical_wheel(mb, y, k):
    """Chunky beveled off-road tire + deep-dish armored steel rim on side k (+1 or -1)."""
    cz = WHEEL_R * math.cos(math.pi / WHEEL_SIDES)
    x_in = 0.80
    x_out = 1.15
    x_sh = 1.11  # chamfered tire shoulder

    def ring(x, r):
        turn = math.pi / WHEEL_SIDES - math.pi * 0.5
        return [
            (k * x, y + math.cos(turn + math.tau * i / WHEEL_SIDES) * r, cz + math.sin(turn + math.tau * i / WHEEL_SIDES) * r)
            for i in range(WHEEL_SIDES)
        ]

    def band(a, b, mat):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            if k > 0:
                mb.add_quad(a[i], a[j], b[j], b[i], mat, mirror_x=False)
            else:
                mb.add_quad(a[j], a[i], b[i], b[j], mat, mirror_x=False)

    def cap(a, mat):
        verts = [mb.add_vert(p) for p in (a if k > 0 else reversed(a))]
        mb.add_face(verts, mat, mirror_x=False)

    r_tread = WHEEL_R
    r_side = WHEEL_R * 0.90
    r_rim = 0.285
    r_dish = 0.225
    r_hub = 0.115

    # Tire: inner shoulder -> tread -> outer shoulder -> sidewall -> rim lip
    t_in = ring(x_in, r_tread * 0.95)
    t_mid_in = ring(x_in + 0.04, r_tread)
    t_mid_out = ring(x_sh, r_tread)
    t_out = ring(x_out, r_side)
    rim_outer = ring(x_out, r_rim)
    rim_dish = ring(x_out - 0.075, r_dish)
    hub_base = ring(x_out - 0.075, r_hub)
    hub_cap = ring(x_out - 0.02, r_hub * 0.85)

    band(t_in, t_mid_in, "Tire")
    band(t_mid_in, t_mid_out, "Tire")
    band(t_mid_out, t_out, "Tire")
    band(t_out, rim_outer, "Tire")
    band(rim_outer, rim_dish, "Rim")
    band(rim_dish, hub_base, "Armor_Dark")
    band(hub_base, hub_cap, "Steel")
    cap(hub_cap, "Steel")
    # Inner face closed so it doesn't look hollow from underneath
    cap(list(reversed(t_in)), "Tire")


def build_hood_and_nose(mb, paint):
    """Sculpted sloped armored hood with raised power dome, angled front fascia,
    recessed armored grille, recessed dual headlights, and heavy ram bullbar."""
    # Hood side & top loft from front fascia (y=-2.84) to cowl (y=-1.26)
    # Cross-section rings (+X half): [lower_fender, belt_corner, hood_shoulder, dome_edge, center]
    r_front = [
        (1.04, -2.84, 0.82),
        (1.08, -2.82, 1.24),
        (0.96, -2.80, 1.38),
        (0.46, -2.76, 1.44),
        (0.00, -2.76, 1.46),
    ]
    r_mid = [
        (1.12, -2.05, 0.90),
        (1.12, -2.05, 1.36),
        (1.00, -2.05, 1.48),
        (0.52, -2.05, 1.56),
        (0.00, -2.05, 1.58),
    ]
    r_cowl = [
        (1.12, -1.26, 0.96),
        (1.12, -1.26, 1.48),
        (1.04, -1.26, 1.56),
        (0.56, -1.26, 1.63),
        (0.00, -1.26, 1.65),
    ]
    for a, b in ((r_front, r_mid), (r_mid, r_cowl)):
        for i in range(4):
            mat = "Armor_Dark" if i == 3 else paint
            mb.add_quad(a[i], a[i + 1], b[i + 1], b[i], mat)

    # Hood louver vents on the power dome sides (recessed dark strips, proud by 1cm bevel)
    mb.add_box((0.28, -1.62, 1.60), (0.34, 0.24, 0.03), "Grille_Dark", rot_euler=(0.12, 0.0, 0.0))

    # Front nose vertical fascia (split into center grille zone and outer headlight pods)
    # Center fascia: x in [-0.62, 0.62], z from 0.86 to 1.38
    nose_y_bot = -2.86
    nose_y_top = -2.80
    inset_panel(
        mb,
        [(-0.62, nose_y_bot, 0.86), (0.62, nose_y_bot, 0.86), (0.60, nose_y_top, 1.38), (-0.60, nose_y_top, 1.38)],
        (0.06, 0.06, 0.08, 0.10),
        "Armor_Dark",
        "Grille_Dark",
        normal=(0.0, -1.0, 0.0),
        depth_vec=(0.0, 0.06, 0.0),
        mirror_x=False,
    )
    # Heavy horizontal steel grille armor slats inside the cavity
    for gz in (0.96, 1.07, 1.18, 1.29):
        mb.add_box((0.0, -2.83, gz), (1.06, 0.04, 0.032), "Steel", mirror_x=False)
    # Center vertical grille divider bar
    mb.add_box((0.0, -2.83, 1.12), (0.045, 0.045, 0.42), "Steel", mirror_x=False)

    # Upper nose transition strip (z=1.38 to 1.46)
    add_quad_facing(mb, (0.0, nose_y_top, 1.38), (0.60, nose_y_top, 1.38), (0.46, -2.76, 1.44), (0.0, -2.76, 1.46), (0.0, -1.0, 0.5), paint)
    add_quad_facing(mb, (0.60, nose_y_top, 1.38), (1.08, -2.82, 1.24), (0.96, -2.80, 1.38), (0.46, -2.76, 1.44), (0.2, -1.0, 0.4), paint)

    # Outer headlight fascia panels (x from 0.62 to 1.06, mirrored to -X)
    inset_panel(
        mb,
        [(0.62, nose_y_bot, 0.86), (1.04, -2.84, 0.86), (1.08, -2.82, 1.24), (0.60, nose_y_top, 1.38)],
        (0.08, 0.10, 0.22, 0.26),
        paint,
        "Grille_Dark",
        normal=(0.0, -1.0, 0.0),
        depth_vec=(0.0, 0.05, 0.0),
        mirror_x=True,
    )
    # Recessed LED Head_Lamp lens + outer amber turn indicator
    mb.add_box((0.80, -2.83, 1.07), (0.28, 0.05, 0.16), "Head_Lamp")
    mb.add_box((0.99, -2.83, 1.07), (0.08, 0.05, 0.16), "Amber")

    # Lower front apron under fascia (connects to bumper, facing -Y)
    add_quad_facing(mb, (-1.04, -2.84, 0.56), (1.04, -2.84, 0.56), (1.04, -2.84, 0.86), (-1.04, -2.84, 0.86), (0.0, -1.0, 0.0), "Armor_Dark", mirror_x=False)

    # --- Heavy-Duty Tactical Ram Bumper & Bullbar ---
    # Swept-back armored bumper beam
    mb.add_tapered_box(
        [(-1.20, -2.80, 0.56), (1.20, -2.80, 0.56), (1.20, -2.80, 0.88), (-1.20, -2.80, 0.88)],
        [(-1.02, -3.08, 0.58), (1.02, -3.08, 0.58), (1.02, -3.08, 0.86), (-1.02, -3.08, 0.86)],
        "Trim",
        mirror_x=False,
    )
    # Front bumper steel center bash plate / winch fairlead
    mb.add_box((0.0, -3.095, 0.72), (0.64, 0.04, 0.16), "Steel", mirror_x=False)
    mb.add_box((0.0, -3.115, 0.72), (0.32, 0.03, 0.06), "Grille_Dark", mirror_x=False)
    # Recovery tow shackles
    mb.add_box((0.50, -3.11, 0.68), (0.07, 0.08, 0.10), "Steel")

    # Angled underbody skid plate sweeping back toward front axle
    mb.add_tapered_box(
        [(-0.76, -2.30, 0.42), (0.76, -2.30, 0.42), (0.76, -2.30, 0.52), (-0.76, -2.30, 0.52)],
        [(-0.84, -3.00, 0.54), (0.84, -3.00, 0.54), (0.84, -3.00, 0.60), (-0.84, -3.00, 0.60)],
        "Steel",
        mirror_x=False,
    )

    # Heavy tubular / plate A-frame push bar (bullbar)
    # Twin vertical push uprights with slight forward lean
    mb.add_tapered_box(
        [(0.42, -3.02, 0.84), (0.50, -3.02, 0.84), (0.50, -3.08, 1.34), (0.42, -3.08, 1.34)],
        [(0.42, -3.13, 0.84), (0.50, -3.13, 0.84), (0.50, -3.16, 1.34), (0.42, -3.16, 1.34)],
        "Trim",
        mirror_x=True,
    )
    # Horizontal bullbar crossbars (upper & mid)
    mb.add_box((0.0, -3.12, 1.32), (0.98, 0.065, 0.065), "Trim", mirror_x=False)
    mb.add_box((0.0, -3.10, 1.08), (0.96, 0.055, 0.055), "Trim", mirror_x=False)
    # Outer brush-guard wings protecting headlights
    mb.add_box((0.78, -3.02, 1.24), (0.56, 0.05, 0.05), "Trim", rot_euler=(0.0, 0.0, 0.24))
    mb.add_box((1.03, -2.95, 1.04), (0.05, 0.05, 0.40), "Trim")


def build_cabin_and_hull(mb, paint):
    """Faceted ballistic crew cabin with integrated raked split windshield,
    tumblehome armor flanks, flush-inset armored side viewports, side running
    boards, and twin armored rear doors."""
    # --- Main longitudinal hull stations ---
    # y_cowl = -1.26, y_a_top = -0.88 (windshield header), y_door_end = -0.02,
    # y_vp1 = 0.86, y_vp2 = 1.72, y_rear = 2.66
    y_cowl = -1.26
    y_head = -0.88
    y_door = -0.02
    y_s1 = 0.86
    y_s2 = 1.72
    y_rear = 2.66

    # --- Lower armored hull (sill to beltline, with cutouts kept clear of wheels) ---
    # Side rocker & mid-flank between front wheel arch and rear wheel arch
    # Front arch spans roughly y in [-2.39, -1.17]; rear arch spans roughly y in [0.95, 2.17]
    # Center body tub (narrower than wheels, safely tucked inside front/rear bulkheads)
    mb.add_box((0.0, -0.05, 0.86), (1.54, 4.90, 0.64), "Trim", mirror_x=False)
    # Solid dark interior cabin core (safely tucked inside cabin walls & rear bulkhead)
    mb.add_box((0.0, 0.74, 1.68), (1.80, 3.40, 1.24), "Trim", mirror_x=False)

    # Lower side panels (x=1.12 at belt, 1.06 at sill) facing +X:
    # 1. Between front & rear arches: y = -1.16 to +0.94
    add_quad_facing(mb, (1.06, -1.16, SILL_Z), (1.06, 0.94, SILL_Z), (1.12, 0.94, 0.92), (1.12, -1.16, 0.92), (1.0, 0.0, 0.0), "Armor_Dark")
    add_quad_facing(mb, (1.12, -1.16, 0.92), (1.12, 0.94, 0.92), (1.12, 0.94, BELT_Z), (1.12, -1.16, BELT_Z), (1.0, 0.0, 0.0), paint)
    # 2. Above front arch (seamlessly joins hood side at y=-1.26 to beltline)
    add_quad_facing(mb, (1.12, -1.26, 0.96), (1.12, -1.16, 0.92), (1.12, -1.16, BELT_Z), (1.12, -1.26, 1.48), (1.0, 0.0, 0.0), paint)
    add_quad_facing(mb, (1.12, -1.26, 1.48), (1.12, -1.16, BELT_Z), (1.12, -1.26, BELT_Z), (1.04, -1.26, 1.56), (1.0, 0.0, 0.3), paint)
    # 3. Above rear arch: y = 0.94 to 2.18, z = 1.12 to BELT_Z
    add_quad_facing(mb, (1.12, 0.94, 1.10), (1.12, 2.18, 1.10), (1.12, 2.18, BELT_Z), (1.12, 0.94, BELT_Z), (1.0, 0.0, 0.0), paint)
    # 4. Behind rear arch: y = 2.18 to y_rear (2.66)
    add_quad_facing(mb, (1.06, 2.18, SILL_Z + 0.06), (1.04, y_rear, SILL_Z + 0.14), (1.10, y_rear, 0.96), (1.12, 2.18, 0.92), (1.0, 0.0, 0.0), "Armor_Dark")
    add_quad_facing(mb, (1.12, 2.18, 0.92), (1.10, y_rear, 0.96), (1.10, y_rear, BELT_Z), (1.12, 2.18, BELT_Z), (1.0, 0.0, 0.0), paint)
    # 5. Front cheek ahead of front arch: y = -2.84 to -2.38
    add_quad_facing(mb, (1.04, -2.84, 0.62), (1.08, -2.38, SILL_Z + 0.04), (1.12, -2.38, 0.92), (1.04, -2.84, 0.86), (1.0, 0.0, 0.0), "Armor_Dark")

    # Subtle tactical armor beltline accent stripe (clean thin trim strip along flank)
    mb.add_box((1.132, 0.66, 1.46), (0.025, 3.82, 0.055), "Stripe")

    # --- Integrated Raked Split Ballistic Windshield ---
    ws_quad = [
        (0.055, y_cowl, 1.63),
        (1.03, y_cowl, 1.56),
        (0.95, y_head, 2.30),
        (0.055, y_head, 2.32),
    ]
    inset_panel(
        mb,
        ws_quad,
        (0.04, 0.12, 0.08, 0.10),
        paint,
        "Car_Glass",
        normal=(0.0, -0.9, 0.45),
        depth_vec=(0.0, 0.045, -0.015),
        mirror_x=True,
    )
    # Center ballistic windshield post (facing -Y/+Z)
    add_quad_facing(
        mb,
        (-0.055, y_cowl, 1.63),
        (0.055, y_cowl, 1.63),
        (0.055, y_head, 2.32),
        (-0.055, y_head, 2.32),
        (0.0, -0.9, 0.45),
        paint,
        mirror_x=False,
    )
    # Front roof brow / armored sun visor over windshield
    mb.add_tapered_box(
        [(-0.96, y_head, 2.30), (0.96, y_head, 2.30), (0.90, y_head + 0.08, ROOF_Z), (-0.90, y_head + 0.08, ROOF_Z)],
        [(-0.97, y_head - 0.14, 2.27), (0.97, y_head - 0.14, 2.27), (0.91, y_head - 0.06, 2.36), (-0.91, y_head - 0.06, 2.36)],
        "Armor_Dark",
        mirror_x=False,
    )
    # 3 amber heavy-truck roof clearance marker lights on the front brow
    for mx in (-0.52, 0.0, 0.52):
        mb.add_box((mx, y_head - 0.07, 2.36), (0.11, 0.07, 0.05), "Amber", mirror_x=False)

    # --- Upper Faceted Armor Cabin Sides (Tumblehome from x=1.12 at BELT_Z to x=0.98 at z=2.32) ---
    # 1. Front cab door side window (trapezoid following A-pillar rake!)
    cab_side = [
        (1.12, y_cowl, BELT_Z),
        (1.12, y_door, BELT_Z),
        (0.98, y_door, 2.32),
        (0.95, y_head, 2.30),
    ]
    inset_panel(
        mb,
        cab_side,
        (0.10, 0.10, 0.20, 0.15),
        paint,
        "Car_Glass",
        normal=(1.0, 0.0, 0.18),
        depth_vec=(-0.04, 0.0, 0.0),
        mirror_x=True,
    )
    # A-pillar corner bevel (proper triangle, not degenerate quad!) + front roof chamfer cap
    mb.add_tri((1.03, y_cowl, 1.56), (1.12, y_cowl, BELT_Z), (0.95, y_head, 2.30), paint)
    mb.add_tri((0.95, y_head, 2.30), (0.96, y_head + 0.08, 2.30), (0.90, y_head + 0.08, ROOF_Z), paint)

    # 2. Three troop-compartment armored side panels with sleek, mean ballistic gun-slit windows
    bays = [(y_door, y_s1), (y_s1, y_s2), (y_s2, y_rear)]
    for idx, (ya, yb) in enumerate(bays):
        xb = 1.10 if idx == 2 else 1.12
        xt = 0.96 if idx == 2 else 0.98
        bay_quad = [
            (1.12, ya, BELT_Z),
            (xb, yb, BELT_Z),
            (xt, yb, 2.32),
            (0.98, ya, 2.32),
        ]
        inset_panel(
            mb,
            bay_quad,
            (0.15, 0.15, 0.38, 0.26),
            paint,
            "Car_Glass",
            normal=(1.0, 0.0, 0.18),
            depth_vec=(-0.04, 0.0, 0.0),
            mirror_x=True,
        )
        # Small armored gun-port shutter plate below each rear viewport
        ym = 0.5 * (ya + yb)
        mb.add_box((1.09, ym, 1.67), (0.04, 0.14, 0.10), "Steel")

    # --- Chamfered Roof Edge & Main Roof Deck (z = ROOF_Z = 2.40) ---
    roof_stations = [
        (y_head,        0.90, 0.95, 2.30),
        (y_door,        0.92, 0.98, 2.32),
        (y_s1,          0.92, 0.98, 2.32),
        (y_s2,          0.92, 0.98, 2.32),
        (y_rear,        0.88, 0.96, 2.32),
    ]
    for a, b in zip(roof_stations, roof_stations[1:]):
        # Chamfered upper shoulder
        add_quad_facing(mb, (a[2], a[0], a[3]), (b[2], b[0], b[3]), (b[1], b[0], ROOF_Z), (a[1], a[0], ROOF_Z), (0.7, 0.0, 0.7), paint)
        # Flat roof deck
        add_quad_facing(mb, (a[1], a[0], ROOF_Z), (b[1], b[0], ROOF_Z), (0.0, b[0], ROOF_Z), (0.0, a[0], ROOF_Z), (0.0, 0.0, 1.0), paint)

    # --- Rear Armored Bulkhead & Twin Swing Doors (solid backed, outward-facing +Y) ---
    mb.add_tapered_box(
        [(-1.10, y_rear - 0.08, 0.96), (1.10, y_rear - 0.08, 0.96), (1.10, y_rear - 0.08, BELT_Z), (-1.10, y_rear - 0.08, BELT_Z)],
        [(-1.10, y_rear, 0.96), (1.10, y_rear, 0.96), (1.10, y_rear, BELT_Z), (-1.10, y_rear, BELT_Z)],
        paint,
        mirror_x=False,
    )
    mb.add_tapered_box(
        [(-1.04, y_rear - 0.08, 0.68), (1.04, y_rear - 0.08, 0.68), (1.10, y_rear - 0.08, 0.96), (-1.10, y_rear - 0.08, 0.96)],
        [(-1.04, y_rear, 0.68), (1.04, y_rear, 0.68), (1.10, y_rear, 0.96), (-1.10, y_rear, 0.96)],
        "Armor_Dark",
        mirror_x=False,
    )
    # Rear upper bulkhead split into two armored swing doors (left & right, mirrored)
    rear_door = [
        (0.03, y_rear, BELT_Z),
        (0.76, y_rear, BELT_Z),
        (0.72, y_rear, 2.32),
        (0.03, y_rear, 2.32),
    ]
    inset_panel(
        mb,
        rear_door,
        (0.14, 0.14, 0.34, 0.24),
        paint,
        "Car_Glass",
        normal=(0.0, 1.0, 0.0),
        depth_vec=(0.0, -0.04, 0.0),
        mirror_x=True,
    )
    # Solid 3D center vertical door weatherstrip seam + outer rear pillars + roof rear bevel
    mb.add_box((0.0, y_rear, 1.64), (0.075, 0.05, 1.38), "Trim", mirror_x=False)
    add_quad_facing(mb, (0.76, y_rear, BELT_Z), (1.10, y_rear, BELT_Z), (0.96, y_rear, 2.32), (0.72, y_rear, 2.32), (0.0, 1.0, 0.0), paint)
    add_quad_facing(mb, (-0.96, y_rear, 2.32), (0.96, y_rear, 2.32), (0.88, y_rear, ROOF_Z), (-0.88, y_rear, ROOF_Z), (0.0, 1.0, 0.4), paint, mirror_x=False)

    # Rear armored door external hinges, heavy handles, and recessed rear license plate
    for hz in (1.18, 2.02):
        mb.add_box((0.78, y_rear + 0.03, hz), (0.09, 0.05, 0.11), "Trim")
    mb.add_box((0.12, y_rear + 0.035, 1.38), (0.05, 0.05, 0.18), "Steel")
    mb.add_box((0.0, y_rear + 0.02, 1.08), (0.44, 0.03, 0.15), "Stripe", mirror_x=False)

    # Vertical recessed rear taillight pods on outer rear corners
    mb.add_box((0.93, y_rear + 0.02, 1.24), (0.20, 0.06, 0.44), "Trim")
    mb.add_box((0.93, y_rear + 0.045, 1.32), (0.14, 0.04, 0.22), "Tail_Lamp")
    mb.add_box((0.93, y_rear + 0.045, 1.12), (0.14, 0.04, 0.10), "Amber")

    # Heavy-duty rear tactical step bumper
    mb.add_tapered_box(
        [(-1.14, y_rear - 0.02, 0.56), (1.14, y_rear - 0.02, 0.56), (1.14, y_rear - 0.02, 0.84), (-1.14, y_rear - 0.02, 0.84)],
        [(-1.06, y_rear + 0.22, 0.58), (1.06, y_rear + 0.22, 0.58), (1.06, y_rear + 0.22, 0.82), (-1.06, y_rear + 0.22, 0.82)],
        "Trim",
        mirror_x=False,
    )
    # Anti-slip steel step plate on top of rear bumper + recovery hooks
    mb.add_box((0.0, y_rear + 0.12, 0.84), (1.40, 0.18, 0.03), "Steel", mirror_x=False)
    mb.add_box((0.68, y_rear + 0.24, 0.68), (0.07, 0.07, 0.09), "Steel")


def build_tactical_details(mb):
    """Running boards, grab handles, side mirrors, exhaust, roof hatch & rails.
    Roof gear stays <= ROOF_Z + 0.065 so Godot's Lightbar sits flush on the front roof."""
    # Tactical side running boards / step platforms between the wheels
    mb.add_box((1.18, -0.11, 0.52), (0.22, 1.98, 0.065), "Trim")
    mb.add_box((1.22, -0.11, 0.555), (0.12, 1.88, 0.02), "Steel")  # anti-slip tread strip
    # Step mounting brackets
    for by in (-0.85, 0.0, 0.65):
        mb.add_box((1.08, by, 0.50), (0.16, 0.08, 0.08), "Trim")

    # Vertical tactical operator grab rails along the flanks (for SWAT riders on running boards!)
    for gy in (-0.02, 2.54):
        mb.add_box((1.13, gy, 1.84), (0.045, 0.045, 0.72), "Trim")
        for gz in (1.52, 2.16):
            mb.add_box((1.08, gy, gz), (0.10, 0.05, 0.05), "Trim")

    # Cab door handle + external hinges
    mb.add_box((1.135, -0.22, 1.38), (0.04, 0.16, 0.05), "Steel")
    for hz in (1.12, 1.44):
        mb.add_box((1.13, -1.16, hz), (0.04, 0.09, 0.08), "Trim")

    # Rugged truck side mirrors on twin arms
    mb.add_box((1.25, -1.06, 1.86), (0.09, 0.10, 0.36), "Trim")
    mb.add_box((1.16, -1.06, 2.00), (0.18, 0.04, 0.04), "Trim")
    mb.add_box((1.16, -1.06, 1.72), (0.18, 0.04, 0.04), "Trim")

    # Tactical A-pillar spotlight (driver/left side only)
    mb.add_box((1.12, -1.24, 1.66), (0.11, 0.12, 0.11), "Trim", mirror_x=False)
    mb.add_box((1.12, -1.305, 1.66), (0.08, 0.03, 0.08), "Steel", mirror_x=False)

    # Low-profile chamfered roof turret hatch (y = 0.65, clear of front lightbar at y = -0.55)
    # Height peaks at ROOF_Z + 0.06 = 2.46 so d.roof - 0.05 = 2.41 sits right on ROOF_Z (2.40)!
    mb.add_tapered_box(
        [(-0.54, 0.12, ROOF_Z - 0.01), (0.54, 0.12, ROOF_Z - 0.01), (0.46, 0.18, ROOF_Z + 0.06), (-0.46, 0.18, ROOF_Z + 0.06)],
        [(-0.54, 1.18, ROOF_Z - 0.01), (0.54, 1.18, ROOF_Z - 0.01), (0.46, 1.12, ROOF_Z + 0.06), (-0.46, 1.12, ROOF_Z + 0.06)],
        "Armor_Dark",
        mirror_x=False,
    )
    # Rear roof AC / comms armored box (also <= ROOF_Z + 0.06)
    mb.add_box((0.0, 1.98, ROOF_Z + 0.025), (0.96, 0.72, 0.06), "Armor_Dark", mirror_x=False)
    # Low-profile side roof grab rails (starting behind the lightbar zone, y = -0.10 to +2.48)
    mb.add_box((0.76, 1.19, ROOF_Z + 0.04), (0.055, 2.58, 0.04), "Trim")
    for py in (-0.06, 0.80, 1.65, 2.44):
        mb.add_box((0.76, py, ROOF_Z + 0.015), (0.06, 0.07, 0.04), "Trim")

    # Side exhaust pipe tucked under rear-left rocker
    mb.add_box((0.92, 2.42, 0.56), (0.12, 0.36, 0.12), "Steel", mirror_x=False)


def build_swat():
    repo_root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
    glb_path = os.path.join(repo_root, "assets", "models", "vehicles", "Car_Police_SWAT.glb")
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = {
        "paint_hex": "232B38",
        "paint_metallic": 0.22,
        "paint_roughness": 0.56,
        "glass_hex": "2A4256",
        "trim_hex": "121419",
        "rim_hex": "3E4652",
        "rim_metallic": 0.50,
        "rim_roughness": 0.44,
        "coat_weight": 0.18,
    }
    mats = make_materials("SWAT", spec)
    for name, (hex_, rough, metal) in EXTRA_MATS.items():
        m = bpy.data.materials.new(name)
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        mats[name] = m

    mat_order = [
        "Paint_SWAT", "Car_Glass", "Trim", "Grille_Dark", "Tire", "Rim",
        "Head_Lamp", "Tail_Lamp", "Armor_Dark", "Steel", "Amber", "Stripe",
    ]
    mb = MeshBuilder(mat_order)

    build_hood_and_nose(mb, "Paint_SWAT")
    build_cabin_and_hull(mb, "Paint_SWAT")
    add_oct_arch_fender(mb, FRONT_AXLE_Y, ARCH_R, 0.72, 1.12, 0.14, 0.11, "Paint_SWAT", "Armor_Dark")
    add_oct_arch_fender(mb, REAR_AXLE_Y, ARCH_R, 0.72, 1.12, 0.14, 0.11, "Paint_SWAT", "Armor_Dark")
    build_tactical_details(mb)

    for k in (-1.0, 1.0):
        build_tactical_wheel(mb, FRONT_AXLE_Y, k)
        build_tactical_wheel(mb, REAR_AXLE_Y, k)

    body = mb.to_object("Body", mats)
    # Drop unused material slots
    for i in reversed(range(len(body.material_slots))):
        if not any(p.material_index == i for p in body.data.polygons):
            body.data.materials.pop(index=i)

    zs = [v.co.z for v in body.data.vertices]
    ys = [v.co.y for v in body.data.vertices]
    xs = [v.co.x for v in body.data.vertices]
    print(
        f"SWAT: tris={tri_count(body)} "
        f"L={max(ys) - min(ys):.2f}m W={max(xs) - min(xs):.2f}m H={max(zs) - min(zs):.2f}m "
        f"(z: {min(zs):.3f}..{max(zs):.3f})"
    )

    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=glb_path, export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_materials="EXPORT",
    )


if __name__ == "__main__":
    build_swat()
