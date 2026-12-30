"""
Procedural low-poly 3D model generator for DriftLine Car #1: TSUBAME
Silhouette reference: Toyota Vios XP90 (2012 China facelift sedan)

Run via:
    blender -b -P tools/blender/cars/01_tsubame.py
Optional renders for compare loop:
    blender -b -P tools/blender/cars/01_tsubame.py -- --render compare_render.png [--rear rear_render.png] [--side side_render.png]

Exports:
    model-sources/01_Tsubame.blend
    assets/cars/Tier_F/01_Tsubame.glb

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

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from car_builder import ROCKER_TUCK, shoulder, rear_end


# ==============================================================================
# REAL-WORLD DIMENSIONS (Toyota Vios XP90 sedan, 2012) — metres
# ==============================================================================
LENGTH = 4.300          # overall length
WIDTH = 1.690           # body width (excluding side mirrors)
HEIGHT = 1.460          # overall roof height
WHEELBASE = 2.550       # axle-to-axle
FRONT_OVERHANG = 0.810  # nose tip to front axle
REAR_OVERHANG = 0.940   # rear axle to tail tip

HALF_L = LENGTH * 0.5                         # 2.150
HALF_W = WIDTH * 0.5                          # 0.845
Y_FRONT_TIP = -HALF_L                         # -2.150 (front = -Y in Blender -> +Z in Godot)
Y_REAR_TIP = HALF_L                           # +2.150 (rear  = +Y in Blender -> -Z in Godot)
Y_FRONT_AXLE = Y_FRONT_TIP + FRONT_OVERHANG   # -1.340
Y_REAR_AXLE = Y_REAR_TIP - REAR_OVERHANG      # +1.210

# Wheel & tire (185/60 R15 alloy)
TIRE_W = 0.185
R_TIRE = 0.302
R_RIM = 0.194
WHEEL_Z = R_TIRE        # exact lowest tire vertex sits dead on z=0.0000m
WHEEL_X_FRONT = 0.742   # front track ~1.484 m (tires sit cleanly near arch lip)
WHEEL_X_REAR = 0.736    # rear track ~1.472 m

# Wheel arch cutout
ARCH_R = 0.342
ARCH_Z = 0.312          # arch center slightly above hub Z (0.302) for even gap
ARCH_DEPTH = 0.245      # inner well depth

# Flat-colour materials sampled from reference photo (no textures)
MAT_SPECS = {
    "Paint_Tsubame": {"hex": "A82D26", "metallic": 0.35, "roughness": 0.36, "emit": 0.0},
    "Car_Glass":     {"hex": "243642", "metallic": 0.12, "roughness": 0.14, "emit": 0.0},
    "Trim":          {"hex": "1B1B1D", "metallic": 0.00, "roughness": 0.74, "emit": 0.0},
    "Grille_Dark":   {"hex": "101012", "metallic": 0.00, "roughness": 0.88, "emit": 0.0},
    "Tire":          {"hex": "232221", "metallic": 0.00, "roughness": 0.88, "emit": 0.0},
    "Rim":           {"hex": "CDCFD1", "metallic": 0.62, "roughness": 0.30, "emit": 0.0},
    "Head_Lamp":     {"hex": "FFF5D8", "metallic": 0.00, "roughness": 0.12, "emit": 2.6},
    "Tail_Lamp":     {"hex": "EE2218", "metallic": 0.00, "roughness": 0.18, "emit": 2.4},
}


# ==============================================================================
# HELPERS
# ==============================================================================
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


def make_materials():
    mats = {}
    for name, spec in MAT_SPECS.items():
        mat = bpy.data.materials.get(name)
        if mat is None:
            mat = bpy.data.materials.new(name=name)
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        rgba = hex_to_rgba(spec["hex"])
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Metallic"].default_value = spec["metallic"]
        bsdf.inputs["Roughness"].default_value = spec["roughness"]
        if spec["emit"] > 0.0:
            bsdf.inputs["Emission Color"].default_value = rgba
            bsdf.inputs["Emission Strength"].default_value = spec["emit"]
        if name.startswith("Paint_") and "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = 0.88
            bsdf.inputs["Coat Roughness"].default_value = 0.08
        elif name == "Car_Glass" and "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = 1.0
            bsdf.inputs["Coat Roughness"].default_value = 0.03
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        mats[name] = mat
    return mats


def _v2_smooth_and_ao(bm, mesh, mat_names, angle_deg=36.0):
    thresh = math.radians(angle_deg)
    bm.edges.ensure_lookup_table()
    to_split = [e for e in bm.edges if len(e.link_faces) == 2 and (e.link_faces[0].material_index != e.link_faces[1].material_index or e.calc_face_angle(0.0) > thresh)]
    if to_split:
        bmesh.ops.split_edges(bm, edges=to_split)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons:
        p.use_smooth = True
    col_attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    zs = [v.co.z for v in mesh.vertices]
    z_min = min(zs) if zs else 0.0
    z_span = max(0.01, (max(zs) if zs else 1.5) - z_min)
    cls_map = {"Tire": 0.08, "Car_Glass": 0.40, "Rim": 0.56, "Head_Lamp": 0.92, "Tail_Lamp": 0.92}
    for poly in mesh.polygons:
        mn = mat_names[poly.material_index] if poly.material_index < len(mat_names) else "Trim"
        cls_a = cls_map.get(mn, 0.24)
        is_paint = mn.startswith("Paint_")
        for li in poly.loop_indices:
            v = mesh.vertices[mesh.loops[li].vertex_index].co
            tz = (v.z - z_min) / z_span
            ao = min(1.0, max(0.55, 0.62 + 0.38 * (tz ** 0.55)))
            col_attr.data[li].color = (ao, ao, ao, 1.0) if is_paint else (1.0, 1.0, 1.0, cls_a)


class MeshBuilder:
    """Builds a single clean flat-shaded bmesh with per-face material indices."""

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
        """pts_back/front: 4 corner points [bl, br, tr, tl]."""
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
        cz_rot, sz_rot = math.cos(rot_z), math.sin(rot_z)
        front, back = [], []
        for i in range(sides):
            ang = 2.0 * math.pi * i / sides
            dx, dz = math.cos(ang) * radius, math.sin(ang) * radius
            rx, ry = dx * cz_rot, dx * sz_rot
            front.append((cx + rx, cy + ry, cz + dz))
            if thickness > 0.0:
                tx, ty = sgn * thickness * (-sz_rot), sgn * thickness * cz_rot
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
        mesh = bpy.data.meshes.new(name)
        _v2_smooth_and_ao(self.bm, mesh, self.mat_names, 36.0)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        for mn in self.mat_names:
            obj.data.materials.append(mats[mn])
        return obj


def front_bumper_pt(x_frac, z):
    """Parametric curved surface of the XP90 front bumper fascia (left half X >= 0).
    x_frac in [0..1]: 0 = center nose, 1 = outer fender corner."""
    hw = 0.780
    x = x_frac * hw
    # Smooth wrap-back curve in plan view (sweeps back strongly like XP90!)
    y_plan = -2.142 + 0.340 * (x_frac ** 1.65)
    # Rounded bumper belly + soft upper nose rake back into hood
    y_prof = -0.024 * math.sin(min(1.0, max(0.0, (z - 0.17) / 0.52)) * math.pi)
    if z > 0.52:
        y_prof += 0.145 * ((z - 0.52) / 0.20) ** 1.45
    return (x, y_plan + y_prof, z)


def rear_bumper_pt(x_frac, z):
    """Parametric curved surface of the XP90 rear bumper/tail fascia (left half X >= 0)."""
    hw = 0.745
    x = x_frac * hw
    y_plan = 2.138 - 0.265 * (x_frac ** 1.72)
    # Rounded rear bumper belly curving gently inward toward lower edge & trunk top
    y_prof = 0.028 * math.sin(min(1.0, max(0.0, (z - 0.22) / 0.62)) * math.pi)
    if z > 0.66:
        y_prof -= 0.115 * ((z - 0.66) / 0.34) ** 1.35
    if z < 0.34:
        y_prof -= 0.035 * ((0.34 - z) / 0.12) ** 1.3
    return (x, y_plan + y_prof, z)


def offset_y(p, dy):
    return (p[0], p[1] + dy, p[2])


def offset_xy(p, dx, dy):
    return (p[0] + dx, p[1] + dy, p[2])


def build_body(mats):
    mat_order = ["Paint_Tsubame", "Car_Glass", "Trim", "Grille_Dark", "Rim", "Head_Lamp", "Tail_Lamp"]
    mb = MeshBuilder(mat_order)

    # ------------------------------------------------------------------
    # 1. LOWER HULL SIDE LOFT (7-point smooth wheel arches + tucked rocker)
    #    Tuple: (y, z_bot, z_mid, z_belt, hw_bot, hw_mid, hw_belt, y_sweep_outer)
    # ------------------------------------------------------------------
    def arch_pts(y_axle, angles_deg):
        pts = []
        for a in angles_deg:
            rad = math.radians(a)
            pts.append((y_axle - math.cos(rad) * ARCH_R, ARCH_Z + math.sin(rad) * ARCH_R))
        return pts

    fa = arch_pts(Y_FRONT_AXLE, (0, 30, 60, 90, 120, 150, 180))
    ra = arch_pts(Y_REAR_AXLE,  (0, 30, 60, 90, 120, 150, 180))

    # Clamp arch bottom ends smoothly to rocker height
    stations = [
        # Front corner (joins smoothly with parametric front bumper face!)
        (-1.802, 0.235, 0.455, 0.665, 0.735, 0.800, 0.772, 0.000),  # 0  outer bumper corner (rounded chin!)
        (-1.730, 0.180, 0.485, 0.728, 0.766, 0.832, 0.794, 0.000),  # 1  fender leading edge
        # Front wheel arch (7 points: indices 2..8)
        (fa[0][0], 0.172, 0.515, 0.764, 0.776, 0.840, 0.800, 0.000), # 2  arch start (0°)
        (fa[1][0], fa[1][1], 0.585, 0.795, 0.782, 0.845, 0.805, 0.0),# 3  30°
        (fa[2][0], fa[2][1], 0.655, 0.822, 0.785, 0.846, 0.807, 0.0),# 4  60°
        (fa[3][0], fa[3][1], 0.705, 0.842, 0.785, 0.846, 0.808, 0.0),# 5  90° apex
        (fa[4][0], fa[4][1], 0.670, 0.864, 0.785, 0.846, 0.808, 0.0),# 6  120°
        (fa[5][0], fa[5][1], 0.600, 0.880, 0.782, 0.844, 0.807, 0.0),# 7  150°
        (fa[6][0], 0.158, 0.540, 0.892, 0.774, 0.840, 0.805, 0.000), # 8  arch end (180°)
        # Cabin / doors (indices 9..11)
        (-0.770, 0.158, 0.548, 0.906, 0.768, 0.838, 0.800, 0.000),   # 9  A-pillar foot / cowl
        ( 0.050, 0.160, 0.568, 0.942, 0.768, 0.838, 0.798, 0.000),   # 10 B-pillar
        ( 0.620, 0.164, 0.580, 0.976, 0.770, 0.840, 0.800, 0.000),   # 11 rear door mid
        # Rear wheel arch (7 points: indices 12..18)
        (ra[0][0], 0.168, 0.588, 0.992, 0.774, 0.843, 0.802, 0.000), # 12 rear arch start (0°)
        (ra[1][0], ra[1][1], 0.635, 1.000, 0.780, 0.846, 0.803, 0.0),# 13 30°
        (ra[2][0], ra[2][1], 0.692, 1.008, 0.782, 0.846, 0.802, 0.0),# 14 60°
        (ra[3][0], ra[3][1], 0.735, 1.016, 0.782, 0.846, 0.800, 0.0),# 15 90° apex
        (ra[4][0], ra[4][1], 0.700, 1.024, 0.782, 0.844, 0.796, 0.0),# 16 120°
        (ra[5][0], ra[5][1], 0.638, 1.028, 0.778, 0.840, 0.790, 0.0),# 17 150°
        (ra[6][0], 0.205, 0.598, 1.028, 0.768, 0.832, 0.782, 0.000), # 18 rear arch end (180°)
        # Rear quarter -> corner (rounded stubby XP90 tail!)
        ( 1.872, 0.265, 0.590, 0.972, 0.715, 0.778, 0.730, 0.000),   # 19 rear corner
    ]

    for i in (1, 9, 10, 11):   # the rocker undercut, away from the wheel arches
        s = list(stations[i])
        s[4] -= ROCKER_TUCK
        stations[i] = tuple(s)

    def pt_bot(s):  return (s[4], s[0] + s[7], s[1])
    def pt_mid(s):  return (s[5], s[0] + s[7], s[2])
    def pt_belt(s): return (s[6], s[0] + s[7], s[3])

    def pt_sh(i):
        s = stations[i]
        x, z = shoulder(s[5], s[6], s[2], s[3], s[0], ra[3][0], i == 0 or i == len(stations) - 1)
        return (x, s[0] + s[7], z)

    # Side body strips (tucked rocker -> mid-body shoulder -> beltline)
    for i in range(len(stations) - 1):
        a, b = stations[i], stations[i + 1]
        mb.add_quad(pt_bot(a), pt_bot(b), pt_mid(b), pt_mid(a), "Paint_Tsubame")
        mb.add_quad(pt_mid(a), pt_mid(b), pt_sh(i + 1), pt_sh(i), "Paint_Tsubame")
        mb.add_quad(pt_sh(i), pt_sh(i + 1), pt_belt(b), pt_belt(a), "Paint_Tsubame")

    # ------------------------------------------------------------------
    # 2. SCULPTED CURVED FRONT BUMPER (4 smooth horizontal segments X: 0 -> 1)
    # ------------------------------------------------------------------
    fx_fracs = (0.0, 0.28, 0.56, 0.80, 1.0)
    z_bands = (0.235, 0.455, 0.665)
    for k in range(len(fx_fracs) - 1):
        u0, u1 = fx_fracs[k], fx_fracs[k + 1]
        for j in range(2):
            zb, zt = z_bands[j], z_bands[j + 1]
            p00 = front_bumper_pt(u0, zb)
            p10 = front_bumper_pt(u1, zb)
            p11 = front_bumper_pt(u1, zt)
            p01 = front_bumper_pt(u0, zt)
            if k == len(fx_fracs) - 2:
                s0 = stations[0]
                p10 = pt_bot(s0) if j == 0 else pt_mid(s0)
                p11 = pt_mid(s0) if j == 0 else pt_belt(s0)
            mb.add_quad(p00, p10, p11, p01, "Paint_Tsubame")

    # ------------------------------------------------------------------
    # 3. SMOOTHLY SLOPING HOOD (stitched strictly flush to bumper crown!)
    # ------------------------------------------------------------------
    # Leading edge matches front_bumper_pt(u, 0.665) exactly — zero overhang lip!
    fb_top_0 = front_bumper_pt(0.00, 0.665)
    fb_top_m = front_bumper_pt(0.56, 0.665)
    hood_y_rows = [
        # (y_center, z_center, y_mid, z_mid, x_mid, station_idx_outer)
        (fb_top_0[1], fb_top_0[2], fb_top_m[1], fb_top_m[2], fb_top_m[0], 0),  # flush bumper crown!
        (-1.845, 0.752, -1.800, 0.742, 0.435, 1),  # above headlight front
        (-1.684, 0.804, -1.684, 0.794, 0.435, 2),  # front arch start
        (-1.340, 0.868, -1.340, 0.858, 0.425, 5),  # front arch apex
        (-0.996, 0.906, -0.996, 0.902, 0.415, 8),  # front arch end
        (-0.835, 0.916, -0.805, 0.912, 0.405, 9),  # windshield base / cowl
    ]
    for i in range(len(hood_y_rows) - 1):
        a, b = hood_y_rows[i], hood_y_rows[i + 1]
        ca = (0.0, a[0], a[1])
        cb = (0.0, b[0], b[1])
        ma = (a[4], a[2], a[3])
        mb_ = (b[4], b[2], b[3])
        oa = pt_belt(stations[a[5]])
        ob = pt_belt(stations[b[5]])
        mb.add_quad(oa, ob, mb_, ma, "Paint_Tsubame")
        mb.add_quad(ma, mb_, cb, ca, "Paint_Tsubame")
    # Fill tiny triangle along curved bumper crown between u=0.0..0.56 and row 0
    fb_top_q = front_bumper_pt(0.28, 0.665)
    mb.add_tri(fb_top_0, fb_top_q, fb_top_m, "Paint_Tsubame")
    fb_top_r = front_bumper_pt(0.80, 0.665)
    mb.add_tri(fb_top_m, fb_top_r, pt_belt(stations[0]), "Paint_Tsubame")

    # ------------------------------------------------------------------
    # 4. SCULPTED REAR BUMPER & SHORT HIGH XP90 TRUNK DECK
    # ------------------------------------------------------------------
    rx_fracs = (0.0, 0.34, 0.68, 1.0)
    rz_bands = (0.265, 0.590, 0.972)
    for k in range(len(rx_fracs) - 1):
        u0, u1 = rx_fracs[k], rx_fracs[k + 1]
        for j in range(2):
            zb, zt = rz_bands[j], rz_bands[j + 1]
            p00 = rear_bumper_pt(u0, zb)
            p10 = rear_bumper_pt(u1, zb)
            p11 = rear_bumper_pt(u1, zt)
            p01 = rear_bumper_pt(u0, zt)
            if k == len(rx_fracs) - 2:
                s19 = stations[19]
                p10 = pt_bot(s19) if j == 0 else pt_mid(s19)
                p11 = pt_mid(s19) if j == 0 else pt_belt(s19)
            mb.add_quad(p10, p00, p01, p11, "Paint_Tsubame")

    rear_end(mb, {"new_diffuser": True, "new_tips": True}, rear_bumper_pt, rz_bands[0])

    # Trunk deck (station 18 -> 19 -> curved rear lip)
    s18, s19 = stations[18], stations[19]
    dc18 = (0.0, 1.580, 1.044)
    dc19 = rear_bumper_pt(0.0, 0.972)
    rb_1 = rear_bumper_pt(0.68, 0.972)
    mb.add_quad(pt_belt(s18), pt_belt(s19), rb_1, dc18, "Paint_Tsubame")
    mb.add_tri(dc18, rb_1, dc19, "Paint_Tsubame")

    # ------------------------------------------------------------------
    # 5. UNDERBODY & DEEP WHEEL WELL LINERS
    # ------------------------------------------------------------------
    for i in range(len(stations) - 1):
        a, b = stations[i], stations[i + 1]
        pa, pb = pt_bot(a), pt_bot(b)
        if i in (2, 3, 4, 5, 6, 7, 12, 13, 14, 15, 16, 17):
            ia = (pa[0] - ARCH_DEPTH, pa[1], 0.160)
            ib = (pb[0] - ARCH_DEPTH, pb[1], 0.160)
            ca = (0.0, pa[1], 0.160)
            cb = (0.0, pb[1], 0.160)
            mb.add_quad(ca, cb, ib, ia, "Grille_Dark")
        else:
            mb.add_quad((0.0, pa[1], pa[2]), (0.0, pb[1], pb[2]), pb, pa, "Grille_Dark")
    # Front/rear under-pan caps
    fb0 = front_bumper_pt(0.0, 0.235)
    mb.add_tri(fb0, pt_bot(stations[0]), (0.0, stations[0][0], 0.235), "Grille_Dark")
    rb0_bot = rear_bumper_pt(0.0, 0.265)
    mb.add_tri(pt_bot(stations[19]), rb0_bot, (0.0, stations[19][0], 0.265), "Grille_Dark")

    # Wheel well arch ceilings & vertical inner backing walls
    for idx_range in (range(2, 8), range(12, 18)):
        for i in idx_range:
            a, b = stations[i], stations[i + 1]
            pa, pb = pt_bot(a), pt_bot(b)
            ia = (pa[0] - ARCH_DEPTH, pa[1], pa[2])
            ib = (pb[0] - ARCH_DEPTH, pb[1], pb[2])
            mb.add_quad(pa, ia, ib, pb, "Trim")
            mb.add_quad(ia, (ia[0], pa[1], 0.160), (ib[0], pb[1], 0.160), ib, "Grille_Dark")

    # ------------------------------------------------------------------
    # 6. GREENHOUSE: CURVED ROOF, SLEEK PILLARS, RECESSED GLASS
    # ------------------------------------------------------------------
    # XP90 arched roof profile peaking at exactly 1.460 m
    roof_pts = [
        # (y_edge, z_edge, hw_roof, y_center, z_center)
        (-0.085, 1.382, 0.578, -0.125, 1.416),  # 0 windshield header
        ( 0.220, 1.430, 0.592,  0.220, 1.460),  # 1 peak (front/B-pillar)
        ( 0.620, 1.422, 0.588,  0.620, 1.452),  # 2 mid-rear arch
        ( 0.960, 1.386, 0.575,  0.980, 1.416),  # 3 C-pillar curve
        ( 1.180, 1.336, 0.554,  1.202, 1.366),  # 4 rear glass header (sleeker slope!)
    ]

    for i in range(len(roof_pts) - 1):
        a, b = roof_pts[i], roof_pts[i + 1]
        pa, pb = (a[2], a[0], a[1]), (b[2], b[0], b[1])
        ca, cb = (0.0, a[3], a[4]), (0.0, b[3], b[4])
        mb.add_quad(pa, pb, cb, ca, "Paint_Tsubame")

    # Corners at beltline
    a_foot_out = pt_belt(stations[9])   # (0.800, -0.770, 0.906)
    a_foot_ctr = (0.000, -0.835, 0.916)
    c_foot_out = pt_belt(stations[18])  # (0.782,  1.552, 1.034)
    c_foot_ctr = (0.000,  1.580, 1.050)

    r0_out = (roof_pts[0][2], roof_pts[0][0], roof_pts[0][1])
    r0_ctr = (0.0,            roof_pts[0][3], roof_pts[0][4])
    r1_out = (roof_pts[1][2], roof_pts[1][0], roof_pts[1][1])
    r2_out = (roof_pts[2][2], roof_pts[2][0], roof_pts[2][1])
    r3_out = (roof_pts[3][2], roof_pts[3][0], roof_pts[3][1])
    r4_out = (roof_pts[4][2], roof_pts[4][0], roof_pts[4][1])
    r4_ctr = (0.0,            roof_pts[4][3], roof_pts[4][4])

    # Curved Windshield (2 segments across X for authentic XP90 wrap!)
    ws_b_mid = (0.370, -0.818, 0.915)
    ws_b_in  = (0.722, -0.768, 0.912)
    ws_t_mid = (0.285, -0.112, 1.404)
    ws_t_in  = (0.528, -0.088, 1.380)
    mb.add_quad(ws_b_mid, a_foot_ctr, r0_ctr, ws_t_mid, "Car_Glass")
    mb.add_quad(ws_b_in, ws_b_mid, ws_t_mid, ws_t_in, "Car_Glass")

    # Sleek body-coloured A-pillars (stitched directly to r0_out — watertight!)
    mb.add_quad(a_foot_out, ws_b_in, ws_t_in, r0_out, "Paint_Tsubame")
    a_pil_aft_b = (0.800, -0.690, 0.912)
    a_pil_aft_t = (r0_out[0] + 0.006, r0_out[1] + 0.060, r0_out[2] - 0.032)
    mb.add_quad(a_pil_aft_b, a_foot_out, r0_out, a_pil_aft_t, "Paint_Tsubame")

    # Black windshield cowl + twin subtle wipers (signature XP90 detail!)
    cowl_c_f = (0.000, -0.905, 0.914)
    cowl_m_f = (0.380, -0.880, 0.912)
    cowl_o_f = (0.735, -0.830, 0.904)
    mb.add_quad(cowl_m_f, cowl_c_f, a_foot_ctr, ws_b_mid, "Trim")
    mb.add_quad(cowl_o_f, cowl_m_f, ws_b_mid, ws_b_in, "Trim")
    mb.add_box((0.250, -0.785, 0.930), (0.390, 0.022, 0.016), "Trim", rot_euler=(0.45, 0.0, -0.14), mirror_x=False)
    mb.add_box((-0.210, -0.785, 0.930), (0.410, 0.022, 0.016), "Trim", rot_euler=(0.45, 0.0, -0.12), mirror_x=False)

    # Curved Rear Window (backlight) + sleek XP90 rounded C-pillars (stitched to r4_out — watertight!)
    rw_b_in = (0.640, 1.545, 1.032)
    rw_t_in = (0.495, 1.182, 1.334)
    mb.add_quad(c_foot_ctr, rw_b_in, rw_t_in, r4_ctr, "Car_Glass")
    mb.add_quad(rw_b_in, c_foot_out, r4_out, rw_t_in, "Paint_Tsubame")
    c_pil_fwd_b = (0.794, 1.245, 1.016)
    c_pil_fwd_t = (r4_out[0] + 0.008, r4_out[1] - 0.140, r4_out[2] - 0.028)
    mb.add_quad(c_foot_out, c_pil_fwd_b, c_pil_fwd_t, r4_out, "Paint_Tsubame")

    # Watertight arched upper roof side-rail stitched straight through r0_out..r4_out!
    rail_drop = 0.044
    rail_top = [r0_out, r1_out, r2_out, r3_out, r4_out]
    rail_bot = [
        a_pil_aft_t,
        (r1_out[0] + 0.008, r1_out[1], r1_out[2] - rail_drop),
        (r2_out[0] + 0.008, r2_out[1], r2_out[2] - rail_drop),
        (r3_out[0] + 0.008, r3_out[1], r3_out[2] - rail_drop),
        c_pil_fwd_t,
    ]
    for i in range(len(rail_top) - 1):
        mb.add_quad(rail_bot[i + 1], rail_bot[i], rail_top[i], rail_top[i + 1], "Paint_Tsubame")

    # Arched recessed side windows + distinct black B-pillar
    g_f_b  = (0.782, -0.665, 0.920)
    g_b1_b = (0.780,  0.140, 0.946)
    g_b2_b = (0.780,  0.235, 0.952)
    g_m_b  = (0.782,  0.650, 0.978)
    g_r_b  = (0.778,  1.225, 1.020)

    g_f_t  = (rail_bot[0][0] - 0.016, rail_bot[0][1], rail_bot[0][2] - 0.003)
    g_b1_t = (rail_bot[1][0] - 0.016, 0.175,          rail_bot[1][2] - 0.003)
    g_b2_t = (rail_bot[1][0] - 0.016, 0.270,          rail_bot[1][2] - 0.003)
    g_m_t  = (rail_bot[2][0] - 0.016, rail_bot[2][1], rail_bot[2][2] - 0.003)
    g_r_t  = (rail_bot[4][0] - 0.016, rail_bot[4][1], rail_bot[4][2] - 0.003)

    # Lower black weatherstrip window sill
    mb.add_quad(a_pil_aft_b, g_f_b, g_b1_b, (0.798, 0.140, 0.944), "Trim")
    mb.add_quad((0.798, 0.140, 0.944), g_b1_b, g_b2_b, (0.798, 0.235, 0.950), "Trim")
    mb.add_quad((0.798, 0.235, 0.950), g_b2_b, g_m_b, (0.800, 0.650, 0.976), "Trim")
    mb.add_quad((0.800, 0.650, 0.976), g_m_b, g_r_b, c_pil_fwd_b, "Trim")

    # Upper window recess lip
    mb.add_quad(rail_bot[0], g_f_t, g_b1_t, (rail_bot[1][0], 0.175, rail_bot[1][2]), "Trim")
    mb.add_quad((rail_bot[1][0], 0.270, rail_bot[1][2]), g_b2_t, g_m_t, rail_bot[2], "Trim")
    mb.add_quad(rail_bot[2], g_m_t, g_r_t, rail_bot[4], "Trim")

    # Front door glass + tilted black B-pillar + arched rear door glass
    mb.add_quad(g_b1_b, g_f_b, g_f_t, g_b1_t, "Car_Glass")
    bp_off = 0.009
    mb.add_quad(
        (g_b2_b[0] + bp_off, g_b2_b[1], g_b2_b[2]),
        (g_b1_b[0] + bp_off, g_b1_b[1], g_b1_b[2]),
        (g_b1_t[0] + bp_off, g_b1_t[1], g_b1_t[2]),
        (g_b2_t[0] + bp_off, g_b2_t[1], g_b2_t[2]),
        "Trim"
    )
    mb.add_quad(g_m_b, g_b2_b, g_b2_t, g_m_t, "Car_Glass")
    mb.add_quad(g_r_b, g_m_b, g_m_t, g_r_t, "Car_Glass")

    # Black triangular mirror sail corner (tucked flush against glass corner!)
    mb.add_tri((0.788, -0.505, 0.928), (0.788, -0.668, 0.920), (0.742, -0.560, 1.032), "Trim")

    # ------------------------------------------------------------------
    # 7. SIDE MIRRORS (rounded tapered shell!), DOOR HANDLES & SIDE TRIM
    # ------------------------------------------------------------------
    # Stalk on sail base
    mb.add_box((0.832, -0.575, 0.968), (0.095, 0.068, 0.046), "Trim")
    # Tapered aerodynamic mirror housing (rounded front, flat glass rear)
    m_back = [
        (0.840, -0.525, 0.940), (0.995, -0.500, 0.946),
        (0.985, -0.502, 1.028), (0.838, -0.525, 1.032),
    ]
    m_front = [
        (0.855, -0.608, 0.952), (0.970, -0.582, 0.958),
        (0.962, -0.584, 1.018), (0.855, -0.608, 1.022),
    ]
    mb.add_tapered_box(m_back, m_front, "Paint_Tsubame")
    # Mirror glass facing backward (+Y)
    mb.add_quad(
        (0.852, -0.496, 0.948), (0.980, -0.478, 0.954),
        (0.972, -0.480, 1.020), (0.850, -0.496, 1.024),
        "Car_Glass"
    )

    # Door handles (front & rear doors)
    mb.add_box((0.822,  0.040, 0.855), (0.032, 0.145, 0.034), "Paint_Tsubame")
    mb.add_box((0.822,  0.845, 0.896), (0.032, 0.145, 0.034), "Paint_Tsubame")

    # Side door body moulding strip (clean thin ridge matching photo!)
    mb.add_box((0.844, -0.055, 0.562), (0.016, 1.720, 0.028), "Paint_Tsubame", rot_euler=(0.032, 0.0, 0.0))

    # Continuous crisp door shut lines flush proud of outer body curve
    for sy_line, sz_bot, sz_mid, sz_top, xb, xm, xt in (
        (-0.745, 0.240, 0.548, 0.896, 0.785, 0.844, 0.806),
        ( 0.190, 0.240, 0.570, 0.942, 0.785, 0.844, 0.806),
        ( 0.930, 0.480, 0.625, 0.992, 0.805, 0.850, 0.808),
    ):
        mb.add_quad(
            (xb, sy_line - 0.005, sz_bot), (xb, sy_line + 0.005, sz_bot),
            (xm, sy_line + 0.005, sz_mid), (xm, sy_line - 0.005, sz_mid),
            "Trim"
        )
        mb.add_quad(
            (xm, sy_line - 0.005, sz_mid), (xm, sy_line + 0.005, sz_mid),
            (xt, sy_line + 0.005, sz_top), (xt, sy_line - 0.005, sz_top),
            "Trim"
        )

    # ------------------------------------------------------------------
    # 8. FRONT FASCIA: CURVED XP90 V-GRILLE, LOWER INTAKE, FOG POCKETS
    #    Built strictly proud of front_bumper_pt() so ZERO clipping occurs!
    #    ZERO logos, badges, or text anywhere!
    # ------------------------------------------------------------------
    # Smiling V-shaped upper twin-slot grille (2 X-segments following curved bumper)
    ug_f = (0.00, 0.24, 0.48)
    ug_b = (0.505, 0.518, 0.595)
    ug_t = (0.630, 0.638, 0.652)
    for k in range(2):
        u0, u1 = ug_f[k], ug_f[k + 1]
        p00 = offset_y(front_bumper_pt(u0, ug_b[k]), -0.014)
        p10 = offset_y(front_bumper_pt(u1, ug_b[k + 1]), -0.014)
        p11 = offset_y(front_bumper_pt(u1, ug_t[k + 1]), -0.014)
        p01 = offset_y(front_bumper_pt(u0, ug_t[k]), -0.014)
        mb.add_quad(p00, p10, p11, p01, "Grille_Dark")
        # Body-colour twin-slot divider bar across middle of grille (NO badge!)
        m00 = offset_y(front_bumper_pt(u0, lerp(ug_b[k], ug_t[k], 0.44)), -0.020)
        m10 = offset_y(front_bumper_pt(u1, lerp(ug_b[k + 1], ug_t[k + 1], 0.44)), -0.020)
        m11 = offset_y(front_bumper_pt(u1, lerp(ug_b[k + 1], ug_t[k + 1], 0.66)), -0.020)
        m01 = offset_y(front_bumper_pt(u0, lerp(ug_b[k], ug_t[k], 0.66)), -0.020)
        mb.add_quad(m00, m10, m11, m01, "Paint_Tsubame")

    # Wide trapezoidal lower bumper intake (2 X-segments proud of chin)
    li_f = (0.00, 0.24, 0.45)
    li_b = (0.245, 0.252, 0.268)
    li_t = (0.378, 0.382, 0.386)
    for k in range(2):
        u0, u1 = li_f[k], li_f[k + 1]
        p00 = offset_y(front_bumper_pt(u0, li_b[k]), -0.014)
        p10 = offset_y(front_bumper_pt(u1, li_b[k + 1]), -0.014)
        p11 = offset_y(front_bumper_pt(u1, li_t[k + 1]), -0.014)
        p01 = offset_y(front_bumper_pt(u0, li_t[k]), -0.014)
        mb.add_quad(p00, p10, p11, p01, "Grille_Dark")
        # Horizontal lower slat
        s00 = offset_y(front_bumper_pt(u0, lerp(li_b[k], li_t[k], 0.42)), -0.019)
        s10 = offset_y(front_bumper_pt(u1, lerp(li_b[k + 1], li_t[k + 1], 0.42)), -0.019)
        s11 = offset_y(front_bumper_pt(u1, lerp(li_b[k + 1], li_t[k + 1], 0.56)), -0.019)
        s01 = offset_y(front_bumper_pt(u0, lerp(li_b[k], li_t[k], 0.56)), -0.019)
        mb.add_quad(s00, s10, s11, s01, "Trim")

    # Teardrop/boomerang outer fog-light pockets (cleanly proud of bumper corners!)
    fp0 = offset_y(front_bumper_pt(0.57, 0.278), -0.015)
    fp1 = offset_xy(front_bumper_pt(0.84, 0.308), 0.008, -0.014)
    fp2 = offset_xy(front_bumper_pt(0.87, 0.398), 0.010, -0.014)
    fp3 = offset_y(front_bumper_pt(0.60, 0.352), -0.015)
    mb.add_quad(fp0, fp1, fp2, fp3, "Trim")

    # ------------------------------------------------------------------
    # 9. LIGHTS — THE ONLY DELIBERATE DESIGN CHANGE (CAR-04 compliant!)
    #    Keep exact XP90 corner housing positions, swap lamp layouts:
    #      Front: dark swept corner bezel + TWIN SMALL SQUARE Head_Lamp
    #      Rear:  dark rear corner bezel  + TWIN ROUND Tail_Lamp
    # ------------------------------------------------------------------
    # Front headlight bezel strictly proud of bumper/fender surface (zero diagonal sliver!)
    hb_in_b  = offset_y(front_bumper_pt(0.50, 0.562), -0.018)
    hb_mid_b = offset_xy(front_bumper_pt(0.76, 0.564), 0.014, -0.020)
    hb_ou_b  = offset_xy(front_bumper_pt(0.95, 0.608), 0.014, -0.016)
    hb_ou_t  = offset_xy(front_bumper_pt(0.94, 0.665), 0.014, -0.016)
    hb_mid_t = offset_xy(front_bumper_pt(0.76, 0.658), 0.014, -0.020)
    hb_in_t  = offset_y(front_bumper_pt(0.51, 0.646), -0.020)
    mb.add_quad(hb_in_b, hb_mid_b, hb_mid_t, hb_in_t, "Trim")
    mb.add_quad(hb_mid_b, hb_ou_b, hb_ou_t, hb_mid_t, "Trim")

    # Twin small SQUARE emissive headlamps sitting cleanly in front of dark bezel!
    c1 = offset_xy(front_bumper_pt(0.61, 0.608), 0.008, -0.036)
    mb.add_box(c1, (0.088, 0.030, 0.066), "Head_Lamp", rot_euler=(0.14, 0.0, 0.42))
    c2 = offset_xy(front_bumper_pt(0.79, 0.622), 0.020, -0.036)
    mb.add_box(c2, (0.090, 0.030, 0.066), "Head_Lamp", rot_euler=(0.12, 0.0, 0.54))

    # Rear taillight dark bezel housing (2 curved segments strictly matching rear_bumper_pt!)
    tb_b0 = offset_y(rear_bumper_pt(0.46, 0.728), 0.018)
    tb_b1 = offset_xy(rear_bumper_pt(0.68, 0.736), 0.008, 0.022)
    tb_b2 = offset_xy(rear_bumper_pt(0.92, 0.744), 0.018, 0.024)
    tb_t2 = offset_xy(rear_bumper_pt(0.92, 0.908), 0.018, 0.026)
    tb_t1 = offset_xy(rear_bumper_pt(0.68, 0.900), 0.008, 0.024)
    tb_t0 = offset_y(rear_bumper_pt(0.48, 0.892), 0.020)
    mb.add_quad(tb_b1, tb_b0, tb_t0, tb_t1, "Trim")
    mb.add_quad(tb_b2, tb_b1, tb_t1, tb_t2, "Trim")

    # Twin ROUND emissive taillamps per side (8-sided circles angled cleanly along corner!)
    tc1 = offset_xy(rear_bumper_pt(0.60, 0.814), 0.006, 0.038)
    tc2 = offset_xy(rear_bumper_pt(0.80, 0.822), 0.014, 0.040)
    mb.add_disc(tc1, 1.0, 0.058, 8, "Tail_Lamp", thickness=0.020, rot_z=-0.28)
    mb.add_disc(tc2, 1.0, 0.058, 8, "Tail_Lamp", thickness=0.020, rot_z=-0.42)

    # Lower outer rear bumper reflector strips (clean flat detail)
    rf0 = offset_y(rear_bumper_pt(0.58, 0.340), 0.010)
    rf1 = offset_y(rear_bumper_pt(0.84, 0.346), 0.012)
    rf2 = offset_y(rear_bumper_pt(0.84, 0.376), 0.012)
    rf3 = offset_y(rear_bumper_pt(0.58, 0.370), 0.010)
    mb.add_quad(rf1, rf0, rf3, rf2, "Tail_Lamp")

    # Blank rear licence-plate recess (zero text/emblems!)
    rp0 = offset_y(rear_bumper_pt(0.0, 0.692), 0.012)
    rp1 = offset_y(rear_bumper_pt(0.32, 0.696), 0.012)
    rp2 = offset_y(rear_bumper_pt(0.32, 0.810), 0.012)
    rp3 = offset_y(rear_bumper_pt(0.0, 0.806), 0.012)
    mb.add_quad(rp1, rp0, rp3, rp2, "Trim")

    return mb.to_object("Body", mats)


def build_wheel(name, location, is_left, mats):
    """
    15-sided low-poly tire + outer silver alloy rim flange + 5-spoke silver alloy rim.
    Origin strictly at wheel hub center. Triangle count <= 150!
    """
    mat_order = ["Tire", "Rim", "Grille_Dark"]
    bm = bmesh.new()
    sides = 15  # 15 sides is divisible by 5 spokes -> crisp 5-spoke symmetry!
    half_w = TIRE_W * 0.5
    x_sgn = 1.0 if is_left else -1.0
    x_out = x_sgn * half_w
    x_in = -x_sgn * half_w
    x_rim_face = x_sgn * (half_w - 0.008)
    x_rim_back = x_sgn * (half_w - 0.044)
    r_flange_in = R_RIM - 0.024

    def add_f(verts, mat_i):
        f = bm.faces.new(verts)
        f.material_index = mat_i
        f.smooth = False
        return f

    tread_out, tread_in, rim_out, rim_lip_in = [], [], [], []
    # Rotate ring by half-segment + pi/2 so a flat chord sits dead level on ground z=0.000
    ang_off = math.pi * 0.5 + math.pi / sides
    for i in range(sides):
        ang = 2.0 * math.pi * i / sides + ang_off
        cy, cz = math.cos(ang), math.sin(ang)
        tread_out.append(bm.verts.new((x_out * 0.96, cy * R_TIRE, cz * R_TIRE)))
        tread_in.append(bm.verts.new((x_in * 0.96, cy * R_TIRE, cz * R_TIRE)))
        rim_out.append(bm.verts.new((x_out, cy * R_RIM, cz * R_RIM)))
        rim_lip_in.append(bm.verts.new((x_rim_face, cy * r_flange_in, cz * r_flange_in)))

    for i in range(sides):
        j = (i + 1) % sides
        if is_left:
            add_f([tread_out[i], tread_out[j], tread_in[j], tread_in[i]], 0)    # tire tread
            add_f([rim_out[i], rim_out[j], tread_out[j], tread_out[i]], 0)      # tire sidewall
            add_f([rim_lip_in[i], rim_lip_in[j], rim_out[j], rim_out[i]], 1)    # silver rim lip flange!
        else:
            add_f([tread_in[i], tread_in[j], tread_out[j], tread_out[i]], 0)
            add_f([tread_out[i], tread_out[j], rim_out[j], rim_out[i]], 0)
            add_f([rim_out[i], rim_out[j], rim_lip_in[j], rim_lip_in[i]], 1)

    # Inner tire back cap (15-gon = 13 tris)
    add_f(list(reversed(tread_in)) if is_left else tread_in, 0)

    # Dark brake backing plate inside rim (15-gon = 13 tris)
    back_ring = [
        bm.verts.new((x_rim_back, math.cos(2.0 * math.pi * i / sides) * (r_flange_in + 0.002),
                      math.sin(2.0 * math.pi * i / sides) * (r_flange_in + 0.002)))
        for i in range(sides)
    ]
    add_f(back_ring if is_left else list(reversed(back_ring)), 2)

    # 5 chunky tapered silver alloy spokes (matching photo!)
    r_hub = 0.056
    r_tip = r_flange_in + 0.012
    for s in range(5):
        ang = 2.0 * math.pi * s / 5 + 0.18
        ca, sa = math.cos(ang), math.sin(ang)
        py, pz = -sa, ca
        w_in, w_out = 0.025, 0.036
        xf = x_rim_face + x_sgn * 0.004
        pts = [
            (xf, ca * r_hub - py * w_in,  sa * r_hub - pz * w_in),
            (xf, ca * r_hub + py * w_in,  sa * r_hub + pz * w_in),
            (xf, ca * r_tip + py * w_out, sa * r_tip + pz * w_out),
            (xf, ca * r_tip - py * w_out, sa * r_tip - pz * w_out),
        ]
        vf = [bm.verts.new(p) for p in pts]
        add_f(vf if is_left else list(reversed(vf)), 1)

    # Central silver hub cap (5-sided = 3 tris, zero logo!)
    hub_ring = [
        bm.verts.new((x_rim_face + x_sgn * 0.006,
                      math.cos(2.0 * math.pi * s / 5 + 0.18) * r_hub,
                      math.sin(2.0 * math.pi * s / 5 + 0.18) * r_hub))
        for s in range(5)
    ]
    add_f(hub_ring if is_left else list(reversed(hub_ring)), 1)

    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    _v2_smooth_and_ao(bm, mesh, mat_order, 38.0)

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    bpy.context.collection.objects.link(obj)
    for mn in mat_order:
        obj.data.materials.append(mats[mn])
    return obj


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def tri_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def setup_render_scene():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1219
    scene.render.resolution_y = 732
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
    bsdf.inputs["Base Color"].default_value = (0.72, 0.72, 0.70, 1.0)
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
    fill_data.energy = 0.95
    fill_data.color = (0.86, 0.91, 1.0)
    fill = bpy.data.objects.new("_Fill", fill_data)
    fill.rotation_euler = (math.radians(68.0), 0.0, math.radians(-38.0))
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


def parse_args():
    if "--" in sys.argv:
        return sys.argv[sys.argv.index("--") + 1:]
    return []


def main():
    args = parse_args()
    def get_opt(flag):
        if flag in args:
            i = args.index(flag)
            if i + 1 < len(args):
                return args[i + 1]
        return None

    render_path = get_opt("--render")
    rear_path = get_opt("--rear")
    side_path = get_opt("--side")

    script_dir = os.path.dirname(os.path.abspath(__file__))
    repo_root = os.path.abspath(os.path.join(script_dir, "..", "..", ".."))
    blend_path = os.path.join(repo_root, "model-sources", "01_Tsubame.blend")
    glb_path = os.path.join(repo_root, "assets", "cars", "Tier_F", "01_Tsubame.glb")
    os.makedirs(os.path.dirname(blend_path), exist_ok=True)
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)

    clear_scene()
    mats = make_materials()

    body = build_body(mats)
    wheels = [
        build_wheel("Wheel_FL", ( WHEEL_X_FRONT, Y_FRONT_AXLE, WHEEL_Z), True,  mats),
        build_wheel("Wheel_FR", (-WHEEL_X_FRONT, Y_FRONT_AXLE, WHEEL_Z), False, mats),
        build_wheel("Wheel_RL", ( WHEEL_X_REAR,  Y_REAR_AXLE,  WHEEL_Z), True,  mats),
        build_wheel("Wheel_RR", (-WHEEL_X_REAR,  Y_REAR_AXLE,  WHEEL_Z), False, mats),
    ]
    bpy.context.view_layer.update()

    print("=== TSUBAME (01) BUILD STATS ===")
    body_tris = tri_count(body)
    print(f"Body       : {body_tris:4d} tris  (target 800-1500)")
    for w in wheels:
        print(f"{w.name:10s} : {tri_count(w):4d} tris  (target <=150)")

    all_objs = [body] + wheels
    xs, ys, zs = [], [], []
    for o in all_objs:
        for corner in o.bound_box:
            wc = o.matrix_world @ Vector(corner)
            xs.append(wc.x); ys.append(wc.y); zs.append(wc.z)
    print(f"Dimensions : W={max(xs)-min(xs):.3f}m (body excl mirrors={WIDTH:.3f}), "
          f"L={max(ys)-min(ys):.3f}m, H={max(zs)-min(zs):.3f}m, minZ={min(zs):.4f}m")

    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Saved blend: {blend_path}")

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
    print(f"Exported glb: {glb_path}")

    if render_path or rear_path or side_path:
        helpers, gmat = setup_render_scene()
        if render_path:
            # Angle matched closely to Toyota_Vios_XP90_01_China_2012-04-28.jpg
            render_from((-3.42, -3.56, 1.38), (0.0, -0.10, 0.68), 44.0, os.path.abspath(render_path))
            print(f"Rendered   : {os.path.abspath(render_path)}")
        if rear_path:
            render_from((-3.15, 3.65, 1.32), (0.0, 0.30, 0.72), 46.0, os.path.abspath(rear_path))
            print(f"Rendered   : {os.path.abspath(rear_path)}")
        if side_path:
            render_from((-6.40, 0.00, 0.90), (0.0, 0.00, 0.72), 50.0, os.path.abspath(side_path))
            print(f"Rendered   : {os.path.abspath(side_path)}")
        for tmp in helpers:
            bpy.data.objects.remove(tmp, do_unlink=True)
        bpy.data.materials.remove(gmat)


if __name__ == "__main__":
    main()
