"""Tactical Armored SWAT Vehicle (Heat 3 roadblocks) — Blender 5.x bpy."""
import math
import os
import sys
import bpy

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "cars"))
from car_builder import MeshBuilder, make_materials, build_wheel, tri_count


def build_swat():
    repo_root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
    glb_path = os.path.join(repo_root, "assets", "models", "vehicles", "Car_Police_SWAT.glb")
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = {
        "paint_hex": "1A202B",
        "paint_metallic": 0.25,
        "paint_roughness": 0.58,
        "trim_hex": "111317",
        "rim_hex": "3A3F48",
        "rim_metallic": 0.55,
        "rim_roughness": 0.42,
        "wheel_r": 0.52,
        "rim_r": 0.30,
        "tire_w": 0.32,
        "wheel_sides": 14,
        "wheel_style": "steel_hubcap",
        "coat_weight": 0.2,
    }
    mats = make_materials("SWAT", spec)
    mat_order = ["Paint_SWAT", "Car_Glass", "Trim", "Grille_Dark", "Rim", "Head_Lamp", "Tail_Lamp"]
    mb = MeshBuilder(mat_order)

    # Lower armored chassis & ram bumper
    mb.add_box((0.0, 0.0, 0.78), (2.28, 5.75, 0.68), "Trim", mirror_x=False)
    mb.add_box((0.0, -3.02, 0.66), (2.42, 0.34, 0.48), "Trim", mirror_x=False)
    mb.add_box((0.0, -3.22, 0.56), (1.72, 0.14, 0.34), "Grille_Dark", mirror_x=False)
    # Sculpted sloped armored nose & tactical tapered crew cabin
    mb.add_tapered_box(
        [(-1.08, -1.24, 1.05), (1.08, -1.24, 1.05), (1.04, -1.24, 1.62), (-1.04, -1.24, 1.62)],
        [(-1.04, -2.88, 1.02), (1.04, -2.88, 1.02), (0.98, -2.84, 1.50), (-0.98, -2.84, 1.50)],
        "Paint_SWAT", mirror_x=False,
    )
    mb.add_tapered_box(
        [(-1.16, 2.76, 1.02), (1.16, 2.76, 1.02), (1.08, 2.74, 2.46), (-1.08, 2.74, 2.46)],
        [(-1.16, -1.52, 1.02), (1.16, -1.52, 1.02), (1.06, -1.42, 2.46), (-1.06, -1.42, 2.46)],
        "Paint_SWAT", mirror_x=False,
    )
    # Heavy fender flares over wheel wells
    for wy in (-1.85, 1.65):
        mb.add_box((1.19, wy, 0.76), (0.14, 1.18, 0.62), "Trim")
    # Sloped ballistic windshield & narrow armored side gun slits
    mb.add_box((0.0, -1.68, 1.88), (1.92, 0.18, 0.52), "Car_Glass", rot_euler=(0.35, 0.0, 0.0), mirror_x=False)
    mb.add_box((1.17, -0.35, 1.86), (0.04, 1.15, 0.34), "Car_Glass")
    for wy in (0.65, 1.55, 2.30):
        mb.add_box((1.17, wy, 1.88), (0.04, 0.56, 0.24), "Car_Glass")
    # Armored rear doors + twin lamps
    mb.add_box((0.0, 2.79, 1.65), (1.72, 0.06, 1.38), "Trim", mirror_x=False)
    mb.add_box((0.88, -2.90, 0.96), (0.34, 0.08, 0.20), "Head_Lamp")
    mb.add_box((0.92, 2.81, 1.02), (0.28, 0.08, 0.32), "Tail_Lamp")
    # Roof hatch + tactical rail bar
    mb.add_box((0.0, 0.45, 2.51), (0.85, 0.85, 0.12), "Trim", mirror_x=False)
    mb.add_box((0.82, 0.65, 2.52), (0.06, 3.60, 0.09), "Trim")
    # Front grille armor slats
    mb.add_box((0.0, -2.90, 1.24), (1.28, 0.08, 0.38), "Grille_Dark", mirror_x=False)
    for gz in (1.16, 1.24, 1.32):
        mb.add_box((0.0, -2.94, gz), (1.22, 0.04, 0.03), "Rim", mirror_x=False)

    body = mb.to_object("Body", mats)
    wz = spec["wheel_r"] * math.cos(math.pi / spec["wheel_sides"])
    wheels = [
        build_wheel("Wheel_FL", ( 1.08, -1.85, wz), True, mats, spec),
        build_wheel("Wheel_FR", (-1.08, -1.85, wz), False, mats, spec),
        build_wheel("Wheel_RL", ( 1.08,  1.65, wz), True, mats, spec),
        build_wheel("Wheel_RR", (-1.08,  1.65, wz), False, mats, spec),
    ]
    all_objs = [body] + wheels
    print(f"SWAT: body={tri_count(body)} total={sum(tri_count(o) for o in all_objs)}")
    bpy.ops.object.select_all(action="DESELECT")
    for o in all_objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=glb_path, export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_materials="EXPORT",
    )


if __name__ == "__main__":
    build_swat()
