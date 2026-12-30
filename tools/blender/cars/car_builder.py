"""
Shared low-poly procedural car builder for DriftLine (Blender 5.x bpy).
Reuses the exact architecture, materials, flat shading, axis conventions,
glTF export, and compare-render pipeline approved on 01_Tsubame.

Coordinate convention:
    Blender:  +Z up, -Y front, +Y rear, +X left, -X right (1 unit = 1 metre)
    glTF/Godot (+Y up export): +Y up, +Z front, -Z rear, +X left, -X right
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix


def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_to_rgba(hex_str):
    h = hex_str.lstrip("#")
    return (
        srgb_to_linear(int(h[0:2], 16) / 255.0),
        srgb_to_linear(int(h[2:4], 16) / 255.0),
        srgb_to_linear(int(h[4:6], 16) / 255.0),
        1.0,
    )


def lerp(a, b, t):
    return a + (b - a) * t


def offset_y(p, dy):
    return (p[0], p[1] + dy, p[2])


def offset_xy(p, dx, dy):
    return (p[0] + dx, p[1] + dy, p[2])


def offset_xyz(p, dx, dy, dz):
    return (p[0] + dx, p[1] + dy, p[2] + dz)


def make_materials(car_name, spec):
    paint_hex = spec["paint_hex"]
    rim_hex = spec.get("rim_hex", "CDCFD1")
    rim_metal = spec.get("rim_metallic", 0.65)
    rim_rough = spec.get("rim_roughness", 0.28)
    mat_specs = {
        f"Paint_{car_name}": {
            "hex": paint_hex,
            "metallic": spec.get("paint_metallic", 0.32),
            "roughness": spec.get("paint_roughness", 0.38),
            "emit": 0.0,
        },
        "Car_Glass":   {"hex": spec.get("glass_hex", "243642"), "metallic": 0.12, "roughness": 0.14, "emit": 0.0},
        "Trim":        {"hex": spec.get("trim_hex", "1B1B1D"),  "metallic": 0.00, "roughness": 0.74, "emit": 0.0},
        "Grille_Dark": {"hex": "101012", "metallic": 0.00, "roughness": 0.88, "emit": 0.0},
        "Tire":        {"hex": "232221", "metallic": 0.00, "roughness": 0.88, "emit": 0.0},
        "Rim":         {"hex": rim_hex,  "metallic": rim_metal, "roughness": rim_rough, "emit": 0.0},
        "Head_Lamp":   {"hex": "FFF5D8", "metallic": 0.00, "roughness": 0.12, "emit": 2.6},
        "Tail_Lamp":   {"hex": "EE2218", "metallic": 0.00, "roughness": 0.18, "emit": 2.4},
    }
    if spec.get("use_carbon"):
        mat_specs["Carbon"] = {"hex": spec.get("carbon_hex", "24262A"), "metallic": 0.18, "roughness": 0.42, "emit": 0.0}
    if spec.get("accent_hex"):
        mat_specs[f"Accent_{car_name}"] = {
            "hex": spec["accent_hex"],
            "metallic": spec.get("accent_metallic", 0.10),
            "roughness": spec.get("accent_roughness", 0.62),
            "emit": 0.0,
        }
    mats = {}
    for name, ms in mat_specs.items():
        mat = bpy.data.materials.get(name)
        if mat is None:
            mat = bpy.data.materials.new(name=name)
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        rgba = hex_to_rgba(ms["hex"])
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Metallic"].default_value = ms["metallic"]
        bsdf.inputs["Roughness"].default_value = ms["roughness"]
        if ms["emit"] > 0.0:
            bsdf.inputs["Emission Color"].default_value = rgba
            bsdf.inputs["Emission Strength"].default_value = ms["emit"]
        # Clearcoat for paint & glass in Blender 5.x Principled BSDF
        if name.startswith("Paint_") and "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = spec.get("coat_weight", 0.85)
            bsdf.inputs["Coat Roughness"].default_value = spec.get("coat_roughness", 0.08)
        elif name == "Car_Glass" and "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = 1.0
            bsdf.inputs["Coat Roughness"].default_value = 0.03
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        mats[name] = mat
    return mats


def mat_class_id(mat_name):
    """Encodes material class ID in vertex COLOR.a for car_trim.gdshader."""
    if mat_name == "Tire":
        return 0.08
    if mat_name == "Car_Glass":
        return 0.40
    if mat_name == "Rim":
        return 0.56
    if "Chrome" in mat_name or "Exhaust" in mat_name:
        return 0.72
    if mat_name in ("Head_Lamp", "Tail_Lamp", "Light_Red", "Light_Blue"):
        return 0.92
    return 0.24


def set_smooth_by_crease(bm, angle_deg=36.0):
    """Blender 5.x safe smooth-by-crease using split_edges (no removed use_auto_smooth)."""
    thresh = math.radians(angle_deg)
    bm.edges.ensure_lookup_table()
    to_split = []
    for e in bm.edges:
        if len(e.link_faces) == 2:
            f0, f1 = e.link_faces[0], e.link_faces[1]
            if f0.material_index != f1.material_index or e.calc_face_angle(0.0) > thresh:
                to_split.append(e)
    if to_split:
        bmesh.ops.split_edges(bm, edges=to_split)


def bake_vertex_colors(mesh, mat_names):
    """Bakes height/rocker AO in COLOR.r and material class ID in COLOR.a (corner domain)."""
    col_attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    zs = [v.co.z for v in mesh.vertices]
    z_min = min(zs) if zs else 0.0
    z_max = max(zs) if zs else 1.5
    z_span = max(0.01, z_max - z_min)
    for poly in mesh.polygons:
        mn = mat_names[poly.material_index] if poly.material_index < len(mat_names) else "Trim"
        cls_a = mat_class_id(mn)
        is_paint = mn.startswith("Paint_")
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index].co
            tz = (v.z - z_min) / z_span
            ao = min(1.0, max(0.55, 0.62 + 0.38 * (tz ** 0.55)))
            if abs(v.x) > 0.72 and v.z < 0.32:
                ao *= 0.85
            if is_paint:
                col_attr.data[li].color = (ao, ao, ao, 1.0)
            else:
                col_attr.data[li].color = (1.0, 1.0, 1.0, cls_a)


class MeshBuilder:
    """Clean flat-shaded bmesh helper with optional automatic X mirroring."""

    def __init__(self, mat_names):
        self.bm = bmesh.new()
        self.mat_names = list(mat_names)
        self.mat_idx = {n: i for i, n in enumerate(self.mat_names)}

    def add_vert(self, p):
        return self.bm.verts.new(Vector(p))

    def add_face(self, verts, mat_name, mirror_x=True):
        mi = self.mat_idx[mat_name]
        f = self.bm.faces.new(verts)
        f.material_index = mi
        f.smooth = False
        if mirror_x:
            mverts = [self.bm.verts.new(Vector((-v.co.x, v.co.y, v.co.z))) for v in reversed(verts)]
            mf = self.bm.faces.new(mverts)
            mf.material_index = mi
            mf.smooth = False
        return f

    def add_quad(self, p0, p1, p2, p3, mat_name, mirror_x=True):
        return self.add_face([self.add_vert(p) for p in (p0, p1, p2, p3)], mat_name, mirror_x=mirror_x)

    def add_tri(self, p0, p1, p2, mat_name, mirror_x=True):
        return self.add_face([self.add_vert(p) for p in (p0, p1, p2)], mat_name, mirror_x=mirror_x)

    def add_box(self, center, size, mat_name, rot_euler=(0.0, 0.0, 0.0), mirror_x=True):
        sx, sy, sz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        mat = (
            Matrix.Translation(center)
            @ Matrix.Rotation(rot_euler[2], 4, 'Z')
            @ Matrix.Rotation(rot_euler[1], 4, 'Y')
            @ Matrix.Rotation(rot_euler[0], 4, 'X')
        )
        local = [
            (-sx, -sy, -sz), (sx, -sy, -sz), (sx, sy, -sz), (-sx, sy, -sz),
            (-sx, -sy,  sz), (sx, -sy,  sz), (sx, sy,  sz), (-sx, sy,  sz),
        ]
        pts = [mat @ Vector(p) for p in local]
        for q in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (3, 0, 4, 7)):
            self.add_quad(pts[q[0]], pts[q[1]], pts[q[2]], pts[q[3]], mat_name, mirror_x=mirror_x)

    def add_tapered_box(self, pts_back, pts_front, mat_name, mirror_x=True):
        b0, b1, b2, b3 = pts_back
        f0, f1, f2, f3 = pts_front
        self.add_quad(f0, f1, f2, f3, mat_name, mirror_x=mirror_x)
        self.add_quad(b3, b2, b1, b0, mat_name, mirror_x=mirror_x)
        self.add_quad(b0, b1, f1, f0, mat_name, mirror_x=mirror_x)
        self.add_quad(b2, b3, f3, f2, mat_name, mirror_x=mirror_x)
        self.add_quad(b1, b2, f2, f1, mat_name, mirror_x=mirror_x)
        self.add_quad(b3, b0, f0, f3, mat_name, mirror_x=mirror_x)

    def add_disc(self, center, normal_y_sign, radius, sides, mat_name, thickness=0.0, rot_z=0.0, mirror_x=True):
        cx, cy, cz = center
        sgn = 1.0 if normal_y_sign >= 0 else -1.0
        cz_r, sz_r = math.cos(rot_z), math.sin(rot_z)
        front, back = [], []
        for i in range(sides):
            ang = 2.0 * math.pi * i / sides
            dx, dz = math.cos(ang) * radius, math.sin(ang) * radius
            rx, ry = dx * cz_r, dx * sz_r
            front.append((cx + rx, cy + ry, cz + dz))
            if thickness > 0.0:
                tx, ty = sgn * thickness * (-sz_r), sgn * thickness * cz_r
                back.append((cx + rx - tx, cy + ry - ty, cz + dz))
        order = front if sgn < 0 else list(reversed(front))
        self.add_face([self.add_vert(p) for p in order], mat_name, mirror_x=mirror_x)
        if thickness > 0.0:
            for i in range(sides):
                j = (i + 1) % sides
                if sgn > 0:
                    self.add_quad(front[i], back[i], back[j], front[j], mat_name, mirror_x=mirror_x)
                else:
                    self.add_quad(front[i], front[j], back[j], back[i], mat_name, mirror_x=mirror_x)

    def to_object(self, name, mats):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0005)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        set_smooth_by_crease(self.bm, 42.0)
        mesh = bpy.data.meshes.new(name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for p in mesh.polygons:
            p.use_smooth = True
        bake_vertex_colors(mesh, self.mat_names)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        for mn in self.mat_names:
            obj.data.materials.append(mats[mn])
        return obj


def _bumper_pt(x_frac, z, half_w, y_center, sweep_y, sweep_pow, belly_y, z_min, z_max,
               upper_cut_z=None, upper_pull=0.0, lower_cut_z=None, lower_pull=0.0, is_rear=False):
    sgn = 1.0 if is_rear else -1.0
    x = x_frac * half_w
    y_plan = y_center - sgn * sweep_y * (x_frac ** sweep_pow)
    t = min(1.0, max(0.0, (z - z_min) / max(0.01, z_max - z_min)))
    y_prof = sgn * belly_y * math.sin(t * math.pi)
    if upper_cut_z is not None and z > upper_cut_z:
        u = min(1.0, (z - upper_cut_z) / max(0.01, z_max - upper_cut_z))
        y_prof -= sgn * upper_pull * (u ** 1.35)
    if lower_cut_z is not None and z < lower_cut_z:
        u = min(1.0, (lower_cut_z - z) / max(0.01, lower_cut_z - z_min))
        y_prof -= sgn * lower_pull * (u ** 1.3)
    return (x, y_plan + y_prof, z)


ROCKER_TUCK = 0.025    # the sill between the wheels tucks in under the doors
SHOULDER_AT = 0.6      # the shoulder crease, this far up from the middle line to the belt


def shoulder(hwm, hwt, zm, zt, y, y_ra, end=False):
    """The fourth ring of the flank: (x, z) of the shoulder, fuller over the rear wheel. Never wider than the body."""
    x, z = lerp(hwm, hwt, SHOULDER_AT), lerp(zm, zt, SHOULDER_AT)
    if not end:
        x = min(x + 0.003 + 0.016 * math.exp(-((y - y_ra) / 0.42) ** 2), max(hwm, hwt))
    return x, z


def rear_end(mb, spec, rear_pt, rb_z_bot):
    """A diffuser set into the rear bumper's curve and chrome exhaust tips, for cars that have none of their own."""
    z0, z1 = rb_z_bot + 0.004, rb_z_bot + 0.13
    if spec.get("new_diffuser"):
        for u0, u1 in ((0.0, 0.34), (0.34, 0.66)):
            mb.add_quad(offset_y(rear_pt(u1, z0), 0.012), offset_y(rear_pt(u0, z0), 0.012),
                        offset_y(rear_pt(u0, z1), 0.012), offset_y(rear_pt(u1, z1), 0.012), "Grille_Dark")
        for u in (0.11, 0.40):
            a, b = rear_pt(u, z0), rear_pt(u, z1)
            mb.add_quad(offset_y(a, 0.012), offset_y(a, 0.055), offset_y(b, 0.022), offset_y(b, 0.012), "Trim")
    if spec.get("new_tips"):
        p = rear_pt(0.53, rb_z_bot + 0.085)
        mb.add_disc((p[0], p[1] + 0.045, p[2]), 1.0, 0.043, 6, "Rim", thickness=0.055, mirror_x=True)
        mb.add_disc((p[0], p[1] + 0.047, p[2]), 1.0, 0.028, 6, "Grille_Dark", mirror_x=True)


def build_standard_car_body(car_name, spec, mats):
    """
    Constructs a high-likeness low-poly flat-shaded car body from a spec dict.
    Targets 800-1500 tris with real wheel arches, watertight pillars, curved bumpers,
    distinctive grille/intakes, mirrors, door shut lines, handles, bespoke lamps,
    and optional car-specific extra_fn(mb, spec, front_pt, rear_pt, paint, accent).
    """
    paint = f"Paint_{car_name}"
    accent = f"Accent_{car_name}" if spec.get("accent_hex") else paint
    mat_order = [paint, "Car_Glass", "Trim", "Grille_Dark", "Rim", "Head_Lamp", "Tail_Lamp"]
    if spec.get("accent_hex"):
        mat_order.insert(1, accent)
    if spec.get("use_carbon"):
        mat_order.append("Carbon")
    mb = MeshBuilder(mat_order)

    L = spec["length"]
    W = spec["width"]
    H = spec["height"]
    FO = spec["front_overhang"]
    WB = spec["wheelbase"]
    half_l = L * 0.5
    half_w = W * 0.5
    y_front = -half_l
    y_rear = half_l
    y_fa = y_front + FO
    y_ra = y_fa + WB

    arch_r = spec["arch_r"]
    arch_z = spec["arch_z"]
    arch_depth = spec.get("arch_depth", 0.24)
    z_sill = spec.get("sill_z", 0.165)

    # Bumper curvature helpers
    fb_hw = spec.get("fb_hw", half_w * 0.925)
    fb_sweep = spec.get("fb_sweep", 0.24)
    fb_pow = spec.get("fb_pow", 1.7)
    belly_boost = spec.get("bumper_belly_boost", 0.008)
    fb_belly = spec.get("fb_belly", 0.024) + belly_boost
    fb_z_bot = spec.get("fb_z_bot", z_sill + 0.04)
    fb_z_mid = spec.get("fb_z_mid", 0.44)
    fb_z_top = spec.get("fb_z_top", 0.68)
    fb_upper_cut = spec.get("fb_upper_cut", fb_z_top - 0.16)
    fb_upper_pull = spec.get("fb_upper_pull", 0.10)

    rb_hw = spec.get("rb_hw", half_w * 0.90)
    rb_sweep = spec.get("rb_sweep", 0.20)
    rb_pow = spec.get("rb_pow", 1.75)
    rb_belly = spec.get("rb_belly", 0.024) + belly_boost
    rb_z_bot = spec.get("rb_z_bot", z_sill + 0.06)
    rb_z_mid = spec.get("rb_z_mid", 0.52)
    rb_z_top = spec.get("rb_z_top", 0.90)
    rb_upper_cut = spec.get("rb_upper_cut", rb_z_top - 0.24)
    rb_upper_pull = spec.get("rb_upper_pull", 0.08)

    def front_pt(u, z):
        return _bumper_pt(
            u, z, fb_hw, y_front + 0.015, fb_sweep, fb_pow, fb_belly,
            fb_z_bot, fb_z_top, fb_upper_cut, fb_upper_pull,
            fb_z_bot + 0.09, spec.get("fb_lower_pull", 0.03), is_rear=False
        )

    def rear_pt(u, z):
        return _bumper_pt(
            u, z, rb_hw, y_rear - 0.015, rb_sweep, rb_pow, rb_belly,
            rb_z_bot, rb_z_top, rb_upper_cut, rb_upper_pull,
            rb_z_bot + 0.10, spec.get("rb_lower_pull", 0.03), is_rear=True
        )

    # Helper to compute belt height & width at any Y by interpolating user profile
    # profile_pts: sorted list of (y, z_bot, z_mid, z_belt, hw_bot, hw_mid, hw_belt)
    def interp_prof(y, pts):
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

    prof = spec["side_profile"]
    # Build smooth station list including 7-point front & rear wheel arches (stays <= 1800 tris budget)
    arch_angles = (0, 30, 60, 90, 120, 150, 180)
    fa_ys = [y_fa - math.cos(math.radians(a)) * arch_r for a in arch_angles]
    ra_ys = [y_ra - math.cos(math.radians(a)) * arch_r for a in arch_angles]

    y_fb_corner = front_pt(1.0, fb_z_mid)[1]
    y_rb_corner = rear_pt(1.0, rb_z_mid)[1]
    a_foot_y = spec["a_foot_y"]
    c_foot_y = spec["c_foot_y"]
    b_pillar_y = spec.get("b_pillar_y", (a_foot_y + c_foot_y) * 0.48)

    raw_ys = [y_fb_corner]
    # Add any extra pre-arch front station
    if y_fb_corner < fa_ys[0] - 0.08:
        raw_ys.append(lerp(y_fb_corner, fa_ys[0], 0.55))
    raw_ys.extend(fa_ys)
    # Cabin mid stations between arches
    for ym in sorted([a_foot_y, b_pillar_y, lerp(b_pillar_y, c_foot_y, 0.55)]):
        if fa_ys[-1] + 0.06 < ym < ra_ys[0] - 0.06:
            raw_ys.append(ym)
    raw_ys.extend(ra_ys)
    if ra_ys[-1] + 0.08 < y_rb_corner:
        raw_ys.append(lerp(ra_ys[-1], y_rb_corner, 0.50))
    raw_ys.append(y_rb_corner)

    # Deduplicate close Ys while preserving exact arch indices
    stations = []
    fa_idx, ra_idx = [], []
    use_swell = spec.get("fender_swell", True)
    for y in raw_ys:
        zb, zm, zt, hwb, hwm, hwt = interp_prof(y, prof)
        if use_swell:
            fl = 0.015 * math.exp(-((y - y_fa) / 0.38) ** 2) + 0.020 * math.exp(-((y - y_ra) / 0.42) ** 2)
            hwb += fl * 0.45
            hwm += fl
            hwt += fl * 0.55
        is_fa = any(abs(y - ay) < 1e-4 for ay in fa_ys)
        is_ra = any(abs(y - ay) < 1e-4 for ay in ra_ys)
        if is_fa:
            dy = y - y_fa
            if abs(dy) < arch_r - 1e-4:
                az = arch_z + math.sqrt(max(0.0, arch_r * arch_r - dy * dy))
                zb = max(zb, az)
            fa_idx.append(len(stations))
        elif is_ra:
            dy = y - y_ra
            if abs(dy) < arch_r - 1e-4:
                az = arch_z + math.sqrt(max(0.0, arch_r * arch_r - dy * dy))
                zb = max(zb, az)
            ra_idx.append(len(stations))
        # Clamp mid above zb
        zm = max(zm, zb + 0.035)
        stations.append((y, zb, zm, zt, hwb, hwm, hwt))

    # Align outer bumper corner stations strictly to front_pt(1, z) / rear_pt(1, z) with smooth upper taper
    s0 = stations[0]
    stations[0] = (y_fb_corner, fb_z_bot, fb_z_mid, fb_z_top, fb_hw, max(fb_hw, s0[5]), max(fb_hw - 0.018, s0[6] - 0.018))
    sl = stations[-1]
    stations[-1] = (y_rb_corner, rb_z_bot, rb_z_mid, rb_z_top, rb_hw, max(rb_hw, sl[5]), max(rb_hw - 0.018, sl[6] - 0.018))

    for i in range(1, len(stations) - 1):   # the rocker undercut, away from the wheel arches
        if i not in fa_idx and i not in ra_idx:
            y, zb, zm, zt, hwb, hwm, hwt = stations[i]
            stations[i] = (y, zb, zm, zt, hwb - ROCKER_TUCK, hwm, hwt)

    def pt_bot(s):  return (s[4], s[0], s[1])
    def pt_low(s):  return (lerp(s[4], s[5], 0.70) + 0.006, s[0], lerp(s[1], s[2], 0.46))
    def pt_mid(s):  return (s[5], s[0], s[2])
    def pt_belt(s): return (s[6], s[0], s[3])

    def pt_sh(i):
        s = stations[i]
        x, z = shoulder(s[5], s[6], s[2], s[3], s[0], y_ra, i == 0 or i == len(stations) - 1)
        return (x, s[0], z)

    lower_mat = spec.get("lower_cladding_mat")
    lower_clad_z = spec.get("lower_cladding_z", 0.0)

    # 1. Sculpted side body loft (bot -> smooth lower swell -> mid swage -> shoulder -> belt)
    for i in range(len(stations) - 1):
        a, b = stations[i], stations[i + 1]
        use_bot_mat = lower_mat if (lower_mat and max(a[1], b[1]) < lower_clad_z + 0.05 and i not in fa_idx[:-1] and i not in ra_idx[:-1]) else paint
        if lower_mat and a[1] < lower_clad_z and b[1] < lower_clad_z:
            pa_c = (lerp(a[4], a[5], 0.45), a[0], lower_clad_z)
            pb_c = (lerp(b[4], b[5], 0.45), b[0], lower_clad_z)
            mb.add_quad(pt_bot(a), pt_bot(b), pb_c, pa_c, lower_mat)
            mb.add_quad(pa_c, pb_c, pt_mid(b), pt_mid(a), paint)
        else:
            mb.add_quad(pt_bot(a), pt_bot(b), pt_low(b), pt_low(a), use_bot_mat if use_bot_mat else paint)
            mb.add_quad(pt_low(a), pt_low(b), pt_mid(b), pt_mid(a), use_bot_mat if use_bot_mat else paint)
        if spec.get("shoulder", True):
            mb.add_quad(pt_mid(a), pt_mid(b), pt_sh(i + 1), pt_sh(i), paint)
            mb.add_quad(pt_sh(i), pt_sh(i + 1), pt_belt(b), pt_belt(a), paint)
        else:
            mb.add_quad(pt_mid(a), pt_mid(b), pt_belt(b), pt_belt(a), paint)

    # 2. Curved front bumper (4 horizontal x 3 vertical bands, seamlessly stitched to stations[0])
    fx_fracs = (0.0, 0.28, 0.56, 0.80, 1.0)
    fb_z_low = lerp(fb_z_bot, fb_z_mid, 0.46)
    z_bands_f = (fb_z_bot, fb_z_low, fb_z_mid, fb_z_top)
    bumper_mat = spec.get("bumper_mat", paint)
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
            mb.add_quad(p00, p10, p11, p01, paint if (j == 2 and bumper_mat != paint and spec.get("bumper_lower_only")) else bumper_mat)

    # 3. Sloping hood stitched flush to front bumper crown & A-pillar base!
    hood_mat = spec.get("hood_mat", paint)
    fb_c0 = front_pt(0.0, fb_z_top)
    fb_cm = front_pt(0.56, fb_z_top)
    fb_cq = front_pt(0.28, fb_z_top)
    fb_cr = front_pt(0.80, fb_z_top)
    fb_co = pt_belt(stations[0])
    # Collect outer hood stations from 0 up to a_foot_y
    hood_outer = [s for s in stations if s[0] < a_foot_y - 0.02]
    a_prof = interp_prof(a_foot_y, prof)
    a_foot_out = (a_prof[5], a_foot_y, a_prof[2])
    a_foot_ctr = (0.0, a_foot_y - spec.get("ws_base_sweep", 0.055), a_prof[2] + spec.get("cowl_crown", 0.014))
    hood_outer.append((a_foot_y, a_prof[0], a_prof[1], a_prof[2], a_prof[3], a_prof[4], a_prof[5]))

    hood_crown = spec.get("hood_crown", 0.022)
    hood_rows = [(fb_c0, fb_cm, fb_co)]
    for idx in range(1, len(hood_outer) - 1):
        ss = hood_outer[idx]
        t = (ss[0] - stations[0][0]) / max(0.1, a_foot_y - stations[0][0])
        zc = lerp(fb_c0[2], a_foot_ctr[2], t ** 0.85) + hood_crown * math.sin(t * math.pi)
        yc = lerp(fb_c0[1], a_foot_ctr[1], t)
        xm = ss[6] * 0.54
        zm = lerp(zc, ss[3], 0.36)
        ym = lerp(yc, ss[0], 0.55)
        hood_rows.append(((0.0, yc, zc), (xm, ym, zm), pt_belt(ss)))
    hood_rows.append((a_foot_ctr, (a_foot_out[0] * 0.52, lerp(a_foot_ctr[1], a_foot_y, 0.50), lerp(a_foot_ctr[2], a_foot_out[2], 0.32)), a_foot_out))

    for i in range(len(hood_rows) - 1):
        c0, m0, o0 = hood_rows[i]
        c1, m1, o1 = hood_rows[i + 1]
        mb.add_quad(o0, o1, m1, m0, hood_mat)
        mb.add_quad(m0, m1, c1, c0, hood_mat)
    # Fill tiny triangles along curved front bumper crown
    mb.add_tri(fb_c0, fb_cq, fb_cm, paint)
    mb.add_tri(fb_cm, fb_cr, fb_co, paint)

    # 4. Curved rear bumper (3 horizontal x 3 vertical bands, seamlessly stitched to stations[-1])
    rx_fracs = (0.0, 0.34, 0.68, 1.0)
    rb_z_low = lerp(rb_z_bot, rb_z_mid, 0.46)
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
            mb.add_quad(p10, p00, p01, p11, bumper_mat)

    # Trunk deck (from c_foot_y to rear bumper lip)
    c_prof = interp_prof(c_foot_y, prof)
    c_foot_out = (c_prof[5], c_foot_y, c_prof[2])
    c_foot_ctr = (0.0, c_foot_y + spec.get("rw_base_sweep", 0.032), c_prof[2] + spec.get("deck_crown", 0.016))
    rb_c0 = rear_pt(0.0, rb_z_top)
    rb_c1 = rear_pt(0.68, rb_z_top)
    rb_co = pt_belt(stations[-1])
    if c_foot_y < y_rb_corner - 0.05:
        mb.add_quad(c_foot_out, rb_co, rb_c1, c_foot_ctr, paint)
        mb.add_tri(c_foot_ctr, rb_c1, rb_c0, paint)
    else:
        mb.add_tri(c_foot_out, rb_co, c_foot_ctr, paint)
        mb.add_quad(c_foot_ctr, rb_co, rb_c1, rb_c0, paint)

    # 5. Underbody & deep wheel well liners
    arch_set = set(fa_idx[:-1] + ra_idx[:-1])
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
    mb.add_tri(front_pt(0.0, fb_z_bot), pt_bot(stations[0]), (0.0, stations[0][0], fb_z_bot), "Grille_Dark")
    mb.add_tri(pt_bot(stations[-1]), rear_pt(0.0, rb_z_bot), (0.0, stations[-1][0], rb_z_bot), "Grille_Dark")

    # 6. Greenhouse: watertight roof, pillars, recessed glass, accent roof option (or open-top roadster)
    if spec.get("open_top"):
        ws_top_pts = spec["ws_top_pts"]  # (y_edge, z_edge, hw, y_center, z_center)
        r0_out = (ws_top_pts[2], ws_top_pts[0], ws_top_pts[1])
        r0_ctr = (0.0, ws_top_pts[3], ws_top_pts[4])
        a_pil_w = spec.get("a_pillar_w", 0.064)
        ws_b_mid = (a_foot_out[0] * 0.48, lerp(a_foot_ctr[1], a_foot_out[1], 0.25), lerp(a_foot_ctr[2], a_foot_out[2], 0.25))
        ws_b_in  = (a_foot_out[0] - a_pil_w, a_foot_out[1] + 0.002, a_foot_out[2] + 0.004)
        ws_t_mid = (r0_out[0] * 0.48, lerp(r0_ctr[1], r0_out[1], 0.28), lerp(r0_ctr[2], r0_out[2], 0.28))
        ws_t_in  = (r0_out[0] - a_pil_w * 0.72, r0_out[1] - 0.004, r0_out[2] - 0.002)
        mb.add_quad(ws_b_mid, a_foot_ctr, r0_ctr, ws_t_mid, "Car_Glass")
        mb.add_quad(ws_b_in, ws_b_mid, ws_t_mid, ws_t_in, "Car_Glass")
        # Thin windscreen frame header + A-pillars
        a_pil_mat = "Trim" if spec.get("ws_frame_trim") else paint
        mb.add_quad(a_foot_out, ws_b_in, ws_t_in, r0_out, a_pil_mat)
        mb.add_quad(ws_t_in, r0_ctr, (0.0, r0_ctr[1] + 0.045, r0_ctr[2] + 0.008), (r0_out[0], r0_out[1] + 0.040, r0_out[2] + 0.006), a_pil_mat)
        # Black windshield cowl strip
        cowl_d = 0.055
        mb.add_quad(
            (ws_b_mid[0], ws_b_mid[1] - cowl_d, ws_b_mid[2] - 0.002),
            (0.0, a_foot_ctr[1] - cowl_d, a_foot_ctr[2] - 0.003),
            a_foot_ctr, ws_b_mid, "Trim"
        )
        mb.add_quad(
            (ws_b_in[0] + 0.01, ws_b_in[1] - cowl_d, ws_b_in[2] - 0.006),
            (ws_b_mid[0], ws_b_mid[1] - cowl_d, ws_b_mid[2] - 0.002),
            ws_b_mid, ws_b_in, "Trim"
        )
        # Open cockpit floor tub (recessed dark) bridging a_foot to c_foot
        tub_z = spec.get("cockpit_z", a_foot_out[2] - 0.22)
        mb.add_quad((a_foot_out[0] - 0.06, a_foot_y + 0.04, tub_z), (0.0, a_foot_y + 0.04, tub_z),
                    (0.0, c_foot_y - 0.02, tub_z), (c_foot_out[0] - 0.06, c_foot_y - 0.02, tub_z), "Grille_Dark")
        # Front & rear cockpit bulkheads
        mb.add_quad(a_foot_out, a_foot_ctr, (0.0, a_foot_y + 0.04, tub_z), (a_foot_out[0] - 0.06, a_foot_y + 0.04, tub_z), "Trim")
        mb.add_quad(c_foot_ctr, c_foot_out, (c_foot_out[0] - 0.06, c_foot_y - 0.02, tub_z), (0.0, c_foot_y - 0.02, tub_z), "Trim")
    else:
        roof_mat = spec.get("roof_mat", paint)
        if roof_mat == "accent":
            roof_mat = accent
        roof_pts = spec["roof_pts"]  # list of (y_edge, z_edge, hw_roof, y_center, z_center)
        for i in range(len(roof_pts) - 1):
            a, b = roof_pts[i], roof_pts[i + 1]
            pa, pb = (a[2], a[0], a[1]), (b[2], b[0], b[1])
            ca, cb = (0.0, a[3], a[4]), (0.0, b[3], b[4])
            # Support optional rear-only landau roof (e.g. Buick Regal 1987)
            seg_mat = accent if (spec.get("landau_from_idx") is not None and i >= spec["landau_from_idx"]) else roof_mat
            mb.add_quad(pa, pb, cb, ca, seg_mat)

        r_out = [(r[2], r[0], r[1]) for r in roof_pts]
        r0_out, r0_ctr = r_out[0], (0.0, roof_pts[0][3], roof_pts[0][4])
        rl_out, rl_ctr = r_out[-1], (0.0, roof_pts[-1][3], roof_pts[-1][4])

        # Curved Windshield (2 segments across X)
        a_pil_w = spec.get("a_pillar_w", 0.068)
        ws_b_mid = (a_foot_out[0] * 0.48, lerp(a_foot_ctr[1], a_foot_out[1], 0.25), lerp(a_foot_ctr[2], a_foot_out[2], 0.25))
        ws_b_in  = (a_foot_out[0] - a_pil_w, a_foot_out[1] + 0.002, a_foot_out[2] + 0.004)
        ws_t_mid = (r0_out[0] * 0.48, lerp(r0_ctr[1], r0_out[1], 0.28), lerp(r0_ctr[2], r0_out[2], 0.28))
        ws_t_in  = (r0_out[0] - a_pil_w * 0.72, r0_out[1] - 0.004, r0_out[2] - 0.002)
        mb.add_quad(ws_b_mid, a_foot_ctr, r0_ctr, ws_t_mid, "Car_Glass")
        mb.add_quad(ws_b_in, ws_b_mid, ws_t_mid, ws_t_in, "Car_Glass")

        # Body-coloured A-pillars (stitched directly to r0_out — watertight!)
        a_pil_mat = accent if spec.get("a_pillar_accent") else paint
        mb.add_quad(a_foot_out, ws_b_in, ws_t_in, r0_out, a_pil_mat)
        a_pil_aft_b = (a_foot_out[0], a_foot_y + a_pil_w * 1.15, interp_prof(a_foot_y + a_pil_w * 1.15, prof)[2])
        a_pil_aft_t = (r0_out[0] + 0.006, r0_out[1] + a_pil_w * 0.85, r0_out[2] - 0.030)
        mb.add_quad(a_pil_aft_b, a_foot_out, r0_out, a_pil_aft_t, a_pil_mat)

        # Black windshield cowl strip + twin wiper blades
        cowl_d = 0.055
        mb.add_quad(
            (ws_b_mid[0], ws_b_mid[1] - cowl_d, ws_b_mid[2] - 0.002),
            (0.0, a_foot_ctr[1] - cowl_d, a_foot_ctr[2] - 0.003),
            a_foot_ctr, ws_b_mid, "Trim"
        )
        mb.add_quad(
            (ws_b_in[0] + 0.01, ws_b_in[1] - cowl_d, ws_b_in[2] - 0.006),
            (ws_b_mid[0], ws_b_mid[1] - cowl_d, ws_b_mid[2] - 0.002),
            ws_b_mid, ws_b_in, "Trim"
        )

        # Curved Rear Window (backlight) + C-pillar (body or landau accent!)
        c_pil_w = spec.get("c_pillar_w", 0.145)
        c_pil_mat = accent if (spec.get("landau_from_idx") is not None) else (accent if spec.get("c_pillar_accent") else paint)
        rw_b_in = (max(0.28, c_foot_out[0] - c_pil_w * 0.85), c_foot_out[1] - 0.005, c_foot_out[2] - 0.002)
        rw_t_in = (max(0.24, rl_out[0] - c_pil_w * 0.42), rl_out[1] + 0.004, rl_out[2] - 0.004)
        mb.add_quad(c_foot_ctr, rw_b_in, rw_t_in, rl_ctr, "Car_Glass")
        mb.add_quad(rw_b_in, c_foot_out, rl_out, rw_t_in, c_pil_mat)

        c_win_end_y = spec.get("c_win_end_y", c_foot_y - c_pil_w * 1.95)
        c_pil_fwd_b = (interp_prof(c_win_end_y, prof)[5], c_win_end_y, interp_prof(c_win_end_y, prof)[2])
        c_pil_fwd_t = (rl_out[0] + 0.008, rl_out[1] - max(0.08, c_pil_w * 0.85), rl_out[2] - 0.028)
        mb.add_quad(c_foot_out, c_pil_fwd_b, c_pil_fwd_t, rl_out, c_pil_mat)

        # Watertight upper roof side-rail stitched straight through r_out[0..-1]!
        rail_drop = spec.get("rail_drop", 0.042)
        rail_bot = [a_pil_aft_t]
        for k in range(1, len(r_out) - 1):
            rail_bot.append((r_out[k][0] + 0.008, r_out[k][1], r_out[k][2] - rail_drop))
        rail_bot.append(c_pil_fwd_t)
        for i in range(len(r_out) - 1):
            seg_mat = accent if (spec.get("landau_from_idx") is not None and i >= spec["landau_from_idx"]) else roof_mat
            mb.add_quad(rail_bot[i + 1], rail_bot[i], r_out[i], r_out[i + 1], seg_mat)

        # Side windows (front + optional B-pillar + rear)
        recess = 0.018
        g_f_b = (a_pil_aft_b[0] - recess, a_pil_aft_b[1] + 0.016, a_pil_aft_b[2] + 0.006)
        g_r_b = (c_pil_fwd_b[0] - recess, c_pil_fwd_b[1] - 0.016, c_pil_fwd_b[2] + 0.006)
        g_f_t = (rail_bot[0][0] - recess, rail_bot[0][1], rail_bot[0][2] - 0.003)
        g_r_t = (rail_bot[-1][0] - recess, rail_bot[-1][1], rail_bot[-1][2] - 0.003)

        if spec.get("pillarless", False) or spec.get("no_b_pillar", False):
            # Single continuous glass band (roadster / pillarless coupe)
            g_m_b = (lerp(g_f_b[0], g_r_b[0], 0.5), lerp(g_f_b[1], g_r_b[1], 0.5), lerp(g_f_b[2], g_r_b[2], 0.5))
            g_m_t = (rail_bot[len(rail_bot) // 2][0] - recess, rail_bot[len(rail_bot) // 2][1], rail_bot[len(rail_bot) // 2][2] - 0.003)
            mb.add_quad(g_m_b, g_f_b, g_f_t, g_m_t, "Car_Glass")
            mb.add_quad(g_r_b, g_m_b, g_m_t, g_r_t, "Car_Glass")
            mb.add_quad(a_pil_aft_b, g_f_b, g_r_b, c_pil_fwd_b, "Trim")
            mb.add_quad(rail_bot[0], g_f_t, g_r_t, rail_bot[-1], "Trim")
        else:
            b_w = spec.get("b_pillar_w", 0.088)
            b_mat = paint if spec.get("b_pillar_body") else "Trim"
            by1, by2 = b_pillar_y - b_w * 0.5, b_pillar_y + b_w * 0.5
            t1 = max(0.15, min(0.85, (by1 - g_f_b[1]) / max(0.1, g_r_b[1] - g_f_b[1])))
            t2 = max(0.18, min(0.88, (by2 - g_f_b[1]) / max(0.1, g_r_b[1] - g_f_b[1])))
            bp_b1_o = (interp_prof(by1, prof)[5], by1, interp_prof(by1, prof)[2])
            bp_b2_o = (interp_prof(by2, prof)[5], by2, interp_prof(by2, prof)[2])
            g_b1_b = (bp_b1_o[0] - recess, by1, bp_b1_o[2] + 0.004)
            g_b2_b = (bp_b2_o[0] - recess, by2, bp_b2_o[2] + 0.004)
            # Top of B-pillar interpolated along rail_bot
            def interp_rail(yf):
                for k in range(len(rail_bot) - 1):
                    if rail_bot[k][1] <= yf <= rail_bot[k + 1][1]:
                        tt = (yf - rail_bot[k][1]) / max(1e-4, rail_bot[k + 1][1] - rail_bot[k][1])
                        return tuple(lerp(rail_bot[k][j], rail_bot[k + 1][j], tt) for j in range(3))
                return rail_bot[1]
            rb1, rb2 = interp_rail(by1 + 0.03), interp_rail(by2 + 0.03)
            g_b1_t = (rb1[0] - recess, rb1[1], rb1[2] - 0.003)
            g_b2_t = (rb2[0] - recess, rb2[1], rb2[2] - 0.003)

            mb.add_quad(a_pil_aft_b, g_f_b, g_b1_b, bp_b1_o, "Trim")
            mb.add_quad(bp_b1_o, g_b1_b, g_b2_b, bp_b2_o, "Trim")
            mb.add_quad(bp_b2_o, g_b2_b, g_r_b, c_pil_fwd_b, "Trim")
            mb.add_quad(rail_bot[0], g_f_t, g_b1_t, rb1, "Trim")
            mb.add_quad(rb2, g_b2_t, g_r_t, rail_bot[-1], "Trim")

            mb.add_quad(g_b1_b, g_f_b, g_f_t, g_b1_t, "Car_Glass")
            mb.add_quad(g_r_b, g_b2_b, g_b2_t, g_r_t, "Car_Glass")
            if spec.get("fill_rail_gap"):   # a long curved rail leaves a slit over the straight top of the windows
                for t0, t1 in ((g_f_t, g_b1_t), (g_b2_t, g_r_t)):
                    above = [(p[0] - recess, p[1], p[2] - 0.003) for p in rail_bot if t0[1] + 0.01 < p[1] < t1[1] - 0.01]
                    chain = [t0] + above + [t1]
                    for k in range(1, len(chain) - 1):
                        mb.add_tri(t0, chain[k], chain[k + 1], "Car_Glass")
            off = 0.009
            mb.add_quad(
                (g_b2_b[0] + off, g_b2_b[1], g_b2_b[2]),
                (g_b1_b[0] + off, g_b1_b[1], g_b1_b[2]),
                (g_b1_t[0] + off, g_b1_t[1], g_b1_t[2]),
                (g_b2_t[0] + off, g_b2_t[1], g_b2_t[2]),
                b_mat
            )

    # 7. Side mirrors (skip if fender_mirrors=True, those are placed in extra_fn)
    if not spec.get("fender_mirrors", False):
        my = a_foot_y + 0.14
        mp = interp_prof(my, prof)
        mz = mp[2] + 0.065
        mx = mp[5]
        m_mat = spec.get("mirror_mat", paint)
        mb.add_box((mx + 0.032, my, mz - 0.005), (0.09, 0.06, 0.04), "Trim")
        mb.add_box((mx + 0.115, my + 0.015, mz + 0.005), (0.14, 0.11, 0.088), m_mat, rot_euler=(0.0, 0.0, -0.16))
        mb.add_box((mx + 0.115, my + 0.070, mz + 0.005), (0.115, 0.012, 0.066), "Car_Glass", rot_euler=(0.0, 0.0, -0.16))

    # Door handles (2-door or 4-door)
    handle_mat = spec.get("handle_mat", paint)
    for hy in spec.get("door_handle_ys", [lerp(a_foot_y, c_foot_y, 0.40)]):
        hp = interp_prof(hy, prof)
        mb.add_box((hp[5] + 0.014, hy, hp[2] - 0.075), (0.028, 0.135, 0.030), handle_mat)

    # Optional side moulding strip
    if spec.get("side_strip", True):
        strip_mat = spec.get("side_strip_mat", paint)
        sy0 = spec.get("side_strip_y0", fa_ys[-1] + 0.06)
        sy1 = spec.get("side_strip_y1", ra_ys[0] - 0.06)
        sz = spec.get("side_strip_z", 0.54)
        smx = interp_prof((sy0 + sy1) * 0.5, prof)[4] + 0.005
        mb.add_box((smx, (sy0 + sy1) * 0.5, sz), (0.014, sy1 - sy0, 0.026), strip_mat)

    # Continuous door shut lines
    for ly in spec.get("shut_line_ys", [a_foot_y + 0.03, b_pillar_y]):
        lp = interp_prof(ly, prof)
        zb_l = max(lp[0] + 0.08, 0.24)
        mb.add_quad((lp[3] + 0.012, ly - 0.004, zb_l), (lp[3] + 0.012, ly + 0.004, zb_l),
                    (lp[4] + 0.006, ly + 0.004, lp[1]), (lp[4] + 0.006, ly - 0.004, lp[1]), "Trim")
        mb.add_quad((lp[4] + 0.006, ly - 0.004, lp[1]), (lp[4] + 0.006, ly + 0.004, lp[1]),
                    (lp[5] + 0.006, ly + 0.004, lp[2] - 0.01), (lp[5] + 0.006, ly - 0.004, lp[2] - 0.01), "Trim")

    # 8. Standard Grille & Lower Intake (can be suppressed for custom grilles)
    if spec.get("grille"):
        g = spec["grille"]
        u_max = g.get("u_max", 0.44)
        gb, gt = g["z_bot"], g["z_top"]
        gmat = g.get("mat", "Grille_Dark")
        g_off = g.get("y_off", -0.016)
        u_mid = u_max * 0.52
        for u0, u1 in ((0.0, u_mid), (u_mid, u_max)):
            mb.add_quad(
                offset_y(front_pt(u0, gb), g_off), offset_y(front_pt(u1, gb), g_off),
                offset_y(front_pt(u1, gt), g_off), offset_y(front_pt(u0, gt), g_off), gmat
            )
        if g.get("slats"):
            smat = g.get("slat_mat", "Rim")
            for frac in g["slats"]:
                zz = lerp(gb, gt, frac)
                for u0, u1 in ((0.0, u_mid), (u_mid, u_max)):
                    mb.add_quad(
                        offset_y(front_pt(u0, zz - 0.008), g_off - 0.005),
                        offset_y(front_pt(u1, zz - 0.008), g_off - 0.005),
                        offset_y(front_pt(u1, zz + 0.008), g_off - 0.005),
                        offset_y(front_pt(u0, zz + 0.008), g_off - 0.005), smat
                    )
        if g.get("bars_vert"):
            bmat = g.get("slat_mat", "Rim")
            n = g["bars_vert"]
            for bi in range(n):
                uf = lerp(0.03, u_max - 0.02, bi / max(1, n - 1))
                p0 = offset_y(front_pt(uf, gb + 0.005), g_off - 0.006)
                p1 = offset_y(front_pt(uf + 0.014, gb + 0.005), g_off - 0.006)
                p2 = offset_y(front_pt(uf + 0.014, gt - 0.005), g_off - 0.006)
                p3 = offset_y(front_pt(uf, gt - 0.005), g_off - 0.006)
                mb.add_quad(p0, p1, p2, p3, bmat)

    if spec.get("lower_intake"):
        li = spec["lower_intake"]
        u_max = li.get("u_max", 0.48)
        lb, lt = li["z_bot"], li["z_top"]
        u_mid = u_max * 0.52
        for u0, u1 in ((0.0, u_mid), (u_mid, u_max)):
            mb.add_quad(
                offset_y(front_pt(u0, lb), -0.014), offset_y(front_pt(u1, lb), -0.014),
                offset_y(front_pt(u1, lt), -0.014), offset_y(front_pt(u0, lt), -0.014), "Grille_Dark"
            )

    # 9. Lights (EXACT lamp layout per prompt table — only deliberate change!)
    _add_headlights(mb, spec, front_pt)
    _add_taillights(mb, spec, rear_pt)

    # Blank rear plate recess
    rp_b, rp_t = rb_z_bot + 0.38, min(rb_z_top - 0.06, rb_z_bot + 0.51)
    if rp_t > rp_b + 0.05 and not spec.get("skip_plate_recess"):
        mb.add_quad(
            offset_y(rear_pt(0.30, rp_b), 0.012), offset_y(rear_pt(0.0, rp_b), 0.012),
            offset_y(rear_pt(0.0, rp_t), 0.012), offset_y(rear_pt(0.30, rp_t), 0.012), "Trim"
        )

    # 10. Optional sculpted finned diffuser & round exhaust tips (v2 default on new cars)
    if spec.get("diffuser_fins", 0) > 0:
        n_fins = spec["diffuser_fins"]
        dz0 = rb_z_bot + 0.015
        dz1 = rb_z_bot + 0.16
        dy = y_rear + 0.018
        span = rb_hw * 0.68
        mb.add_box((0.0, dy - 0.03, (dz0 + dz1) * 0.5), (span * 2.0, 0.04, dz1 - dz0), "Grille_Dark", mirror_x=False)
        for fi in range(n_fins):
            fx = lerp(-span * 0.85, span * 0.85, fi / max(1, n_fins - 1)) if n_fins > 1 else 0.0
            mb.add_box((fx, dy + 0.01, (dz0 + dz1) * 0.5), (0.022, 0.08, dz1 - dz0 + 0.01), "Trim", mirror_x=False)
    for ex_x in spec.get("exhaust_tips", []):
        mb.add_disc((ex_x, y_rear + 0.025, rb_z_bot + 0.085), 1.0, 0.044, 8, "Rim", thickness=0.045, mirror_x=True)
    rear_end(mb, spec, rear_pt, rb_z_bot)

    # 11. Car-specific bespoke geometry hook (push bar, spoiler, chrome bumpers, scoops, etc.)
    if spec.get("extra_fn"):
        spec["extra_fn"](mb, spec, front_pt, rear_pt, paint, accent, interp_prof)

    return mb.to_object("Body", mats)


def _add_headlights(mb, spec, front_pt):
    hl = spec["headlights"]
    kind = hl["kind"]
    if kind == "none":
        return
    u0, u1 = hl.get("u0", 0.50), hl.get("u1", 0.90)
    zb, zt = hl["z_bot"], hl["z_top"]
    zm = (zb + zt) * 0.5
    um = (u0 + u1) * 0.5
    # Dark corner housing bezel (flush with curved fender corner)
    b0 = offset_y(front_pt(u0, zb), -0.014)
    bm = offset_y(front_pt(um, zb), -0.016)
    b1 = offset_y(front_pt(u1, zb + 0.01), -0.012)
    t1 = offset_y(front_pt(u1, zt), -0.012)
    tm = offset_y(front_pt(um, zt), -0.016)
    t0 = offset_y(front_pt(u0, zt - 0.005), -0.014)
    mb.add_quad(b0, bm, tm, t0, "Trim")
    mb.add_quad(bm, b1, t1, tm, "Trim")

    h_ang = math.atan2(front_pt(u1, zm)[1] - front_pt(u0, zm)[1], max(0.01, front_pt(u1, zm)[0] - front_pt(u0, zm)[0]))
    if kind == "twin_round":
        r = min(0.052, (zt - zb) * 0.40)
        for uf in (lerp(u0, u1, 0.28), lerp(u0, u1, 0.72)):
            p = offset_xy(front_pt(uf, zm), 0.008, -0.032)
            mb.add_disc(p, -1.0, r, 8, "Head_Lamp", thickness=0.018, rot_z=h_ang * 0.85)
    elif kind == "wide_rect":
        p = offset_xy(front_pt(um, zm), 0.006, -0.030)
        w = (front_pt(u1, zm)[0] - front_pt(u0, zm)[0]) * 0.88
        h = (zt - zb) * 0.68
        mb.add_box(p, (w, 0.026, h), "Head_Lamp", rot_euler=(0.08, 0.0, h_ang * 0.85))
    elif kind == "thin_slit":
        p = offset_xy(front_pt(um, zm), 0.006, -0.030)
        w = (front_pt(u1, zm)[0] - front_pt(u0, zm)[0]) * 0.90
        h = max(0.026, (zt - zb) * 0.34)
        mb.add_box(p, (w, 0.026, h), "Head_Lamp", rot_euler=(0.08, 0.0, h_ang * 0.85))
    elif kind == "large_round":
        r = min(0.072, (zt - zb) * 0.44)
        p = offset_xy(front_pt(um, zm), 0.008, -0.032)
        mb.add_disc(p, -1.0, r, 10, "Head_Lamp", thickness=0.018, rot_z=h_ang * 0.85)
    elif kind == "twin_small_squares":
        for uf in (lerp(u0, u1, 0.30), lerp(u0, u1, 0.72)):
            p = offset_xy(front_pt(uf, zm), 0.008, -0.032)
            mb.add_box(p, (0.082, 0.028, 0.062), "Head_Lamp", rot_euler=(0.10, 0.0, h_ang * 0.85))
    elif kind == "three_square_dots":
        for uf in (lerp(u0, u1, 0.20), lerp(u0, u1, 0.50), lerp(u0, u1, 0.80)):
            p = offset_xy(front_pt(uf, zm), 0.008, -0.032)
            mb.add_box(p, (0.056, 0.026, 0.056), "Head_Lamp", rot_euler=(0.10, 0.0, h_ang * 0.85))


def _add_taillights(mb, spec, rear_pt):
    tl = spec["taillights"]
    kind = tl["kind"]
    u0, u1 = tl.get("u0", 0.46), tl.get("u1", 0.92)
    zb, zt = tl["z_bot"], tl["z_top"]
    zm = (zb + zt) * 0.5
    um = (u0 + u1) * 0.5

    if kind == "full_width_bar":
        # Full-width dark bezel + emissive lightbar
        for ua, ub in ((0.0, 0.48), (0.48, u1)):
            mb.add_quad(
                offset_xy(rear_pt(ub, zb), 0.008 if ub > 0.7 else 0.0, 0.018),
                offset_xy(rear_pt(ua, zb), 0.0, 0.018),
                offset_xy(rear_pt(ua, zt), 0.0, 0.018),
                offset_xy(rear_pt(ub, zt), 0.008 if ub > 0.7 else 0.0, 0.018), "Trim"
            )
            mb.add_quad(
                offset_xy(rear_pt(ub, lerp(zb, zt, 0.25)), 0.008 if ub > 0.7 else 0.0, 0.028),
                offset_xy(rear_pt(ua, lerp(zb, zt, 0.25)), 0.0, 0.028),
                offset_xy(rear_pt(ua, lerp(zb, zt, 0.75)), 0.0, 0.028),
                offset_xy(rear_pt(ub, lerp(zb, zt, 0.75)), 0.008 if ub > 0.7 else 0.0, 0.028), "Tail_Lamp"
            )
        return

    # Corner dark bezel (2 segments following curved tail corner)
    b0 = offset_y(rear_pt(u0, zb), 0.018)
    bm = offset_xy(rear_pt(um, zb), 0.006, 0.022)
    b1 = offset_xy(rear_pt(u1, zb + 0.006), 0.014, 0.022)
    t1 = offset_xy(rear_pt(u1, zt), 0.014, 0.022)
    tm = offset_xy(rear_pt(um, zt), 0.006, 0.022)
    t0 = offset_y(rear_pt(u0, zt), 0.018)
    mb.add_quad(bm, b0, t0, tm, "Trim")
    mb.add_quad(b1, bm, tm, t1, "Trim")

    r_ang = math.atan2(rear_pt(u1, zm)[1] - rear_pt(u0, zm)[1], max(0.01, rear_pt(u1, zm)[0] - rear_pt(u0, zm)[0]))
    w_full = max(0.14, rear_pt(u1, zm)[0] - rear_pt(u0, zm)[0])
    if kind == "stacked_bars":
        for zf in (0.30, 0.70):
            zz = lerp(zb, zt, zf)
            p = offset_xy(rear_pt(um, zz), 0.008, 0.032)
            mb.add_box(p, (w_full * 0.84, 0.024, (zt - zb) * 0.24), "Tail_Lamp", rot_euler=(0.0, 0.0, r_ang * 0.88))
    elif kind == "twin_round":
        r = min(0.056, (zt - zb) * 0.36)
        for uf in (lerp(u0, u1, 0.28), lerp(u0, u1, 0.72)):
            p = offset_xy(rear_pt(uf, zm), 0.010, 0.034)
            mb.add_disc(p, 1.0, r, 8, "Tail_Lamp", thickness=0.018, rot_z=r_ang * 0.88)
    elif kind == "one_large_round":
        r = min(0.072, (zt - zb) * 0.44)
        p = offset_xy(rear_pt(um, zm), 0.010, 0.034)
        mb.add_disc(p, 1.0, r, 10, "Tail_Lamp", thickness=0.018, rot_z=r_ang * 0.88)
    elif kind == "one_rect":
        p = offset_xy(rear_pt(um, zm), 0.008, 0.032)
        mb.add_box(p, (w_full * 0.84, 0.024, (zt - zb) * 0.65), "Tail_Lamp", rot_euler=(0.0, 0.0, r_ang * 0.88))
    elif kind == "thin_slit":
        p = offset_xy(rear_pt(um, zm), 0.008, 0.032)
        mb.add_box(p, (w_full * 0.88, 0.024, max(0.026, (zt - zb) * 0.32)), "Tail_Lamp", rot_euler=(0.0, 0.0, r_ang * 0.88))
    elif kind == "three_square_dots":
        for uf in (lerp(u0, u1, 0.20), lerp(u0, u1, 0.50), lerp(u0, u1, 0.80)):
            p = offset_xy(rear_pt(uf, zm), 0.010, 0.034)
            mb.add_box(p, (0.056, 0.024, 0.056), "Tail_Lamp", rot_euler=(0.0, 0.0, r_ang * 0.88))
    elif kind == "l_shape":
        p_h = offset_xy(rear_pt(um, lerp(zb, zt, 0.24)), 0.008, 0.032)
        mb.add_box(p_h, (w_full * 0.84, 0.024, (zt - zb) * 0.26), "Tail_Lamp", rot_euler=(0.0, 0.0, r_ang * 0.88))
        p_v = offset_xy(rear_pt(lerp(u0, u1, 0.82), zm), 0.010, 0.034)
        mb.add_box(p_v, (0.048, 0.024, (zt - zb) * 0.78), "Tail_Lamp", rot_euler=(0.0, 0.0, r_ang * 0.88))


def build_wheel(name, location, is_left, mats, spec):
    """
    14-16 sided low-poly tire + rim matching photo spoke style & colour.
    Origin strictly at wheel hub center. Triangle count <= 150.
    """
    mat_order = ["Tire", "Rim", "Grille_Dark"]
    bm = bmesh.new()
    sides = min(spec.get("wheel_sides", 14), 14)
    r_tire = spec["wheel_r"]
    r_rim = spec["rim_r"]
    half_w = spec["tire_w"] * 0.5
    style = spec.get("wheel_style", "5_spoke")
    x_sgn = 1.0 if is_left else -1.0
    x_out = x_sgn * half_w
    x_in = -x_sgn * half_w
    x_rim_face = x_sgn * (half_w - 0.008)
    x_rim_back = x_sgn * (half_w - 0.044)
    r_flange_in = r_rim - 0.024

    def add_f(verts, mat_i):
        f = bm.faces.new(verts)
        f.material_index = mat_i
        f.smooth = False
        return f

    ang_off = math.pi * 0.5 + math.pi / sides
    tread_out, tread_in, rim_out, rim_lip_in = [], [], [], []
    for i in range(sides):
        ang = 2.0 * math.pi * i / sides + ang_off
        cy, cz = math.cos(ang), math.sin(ang)
        tread_out.append(bm.verts.new((x_out * 0.96, cy * r_tire, cz * r_tire)))
        tread_in.append(bm.verts.new((x_in * 0.96, cy * r_tire, cz * r_tire)))
        rim_out.append(bm.verts.new((x_out, cy * r_rim, cz * r_rim)))
        rim_lip_in.append(bm.verts.new((x_rim_face, cy * r_flange_in, cz * r_flange_in)))

    for i in range(sides):
        j = (i + 1) % sides
        if is_left:
            add_f([tread_out[i], tread_out[j], tread_in[j], tread_in[i]], 0)
            add_f([rim_out[i], rim_out[j], tread_out[j], tread_out[i]], 0)
            add_f([rim_lip_in[i], rim_lip_in[j], rim_out[j], rim_out[i]], 1 if style != "steel_hubcap" else 2)
        else:
            add_f([tread_in[i], tread_in[j], tread_out[j], tread_out[i]], 0)
            add_f([tread_out[i], tread_out[j], rim_out[j], rim_out[i]], 0)
            add_f([rim_out[i], rim_out[j], rim_lip_in[j], rim_lip_in[i]], 1 if style != "steel_hubcap" else 2)

    add_f(list(reversed(tread_in)) if is_left else tread_in, 0)

    if style == "disc":
        # Flat aero hubcap wheel (Mercedes 190E W201)
        add_f(rim_lip_in if is_left else list(reversed(rim_lip_in)), 1)
    elif style == "steel_hubcap":
        # Dark steel disc + proud bright silver center dog-dish cap (Crown Vic Police / Lada)
        add_f(rim_lip_in if is_left else list(reversed(rim_lip_in)), 2)
        r_cap = r_rim * 0.46
        x_cap_f = x_rim_face + x_sgn * 0.020
        x_cap_b = x_rim_face + x_sgn * 0.002
        cap_sides = 8
        cap_f = [
            bm.verts.new((x_cap_f, math.cos(2.0 * math.pi * s / cap_sides) * r_cap,
                          math.sin(2.0 * math.pi * s / cap_sides) * r_cap))
            for s in range(cap_sides)
        ]
        cap_b = [
            bm.verts.new((x_cap_b, math.cos(2.0 * math.pi * s / cap_sides) * (r_cap + 0.012),
                          math.sin(2.0 * math.pi * s / cap_sides) * (r_cap + 0.012)))
            for s in range(cap_sides)
        ]
        if is_left:
            add_f(cap_f, 1)
            for s in range(cap_sides):
                sn = (s + 1) % cap_sides
                add_f([cap_b[s], cap_b[sn], cap_f[sn], cap_f[s]], 1)
        else:
            add_f(list(reversed(cap_f)), 1)
            for s in range(cap_sides):
                sn = (s + 1) % cap_sides
                add_f([cap_f[s], cap_f[sn], cap_b[sn], cap_b[s]], 1)
    elif style == "multi_spoke":
        # Classic wire/lace dish wheel (Buick Regal 1987) — 8 thin spokes + outer flange + hub
        back_ring = [
            bm.verts.new((x_rim_back, math.cos(2.0 * math.pi * i / sides) * (r_flange_in + 0.002),
                          math.sin(2.0 * math.pi * i / sides) * (r_flange_in + 0.002)))
            for i in range(sides)
        ]
        add_f(back_ring if is_left else list(reversed(back_ring)), 2)
        r_hub = r_rim * 0.30
        r_tip = r_flange_in + 0.010
        for s in range(8):
            ang = 2.0 * math.pi * s / 8
            ca, sa = math.cos(ang), math.sin(ang)
            py, pz = -sa, ca
            w = 0.013
            xf = x_rim_face + x_sgn * 0.004
            vf = [bm.verts.new(p) for p in (
                (xf, ca * r_hub - py * w, sa * r_hub - pz * w),
                (xf, ca * r_hub + py * w, sa * r_hub + pz * w),
                (xf, ca * r_tip + py * w, sa * r_tip + pz * w),
                (xf, ca * r_tip - py * w, sa * r_tip - pz * w),
            )]
            add_f(vf if is_left else list(reversed(vf)), 1)
        hub = [bm.verts.new((x_rim_face + x_sgn * 0.008, math.cos(2.0 * math.pi * s / 8) * r_hub,
                             math.sin(2.0 * math.pi * s / 8) * r_hub)) for s in range(8)]
        add_f(hub if is_left else list(reversed(hub)), 1)
    else:
        # 5_spoke (or 6_spoke) alloy wheel
        num_spokes = 6 if style == "6_spoke" else 5
        back_ring = [
            bm.verts.new((x_rim_back, math.cos(2.0 * math.pi * i / sides) * (r_flange_in + 0.002),
                          math.sin(2.0 * math.pi * i / sides) * (r_flange_in + 0.002)))
            for i in range(sides)
        ]
        add_f(back_ring if is_left else list(reversed(back_ring)), 2)
        r_hub = r_rim * 0.28
        r_tip = r_flange_in + 0.012
        for s in range(num_spokes):
            ang = 2.0 * math.pi * s / num_spokes + 0.18
            ca, sa = math.cos(ang), math.sin(ang)
            py, pz = -sa, ca
            w_in, w_out = 0.023, 0.034
            xf = x_rim_face + x_sgn * 0.004
            vf = [bm.verts.new(p) for p in (
                (xf, ca * r_hub - py * w_in,  sa * r_hub - pz * w_in),
                (xf, ca * r_hub + py * w_in,  sa * r_hub + pz * w_in),
                (xf, ca * r_tip + py * w_out, sa * r_tip + pz * w_out),
                (xf, ca * r_tip - py * w_out, sa * r_tip - pz * w_out),
            )]
            add_f(vf if is_left else list(reversed(vf)), 1)
        hub = [bm.verts.new((x_rim_face + x_sgn * 0.006, math.cos(2.0 * math.pi * s / num_spokes + 0.18) * r_hub,
                             math.sin(2.0 * math.pi * s / num_spokes + 0.18) * r_hub)) for s in range(num_spokes)]
        add_f(hub if is_left else list(reversed(hub)), 1)

    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    set_smooth_by_crease(bm, 38.0)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    bake_vertex_colors(mesh, mat_order)

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    bpy.context.collection.objects.link(obj)
    for mn in mat_order:
        obj.data.materials.append(mats[mn])
    return obj


def tri_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def setup_render_scene(res_x=1000, res_y=640):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0

    bpy.ops.mesh.primitive_plane_add(size=40.0, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = "_CompareGround"
    gmat = bpy.data.materials.new("_GroundMat")
    bsdf = gmat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.70, 0.70, 0.68, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.92
    ground.data.materials.append(gmat)

    world = bpy.data.worlds.new("_CompareWorld")
    scene.world = world
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.78, 0.85, 0.94, 1.0)
    bg.inputs["Strength"].default_value = 0.88

    sun_data = bpy.data.lights.new("_Sun", type="SUN")
    sun_data.energy = 3.2
    sun_data.color = (1.0, 0.96, 0.90)
    sun = bpy.data.objects.new("_Sun", sun_data)
    sun.rotation_euler = (math.radians(40.0), math.radians(12.0), math.radians(-130.0))
    scene.collection.objects.link(sun)

    fill_data = bpy.data.lights.new("_Fill", type="SUN")
    fill_data.energy = 1.05
    fill_data.color = (0.86, 0.91, 1.0)
    fill = bpy.data.objects.new("_Fill", fill_data)
    fill.rotation_euler = (math.radians(66.0), 0.0, math.radians(-42.0))
    scene.collection.objects.link(fill)

    return [ground, sun, fill], gmat


def render_from(cam_loc, target, lens, output_path):
    scene = bpy.context.scene
    cam_data = bpy.data.cameras.new("_CompareCam")
    cam_data.lens = lens
    cam_data.sensor_width = 36.0
    cam = bpy.data.objects.new("_CompareCam", cam_data)
    cam.location = Vector(cam_loc)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.filepath = output_path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    bpy.data.cameras.remove(cam_data)


def run_car_build(nn, car_name, tier_folder, spec, script_path):
    """Main entry point called by each tools/blender/cars/NN_name.py script."""
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

    def get_opt(flag):
        if flag in args:
            i = args.index(flag)
            if i + 1 < len(args):
                return args[i + 1]
        return None

    with open(script_path, encoding="utf-8") as f:
        src = f.read().lower().replace("radiator exhaust", "")
    spec["new_diffuser"] = "diffuser" not in src
    spec["new_tips"] = "exhaust" not in src

    render_path = get_opt("--render")
    rear_path = get_opt("--rear")

    repo_root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(script_path)), "..", "..", ".."))
    blend_path = os.path.join(repo_root, "model-sources", f"{nn}_{car_name}.blend")
    glb_path = os.path.join(repo_root, "assets", "cars", tier_folder, f"{nn}_{car_name}.glb")
    os.makedirs(os.path.dirname(blend_path), exist_ok=True)
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = make_materials(car_name, spec)

    body = build_standard_car_body(car_name, spec, mats)
    y_fa = -spec["length"] * 0.5 + spec["front_overhang"]
    y_ra = y_fa + spec["wheelbase"]
    sides = min(spec.get("wheel_sides", 14), 14)
    # Even-sided ring with half-step offset rests flat on chord at r * cos(pi/sides); odd rests on vertex at r
    wz = spec["wheel_r"] * math.cos(math.pi / sides) if (sides % 2 == 0) else spec["wheel_r"]
    wx_f = spec.get("track_f", spec["width"] - spec["tire_w"] - 0.04) * 0.5
    wx_r = spec.get("track_r", spec["width"] - spec["tire_w"] - 0.04) * 0.5

    wheels = [
        build_wheel("Wheel_FL", ( wx_f, y_fa, wz), True,  mats, spec),
        build_wheel("Wheel_FR", (-wx_f, y_fa, wz), False, mats, spec),
        build_wheel("Wheel_RL", ( wx_r, y_ra, wz), True,  mats, spec),
        build_wheel("Wheel_RR", (-wx_r, y_ra, wz), False, mats, spec),
    ]
    bpy.context.view_layer.update()

    b_tris = tri_count(body)
    w_tris = [tri_count(w) for w in wheels]
    all_objs = [body] + wheels
    xs, ys, zs = [], [], []
    for o in all_objs:
        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            xs.append(wc.x); ys.append(wc.y); zs.append(wc.z)
    print(f"=== {nn} {car_name.upper()} ===")
    print(f"Body={b_tris} tris (800-1500) | Wheels={w_tris} (<=150) | Total={b_tris + sum(w_tris)}")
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
            cam_loc = spec.get("cam_loc", (-3.35, -3.55, 1.32))
            cam_tgt = spec.get("cam_tgt", (0.0, -0.08, 0.65))
            cam_lens = spec.get("cam_lens", 45.0)
            render_from(cam_loc, cam_tgt, cam_lens, os.path.abspath(render_path))
        if rear_path:
            render_from((-3.15, 3.85, 1.30), (0.0, 0.25, 0.68), 46.0, os.path.abspath(rear_path))
        for tmp in helpers:
            bpy.data.objects.remove(tmp, do_unlink=True)
        bpy.data.materials.remove(gmat)
