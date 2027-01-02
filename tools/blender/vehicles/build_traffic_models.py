"""Build all 16 final traf_*.glb traffic models for DriftLine (Blender 5.2 bpy).

Coordinate convention:
  Blender:  +Y forward, +Z up, -X left, +X right, origin on ground at wheelbase centre.
  glTF/Godot (export_yup=True): -Z forward, +Y up, -X left, +X right, origin on ground at wheelbase centre.

Materials (max 4): Traf_Paint, Traf_Glass, Traf_Trim, Traf_Lamp.
Required nodes: Body (with 7 blend shapes), Glass (where applicable), WheelFL, WheelFR, WheelRL, WheelRR,
HeadLamp_L, HeadLamp_R, TailLamp_L, TailLamp_R, plus MountedSedan (traf_truckB), Load (traf_container_truck),
MastForks (traf_forklift).

Usage:
  blender --background --python tools/blender/vehicles/build_traffic_models.py
"""

import json
import math
import os
import bpy
import bmesh
from mathutils import Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "traffic")
META_OUT = os.path.join(REPO_ROOT, "tools", "blender", "vehicles", "_traffic_build_meta.json")


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(h):
    h = h.lstrip("#")
    return (
        srgb_to_linear(int(h[0:2], 16) / 255.0),
        srgb_to_linear(int(h[2:4], 16) / 255.0),
        srgb_to_linear(int(h[4:6], 16) / 255.0),
        1.0,
    )


def make_materials(paint_hex="DCE0E6"):
    """Exactly 4 clean generic materials."""
    specs = {
        "Traf_Paint": (paint_hex, 0.28, 0.34, 0.0, 0.75),
        "Traf_Glass": ("1B2A38", 0.10, 0.12, 0.0, 0.90),
        "Traf_Trim":  ("22262C", 0.08, 0.72, 0.0, 0.00),
        "Traf_Lamp":  ("FFF6DC", 0.00, 0.15, 1.8, 0.00),
    }
    mats = {}
    for name, (hx, met, rough, emit, coat) in specs.items():
        m = bpy.data.materials.new(name=name)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
        col = hex_rgba(hx)
        bsdf.inputs["Base Color"].default_value = col
        bsdf.inputs["Metallic"].default_value = met
        bsdf.inputs["Roughness"].default_value = rough
        if emit > 0.0:
            bsdf.inputs["Emission Color"].default_value = col
            bsdf.inputs["Emission Strength"].default_value = emit
        if coat > 0.0 and "Coat Weight" in bsdf.inputs:
            bsdf.inputs["Coat Weight"].default_value = coat
            bsdf.inputs["Coat Roughness"].default_value = 0.08
        nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
        mats[name] = m
    return mats


class PartBuilder:
    """Lightweight bmesh builder with material index tracking and box/loft/cylinder helpers."""

    def __init__(self, mat_order):
        self.mat_order = list(mat_order)
        self.mat_idx = {m: i for i, m in enumerate(mat_order)}
        self.bm = bmesh.new()

    def _v(self, p):
        return self.bm.verts.new(Vector(p))

    def quad(self, a, b, c, d, mat, mirror_x=False):
        mi = self.mat_idx[mat]
        try:
            f = self.bm.faces.new((self._v(a), self._v(b), self._v(c), self._v(d)))
            f.material_index = mi
        except ValueError:
            pass
        if mirror_x:
            ma = (-a[0], a[1], a[2])
            mb = (-b[0], b[1], b[2])
            mc = (-c[0], c[1], c[2])
            md = (-d[0], d[1], d[2])
            try:
                f2 = self.bm.faces.new((self._v(md), self._v(mc), self._v(mb), self._v(ma)))
                f2.material_index = mi
            except ValueError:
                pass

    def tri(self, a, b, c, mat, mirror_x=False):
        mi = self.mat_idx[mat]
        try:
            f = self.bm.faces.new((self._v(a), self._v(b), self._v(c)))
            f.material_index = mi
        except ValueError:
            pass
        if mirror_x:
            ma = (-a[0], a[1], a[2])
            mb = (-b[0], b[1], b[2])
            mc = (-c[0], c[1], c[2])
            try:
                f2 = self.bm.faces.new((self._v(mc), self._v(mb), self._v(ma)))
                f2.material_index = mi
            except ValueError:
                pass

    def box(self, center, size, mat, segs=(1, 1, 1), mirror_x=False):
        cx, cy, cz = center
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        sx, sy, sz = segs

        def add_one(ox):
            # Build subdivided box faces
            xs = [ox - hx + (2 * hx) * i / sx for i in range(sx + 1)]
            ys = [cy - hy + (2 * hy) * i / sy for i in range(sy + 1)]
            zs = [cz - hz + (2 * hz) * i / sz for i in range(sz + 1)]
            # +Z top, -Z bottom
            for i in range(sx):
                for j in range(sy):
                    self.quad((xs[i], ys[j], zs[-1]), (xs[i + 1], ys[j], zs[-1]),
                              (xs[i + 1], ys[j + 1], zs[-1]), (xs[i], ys[j + 1], zs[-1]), mat)
                    self.quad((xs[i], ys[j + 1], zs[0]), (xs[i + 1], ys[j + 1], zs[0]),
                              (xs[i + 1], ys[j], zs[0]), (xs[i], ys[j], zs[0]), mat)
            # +Y front, -Y rear
            for i in range(sx):
                for k in range(sz):
                    self.quad((xs[i], ys[-1], zs[k + 1]), (xs[i + 1], ys[-1], zs[k + 1]),
                              (xs[i + 1], ys[-1], zs[k]), (xs[i], ys[-1], zs[k]), mat)
                    self.quad((xs[i + 1], ys[0], zs[k + 1]), (xs[i], ys[0], zs[k + 1]),
                              (xs[i], ys[0], zs[k]), (xs[i + 1], ys[0], zs[k]), mat)
            # +X right, -X left
            for j in range(sy):
                for k in range(sz):
                    self.quad((xs[-1], ys[j], zs[k]), (xs[-1], ys[j + 1], zs[k]),
                              (xs[-1], ys[j + 1], zs[k + 1]), (xs[-1], ys[j], zs[k + 1]), mat)
                    self.quad((xs[0], ys[j + 1], zs[k]), (xs[0], ys[j], zs[k]),
                              (xs[0], ys[j], zs[k + 1]), (xs[0], ys[j + 1], zs[k + 1]), mat)

        add_one(cx)
        if mirror_x and abs(cx) > 1e-4:
            add_one(-cx)

    def loft(self, stations, mat_side="Traf_Paint", mat_top="Traf_Paint", mat_end="Traf_Paint"):
        """Loft a symmetric hull from stations along Y (rear to front or front to rear).
        Each station: (y, [(x, z), ...]) from bottom-center (x=0) up right side to top-center (x=0).
        """
        # Build full closed rings around X=0
        rings = []
        for y, half_pts in stations:
            # Right side: bottom-center -> outer -> top-center
            # Left side: top-center -> outer(-x) -> bottom-center
            right = [(x, y, z) for (x, z) in half_pts]
            left = [(-x, y, z) for (x, z) in reversed(half_pts[1:-1])]
            rings.append(right + left)

        n = len(rings[0])
        for i in range(len(rings) - 1):
            r0, r1 = rings[i], rings[i + 1]
            for k in range(n):
                kn = (k + 1) % n
                # Determine if top or side
                z_avg = 0.25 * (r0[k][2] + r0[kn][2] + r1[k][2] + r1[kn][2])
                x_avg = 0.25 * (abs(r0[k][0]) + abs(r0[kn][0]) + abs(r1[k][0]) + abs(r1[kn][0]))
                m = mat_top if x_avg < 0.35 and z_avg > 0.6 else mat_side
                self.quad(r0[k], r0[kn], r1[kn], r1[k], m)

        # Cap both ends with fan from center
        for end_idx, flip in ((0, True), (-1, False)):
            r = rings[end_idx]
            cx = 0.0
            cy = r[0][1]
            cz = sum(p[2] for p in r) / len(r)
            c_pt = (cx, cy, cz)
            for k in range(n):
                kn = (k + 1) % n
                if flip:
                    self.tri(c_pt, r[kn], r[k], mat_end)
                else:
                    self.tri(c_pt, r[k], r[kn], mat_end)

    def wheel_mesh(self, radius, width, sides=16, side_sign=1.0):
        """Build a wheel centered at (0, 0, 0) with axle along X."""
        hw = width * 0.5
        rim_r = radius * 0.62
        hub_r = radius * 0.22
        outer_x = hw * side_sign
        inner_x = -hw * side_sign
        recess_x = (hw - 0.03) * side_sign

        def ring(x, r):
            return [(x, math.cos(math.tau * i / sides) * r, math.sin(math.tau * i / sides) * r) for i in range(sides)]

        r_in = ring(inner_x, radius)
        r_out = ring(outer_x, radius)
        r_rim = ring(outer_x, rim_r)
        r_rec = ring(recess_x, rim_r * 0.85)
        r_hub = ring(outer_x, hub_r)
        r_in_rim = ring(inner_x, rim_r)

        for i in range(sides):
            j = (i + 1) % sides
            if side_sign > 0:
                self.quad(r_in[i], r_out[i], r_out[j], r_in[j], "Traf_Trim")
                self.quad(r_out[i], r_rim[i], r_rim[j], r_out[j], "Traf_Trim")
                self.quad(r_rim[i], r_rec[i], r_rec[j], r_rim[j], "Traf_Paint")
                self.quad(r_rec[i], r_hub[i], r_hub[j], r_rec[j], "Traf_Paint")
                self.tri((outer_x, 0.0, 0.0), r_hub[j], r_hub[i], "Traf_Trim")
                self.quad(r_in_rim[i], r_in[i], r_in[j], r_in_rim[j], "Traf_Trim")
                self.tri((inner_x, 0.0, 0.0), r_in_rim[i], r_in_rim[j], "Traf_Trim")
            else:
                self.quad(r_in[j], r_out[j], r_out[i], r_in[i], "Traf_Trim")
                self.quad(r_out[j], r_rim[j], r_rim[i], r_out[i], "Traf_Trim")
                self.quad(r_rim[j], r_rec[j], r_rec[i], r_rim[i], "Traf_Paint")
                self.quad(r_rec[j], r_hub[j], r_hub[i], r_rec[i], "Traf_Paint")
                self.tri((outer_x, 0.0, 0.0), r_hub[i], r_hub[j], "Traf_Trim")
                self.quad(r_in_rim[j], r_in[j], r_in[i], r_in_rim[i], "Traf_Trim")
                self.tri((inner_x, 0.0, 0.0), r_in_rim[j], r_in_rim[i], "Traf_Trim")

    def to_object(self, name, mats, location=(0.0, 0.0, 0.0)):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0015)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for mname in self.mat_order:
            mesh.materials.append(mats[mname])
        # Drop unused material slots
        used = {p.material_index for p in mesh.polygons}
        for i in reversed(range(len(mesh.materials))):
            if i not in used:
                mesh.materials.pop(index=i)
        obj = bpy.data.objects.new(name, mesh)
        obj.location = Vector(location)
        bpy.context.collection.objects.link(obj)
        return obj


def add_damage_shape_keys(obj, half_w, y_min, y_max, z_max, exclude_fn=None):
    """Add the 7 required blend shapes to Body:
    dent_front, dent_rear, dent_left, dent_right, dent_roof, crumple_front, crumple_rear.
    Deformation depth is 8-12% of half_w inward, keeping silhouettes readable.
    """
    mesh = obj.data
    obj.shape_key_add(name="Basis", from_mix=False)
    length = max(y_max - y_min, 0.1)
    y_mid = 0.5 * (y_min + y_max)
    dent_d = half_w * 0.095
    crumple_d = half_w * 0.118

    def ripple(co, freq=14.0):
        return 0.85 + 0.15 * math.sin(co.x * freq + co.y * (freq * 0.7) + co.z * (freq * 1.1))

    specs = [
        "dent_front",
        "dent_rear",
        "dent_left",
        "dent_right",
        "dent_roof",
        "crumple_front",
        "crumple_rear",
    ]
    for sk_name in specs:
        sk = obj.shape_key_add(name=sk_name, from_mix=False)
        for idx, v in enumerate(mesh.vertices):
            co = v.co.copy()
            if exclude_fn is not None and exclude_fn(co):
                sk.data[idx].co = co
                continue
            dx = dy = dz = 0.0
            r = ripple(co)
            if sk_name == "dent_front":
                # Front bumper/hood zone (y near y_max)
                t = max(0.0, (co.y - (y_max - length * 0.22)) / (length * 0.22))
                z_w = max(0.0, 1.0 - abs(co.z - z_max * 0.42) / max(z_max * 0.45, 0.2))
                w = (t * t) * z_w * r
                dy = -dent_d * w
                dz = -dent_d * 0.18 * w
            elif sk_name == "dent_rear":
                t = max(0.0, ((y_min + length * 0.22) - co.y) / (length * 0.22))
                z_w = max(0.0, 1.0 - abs(co.z - z_max * 0.45) / max(z_max * 0.45, 0.2))
                w = (t * t) * z_w * r
                dy = dent_d * w
                dz = -dent_d * 0.15 * w
            elif sk_name == "dent_left":
                # Left side is -X
                if co.x < -half_w * 0.35:
                    tx = max(0.0, (-co.x - half_w * 0.35) / (half_w * 0.65))
                    ty = max(0.0, 1.0 - abs(co.y - y_mid) / (length * 0.42))
                    tz = max(0.0, 1.0 - abs(co.z - z_max * 0.45) / max(z_max * 0.48, 0.2))
                    w = (tx * tx) * ty * tz * r
                    dx = dent_d * w
            elif sk_name == "dent_right":
                # Right side is +X
                if co.x > half_w * 0.35:
                    tx = max(0.0, (co.x - half_w * 0.35) / (half_w * 0.65))
                    ty = max(0.0, 1.0 - abs(co.y - y_mid) / (length * 0.42))
                    tz = max(0.0, 1.0 - abs(co.z - z_max * 0.45) / max(z_max * 0.48, 0.2))
                    w = (tx * tx) * ty * tz * r
                    dx = -dent_d * w
            elif sk_name == "dent_roof":
                if co.z > z_max * 0.72:
                    tz = max(0.0, (co.z - z_max * 0.72) / max(z_max * 0.28, 0.1))
                    ty = max(0.0, 1.0 - abs(co.y - y_mid) / (length * 0.40))
                    tx = max(0.0, 1.0 - abs(co.x) / max(half_w * 0.95, 0.1))
                    w = tz * ty * (0.4 + 0.6 * tx) * r
                    dz = -dent_d * 0.95 * w
            elif sk_name == "crumple_front":
                t = max(0.0, (co.y - (y_max - length * 0.30)) / (length * 0.30))
                w = (t ** 1.5) * r
                dy = -crumple_d * 1.05 * w
                # Slight hood buckle upward in middle, fenders pinch inward
                if co.z > z_max * 0.35 and co.z < z_max * 0.75:
                    dz = crumple_d * 0.28 * w * max(0.0, 1.0 - abs(co.x) / max(half_w, 0.1))
                dx = -math.copysign(crumple_d * 0.22 * w * (abs(co.x) / max(half_w, 0.1)), co.x) if abs(co.x) > 0.05 else 0.0
            elif sk_name == "crumple_rear":
                t = max(0.0, ((y_min + length * 0.30) - co.y) / (length * 0.30))
                w = (t ** 1.5) * r
                dy = crumple_d * 1.05 * w
                if co.z > z_max * 0.35 and co.z < z_max * 0.78:
                    dz = crumple_d * 0.22 * w * max(0.0, 1.0 - abs(co.x) / max(half_w, 0.1))
                dx = -math.copysign(crumple_d * 0.22 * w * (abs(co.x) / max(half_w, 0.1)), co.x) if abs(co.x) > 0.05 else 0.0

            new_co = Vector((co.x + dx, co.y + dy, max(co.z + dz, 0.06)))
            sk.data[idx].co = new_co


def make_profile_ring(hw_bot, hw_mid, hw_belt, hw_roof, z_bot, z_mid, z_belt, z_roof):
    """8-point half cross-section from bottom-center (0, z_bot) up right side to top-center (0, z_roof)."""
    return [
        (0.0, z_bot),
        (hw_bot * 0.72, z_bot),
        (hw_bot, z_bot + 0.06),
        (hw_mid, z_mid),
        (hw_belt, z_belt),
        (hw_belt * 0.94, z_belt + (z_roof - z_belt) * 0.22),
        (hw_roof, z_roof - 0.04),
        (hw_roof * 0.55, z_roof),
        (0.0, z_roof + 0.015),
    ]


def add_wheels(mats, mat_order, track, y_front, y_rear, r_front, r_rear, w_front, w_rear, sides=16):
    objs = []
    specs = [
        ("WheelFL", -track, y_front, r_front, w_front, -1.0),
        ("WheelFR",  track, y_front, r_front, w_front,  1.0),
        ("WheelRL", -track, y_rear,  r_rear,  w_rear,  -1.0),
        ("WheelRR",  track, y_rear,  r_rear,  w_rear,   1.0),
    ]
    for name, wx, wy, wr, ww, sgn in specs:
        pb = PartBuilder(mat_order)
        pb.wheel_mesh(wr, ww, sides=sides, side_sign=sgn)
        objs.append(pb.to_object(name, mats, location=(wx, wy, wr)))
    return objs


def add_lamps(mats, mat_order, lx, ly_f, lz_f, lsize_f, rx, ly_r, lz_r, lsize_r):
    objs = []
    for name, pos, sz in (
        ("HeadLamp_L", (-lx, ly_f, lz_f), lsize_f),
        ("HeadLamp_R", ( lx, ly_f, lz_f), lsize_f),
        ("TailLamp_L", (-rx, ly_r, lz_r), lsize_r),
        ("TailLamp_R", ( rx, ly_r, lz_r), lsize_r),
    ):
        pb = PartBuilder(mat_order)
        pb.box((0.0, 0.0, 0.0), sz, "Traf_Lamp", segs=(1, 1, 1))
        objs.append(pb.to_object(name, mats, location=pos))
    return objs


def add_passenger_glass(pb_g, y_cowl, y_wtop, y_rtop, y_rbot, z_belt, z_roof, hw_belt, hw_roof):
    """Add windshield, rear window, and side window strips onto Glass mesh."""
    eps = 0.014
    # Windshield
    pb_g.quad((-hw_belt * 0.88, y_cowl + eps, z_belt + 0.02),
              ( hw_belt * 0.88, y_cowl + eps, z_belt + 0.02),
              ( hw_roof * 0.86, y_wtop + eps, z_roof - 0.03),
              (-hw_roof * 0.86, y_wtop + eps, z_roof - 0.03), "Traf_Glass")
    # Rear glass
    pb_g.quad(( hw_belt * 0.86, y_rbot - eps, z_belt + 0.03),
              (-hw_belt * 0.86, y_rbot - eps, z_belt + 0.03),
              (-hw_roof * 0.84, y_rtop - eps, z_roof - 0.03),
              ( hw_roof * 0.84, y_rtop - eps, z_roof - 0.03), "Traf_Glass")
    # Side windows (split into 2 panes per side for clean pillars)
    y_b0 = 0.5 * (y_cowl + y_rbot)
    y_b1 = 0.5 * (y_wtop + y_rtop)
    for y0b, y1b, y0t, y1t in (
        (y_cowl - 0.04, y_b0 + 0.04, y_wtop - 0.04, y_b1 + 0.04),
        (y_b0 - 0.04, y_rbot + 0.04, y_b1 - 0.04, y_rtop + 0.04),
    ):
        pb_g.quad((hw_belt + eps, y0b, z_belt + 0.03),
                  (hw_belt + eps, y1b, z_belt + 0.03),
                  (hw_roof + eps, y1t, z_roof - 0.05),
                  (hw_roof + eps, y0t, z_roof - 0.05), "Traf_Glass", mirror_x=True)


def build_passenger_car(kind, cfg, mats, mat_order):
    """Build hatchback, sedan, or SUV from silhouette parameters matching reference sheets."""
    L = cfg["L"]
    W = cfg["W"]
    H = cfg["H"]
    hw = W * 0.5
    wb = cfg["wb"]
    y_front_axle = wb * 0.5
    y_rear_axle = -wb * 0.5
    y_front = cfg["y_front"]
    y_rear = y_front - L
    r = cfg["wheel_r"]
    ww = cfg["wheel_w"]
    z_bot = cfg["z_bot"]
    z_belt = cfg["z_belt"]
    z_hood = cfg["z_hood"]
    z_trunk = cfg["z_trunk"]
    y_cowl = cfg["y_cowl"]
    y_wtop = cfg["y_wtop"]
    y_rtop = cfg["y_rtop"]
    y_rbot = cfg["y_rbot"]
    roof_w = hw * cfg["roof_w_ratio"]

    pb = PartBuilder(mat_order)
    # 12 longitudinal stations from rear to front for smooth silhouette & clean dent deformation
    stations = [
        (y_rear,                     make_profile_ring(hw * 0.78, hw * 0.86, hw * 0.82, hw * 0.72, z_bot + 0.12, z_bot + 0.34, z_trunk * 0.90, z_trunk)),
        (y_rear + 0.14,              make_profile_ring(hw * 0.90, hw * 0.97, hw * 0.94, hw * 0.86, z_bot + 0.04, z_bot + 0.34, z_trunk * 0.96, z_trunk + 0.03)),
        (y_rbot,                     make_profile_ring(hw * 0.95, hw * 1.00, hw * 0.98, hw * 0.92, z_bot,        z_bot + 0.36, z_belt,         z_trunk + 0.05)),
        (y_rear_axle,                make_profile_ring(hw * 0.96, hw * 1.01, hw * 0.99, roof_w * 1.06, z_bot,    z_bot + 0.38, z_belt,         min(H - 0.04, z_belt + (H - z_belt) * cfg["rear_axle_roof_t"]))),
        (y_rtop,                     make_profile_ring(hw * 0.96, hw * 1.00, hw * 0.98, roof_w,    z_bot,        z_bot + 0.38, z_belt,         H - 0.02)),
        (0.5 * (y_rtop + y_wtop),    make_profile_ring(hw * 0.96, hw * 1.00, hw * 0.98, roof_w,    z_bot,        z_bot + 0.38, z_belt,         H)),
        (y_wtop,                     make_profile_ring(hw * 0.96, hw * 1.00, hw * 0.98, roof_w * 0.98, z_bot,    z_bot + 0.38, z_belt - 0.02,  H - 0.03)),
        (y_cowl,                     make_profile_ring(hw * 0.96, hw * 1.00, hw * 0.97, hw * 0.90, z_bot,        z_bot + 0.36, z_belt - 0.04,  z_hood + 0.05)),
        (y_front_axle,               make_profile_ring(hw * 0.95, hw * 1.00, hw * 0.96, hw * 0.88, z_bot,        z_bot + 0.34, z_hood - 0.03,  z_hood + 0.02)),
        (y_front - 0.36,             make_profile_ring(hw * 0.92, hw * 0.96, hw * 0.92, hw * 0.82, z_bot + 0.02, z_bot + 0.30, z_hood - 0.08,  z_hood - 0.04)),
        (y_front - 0.12,             make_profile_ring(hw * 0.84, hw * 0.90, hw * 0.86, hw * 0.74, z_bot + 0.06, z_bot + 0.28, z_hood - 0.14,  z_hood - 0.11)),
        (y_front,                    make_profile_ring(hw * 0.72, hw * 0.80, hw * 0.74, hw * 0.62, z_bot + 0.10, z_bot + 0.26, z_hood - 0.20,  z_hood - 0.18)),
    ]
    pb.loft(stations, "Traf_Paint", "Traf_Paint", "Traf_Paint")

    # Front grille, lower intake, bumpers, side mirrors, optional roof rails
    pb.box((0.0, y_front + 0.01, z_hood - 0.28), (W * 0.56, 0.05, cfg["grille_h"]), "Traf_Trim", segs=(2, 1, 1))
    pb.box((0.0, y_front + 0.02, z_bot + 0.12), (W * 0.66, 0.06, 0.12), "Traf_Trim", segs=(2, 1, 1))
    pb.box((0.0, y_rear - 0.01, z_bot + 0.15), (W * 0.82, 0.06, 0.16), "Traf_Trim", segs=(2, 1, 1))
    # Side mirrors
    pb.box((hw + 0.07, y_cowl - 0.12, z_belt + 0.06), (0.14, 0.10, 0.08), "Traf_Trim", mirror_x=True)
    # Wheel arch trim flares (for SUVs or extra detail)
    if cfg.get("fender_trim"):
        for ay in (y_front_axle, y_rear_axle):
            pb.box((hw + 0.01, ay, r + 0.22), (0.04, r * 1.9, 0.08), "Traf_Trim", segs=(2, 4, 2), mirror_x=True)
        # Side door molding, running boards, and skid plates for SUVs
        pb.box((hw + 0.01, 0.0, z_bot + 0.06), (0.08, wb * 0.72, 0.06), "Traf_Trim", segs=(2, 4, 1), mirror_x=True)
        pb.box((0.0, y_front - 0.02, z_bot + 0.05), (W * 0.54, 0.14, 0.08), "Traf_Trim", segs=(3, 2, 1))
        pb.box((0.0, y_rear + 0.02, z_bot + 0.06), (W * 0.54, 0.14, 0.08), "Traf_Trim", segs=(3, 2, 1))
        # Door handles
        for hy in (0.15, -0.75):
            pb.box((hw + 0.015, hy, z_belt - 0.10), (0.03, 0.16, 0.04), "Traf_Trim", mirror_x=True)
    if cfg.get("roof_rails"):
        rail_l = y_wtop - y_rtop - 0.12
        pb.box((roof_w * 0.88, 0.5 * (y_wtop + y_rtop), H + 0.03), (0.05, max(rail_l, 0.8), 0.05), "Traf_Trim", segs=(2, 4, 1), mirror_x=True)
    # Rear spoiler lip on hatchbacks / SUVs
    if cfg.get("spoiler"):
        pb.box((0.0, y_rtop - 0.04, H - 0.02), (roof_w * 1.75, 0.14, 0.05), "Traf_Paint", segs=(2, 1, 1))

    body_obj = pb.to_object("Body", mats)
    add_damage_shape_keys(body_obj, hw, y_rear, y_front, H)

    # Separate non-deforming Glass
    pb_g = PartBuilder(mat_order)
    add_passenger_glass(pb_g, y_cowl, y_wtop, y_rtop, y_rbot, z_belt, H, hw * 0.96, roof_w)
    glass_obj = pb_g.to_object("Glass", mats)

    wheel_sides = cfg.get("wheel_sides", 16)
    track = hw - ww * 0.44
    wheels = add_wheels(mats, mat_order, track, y_front_axle, y_rear_axle, r, r, ww, ww, sides=wheel_sides)
    lamps = add_lamps(
        mats, mat_order,
        hw * 0.68, y_front - 0.05, z_hood - 0.18, (0.32, 0.12, 0.13),
        hw * 0.68, y_rear + 0.03, z_trunk - 0.08, (0.34, 0.08, 0.14),
    )
    return [body_obj, glass_obj] + wheels + lamps, {
        "length": L, "width": W, "height": H, "wheel_r": r,
        "y_min": y_rear, "y_max": y_front, "z_max": H, "kind_group": cfg["group"],
    }


def build_van(kind, cfg, mats, mat_order):
    """Build vanA (American panel van) or vanB (cab-over high-roof minibus)."""
    L, W, H = cfg["L"], cfg["W"], cfg["H"]
    hw = W * 0.5
    wb = cfg["wb"]
    y_fa, y_ra = wb * 0.5, -wb * 0.5
    y_f = cfg["y_front"]
    y_r = y_f - L
    r, ww = cfg["wheel_r"], cfg["wheel_w"]
    z_bot, z_belt = cfg["z_bot"], cfg["z_belt"]
    y_cowl, y_wtop = cfg["y_cowl"], cfg["y_wtop"]
    roof_w = hw * 0.90

    pb = PartBuilder(mat_order)
    stations = [
        (y_r,            make_profile_ring(hw * 0.90, hw * 0.96, hw * 0.95, roof_w * 0.92, z_bot + 0.06, z_bot + 0.45, z_belt, H - 0.06)),
        (y_r + 0.18,     make_profile_ring(hw * 0.96, hw * 1.00, hw * 0.99, roof_w,        z_bot,        z_bot + 0.48, z_belt, H)),
        (y_ra,           make_profile_ring(hw * 0.96, hw * 1.00, hw * 0.99, roof_w,        z_bot,        z_bot + 0.48, z_belt, H)),
        (0.0,            make_profile_ring(hw * 0.96, hw * 1.00, hw * 0.99, roof_w,        z_bot,        z_bot + 0.48, z_belt, H)),
        (y_fa * 0.5,     make_profile_ring(hw * 0.96, hw * 1.00, hw * 0.99, roof_w,        z_bot,        z_bot + 0.48, z_belt, H)),
        (y_wtop,         make_profile_ring(hw * 0.96, hw * 1.00, hw * 0.98, roof_w * 0.96, z_bot,        z_bot + 0.46, z_belt, H - 0.04)),
        (y_cowl,         make_profile_ring(hw * 0.95, hw * 0.99, hw * 0.96, hw * 0.90,     z_bot,        z_bot + 0.42, z_belt - 0.04, z_belt + 0.04)),
        (y_f - 0.14,     make_profile_ring(hw * 0.90, hw * 0.95, hw * 0.92, hw * 0.84,     z_bot + 0.04, z_bot + 0.36, z_belt - 0.12, z_belt - 0.06)),
        (y_f,            make_profile_ring(hw * 0.80, hw * 0.88, hw * 0.84, hw * 0.74,     z_bot + 0.08, z_bot + 0.32, z_belt - 0.22, z_belt - 0.18)),
    ]
    pb.loft(stations, "Traf_Paint", "Traf_Paint", "Traf_Paint")

    # Grille, bumpers, mirrors, roof ribs, side sliding door track & step
    pb.box((0.0, y_f + 0.02, z_bot + 0.45), (W * 0.62, 0.06, 0.34), "Traf_Trim", segs=(4, 1, 3))
    pb.box((0.0, y_f + 0.04, z_bot + 0.16), (W * 0.94, 0.10, 0.18), "Traf_Trim", segs=(4, 2, 1))
    pb.box((0.0, y_r - 0.04, z_bot + 0.18), (W * 0.94, 0.10, 0.18), "Traf_Trim", segs=(4, 2, 1))
    pb.box((hw + 0.09, y_cowl - 0.10, z_belt + 0.16), (0.14, 0.12, 0.22), "Traf_Trim", segs=(2, 2, 2), mirror_x=True)
    pb.box((hw + 0.01, 0.0, z_bot + 0.28), (0.04, L * 0.72, 0.10), "Traf_Trim", segs=(1, 6, 2), mirror_x=True)
    # Roof longitudinal ribs
    for rx in (-0.52, -0.18, 0.18, 0.52):
        pb.box((rx, 0.5 * (y_r + y_wtop), H + 0.015), (0.06, (y_wtop - y_r) * 0.85, 0.025), "Traf_Paint", segs=(1, 6, 1))
    # Rear door seam trim & hinges
    pb.box((0.0, y_r - 0.01, 0.5 * (z_bot + H)), (0.03, 0.02, H - z_bot - 0.3), "Traf_Trim", segs=(1, 1, 4))
    for hz in (z_bot + 0.45, H - 0.45):
        pb.box((hw * 0.92, y_r - 0.02, hz), (0.06, 0.05, 0.10), "Traf_Trim", mirror_x=True)

    body_obj = pb.to_object("Body", mats)
    add_damage_shape_keys(body_obj, hw, y_r, y_f, H)

    # Glass
    pb_g = PartBuilder(mat_order)
    eps = 0.015
    # Windshield
    pb_g.quad((-hw * 0.88, y_cowl + eps, z_belt + 0.02), (hw * 0.88, y_cowl + eps, z_belt + 0.02),
              (roof_w * 0.88, y_wtop + eps, H - 0.16), (-roof_w * 0.88, y_wtop + eps, H - 0.16), "Traf_Glass")
    # Front cab side windows
    pb_g.quad((hw + eps, y_cowl - 0.05, z_belt + 0.04), (hw + eps, y_cowl - 0.95, z_belt + 0.04),
              (roof_w + 0.06, y_cowl - 0.95, H - 0.22), (roof_w + 0.06, y_wtop - 0.06, H - 0.22), "Traf_Glass", mirror_x=True)
    if cfg.get("side_windows"):
        # Minibus passenger side windows (3 bays)
        y_span_s = y_r + 0.28
        y_span_e = y_cowl - 1.10
        bays = 3
        for bi in range(bays):
            ya = y_span_s + (y_span_e - y_span_s) * (bi / bays) + 0.06
            yb = y_span_s + (y_span_e - y_span_s) * ((bi + 1) / bays) - 0.06
            pb_g.quad((hw + eps, yb, z_belt + 0.06), (hw + eps, ya, z_belt + 0.06),
                      (roof_w + 0.05, ya, H - 0.24), (roof_w + 0.05, yb, H - 0.24), "Traf_Glass", mirror_x=True)
    # Rear window(s)
    pb_g.quad((hw * 0.78, y_r - eps, z_belt + 0.12), (-hw * 0.78, y_r - eps, z_belt + 0.12),
              (-roof_w * 0.78, y_r - eps, H - 0.22), (roof_w * 0.78, y_r - eps, H - 0.22), "Traf_Glass")
    glass_obj = pb_g.to_object("Glass", mats)

    track = hw - ww * 0.44
    wheels = add_wheels(mats, mat_order, track, y_fa, y_ra, r, r, ww, ww, sides=20)
    lamps = add_lamps(
        mats, mat_order,
        hw * 0.76, y_f - 0.04, z_bot + 0.46, (0.28, 0.10, 0.22),
        hw * 0.82, y_r + 0.03, z_bot + 0.62, (0.16, 0.08, 0.44),
    )
    return [body_obj, glass_obj] + wheels + lamps, {
        "length": L, "width": W, "height": H, "wheel_r": r,
        "y_min": y_r, "y_max": y_f, "z_max": H, "kind_group": "van",
    }


def build_cab_over_truck(kind, cfg, mats, mat_order):
    """Build traf_cargoVan, traf_truckA (box), traf_truckB (flatbed + MountedSedan), or traf_container_truck (cab + Load)."""
    L, W, H = cfg["L"], cfg["W"], cfg["H"]
    hw = W * 0.5
    wb = cfg["wb"]
    y_fa, y_ra = wb * 0.5, -wb * 0.5
    y_f = cfg["y_front"]
    y_r = y_f - L
    r, ww = cfg["wheel_r"], cfg["wheel_w"]
    cab_h = cfg["cab_h"]
    cab_back = cfg["cab_back"]
    cab_hw = cfg["cab_w"] * 0.5
    deck_z = cfg["deck_z"]

    pb = PartBuilder(mat_order)
    # Cab loft (cab-over upright nose)
    z_cb = cfg["z_bot"]
    z_belt = z_cb + (cab_h - z_cb) * 0.46
    cab_stations = [
        (cab_back,     make_profile_ring(cab_hw * 0.96, cab_hw, cab_hw, cab_hw * 0.92, z_cb, z_cb + 0.35, z_belt, cab_h)),
        (cab_back + 0.55, make_profile_ring(cab_hw * 0.96, cab_hw, cab_hw, cab_hw * 0.92, z_cb, z_cb + 0.35, z_belt, cab_h)),
        (y_f - 0.34,   make_profile_ring(cab_hw * 0.95, cab_hw, cab_hw * 0.98, cab_hw * 0.88, z_cb, z_cb + 0.35, z_belt, cab_h - 0.04)),
        (y_f - 0.12,   make_profile_ring(cab_hw * 0.90, cab_hw * 0.95, cab_hw * 0.93, cab_hw * 0.84, z_cb + 0.04, z_cb + 0.32, z_belt - 0.04, z_belt + 0.04)),
        (y_f,          make_profile_ring(cab_hw * 0.84, cab_hw * 0.90, cab_hw * 0.88, cab_hw * 0.80, z_cb + 0.08, z_cb + 0.30, z_belt - 0.12, z_belt - 0.08)),
    ]
    pb.loft(cab_stations, "Traf_Paint", "Traf_Paint", "Traf_Paint")

    # Cab grille, front bumper, mirrors, steps, chassis details
    pb.box((0.0, y_f + 0.02, z_cb + 0.42), (cab_hw * 1.45, 0.06, 0.34), "Traf_Trim", segs=(4, 1, 3))
    pb.box((0.0, y_f + 0.05, z_cb + 0.14), (cab_hw * 1.94, 0.12, 0.20), "Traf_Trim", segs=(4, 2, 1))
    pb.box((cab_hw + 0.14, y_f - 0.22, z_belt + 0.22), (0.12, 0.10, 0.30), "Traf_Trim", segs=(2, 1, 2), mirror_x=True)
    # Chassis rails, crossmembers, fuel tank & battery box
    chassis_len = (cab_back - y_r) + 0.4
    chassis_cy = 0.5 * (y_r + cab_back) + 0.2
    pb.box((cab_hw * 0.42, chassis_cy, deck_z - 0.14), (0.14, chassis_len, 0.22), "Traf_Trim", segs=(2, 6, 2), mirror_x=True)
    pb.box((cab_hw * 0.72, 0.5 * (y_ra + cab_back), deck_z - 0.30), (0.32, 0.75, 0.32), "Traf_Trim", segs=(2, 3, 2), mirror_x=True)
    # Rear bumper / underride guard / mudflaps
    pb.box((0.0, y_r + 0.04, deck_z - 0.22), (W * 0.92, 0.10, 0.18), "Traf_Trim", segs=(4, 1, 2))
    pb.box((hw * 0.82, y_ra - r - 0.12, r * 0.65), (0.34, 0.04, r * 1.1), "Traf_Trim", segs=(2, 1, 2), mirror_x=True)

    extra_objs = []
    mode = cfg["rear_mode"]
    box_len = cab_back - 0.08 - y_r
    box_cy = 0.5 * (y_r + cab_back - 0.08)

    if mode == "box":
        # Ribbed aluminum cargo box part of Body
        box_h = H - deck_z
        pb.box((0.0, box_cy, deck_z + box_h * 0.5), (W, box_len, box_h), "Traf_Paint", segs=(4, 7, 4))
        # Subtle vertical side ribs & rear door bars
        for i in range(6):
            ry = y_r + box_len * (i + 1) / 7.0
            pb.box((hw + 0.01, ry, deck_z + box_h * 0.5), (0.025, 0.05, box_h * 0.94), "Traf_Trim", segs=(1, 1, 2), mirror_x=True)
        pb.box((0.0, y_r - 0.015, deck_z + box_h * 0.5), (0.04, 0.03, box_h * 0.92), "Traf_Trim", segs=(1, 1, 3))
        pb.box((0.22, y_r - 0.02, deck_z + box_h * 0.5), (0.03, 0.03, box_h * 0.86), "Traf_Trim", segs=(1, 1, 3), mirror_x=True)
    elif mode == "flatbed":
        # Low-sided flatbed deck
        pb.box((0.0, box_cy, deck_z + 0.05), (W, box_len, 0.10), "Traf_Paint", segs=(4, 6, 1))
        pb.box((hw - 0.04, box_cy, deck_z + 0.24), (0.08, box_len, 0.28), "Traf_Paint", segs=(1, 6, 2), mirror_x=True)
        pb.box((0.0, y_r + 0.04, deck_z + 0.24), (W, 0.08, 0.28), "Traf_Paint", segs=(4, 1, 2))
        pb.box((0.0, cab_back - 0.10, deck_z + 0.45), (W * 0.96, 0.08, 0.72), "Traf_Trim", segs=(4, 1, 2))
        # Separate MountedSedan node (not merged into Body!)
        pb_s = PartBuilder(mat_order)
        ms_L, ms_W, ms_H = 3.70, 1.54, 1.18
        ms_hw = ms_W * 0.5
        ms_y0 = box_cy - ms_L * 0.5
        ms_y1 = box_cy + ms_L * 0.5
        ms_z0 = deck_z + 0.12
        ms_stations = [
            (ms_y0,              make_profile_ring(ms_hw * 0.82, ms_hw * 0.90, ms_hw * 0.86, ms_hw * 0.76, ms_z0 + 0.18, ms_z0 + 0.42, ms_z0 + 0.68, ms_z0 + 0.74)),
            (ms_y0 + 0.45,       make_profile_ring(ms_hw * 0.94, ms_hw,        ms_hw * 0.96, ms_hw * 0.84, ms_z0 + 0.14, ms_z0 + 0.44, ms_z0 + 0.74, ms_z0 + 0.80)),
            (ms_y0 + 0.95,       make_profile_ring(ms_hw * 0.95, ms_hw,        ms_hw * 0.96, ms_hw * 0.76, ms_z0 + 0.14, ms_z0 + 0.44, ms_z0 + 0.74, ms_z0 + ms_H)),
            (ms_y0 + 2.15,       make_profile_ring(ms_hw * 0.95, ms_hw,        ms_hw * 0.96, ms_hw * 0.76, ms_z0 + 0.14, ms_z0 + 0.44, ms_z0 + 0.74, ms_z0 + ms_H)),
            (ms_y0 + 2.75,       make_profile_ring(ms_hw * 0.94, ms_hw,        ms_hw * 0.94, ms_hw * 0.84, ms_z0 + 0.14, ms_z0 + 0.42, ms_z0 + 0.70, ms_z0 + 0.74)),
            (ms_y1,              make_profile_ring(ms_hw * 0.78, ms_hw * 0.86, ms_hw * 0.80, ms_hw * 0.68, ms_z0 + 0.18, ms_z0 + 0.36, ms_z0 + 0.56, ms_z0 + 0.60)),
        ]
        pb_s.loft(ms_stations, "Traf_Paint", "Traf_Paint", "Traf_Paint")
        # Mounted sedan glass & simple wheels
        add_passenger_glass(pb_s, ms_y0 + 2.72, ms_y0 + 2.15, ms_y0 + 0.95, ms_y0 + 0.52, ms_z0 + 0.73, ms_z0 + ms_H, ms_hw * 0.95, ms_hw * 0.76)
        for ay in (ms_y0 + 0.72, ms_y1 - 0.72):
            pb_s.box((ms_hw * 0.82, ay, ms_z0 + 0.24), (0.18, 0.48, 0.48), "Traf_Trim", mirror_x=True)
        extra_objs.append(pb_s.to_object("MountedSedan", mats))
    elif mode == "container":
        # Flat container chassis frame + separate Load shipping container node
        pb.box((0.0, box_cy, deck_z + 0.04), (W * 0.94, box_len, 0.08), "Traf_Trim", segs=(3, 6, 1))
        # Twist-lock corner posts
        for ly in (y_r + 0.10, cab_back - 0.18):
            pb.box((hw * 0.92, ly, deck_z + 0.10), (0.12, 0.12, 0.10), "Traf_Trim", mirror_x=True)
        pb_load = PartBuilder(mat_order)
        cont_h = H - deck_z - 0.08
        cont_cz = deck_z + 0.08 + cont_h * 0.5
        pb_load.box((0.0, box_cy, cont_cz), (W, box_len - 0.06, cont_h), "Traf_Paint", segs=(4, 8, 3))
        # Corrugated vertical ribs on shipping container
        for i in range(8):
            ry = y_r + 0.35 + (box_len - 0.70) * (i / 7.0)
            pb_load.box((hw + 0.015, ry, cont_cz), (0.03, 0.12, cont_h * 0.90), "Traf_Trim", segs=(1, 1, 2), mirror_x=True)
        # Rear container locking bars
        pb_load.box((0.26, y_r + 0.01, cont_cz), (0.04, 0.04, cont_h * 0.88), "Traf_Trim", segs=(1, 1, 3), mirror_x=True)
        extra_objs.append(pb_load.to_object("Load", mats))

    body_obj = pb.to_object("Body", mats)
    add_damage_shape_keys(body_obj, hw, y_r, y_f, H)

    # Cab Glass
    pb_g = PartBuilder(mat_order)
    eps = 0.015
    pb_g.quad((-cab_hw * 0.88, y_f - 0.11 + eps, z_belt + 0.04), (cab_hw * 0.88, y_f - 0.11 + eps, z_belt + 0.04),
              (cab_hw * 0.84, y_f - 0.34 + eps, cab_h - 0.14), (-cab_hw * 0.84, y_f - 0.34 + eps, cab_h - 0.14), "Traf_Glass")
    pb_g.quad((cab_hw + eps, y_f - 0.18, z_belt + 0.04), (cab_hw + eps, cab_back + 0.14, z_belt + 0.04),
              (cab_hw * 0.95 + eps, cab_back + 0.14, cab_h - 0.16), (cab_hw * 0.95 + eps, y_f - 0.36, cab_h - 0.16), "Traf_Glass", mirror_x=True)
    glass_obj = pb_g.to_object("Glass", mats)

    track_f = cab_hw - ww * 0.42
    track_r = hw - ww * 0.50
    wheels = []
    for name, wx, wy, sgn in (
        ("WheelFL", -track_f, y_fa, -1.0),
        ("WheelFR",  track_f, y_fa,  1.0),
        ("WheelRL", -track_r, y_ra, -1.0),
        ("WheelRR",  track_r, y_ra,  1.0),
    ):
        pb_w = PartBuilder(mat_order)
        pb_w.wheel_mesh(r, ww * (1.25 if "R" in name[5:] else 1.0), sides=20, side_sign=sgn)
        wheels.append(pb_w.to_object(name, mats, location=(wx, wy, r)))

    lamps = add_lamps(
        mats, mat_order,
        cab_hw * 0.78, y_f - 0.02, z_cb + 0.42, (0.24, 0.08, 0.30),
        hw * 0.76, y_r + 0.02, deck_z - 0.18, (0.30, 0.06, 0.14),
    )
    return [body_obj, glass_obj] + wheels + lamps + extra_objs, {
        "length": L, "width": W, "height": H, "wheel_r": r,
        "y_min": y_r, "y_max": y_f, "z_max": H, "kind_group": "truck",
    }


def build_bus(mats, mat_order):
    """Build traf_bus (10.50 x 2.49 x 3.15 m transit bus). Bus windows are in Glass (never deform)."""
    L, W, H = 10.50, 2.49, 3.15
    hw = W * 0.5
    wb = 5.40
    y_fa, y_ra = wb * 0.5, -wb * 0.5
    y_f = 5.10
    y_r = y_f - L   # -5.40
    r, ww = 0.49, 0.32
    z_bot, z_belt = 0.42, 1.38
    roof_w = hw * 0.94

    pb = PartBuilder(mat_order)
    ys = [y_r, y_r + 0.18, -3.6, y_ra, -1.2, 0.4, 1.8, y_fa, 3.9, y_f - 0.22, y_f]
    stations = []
    for y in ys:
        if y == y_r or y == y_f:
            stations.append((y, make_profile_ring(hw * 0.90, hw * 0.96, hw * 0.96, roof_w * 0.92, z_bot + 0.08, z_bot + 0.55, z_belt, H - 0.10)))
        else:
            stations.append((y, make_profile_ring(hw * 0.97, hw, hw, roof_w, z_bot, z_bot + 0.55, z_belt, H)))
    pb.loft(stations, "Traf_Paint", "Traf_Paint", "Traf_Paint")

    # Roof AC unit & hatches, front/rear bumpers, side mirrors, side trim & pillars
    pb.box((0.0, 0.2, H + 0.10), (1.50, 3.20, 0.18), "Traf_Trim", segs=(4, 6, 2))
    for hy in (-2.6, 2.8):
        pb.box((0.0, hy, H + 0.04), (0.95, 0.85, 0.08), "Traf_Paint", segs=(2, 2, 1))
    pb.box((0.0, y_f + 0.04, z_bot + 0.18), (W * 0.94, 0.12, 0.24), "Traf_Trim", segs=(4, 2, 2))
    pb.box((0.0, y_r - 0.04, z_bot + 0.18), (W * 0.94, 0.12, 0.24), "Traf_Trim", segs=(4, 2, 2))
    pb.box((0.0, y_f + 0.02, z_bot + 0.46), (1.20, 0.06, 0.22), "Traf_Trim", segs=(4, 1, 2))
    pb.box((hw + 0.16, y_f - 0.20, z_belt + 0.72), (0.14, 0.12, 0.36), "Traf_Trim", segs=(2, 1, 2), mirror_x=True)
    # Side rubbing rail & window pillars
    pb.box((hw + 0.015, -0.15, z_bot + 0.32), (0.04, L * 0.88, 0.10), "Traf_Trim", segs=(1, 8, 1), mirror_x=True)
    for py in (-4.0, -2.5, -1.0, 0.5, 2.0, 3.5):
        pb.box((hw + 0.01, py, z_belt + 0.76), (0.03, 0.10, 1.44), "Traf_Trim", segs=(1, 1, 2), mirror_x=True)
    # Rear engine louvers
    pb.box((hw + 0.01, y_r + 0.65, z_bot + 0.52), (0.03, 0.85, 0.65), "Traf_Trim", segs=(1, 3, 3), mirror_x=True)

    body_obj = pb.to_object("Body", mats)
    add_damage_shape_keys(body_obj, hw, y_r, y_f, H)

    # Separate non-deforming Bus Glass (windows never deform!)
    pb_g = PartBuilder(mat_order)
    eps = 0.016
    # Big front windshield
    pb_g.quad((-hw * 0.90, y_f + eps, z_belt + 0.04), (hw * 0.90, y_f + eps, z_belt + 0.04),
              (roof_w * 0.88, y_f - 0.16 + eps, H - 0.26), (-roof_w * 0.88, y_f - 0.16 + eps, H - 0.26), "Traf_Glass")
    # Rear window
    pb_g.quad((hw * 0.82, y_r - eps, z_belt + 0.60), (-hw * 0.82, y_r - eps, z_belt + 0.60),
              (-roof_w * 0.82, y_r - eps, H - 0.28), (roof_w * 0.82, y_r - eps, H - 0.28), "Traf_Glass")
    # 6 side window bays per side
    y0, y1 = y_r + 0.35, y_f - 0.35
    bays = 6
    for bi in range(bays):
        ya = y0 + (y1 - y0) * (bi / bays) + 0.07
        yb = y0 + (y1 - y0) * ((bi + 1) / bays) - 0.07
        pb_g.quad((hw + eps, yb, z_belt + 0.06), (hw + eps, ya, z_belt + 0.06),
                  (roof_w + 0.04, ya, H - 0.28), (roof_w + 0.04, yb, H - 0.28), "Traf_Glass", mirror_x=True)
    glass_obj = pb_g.to_object("Glass", mats)

    track = hw - ww * 0.48
    wheels = add_wheels(mats, mat_order, track, y_fa, y_ra, r, r, ww, ww * 1.2, sides=22)
    lamps = add_lamps(
        mats, mat_order,
        hw * 0.78, y_f - 0.02, z_bot + 0.42, (0.38, 0.08, 0.18),
        hw * 0.84, y_r + 0.02, z_bot + 0.65, (0.18, 0.08, 0.48),
    )
    return [body_obj, glass_obj] + wheels + lamps, {
        "length": L, "width": W, "height": H, "wheel_r": r,
        "y_min": y_r, "y_max": y_f, "z_max": H, "kind_group": "bus",
    }


def build_forklift(mats, mat_order):
    """Build traf_forklift (3.50 x 1.15 x 2.15 m, generic counterbalance forklift).
    Mast & forks are in separate MastForks node (never deform).
    """
    L, W, H = 3.50, 1.15, 2.15
    hw = W * 0.5
    y_fa, y_ra = 0.62, -0.78
    r_f, r_r = 0.34, 0.26
    ww_f, ww_r = 0.22, 0.18

    pb = PartBuilder(mat_order)
    # Main chassis & curved rear counterweight (from y = -1.42 to +0.85)
    stations = [
        (-1.42, make_profile_ring(hw * 0.74, hw * 0.84, hw * 0.82, hw * 0.72, 0.22, 0.52, 0.92, 1.06)),
        (-1.26, make_profile_ring(hw * 0.90, hw * 0.98, hw * 0.96, hw * 0.88, 0.18, 0.52, 0.94, 1.08)),
        (-0.80, make_profile_ring(hw * 0.94, hw,        hw * 0.98, hw * 0.92, 0.18, 0.48, 0.86, 0.96)),
        (-0.10, make_profile_ring(hw * 0.94, hw,        hw * 0.96, hw * 0.90, 0.16, 0.38, 0.58, 0.62)),
        ( 0.45, make_profile_ring(hw * 0.94, hw,        hw * 0.96, hw * 0.88, 0.16, 0.42, 0.66, 0.72)),
        ( 0.85, make_profile_ring(hw * 0.90, hw * 0.96, hw * 0.92, hw * 0.84, 0.20, 0.44, 0.68, 0.74)),
    ]
    pb.loft(stations, "Traf_Paint", "Traf_Paint", "Traf_Paint")

    # Engine hood / seat pedestal & operator seat
    pb.box((0.0, -0.45, 0.98), (0.64, 0.68, 0.36), "Traf_Trim", segs=(2, 2, 1))
    pb.box((0.0, -0.45, 1.22), (0.48, 0.44, 0.10), "Traf_Trim")
    pb.box((0.0, -0.66, 1.46), (0.46, 0.10, 0.44), "Traf_Trim")
    # Steering column & wheel
    pb.box((0.0, 0.28, 1.02), (0.12, 0.14, 0.58), "Traf_Trim")
    pb.box((0.0, 0.16, 1.32), (0.34, 0.34, 0.05), "Traf_Trim")
    # Overhead guard (4 ROPS pillars + roof frame + bars)
    for py in (-0.82, 0.46):
        pb.box((hw * 0.86, py, 1.48), (0.07, 0.08, 1.26), "Traf_Trim", segs=(1, 1, 3), mirror_x=True)
    pb.box((hw * 0.86, -0.18, H - 0.04), (0.07, 1.36, 0.07), "Traf_Trim", segs=(1, 3, 1), mirror_x=True)
    for ry in (-0.82, -0.40, 0.04, 0.46):
        pb.box((0.0, ry, H - 0.04), (W * 0.92, 0.06, 0.06), "Traf_Trim")

    body_obj = pb.to_object("Body", mats)
    add_damage_shape_keys(body_obj, hw, -1.42, 0.85, H)

    # Separate non-deforming MastForks node (mast + carriage + backrest + two forks extending to y = +2.08)
    pb_m = PartBuilder(mat_order)
    # Dual vertical mast rails
    pb_m.box((0.30, 0.96, 1.16), (0.11, 0.14, 2.02), "Traf_Trim", segs=(1, 1, 3), mirror_x=True)
    pb_m.box((0.20, 0.98, 1.14), (0.07, 0.10, 1.94), "Traf_Trim", segs=(1, 1, 2), mirror_x=True)
    # Crossbars & hydraulic lift cylinder
    for mz in (0.38, 1.15, 2.08):
        pb_m.box((0.0, 0.96, mz), (0.72, 0.08, 0.08), "Traf_Trim")
    pb_m.box((0.0, 0.92, 1.02), (0.10, 0.10, 1.65), "Traf_Trim")
    # Load backrest guard
    pb_m.box((0.0, 1.08, 0.66), (0.94, 0.06, 0.72), "Traf_Trim", segs=(3, 1, 2))
    # Two horizontal forks (from y = 1.08 to y = 2.08 -> total length 1.42 + 2.08 = 3.50 m)
    for fx in (-0.28, 0.28):
        pb_m.box((fx, 1.10, 0.34), (0.11, 0.06, 0.46), "Traf_Trim")
        pb_m.box((fx, 1.58, 0.12), (0.11, 1.00, 0.055), "Traf_Trim", segs=(1, 3, 1))
    mast_obj = pb_m.to_object("MastForks", mats)

    track_f = hw - ww_f * 0.44
    track_r = hw - ww_r * 0.44
    wheels = add_wheels(mats, mat_order, track_f, y_fa, y_ra, r_f, r_r, ww_f, ww_r, sides=18)
    # Adjust rear track slightly inward
    wheels[2].location.x = -track_r
    wheels[3].location.x = track_r

    lamps = add_lamps(
        mats, mat_order,
        hw * 0.78, 0.48, 1.86, (0.12, 0.10, 0.10),
        hw * 0.76, -1.40, 0.92, (0.14, 0.06, 0.10),
    )
    return [body_obj, mast_obj] + wheels + lamps, {
        "length": L, "width": W, "height": H, "wheel_r": r_f,
        "y_min": -1.42, "y_max": 2.08, "z_max": H, "kind_group": "forklift",
    }


def vehicle_specs():
    """All 16 vehicle dimensional specs taken directly from the reference sheets."""
    return [
        # --- Hatchbacks (target 1,200-2,000 tris) ---
        ("traf_hatchA", "passenger", {
            "L": 4.00, "W": 1.70, "H": 1.53, "wb": 2.50, "y_front": 2.05,
            "wheel_r": 0.30, "wheel_w": 0.19, "z_bot": 0.22, "z_belt": 0.92, "z_hood": 0.88, "z_trunk": 0.96,
            "y_cowl": 0.92, "y_wtop": 0.18, "y_rtop": -1.30, "y_rbot": -1.78,
            "roof_w_ratio": 0.76, "rear_axle_roof_t": 0.96, "grille_h": 0.18, "spoiler": True, "group": "car", "wheel_sides": 16,
        }),
        ("traf_hatchB", "passenger", {
            "L": 4.07, "W": 1.69, "H": 1.49, "wb": 2.51, "y_front": 2.12,
            "wheel_r": 0.30, "wheel_w": 0.19, "z_bot": 0.22, "z_belt": 0.90, "z_hood": 0.86, "z_trunk": 0.94,
            "y_cowl": 0.95, "y_wtop": 0.15, "y_rtop": -1.28, "y_rbot": -1.76,
            "roof_w_ratio": 0.75, "rear_axle_roof_t": 0.95, "grille_h": 0.22, "spoiler": True, "group": "car", "wheel_sides": 16,
        }),
        # --- Sedans (target 1,200-2,000 tris) ---
        ("traf_sedanA", "passenger", {
            "L": 4.55, "W": 1.75, "H": 1.47, "wb": 2.60, "y_front": 2.30,
            "wheel_r": 0.31, "wheel_w": 0.20, "z_bot": 0.22, "z_belt": 0.92, "z_hood": 0.88, "z_trunk": 0.96,
            "y_cowl": 1.00, "y_wtop": 0.22, "y_rtop": -0.92, "y_rbot": -1.65,
            "roof_w_ratio": 0.74, "rear_axle_roof_t": 0.72, "grille_h": 0.20, "group": "car", "wheel_sides": 16,
        }),
        ("traf_sedanB", "passenger", {
            "L": 4.63, "W": 1.78, "H": 1.44, "wb": 2.70, "y_front": 2.34,
            "wheel_r": 0.32, "wheel_w": 0.20, "z_bot": 0.20, "z_belt": 0.90, "z_hood": 0.85, "z_trunk": 0.94,
            "y_cowl": 0.98, "y_wtop": 0.18, "y_rtop": -0.95, "y_rbot": -1.72,
            "roof_w_ratio": 0.74, "rear_axle_roof_t": 0.70, "grille_h": 0.24, "group": "car", "wheel_sides": 16,
        }),
        ("traf_sedanC", "passenger", {
            "L": 4.57, "W": 1.76, "H": 1.49, "wb": 2.64, "y_front": 2.32,
            "wheel_r": 0.32, "wheel_w": 0.20, "z_bot": 0.21, "z_belt": 0.93, "z_hood": 0.90, "z_trunk": 0.99,
            "y_cowl": 0.96, "y_wtop": 0.20, "y_rtop": -0.94, "y_rbot": -1.68,
            "roof_w_ratio": 0.75, "rear_axle_roof_t": 0.74, "grille_h": 0.22, "group": "car", "wheel_sides": 16,
        }),
        ("traf_sedanD", "passenger", {
            "L": 4.65, "W": 1.83, "H": 1.42, "wb": 2.70, "y_front": 2.36,
            "wheel_r": 0.32, "wheel_w": 0.21, "z_bot": 0.20, "z_belt": 0.89, "z_hood": 0.84, "z_trunk": 0.93,
            "y_cowl": 0.96, "y_wtop": 0.14, "y_rtop": -0.96, "y_rbot": -1.76,
            "roof_w_ratio": 0.73, "rear_axle_roof_t": 0.68, "grille_h": 0.24, "group": "car", "wheel_sides": 16,
        }),
        # --- SUVs (target 1,800-2,600 tris) ---
        ("traf_suvA", "passenger", {
            "L": 4.63, "W": 1.87, "H": 1.67, "wb": 2.75, "y_front": 2.32,
            "wheel_r": 0.36, "wheel_w": 0.23, "z_bot": 0.28, "z_belt": 1.06, "z_hood": 1.02, "z_trunk": 1.08,
            "y_cowl": 0.96, "y_wtop": 0.24, "y_rtop": -1.48, "y_rbot": -2.02,
            "roof_w_ratio": 0.78, "rear_axle_roof_t": 0.96, "grille_h": 0.28,
            "fender_trim": True, "roof_rails": True, "spoiler": True, "group": "suv", "wheel_sides": 20,
        }),
        ("traf_suvB", "passenger", {
            "L": 5.17, "W": 2.00, "H": 1.94, "wb": 3.07, "y_front": 2.58,
            "wheel_r": 0.41, "wheel_w": 0.26, "z_bot": 0.34, "z_belt": 1.22, "z_hood": 1.18, "z_trunk": 1.20,
            "y_cowl": 1.06, "y_wtop": 0.42, "y_rtop": -2.06, "y_rbot": -2.42,
            "roof_w_ratio": 0.82, "rear_axle_roof_t": 0.98, "grille_h": 0.36,
            "fender_trim": True, "roof_rails": True, "spoiler": True, "group": "suv", "wheel_sides": 20,
        }),
        # --- Vans (target 1,800-2,600 tris) ---
        ("traf_vanA", "van", {
            "L": 5.69, "W": 2.01, "H": 2.13, "wb": 3.43, "y_front": 2.82,
            "wheel_r": 0.38, "wheel_w": 0.24, "z_bot": 0.30, "z_belt": 1.20,
            "y_cowl": 1.96, "y_wtop": 1.32, "side_windows": False,
        }),
        ("traf_vanB", "van", {
            "L": 5.23, "W": 1.88, "H": 2.29, "wb": 2.94, "y_front": 2.66,
            "wheel_r": 0.35, "wheel_w": 0.22, "z_bot": 0.28, "z_belt": 1.20,
            "y_cowl": 2.28, "y_wtop": 1.72, "side_windows": True,
        }),
        ("traf_cargoVan", "truck", {
            "L": 4.44, "W": 1.69, "H": 1.92, "wb": 2.40, "y_front": 2.24,
            "wheel_r": 0.32, "wheel_w": 0.20, "z_bot": 0.26, "cab_h": 1.82, "cab_back": 0.86, "cab_w": 1.62,
            "deck_z": 0.72, "rear_mode": "box",
        }),
        # --- Trucks & Bus (target 2,000-3,000 tris) ---
        ("traf_truckA", "truck", {
            "L": 5.99, "W": 2.04, "H": 2.90, "wb": 3.36, "y_front": 2.82,
            "wheel_r": 0.40, "wheel_w": 0.24, "z_bot": 0.34, "cab_h": 2.20, "cab_back": 1.04, "cab_w": 1.96,
            "deck_z": 0.96, "rear_mode": "box",
        }),
        ("traf_truckB", "truck", {
            "L": 5.99, "W": 2.04, "H": 2.15, "wb": 3.36, "y_front": 2.82,
            "wheel_r": 0.40, "wheel_w": 0.24, "z_bot": 0.34, "cab_h": 2.20, "cab_back": 1.04, "cab_w": 1.96,
            "deck_z": 0.96, "rear_mode": "flatbed",
        }),
        ("traf_bus", "bus", {}),
        ("traf_forklift", "forklift", {}),
        ("traf_container_truck", "truck", {
            "L": 6.40, "W": 2.10, "H": 2.95, "wb": 3.60, "y_front": 2.94,
            "wheel_r": 0.42, "wheel_w": 0.25, "z_bot": 0.36, "cab_h": 2.22, "cab_back": 1.16, "cab_w": 1.96,
            "deck_z": 0.98, "rear_mode": "container",
        }),
    ]


def total_tris(objs):
    t = 0
    for o in objs:
        if o.type == "MESH":
            for p in o.data.polygons:
                t += len(p.vertices) - 2
    return t


def build_all():
    os.makedirs(OUT_DIR, exist_ok=True)
    mat_order = ["Traf_Paint", "Traf_Glass", "Traf_Trim", "Traf_Lamp"]
    report = {}

    for kind, builder_type, cfg in vehicle_specs():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mats = make_materials()

        if builder_type == "passenger":
            objs, meta = build_passenger_car(kind, cfg, mats, mat_order)
        elif builder_type == "van":
            objs, meta = build_van(kind, cfg, mats, mat_order)
        elif builder_type == "truck":
            objs, meta = build_cab_over_truck(kind, cfg, mats, mat_order)
        elif builder_type == "bus":
            objs, meta = build_bus(mats, mat_order)
        elif builder_type == "forklift":
            objs, meta = build_forklift(mats, mat_order)
        else:
            raise ValueError(builder_type)

        tris = total_tris(objs)
        mat_names = sorted({m.name for o in objs if o.type == "MESH" for m in o.data.materials})
        body = next(o for o in objs if o.name == "Body")
        sk_names = [k.name for k in body.data.shape_keys.key_blocks if k.name != "Basis"] if body.data.shape_keys else []

        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)

        glb_path = os.path.join(OUT_DIR, f"{kind}.glb")
        bpy.ops.export_scene.gltf(
            filepath=glb_path,
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=False,
            export_morph=True,
            export_materials="EXPORT",
        )

        meta["tris"] = tris
        meta["materials"] = mat_names
        meta["nodes"] = [o.name for o in objs]
        meta["blend_shapes"] = sk_names
        report[kind] = meta
        print(f"BUILT {kind}: tris={tris} mats={len(mat_names)} shapes={len(sk_names)} nodes={len(objs)}")

    with open(META_OUT, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)
    print(f"ALL {len(report)} MODELS BUILT -> {OUT_DIR}")


if __name__ == "__main__":
    build_all()
