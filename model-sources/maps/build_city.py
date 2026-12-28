"""
DriftLine Low-Poly Map Scenery Generator — City Kit
Generates 9 original low-poly City buildings in Blender 5.2, saves .blend,
exports GLBs to assets/map_kits/city/, validates every GLB by re-importing,
renders model-sources/maps/preview_city.png, and writes progress.md.

Hard rules honored:
- Footprint: exactly 18.0 m (X: -9..9) x 15.0 m (Y: -7.5..7.5), nothing sticks out.
- Lowest point Z = 0.0, front faces Blender -Y (+Z in Godot).
- Flat-colour Principled BSDF materials only; max 8 materials per model.
- Window_Lit / Sign_Lit have emission strength 1.0; all others 0.0.
- Max 400 triangles per model after triangulation.
- Flat shading, outward normals, no hidden bottom faces, no collision/lights/cameras.
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

PROJECT_ROOT = r"C:\Users\User\Desktop\DriftLine"
OUT_GLB_DIR = os.path.join(PROJECT_ROOT, "assets", "map_kits", "city")
OUT_SRC_DIR = os.path.join(PROJECT_ROOT, "model-sources", "maps")
REF_HOUSE_GLB = os.path.join(PROJECT_ROOT, "assets", "driftline_pack1", "models", "buildings", "House_Suburban.glb")
BLEND_PATH = os.path.join(OUT_SRC_DIR, "city_kit.blend")
PREVIEW_PATH = os.path.join(OUT_SRC_DIR, "preview_city.png")
PROGRESS_PATH = os.path.join(OUT_SRC_DIR, "progress.md")

os.makedirs(OUT_GLB_DIR, exist_ok=True)
os.makedirs(OUT_SRC_DIR, exist_ok=True)

# ---------------------------------------------------------------------------
# Palette (matching driftline_pack1 / pack2 linear values + vibrant accents)
# ---------------------------------------------------------------------------
PALETTE = {
    # Shared core from pack1/pack2
    "Wall_Concrete":  ((0.663, 0.690, 0.722), False),
    "Wall_Brick":     ((0.710, 0.337, 0.243), False),
    "Wall_Cream":     ((0.929, 0.890, 0.812), False),
    "Wall_Teal":      ((0.373, 0.659, 0.627), False),
    "Wall_Slate":     ((0.380, 0.480, 0.610), False),
    "Wall_Sand":      ((0.830, 0.690, 0.460), False),
    "Wall_Charcoal":  ((0.260, 0.300, 0.365), False),
    "Wall_Coral":     ((0.820, 0.420, 0.340), False),
    "Wall_Butter":    ((0.940, 0.840, 0.560), False),
    "Roof_Dark":      ((0.227, 0.255, 0.298), False),
    "Roof_Light":     ((0.540, 0.570, 0.600), False),
    "Trim":           ((0.137, 0.153, 0.180), False),
    "Metal_Grey":     ((0.549, 0.580, 0.620), False),
    "Window":         ((0.169, 0.290, 0.400), False),
    "Window_Lit":     ((1.000, 0.906, 0.639), True),
    "Sign_Lit":       ((0.350, 0.880, 1.000), True),
    "Awning_Orange":  ((1.000, 0.478, 0.102), False),
    "Awning_White":   ((0.957, 0.945, 0.918), False),
    "Awning_Teal":    ((0.160, 0.640, 0.600), False),
    "Solar_Blue":     ((0.120, 0.260, 0.560), False),
    "Garden_Green":   ((0.240, 0.580, 0.240), False),
    "Wood_Deck":      ((0.604, 0.431, 0.267), False),
    "Heli_Pad":       ((0.280, 0.310, 0.345), False),
    "Accent_Yellow":  ((0.950, 0.780, 0.160), False),
    "Accent_Red":     ((0.820, 0.220, 0.180), False),
    "Water_Tank":     ((0.280, 0.520, 0.720), False),
    "Bay_Line":       ((0.940, 0.940, 0.920), False),
}

# Material cache per scene
_mat_cache = {}

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mat_cache.clear()

def get_mat(name):
    if name in _mat_cache and _mat_cache[name].name in bpy.data.materials:
        return _mat_cache[name]
    rgb, is_emissive = PALETTE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.82
    bsdf.inputs["Metallic"].default_value = 0.0
    if is_emissive:
        if name == "Window_Lit":
            bsdf.inputs["Emission Color"].default_value = (1.0, 0.835, 0.502, 1.0)
        else:
            bsdf.inputs["Emission Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = 1.0
    else:
        bsdf.inputs["Emission Strength"].default_value = 0.0
    _mat_cache[name] = mat
    return mat


# ---------------------------------------------------------------------------
# Low-poly Mesh Builder (direct bmesh, clean flat faces, no hidden bottoms)
# ---------------------------------------------------------------------------
class MeshBuilder:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.mat_names = []
        self.mat_idx = {}

    def _mi(self, mat_name):
        if mat_name not in self.mat_idx:
            self.mat_idx[mat_name] = len(self.mat_names)
            self.mat_names.append(mat_name)
        return self.mat_idx[mat_name]

    def _add_face(self, coords, mat_name):
        verts = [self.bm.verts.new(c) for c in coords]
        try:
            f = self.bm.faces.new(verts)
            f.material_index = self._mi(mat_name)
            f.smooth = False
            return f
        except ValueError:
            return None

    def quad(self, p0, p1, p2, p3, mat_name):
        return self._add_face([p0, p1, p2, p3], mat_name)

    def box(self, x0, x1, y0, y1, z0, z1, mat_name,
            top=True, bottom=False, front=True, back=True, left=True, right=True,
            top_mat=None):
        """Axis-aligned box with optional face culling. Front is -Y."""
        tmat = top_mat if top_mat else mat_name
        if top:
            self.quad((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), tmat)
        if bottom:
            self.quad((x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0), mat_name)
        if front: # -Y
            self.quad((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), mat_name)
        if back:  # +Y
            self.quad((x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1), mat_name)
        if left:  # -X
            self.quad((x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1), mat_name)
        if right: # +X
            self.quad((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1), mat_name)

    def sloped_quad(self, x0, x1, y_front, y_back, z_front, z_back, mat_name, thickness=0.0):
        """Tilted quad (e.g. awning or solar panel). Normal points up/-Y when z_back > z_front."""
        self.quad((x0, y_front, z_front), (x1, y_front, z_front),
                  (x1, y_back, z_back), (x0, y_back, z_back), mat_name)
        if thickness > 0.0:
            zf2 = z_front - thickness
            zb2 = z_back - thickness
            self.quad((x0, y_front, zf2), (x1, y_front, zf2),
                      (x1, y_front, z_front), (x0, y_front, z_front), mat_name)
            self.quad((x0, y_back, zb2), (x0, y_front, zf2),
                      (x0, y_front, z_front), (x0, y_back, z_back), mat_name)
            self.quad((x1, y_front, zf2), (x1, y_back, zb2),
                      (x1, y_back, z_back), (x1, y_front, z_front), mat_name)

    def prism(self, cx, cy, z0, z1, radius, sides, mat_name, top=True, bottom=False, top_mat=None):
        """Vertical regular prism / low-poly cylinder."""
        tmat = top_mat if top_mat else mat_name
        ring0 = []
        ring1 = []
        for i in range(sides):
            a = (2.0 * math.pi * i) / sides + math.pi / sides
            x = cx + math.cos(a) * radius
            y = cy + math.sin(a) * radius
            ring0.append((x, y, z0))
            ring1.append((x, y, z1))
        for i in range(sides):
            j = (i + 1) % sides
            self.quad(ring0[i], ring0[j], ring1[j], ring1[i], mat_name)
        if top:
            self._add_face(ring1, tmat)
        if bottom:
            self._add_face(list(reversed(ring0)), mat_name)

    def window_strip_h(self, x0, x1, y_val, z0, z1, side, mat_name, offset=0.04):
        """Place a flat window quad slightly proud of a wall face (zero-thickness decal strip)."""
        if side == "front": # -Y
            y = y_val - offset
            self.quad((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), mat_name)
        elif side == "back": # +Y
            y = y_val + offset
            self.quad((x1, y, z0), (x0, y, z0), (x0, y, z1), (x1, y, z1), mat_name)

    def window_strip_side(self, x_val, y0, y1, z0, z1, side, mat_name, offset=0.04):
        if side == "left": # -X
            x = x_val - offset
            self.quad((x, y1, z0), (x, y0, z0), (x, y0, z1), (x, y1, z1), mat_name)
        elif side == "right": # +X
            x = x_val + offset
            self.quad((x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1), mat_name)

    def roof_box_parapet(self, x0, x1, y0, y1, z_roof, h, thick, mat_wall, mat_cap):
        """4-segment thin parapet rim sitting on top of main roof (no bottom faces)."""
        self.box(x0, x1, y0, y0 + thick, z_roof, z_roof + h, mat_wall, bottom=False, top_mat=mat_cap)
        self.box(x0, x1, y1 - thick, y1, z_roof, z_roof + h, mat_wall, bottom=False, top_mat=mat_cap)
        self.box(x0, x0 + thick, y0 + thick, y1 - thick, z_roof, z_roof + h, mat_wall, bottom=False, left=True, right=True, front=False, back=False, top_mat=mat_cap)
        self.box(x1 - thick, x1, y0 + thick, y1 - thick, z_roof, z_roof + h, mat_wall, bottom=False, left=True, right=True, front=False, back=False, top_mat=mat_cap)

    def build_object(self):
        # Weld exact duplicate vertices within tiny epsilon if any? Keep sharp split for flat shading
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()

        for mname in self.mat_names:
            mesh.materials.append(get_mat(mname))

        # Ensure flat shading on every polygon
        mesh.polygons.foreach_set("use_smooth", [False] * len(mesh.polygons))
        mesh.update()

        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def add_wall_bands(mb, x0, x1, y0, y1, z_start, floors, floor_h, win_h, lit_pattern,
                   mat_win="Window", mat_lit="Window_Lit", offset=0.05, sides=True):
    """Adds horizontal ribbon window strips on front, back, and optionally left/right."""
    pad_x = 0.9
    pad_y = 0.9
    for f in range(floors):
        zc = z_start + f * floor_h + floor_h * 0.52
        z0 = zc - win_h * 0.5
        z1 = zc + win_h * 0.5
        # Split front/back into 2 or 3 segments so we can light up specific bays
        n_seg = 3
        dx = (x1 - x0 - 2 * pad_x) / n_seg
        for i in range(n_seg):
            sx0 = x0 + pad_x + i * dx + 0.18
            sx1 = x0 + pad_x + (i + 1) * dx - 0.18
            m_f = mat_lit if (f, i, "f") in lit_pattern else mat_win
            m_b = mat_lit if (f, i, "b") in lit_pattern else mat_win
            mb.window_strip_h(sx0, sx1, y0, z0, z1, "front", m_f, offset)
            mb.window_strip_h(sx0, sx1, y1, z0, z1, "back", m_b, offset)
        if sides:
            ns = 2
            dy = (y1 - y0 - 2 * pad_y) / ns
            for i in range(ns):
                sy0 = y0 + pad_y + i * dy + 0.18
                sy1 = y0 + pad_y + (i + 1) * dy - 0.18
                m_l = mat_lit if (f, i, "l") in lit_pattern else mat_win
                m_r = mat_lit if (f, i, "r") in lit_pattern else mat_win
                mb.window_strip_side(x0, sy0, sy1, z0, z1, "left", m_l, offset)
                mb.window_strip_side(x1, sy0, sy1, z0, z1, "right", m_r, offset)


def add_ac_unit(mb, cx, cy, z0, w=2.6, d=2.0, h=1.2, mat_body="Metal_Grey", mat_top="Trim"):
    mb.box(cx - w*0.5, cx + w*0.5, cy - d*0.5, cy + d*0.5, z0, z0 + h, mat_body, bottom=False, top_mat=mat_body)
    # Dark vent grille square on top
    mb.quad((cx - w*0.32, cy - d*0.32, z0 + h + 0.03),
            (cx + w*0.32, cy - d*0.32, z0 + h + 0.03),
            (cx + w*0.32, cy + d*0.32, z0 + h + 0.03),
            (cx - w*0.32, cy + d*0.32, z0 + h + 0.03), mat_top)


def add_solar_row(mb, x0, x1, y_front, y_back, z_base, height=1.1):
    mb.sloped_quad(x0, x1, y_front, y_back, z_base + 0.25, z_base + height, "Solar_Blue", thickness=0.0)
    # Simple back support legs (thin slab)
    mb.quad((x0 + 0.3, y_back, z_base), (x1 - 0.3, y_back, z_base),
            (x1 - 0.3, y_back, z_base + height), (x0 + 0.3, y_back, z_base + height), "Metal_Grey")


# ---------------------------------------------------------------------------
# 1. Office_04F — 18 x 15 x 13.2 m main roof (brick + cream trim + AC & skylight)
# ---------------------------------------------------------------------------
def build_Office_04F():
    mb = MeshBuilder("Office_04F")
    H = 13.2
    # Main body recessed slightly inside 18x15 so front canopy + cornice hit exact 18x15
    # Actually let's use exact ±9, ±7.5 on the main plinth / cornice and ±8.8, ±7.3 on shaft
    mb.box(-9.0, 9.0, -7.5, 7.5, 0.0, 0.6, "Trim", top=True, bottom=False)
    mb.box(-8.8, 8.8, -7.3, 7.3, 0.6, H, "Wall_Brick", top=True, bottom=False, top_mat="Roof_Dark")
    # Parapet reaching exact 18x15 footprint rim
    mb.roof_box_parapet(-9.0, 9.0, -7.5, 7.5, H - 0.35, 0.95, 0.55, "Wall_Cream", "Wall_Cream")
    # Entrance canopy at front (-Y) strictly inside -7.5
    mb.box(-3.6, 3.6, -7.5, -6.2, 3.1, 3.55, "Wall_Cream", bottom=False)
    mb.window_strip_h(-2.8, 2.8, -7.3, 0.6, 3.0, "front", "Window_Lit", 0.04)

    # Ribbon windows on floors 2..4
    lit = {(0,0,"f"), (0,2,"f"), (1,1,"f"), (2,0,"f"), (2,2,"f"), (1,0,"b"), (2,1,"b"), (0,0,"l"), (2,1,"r")}
    add_wall_bands(mb, -8.8, 8.8, -7.3, 7.3, 3.3, 3, 3.3, 1.55, lit, offset=0.05)

    # Roof details: skylight pyramid + 2 AC units + stair hatch (max Z <= H + 2.4)
    # Skylight base + sloped cap (4 clean triangles)
    sx0, sx1, sy0, sy1 = -5.6, 1.2, -3.2, 2.8
    mb.box(sx0, sx1, sy0, sy1, H, H + 0.55, "Wall_Cream", top=False, bottom=False)
    cx, cy = (sx0 + sx1) * 0.5, (sy0 + sy1) * 0.5
    ridge_z = H + 2.0
    mb._add_face([(sx0, sy0, H + 0.55), (sx1, sy0, H + 0.55), (cx, cy, ridge_z)], "Window")
    mb._add_face([(sx1, sy0, H + 0.55), (sx1, sy1, H + 0.55), (cx, cy, ridge_z)], "Window_Lit")
    mb._add_face([(sx1, sy1, H + 0.55), (sx0, sy1, H + 0.55), (cx, cy, ridge_z)], "Window")
    mb._add_face([(sx0, sy1, H + 0.55), (sx0, sy0, H + 0.55), (cx, cy, ridge_z)], "Window")

    add_ac_unit(mb, 4.8, -2.5, H, 3.0, 2.4, 1.25)
    add_ac_unit(mb, 4.8, 2.4, H, 2.8, 2.2, 1.1)
    mb.box(-7.0, -3.2, 3.2, 6.2, H, H + 2.1, "Wall_Brick", bottom=False, top_mat="Wall_Cream")

    return mb.build_object()


# ---------------------------------------------------------------------------
# 2. Office_06F — 18 x 15 x 19.8 m (teal modern office + solar panel roof)
# ---------------------------------------------------------------------------
def build_Office_06F():
    mb = MeshBuilder("Office_06F")
    H = 19.8
    # Base podium exact 18x15 width; front wall recessed 0.05 so window strip stays inside -7.5
    mb.box(-9.0, 9.0, -7.45, 7.5, 0.0, 3.3, "Trim", top=True, bottom=False)
    mb.window_strip_h(-7.5, 7.5, -7.45, 0.6, 2.7, "front", "Window_Lit", 0.04)
    # Main teal tower
    mb.box(-8.8, 8.8, -7.3, 7.3, 3.3, H, "Wall_Teal", top=True, bottom=False, top_mat="Roof_Light")
    # Horizontal crisp white floor-edge bands on top & middle
    mb.box(-9.0, 9.0, -7.5, 7.5, 9.7, 10.2, "Awning_White", top=True, bottom=False)
    mb.box(-9.0, 9.0, -7.5, 7.5, 16.2, 16.7, "Awning_White", top=True, bottom=False)
    # Parapet
    mb.roof_box_parapet(-9.0, 9.0, -7.5, 7.5, H - 0.3, 0.9, 0.5, "Awning_White", "Trim")

    lit = {(0,0,"f"), (1,2,"f"), (2,1,"f"), (3,0,"f"), (4,2,"f"), (1,1,"b"), (3,2,"b"), (2,0,"l"), (4,1,"r")}
    add_wall_bands(mb, -8.8, 8.8, -7.3, 7.3, 3.3, 5, 3.3, 1.65, lit, offset=0.05)

    # Roof: 3 bold tilted solar panel rows facing -Y (front) + stair hut
    add_solar_row(mb, -7.4, 1.8, -5.2, -2.8, H, 1.35)
    add_solar_row(mb, -7.4, 1.8, -1.2, 1.2, H, 1.35)
    add_solar_row(mb, -7.4, 1.8, 2.8, 5.2, H, 1.35)
    # Stair hut + AC
    mb.box(3.2, 7.6, 1.6, 6.2, H, H + 2.8, "Wall_Teal", bottom=False, top_mat="Trim")
    add_ac_unit(mb, 5.4, -2.8, H, 3.2, 2.8, 1.3)

    return mb.build_object()


# ---------------------------------------------------------------------------
# 3. Office_08F — 18 x 15 x 26.4 m (slate blue + helipad roof)
# ---------------------------------------------------------------------------
def build_Office_08F():
    mb = MeshBuilder("Office_08F")
    H = 26.4
    # Exact 18x15 plinth + body (8 mats max); front recessed 0.05 so ground windows stay inside -7.5
    mb.box(-9.0, 9.0, -7.45, 7.5, 0.0, 3.3, "Roof_Dark", top=True, bottom=False)
    mb.window_strip_h(-6.8, -1.0, -7.45, 0.6, 2.5, "front", "Window_Lit", 0.04)
    mb.window_strip_h(1.0, 6.8, -7.45, 0.6, 2.5, "front", "Window", 0.04)
    mb.box(-8.8, 8.8, -7.3, 7.3, 3.3, H, "Wall_Slate", top=True, bottom=False, top_mat="Roof_Dark")
    # Parapet reaching ±9, ±7.5
    mb.roof_box_parapet(-9.0, 9.0, -7.5, 7.5, H - 0.35, 1.0, 0.55, "Wall_Slate", "Metal_Grey")

    # Ribbon windows (7 upper floors, combine pairs visually for super clean low-poly)
    lit = {(0,1,"f"), (1,0,"f"), (2,2,"f"), (3,1,"f"), (4,0,"f"), (5,2,"f"), (6,1,"f"),
           (1,1,"b"), (3,0,"b"), (5,2,"b"), (2,0,"l"), (4,1,"r")}
    add_wall_bands(mb, -8.8, 8.8, -7.3, 7.3, 3.3, 7, 3.3, 1.55, lit, offset=0.05)

    # Helipad centerpiece (octagonal yellow-rimmed pad with bold white H)
    hx, hy = -0.8, 0.0
    mb.prism(hx, hy, H, H + 0.35, 5.4, 8, "Accent_Yellow", top=True, bottom=False, top_mat="Roof_Dark")
    mb.prism(hx, hy, H + 0.35, H + 0.41, 4.4, 8, "Accent_Yellow", top=True, bottom=False, top_mat="Roof_Dark")
    # Bold H letter (3 quads)
    hz = H + 0.45
    mb.quad((hx - 1.55, hy - 1.9, hz), (hx - 0.85, hy - 1.9, hz), (hx - 0.85, hy + 1.9, hz), (hx - 1.55, hy + 1.9, hz), "Awning_White")
    mb.quad((hx + 0.85, hy - 1.9, hz), (hx + 1.55, hy - 1.9, hz), (hx + 1.55, hy + 1.9, hz), (hx + 0.85, hy + 1.9, hz), "Awning_White")
    mb.quad((hx - 0.85, hy - 0.38, hz), (hx + 0.85, hy - 0.38, hz), (hx + 0.85, hy + 0.38, hz), (hx - 0.85, hy + 0.38, hz), "Awning_White")

    # Small stair access hut on corner + beacon
    mb.box(5.2, 8.2, 3.8, 6.6, H, H + 2.4, "Metal_Grey", bottom=False, top_mat="Roof_Dark")
    mb.box(6.2, 7.2, 4.6, 5.6, H + 2.4, H + 3.4, "Sign_Lit", bottom=False)

    return mb.build_object()


# ---------------------------------------------------------------------------
# 4. Office_11F — 18 x 15 x 36.3 m (sandstone stepped setback + water tank)
# ---------------------------------------------------------------------------
def build_Office_11F():
    mb = MeshBuilder("Office_11F")
    H = 36.3
    # Lower 8 floors (26.4 m), exact 18x15 base
    mb.box(-9.0, 9.0, -7.5, 7.5, 0.0, 3.3, "Trim", top=True, bottom=False)
    mb.box(-8.8, 8.8, -7.3, 7.3, 3.3, 26.4, "Wall_Sand", top=True, bottom=False, top_mat="Roof_Light")
    mb.roof_box_parapet(-9.0, 9.0, -7.5, 7.5, 26.1, 0.8, 0.5, "Wall_Sand", "Trim")
    # Upper 3-floor stepped setback (26.4 -> 36.3 m)
    mb.box(-6.8, 6.8, -5.6, 5.6, 26.4, H, "Wall_Sand", top=True, bottom=False, top_mat="Roof_Light")
    mb.roof_box_parapet(-7.0, 7.0, -5.8, 5.8, H - 0.3, 0.85, 0.45, "Roof_Light", "Trim")
    # Glowing crown accent bar on front face of setback (no text)
    mb.window_strip_h(-4.8, 4.8, -5.6, H - 1.4, H - 0.4, "front", "Sign_Lit", 0.06)

    # Lower ribbon windows (grouped as crisp horizontal bands every floor)
    for f in range(1, 8):
        z0 = f * 3.3 + 0.9
        z1 = z0 + 1.5
        m_f = "Window_Lit" if f in (2, 4, 6) else "Window"
        m_b = "Window_Lit" if f in (3, 5) else "Window"
        mb.window_strip_h(-7.8, 7.8, -7.3, z0, z1, "front", m_f, 0.05)
        mb.window_strip_h(-7.8, 7.8, 7.3, z0, z1, "back", m_b, 0.05)
        mb.window_strip_side(-8.8, -6.2, 6.2, z0, z1, "left", "Window", 0.05)
        mb.window_strip_side(8.8, -6.2, 6.2, z0, z1, "right", m_f if f == 4 else "Window", 0.05)

    # Upper setback windows
    for f in range(8, 10):
        z0 = f * 3.3 + 0.9
        z1 = z0 + 1.45
        m = "Window_Lit" if f == 9 else "Window"
        mb.window_strip_h(-5.8, 5.8, -5.6, z0, z1, "front", m, 0.05)
        mb.window_strip_h(-5.8, 5.8, 5.6, z0, z1, "back", "Window", 0.05)

    # Roof landmark: chunky octagonal water tank on steel base + AC unit (max Z = H + 3.9)
    mb.box(-4.2, -0.6, -2.6, 1.0, H, H + 1.3, "Metal_Grey", bottom=False)
    mb.prism(-2.4, -0.8, H + 1.3, H + 3.6, 1.9, 8, "Water_Tank", top=True, bottom=False, top_mat="Trim")
    add_ac_unit(mb, 3.2, 1.4, H, 3.4, 2.6, 1.35)
    mb.box(1.4, 5.2, -4.4, -1.6, H, H + 2.0, "Wall_Sand", bottom=False, top_mat="Roof_Light")

    return mb.build_object()


# ---------------------------------------------------------------------------
# 5. Office_15F — 18 x 15 x 49.5 m (double setback flagship skyscraper)
# ---------------------------------------------------------------------------
def build_Office_15F():
    mb = MeshBuilder("Office_15F")
    H = 49.5
    # Podium (0..6.6 m) exact 18x15; front recessed 0.05 so window stays flush at -7.50
    mb.box(-9.0, 9.0, -7.45, 7.5, 0.0, 6.6, "Trim", top=True, bottom=False, top_mat="Roof_Light")
    mb.window_strip_h(-7.2, 7.2, -7.45, 0.8, 5.2, "front", "Window_Lit", 0.05)
    # Mid tower (6.6..33.0 m)
    mb.box(-8.2, 8.2, -6.7, 6.7, 6.6, 33.0, "Wall_Charcoal", top=True, bottom=False, top_mat="Roof_Light")
    # Upper tower setback (33.0..49.5 m)
    mb.box(-6.2, 6.2, -5.2, 5.2, 33.0, H, "Wall_Charcoal", top=True, bottom=False, top_mat="Roof_Dark")
    # Parapet crown
    mb.roof_box_parapet(-6.4, 6.4, -5.4, 5.4, H - 0.35, 1.0, 0.45, "Metal_Grey", "Sign_Lit")

    # Tall glass curtain strips (vertical modern look keeps tris super low!)
    for ix, x0 in enumerate([-7.2, -2.0, 3.2]):
        x1 = x0 + 4.0
        m = "Window_Lit" if ix == 1 else "Window"
        mb.window_strip_h(x0, x1, -6.7, 8.0, 31.6, "front", m, 0.05)
        mb.window_strip_h(x0, x1, 6.7, 8.0, 31.6, "back", "Window", 0.05)
    # Horizontal mid divider strips
    for z in (13.2, 19.8, 26.4):
        mb.box(-8.3, 8.3, -6.8, 6.8, z, z + 0.45, "Metal_Grey", top=False, bottom=False)

    # Upper curtain strips + horizontal spandrel bands for visual richness
    mb.window_strip_h(-5.0, 5.0, -5.2, 34.4, 47.6, "front", "Window", 0.05)
    mb.window_strip_h(-5.0, 5.0, 5.2, 34.4, 47.6, "back", "Window_Lit", 0.05)
    mb.window_strip_side(-6.2, -4.0, 4.0, 34.4, 47.6, "left", "Window", 0.05)
    mb.window_strip_side(6.2, -4.0, 4.0, 34.4, 47.6, "right", "Window_Lit", 0.05)
    for z in (38.8, 43.2):
        mb.box(-6.3, 6.3, -5.3, 5.3, z, z + 0.4, "Metal_Grey", top=False, bottom=False)

    # Crown penthouse + compact mast (<= 4.0 m above H -> max 53.5 m)
    mb.box(-3.6, 3.6, -2.8, 3.2, H, H + 2.5, "Wall_Charcoal", bottom=False, top_mat="Metal_Grey")
    mb.box(-0.35, 0.35, -0.35, 0.35, H + 2.5, H + 3.9, "Sign_Lit", bottom=False)
    add_ac_unit(mb, -4.2, 1.0, H, 2.4, 2.0, 1.1)

    return mb.build_object()


# ---------------------------------------------------------------------------
# 6. Apartment_05F — 18 x 15 x 16.5 m (balconies + roof garden)
# ---------------------------------------------------------------------------
def build_Apartment_05F():
    mb = MeshBuilder("Apartment_05F")
    H = 16.5
    # Core recessed by 1.2 m on front (-Y), 0.6 m on sides, 0.05 on back so total hits EXACT ±9.0, ±7.5
    mb.box(-8.4, 8.4, -6.3, 7.45, 0.0, H, "Wall_Cream", top=True, bottom=False, top_mat="Roof_Light")
    # Parapet on exact core footprint (front parapet goes to -6.3, base plinth hits ±9, -7.5)
    mb.box(-9.0, 9.0, -7.5, -6.3, 0.0, 0.5, "Trim", top=True, bottom=False)
    mb.box(-9.0, -8.4, -7.5, 7.5, 0.0, 0.5, "Trim", top=True, bottom=False)
    mb.box(8.4, 9.0, -7.5, 7.5, 0.0, 0.5, "Trim", top=True, bottom=False)

    # Front projecting balconies on floors 2..5 (extending right out to Y = -7.5)
    for f in range(1, 5):
        z_floor = f * 3.3
        # Left balcony
        mb.box(-7.6, -1.6, -7.5, -6.3, z_floor, z_floor + 0.35, "Wall_Brick", top=True, bottom=False)
        mb.box(-7.6, -1.6, -7.5, -7.25, z_floor + 0.35, z_floor + 1.15, "Trim", top=True, bottom=False)
        # Right balcony
        mb.box(1.6, 7.6, -7.5, -6.3, z_floor, z_floor + 0.35, "Wall_Brick", top=True, bottom=False)
        mb.box(1.6, 7.6, -7.5, -7.25, z_floor + 0.35, z_floor + 1.15, "Trim", top=True, bottom=False)
        # Front sliding glass doors
        mb.window_strip_h(-6.8, -2.4, -6.3, z_floor + 0.35, z_floor + 2.4, "front", "Window_Lit" if f in (2,4) else "Window", 0.05)
        mb.window_strip_h(2.4, 6.8, -6.3, z_floor + 0.35, z_floor + 2.4, "front", "Window_Lit" if f == 3 else "Window", 0.05)
        # Back windows
        mb.window_strip_h(-6.4, 6.4, 7.45, z_floor + 0.9, z_floor + 2.3, "back", "Window", 0.05)

    # Ground lobby entrance
    mb.window_strip_h(-2.2, 2.2, -6.3, 0.4, 2.8, "front", "Window_Lit", 0.05)

    # Roof garden: wooden deck + 3 chunky green planter beds + stair hut
    mb.roof_box_parapet(-8.4, 8.4, -6.3, 7.5, H - 0.25, 0.8, 0.45, "Wall_Cream", "Wall_Brick")
    mb.quad((-6.8, -4.8, H + 0.05), (6.8, -4.8, H + 0.05), (6.8, 2.2, H + 0.05), (-6.8, 2.2, H + 0.05), "Wood_Deck")
    # Planter beds + lush low-poly shrub/hedge blocks
    mb.box(-6.8, -2.0, -4.8, -2.6, H, H + 0.7, "Wall_Brick", top_mat="Garden_Green", bottom=False)
    mb.box(-6.4, -2.4, -4.4, -3.0, H + 0.7, H + 1.45, "Garden_Green", bottom=False)
    mb.box(2.0, 6.8, -4.8, -2.6, H, H + 0.7, "Wall_Brick", top_mat="Garden_Green", bottom=False)
    mb.box(2.6, 6.2, -4.3, -3.1, H + 0.7, H + 1.65, "Garden_Green", bottom=False)
    mb.box(-7.2, 1.2, 3.0, 5.8, H, H + 0.7, "Wall_Brick", top_mat="Garden_Green", bottom=False)
    # Stair hut
    mb.box(3.2, 7.4, 2.6, 6.4, H, H + 2.6, "Wall_Brick", bottom=False, top_mat="Trim")

    return mb.build_object()


# ---------------------------------------------------------------------------
# 7. Apartment_08F — 18 x 15 x 26.4 m (coral/cream balconies + solar/garden roof)
# ---------------------------------------------------------------------------
def build_Apartment_08F():
    mb = MeshBuilder("Apartment_08F")
    H = 26.4
    # Core recessed on front/sides so balconies hit EXACT ±9.0, ±7.5
    mb.box(-8.5, 8.5, -6.4, 7.5, 0.0, H, "Wall_Coral", top=True, bottom=False, top_mat="Roof_Light")
    # Base plinth hits exact ±9.0, ±7.5
    mb.box(-9.0, 9.0, -7.5, -6.4, 0.0, 0.6, "Trim", top=True, bottom=False)
    mb.box(-9.0, -8.5, -7.5, 7.5, 0.0, 0.6, "Trim", top=True, bottom=False)
    mb.box(8.5, 9.0, -7.5, 7.5, 0.0, 0.6, "Trim", top=True, bottom=False)

    # Cream center vertical accent strip
    mb.box(-2.0, 2.0, -6.45, -6.2, 0.6, H, "Wall_Cream", top=False, bottom=False)

    # Staggered chunky balconies on floors 2..8 (merged every floor for clean look, low tris)
    for f in range(1, 8):
        z0 = f * 3.3
        # Alternate wide balcony slabs to keep silhouette lively
        if f % 2 == 1:
            mb.box(-8.0, -2.2, -7.5, -6.4, z0, z0 + 0.45, "Wall_Cream", top=True, bottom=False)
            mb.box(2.2, 8.0, -7.5, -6.4, z0, z0 + 0.45, "Wall_Cream", top=True, bottom=False)
            m_l = "Window_Lit" if f in (1, 5) else "Window"
            mb.window_strip_h(-7.4, -2.8, -6.4, z0 + 0.5, z0 + 2.3, "front", m_l, 0.05)
            mb.window_strip_h(2.8, 7.4, -6.4, z0 + 0.5, z0 + 2.3, "front", "Window", 0.05)
        else:
            mb.box(-8.0, 8.0, -7.5, -6.4, z0, z0 + 0.45, "Wall_Cream", top=True, bottom=False)
            mb.window_strip_h(-7.0, -2.6, -6.4, z0 + 0.5, z0 + 2.3, "front", "Window", 0.05)
            mb.window_strip_h(2.6, 7.0, -6.4, z0 + 0.5, z0 + 2.3, "front", "Window_Lit" if f == 4 else "Window", 0.05)

    # Side accent windows (combined tall strip)
    mb.window_strip_side(-8.5, -3.5, 3.5, 4.0, H - 2.0, "left", "Window", 0.05)
    mb.window_strip_side(8.5, -3.5, 3.5, 4.0, H - 2.0, "right", "Window", 0.05)

    # Roof: stair hut + solar row + garden planter box (8 mats max)
    mb.roof_box_parapet(-8.5, 8.5, -6.4, 7.5, H - 0.3, 0.85, 0.45, "Wall_Cream", "Trim")
    mb.box(-7.0, -2.8, 2.2, 6.2, H, H + 2.7, "Wall_Coral", bottom=False, top_mat="Trim")
    mb.sloped_quad(-1.2, 7.0, -4.8, -2.2, H + 0.25, H + 1.3, "Solar_Blue", thickness=0.0)
    mb.quad((-0.9, -2.2, H), (6.7, -2.2, H), (6.7, -2.2, H + 1.3), (-0.9, -2.2, H + 1.3), "Trim")
    mb.box(-7.0, 0.0, -4.8, -1.6, H, H + 0.65, "Wall_Cream", top_mat="Garden_Green", bottom=False)
    add_ac_unit(mb, 4.2, 3.4, H, 3.2, 2.4, 1.25, mat_body="Wall_Cream", mat_top="Trim")

    return mb.build_object()


# ---------------------------------------------------------------------------
# 8. Shops_03F — 18 x 15 x 9.9 m (butter yellow + colourful awnings + sign)
# ---------------------------------------------------------------------------
def build_Shops_03F():
    mb = MeshBuilder("Shops_03F")
    H = 9.9
    # Main building recessed on front by 1.8 m (awnings hit EXACT Y = -7.5) and back by 0.05 m (windows hit Y = 7.5)
    mb.box(-9.0, 9.0, -5.7, 7.45, 0.0, H, "Wall_Butter", top=True, bottom=False, top_mat="Roof_Dark")
    # Sidewing/plinth edge at Y = -7.5 for exact footprint? Awning front edge will be at -7.5!
    # Three bright striped sloped awnings along front ground floor (orange, teal, orange) — 8 mats max
    awnings = [
        (-8.9, -3.1, "Awning_Orange"),
        (-2.9,  2.9, "Awning_Teal"),
        ( 3.1,  8.9, "Awning_Orange"),
    ]
    for x0, x1, mat_a in awnings:
        # 2 stripes per shopfront so total triangles stay super low
        xm = (x0 + x1) * 0.5
        mb.sloped_quad(x0, xm, -7.5, -5.7, 2.9, 4.0, mat_a, thickness=0.25)
        mb.sloped_quad(xm, x1, -7.5, -5.7, 2.9, 4.0, "Awning_White", thickness=0.25)
        # Bright glowing storefront window underneath
        mb.window_strip_h(x0 + 0.45, x1 - 0.45, -5.7, 0.45, 2.75, "front", "Window_Lit", 0.05)

    # Upper floors ribbon windows
    for f in (1, 2):
        z0 = f * 3.3 + 0.85
        z1 = z0 + 1.55
        mb.window_strip_h(-7.6, -1.0, -5.7, z0, z1, "front", "Window_Lit" if f == 1 else "Window", 0.05)
        mb.window_strip_h(1.0, 7.6, -5.7, z0, z1, "front", "Window", 0.05)
        mb.window_strip_h(-7.6, 7.6, 7.45, z0, z1, "back", "Window", 0.05)

    # Roof parapet + glowing abstract Sign_Lit bar + big AC units
    mb.roof_box_parapet(-9.0, 9.0, -5.7, 7.5, H - 0.25, 0.85, 0.45, "Wall_Butter", "Roof_Dark")
    # Rooftop sign panel (simple abstract colour blocks, no text)
    mb.box(-5.5, 5.5, -5.2, -4.5, H + 0.6, H + 2.6, "Roof_Dark", bottom=False)
    mb.window_strip_h(-5.0, -0.5, -5.2, H + 0.9, H + 2.3, "front", "Sign_Lit", 0.05)
    mb.window_strip_h(0.2, 5.0, -5.2, H + 0.9, H + 2.3, "front", "Awning_Orange", 0.05)

    add_ac_unit(mb, -4.2, 1.5, H, 3.0, 2.4, 1.3, mat_body="Awning_White", mat_top="Roof_Dark")
    add_ac_unit(mb, 2.6, 2.2, H, 3.4, 2.6, 1.45, mat_body="Awning_White", mat_top="Roof_Dark")

    return mb.build_object()


# ---------------------------------------------------------------------------
# 9. Parking_04F — 18 x 15 x 13.2 m (open top deck, ramps, painted bays)
# ---------------------------------------------------------------------------
def build_Parking_04F():
    mb = MeshBuilder("Parking_04F")
    H = 13.2
    # Concrete base core slightly recessed by 0.05 so dark open deck bands hit EXACT ±9.0, ±7.5
    mb.box(-8.95, 8.95, -7.45, 7.45, 0.0, H, "Wall_Concrete", top=True, bottom=False, top_mat="Roof_Dark")
    # Dark open deck bands on all 4 sides (3 bands for levels 1,2,3)
    for f in range(3):
        z0 = f * 3.3 + 1.05
        z1 = z0 + 1.85
        mb.window_strip_h(-8.2, 8.2, -7.45, z0, z1, "front", "Trim", 0.05)
        mb.window_strip_h(-8.2, 8.2, 7.45, z0, z1, "back", "Trim", 0.05)
        mb.window_strip_side(-8.95, -6.7, 6.7, z0, z1, "left", "Trim", 0.05)
        mb.window_strip_side(8.95, -6.7, 6.7, z0, z1, "right", "Trim", 0.05)

    # Safety yellow stripe band below top parapet
    mb.box(-9.0, 9.0, -7.5, 7.5, H - 0.55, H - 0.05, "Accent_Yellow", top=False, bottom=False)
    # Front entry arch/portal frame on ground
    mb.window_strip_h(-3.2, 3.2, -7.45, 0.0, 2.8, "front", "Trim", 0.05)
    mb.box(-4.2, 4.2, -7.5, -6.6, 2.8, 3.4, "Accent_Yellow", top=True, bottom=False)

    # Open top deck parapet
    mb.roof_box_parapet(-9.0, 9.0, -7.5, 7.5, H, 1.0, 0.55, "Wall_Concrete", "Trim")

    # Painted white parking bay lines on top deck (front row & back row)
    z_line = H + 0.04
    for x in (-6.0, -3.2, -0.4, 2.4, 5.2):
        # Front bays
        mb.quad((x - 0.14, -6.4, z_line), (x + 0.14, -6.4, z_line), (x + 0.14, -2.5, z_line), (x - 0.14, -2.5, z_line), "Bay_Line")
        # Back bays (skip ramp zone x > 1.0)
        if x < 1.0:
            mb.quad((x - 0.14, 2.5, z_line), (x + 0.14, 2.5, z_line), (x + 0.14, 6.4, z_line), (x - 0.14, 6.4, z_line), "Bay_Line")

    # Central ramp structure descending/rising on right-back of top deck
    mb.sloped_quad(1.8, 6.8, -0.4, 5.8, H + 0.05, H + 2.1, "Roof_Dark", thickness=0.0)
    mb.box(1.6, 2.0, -0.4, 5.8, H, H + 2.3, "Accent_Yellow", bottom=False)
    mb.box(6.6, 7.0, -0.4, 5.8, H, H + 2.3, "Accent_Yellow", bottom=False)

    # Elevator/stair tower on corner with glowing P beacon (no text, just Sign_Lit panel)
    mb.box(-8.2, -5.0, 3.2, 6.6, H, H + 3.4, "Wall_Concrete", bottom=False, top_mat="Trim")
    mb.window_strip_h(-7.6, -5.6, 3.2, H + 1.5, H + 2.9, "front", "Sign_Lit", 0.05)

    return mb.build_object()


BUILDERS = [
    ("Office_04F", build_Office_04F, 13.2),
    ("Office_06F", build_Office_06F, 19.8),
    ("Office_08F", build_Office_08F, 26.4),
    ("Office_11F", build_Office_11F, 36.3),
    ("Office_15F", build_Office_15F, 49.5),
    ("Apartment_05F", build_Apartment_05F, 16.5),
    ("Apartment_08F", build_Apartment_08F, 26.4),
    ("Shops_03F", build_Shops_03F, 9.9),
    ("Parking_04F", build_Parking_04F, 13.2),
]


def export_model(obj, filepath):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format='GLB',
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials='EXPORT',
    )


def validate_glb(filepath, expected_roof_h):
    reset_scene()
    bpy.ops.import_scene.gltf(filepath=filepath)
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    cams = [o for o in bpy.data.objects if o.type == 'CAMERA']
    lights = [o for o in bpy.data.objects if o.type == 'LIGHT']
    arms = [o for o in bpy.data.objects if o.type == 'ARMATURE']
    tris = 0
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    mats = set()
    bad_em = []
    for o in meshes:
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
        for v in o.bound_box:
            wv = o.matrix_world @ Vector(v)
            mins.x = min(mins.x, wv.x); mins.y = min(mins.y, wv.y); mins.z = min(mins.z, wv.z)
            maxs.x = max(maxs.x, wv.x); maxs.y = max(maxs.y, wv.y); maxs.z = max(maxs.z, wv.z)
        for m in o.data.materials:
            if m:
                mats.add(m)
                bsdf = m.node_tree.nodes.get("Principled BSDF") if m.node_tree else None
                if bsdf:
                    es = bsdf.inputs["Emission Strength"].default_value
                    if m.name not in ("Window_Lit", "Sign_Lit") and es > 0.001:
                        bad_em.append((m.name, es))
    size = maxs - mins
    errors = []
    if len(meshes) != 1:
        errors.append(f"mesh count {len(meshes)} != 1")
    if cams or lights or arms:
        errors.append(f"extras: cam={len(cams)} light={len(lights)} arm={len(arms)}")
    if tris > 400:
        errors.append(f"tris {tris} > 400")
    if len(mats) > 8:
        errors.append(f"materials {len(mats)} > 8")
    if abs(size.x - 18.0) > 0.05 or abs(size.y - 15.0) > 0.05:
        errors.append(f"footprint {size.x:.2f}x{size.y:.2f} != 18x15")
    if abs(mins.z) > 0.02:
        errors.append(f"min.z {mins.z:.3f} != 0")
    if maxs.z > expected_roof_h + 4.05:
        errors.append(f"max.z {maxs.z:.2f} > roof {expected_roof_h}+4")
    if bad_em:
        errors.append(f"unexpected emission: {bad_em}")
    return {
        "tris": tris,
        "mats": len(mats),
        "size": (size.x, size.y, size.z),
        "mins": (mins.x, mins.y, mins.z),
        "maxs": (maxs.x, maxs.y, maxs.z),
        "errors": errors,
    }


def render_preview(results):
    reset_scene()
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_EEVEE'
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = 'Standard'

    # Bright daylight sky world
    world = bpy.data.worlds.new("Sky")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.58, 0.74, 0.92, 1.0)
    bg.inputs["Strength"].default_value = 0.55

    # Ground plane
    bpy.ops.mesh.primitive_plane_add(size=800, location=(0, 0, -0.02))
    ground = bpy.context.active_object
    gm = bpy.data.materials.new("Ground")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.36, 0.39, 0.43, 1.0)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.95
    ground.data.materials.append(gm)

    # Load all 9 City GLBs + reference House_Suburban in a clean row
    spacing = 24.0
    items = [os.path.join(OUT_GLB_DIR, f"{name}.glb") for name, _, _ in BUILDERS]
    items.append(REF_HOUSE_GLB)
    n = len(items)
    x_start = -((n - 1) * spacing) * 0.5

    for idx, p in enumerate(items):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=p)
        added = [o for o in bpy.data.objects if o not in before]
        tx = x_start + idx * spacing
        keep = []
        for o in added:
            if "Col" in o.name or "convcolonly" in o.name.lower():
                bpy.data.objects.remove(o, do_unlink=True)
            else:
                keep.append(o)
        for o in keep:
            if o.parent is None:
                o.location.x += tx

    # Sun + fill light (balanced so cream/yellow/lit windows read richly without clipping)
    sun_data = bpy.data.lights.new("Sun", type='SUN')
    sun_data.energy = 2.0
    sun_data.color = (1.0, 0.96, 0.90)
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = (math.radians(48), math.radians(-18), math.radians(32))
    scene.collection.objects.link(sun)

    # Camera ~50 degrees above horizon looking at the front (-Y) faces and roofs
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 35.0
    cam = bpy.data.objects.new("Cam", cam_data)
    target = Vector((0.0, 0.0, 14.0))
    dist = 285.0
    elev = math.radians(50.0)
    cam.location = Vector((target.x, -dist * math.cos(elev), target.z + dist * math.sin(elev)))
    direction = target - cam.location
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam

    scene.render.filepath = PREVIEW_PATH
    bpy.ops.render.render(write_still=True)


def main():
    reset_scene()
    built = []
    for name, fn, roof_h in BUILDERS:
        obj = fn()
        glb_path = os.path.join(OUT_GLB_DIR, f"{name}.glb")
        export_model(obj, glb_path)
        built.append((name, obj, glb_path, roof_h))

    # Arrange models in a row inside city_kit.blend for easy human inspection
    for i, (name, obj, _, _) in enumerate(built):
        obj.location.x = (i - 4) * 24.0
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)

    # Validate every exported GLB in a clean empty scene
    results = []
    all_ok = True
    print("\n================ CITY GLB VALIDATION ================")
    for name, _, glb_path, roof_h in built:
        r = validate_glb(glb_path, roof_h)
        results.append((name, r))
        status = "OK" if not r["errors"] else "FAIL: " + "; ".join(r["errors"])
        if r["errors"]:
            all_ok = False
        sx, sy, sz = r["size"]
        print(f"City/{name:14s} | {r['tris']:3d} tris | {r['mats']} mats | {sx:5.2f}x{sy:5.2f}x{sz:5.2f} m | {status}")
    print("=====================================================\n")

    # Render preview
    render_preview(results)
    print(f"Preview rendered: {PREVIEW_PATH}")

    # Write progress.md
    lines = ["# DriftLine Map Kit Progress\n\n"]
    lines.append("Model | Status | Triangles | Size (X x Y x Z m)\n")
    lines.append("---|---|---|---\n")
    for name, r in results:
        sx, sy, sz = r["size"]
        st = "done" if not r["errors"] else "needs-fix"
        lines.append(f"City/{name} | {st} | {r['tris']} | {sx:.2f} x {sy:.2f} x {sz:.2f} m\n")
    with open(PROGRESS_PATH, "w", encoding="utf-8") as f:
        f.writelines(lines)
    print(f"Progress written: {PROGRESS_PATH}")

    if not all_ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
