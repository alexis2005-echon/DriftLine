"""Semi-Truck with Flatbed Trailer & Spillable Timber Load — Blender 5.x bpy."""
import math
import os
import sys
import bpy

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "cars"))
from car_builder import MeshBuilder, make_materials, build_wheel, tri_count


def build_semi():
    repo_root = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
    glb_path = os.path.join(repo_root, "assets", "models", "vehicles", "Semi_Truck.glb")
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = {
        "paint_hex": "A83226",
        "paint_metallic": 0.45,
        "paint_roughness": 0.28,
        "trim_hex": "1A1D22",
        "rim_hex": "C8CDD4",
        "rim_metallic": 0.85,
        "rim_roughness": 0.24,
        "wheel_r": 0.49,
        "rim_r": 0.27,
        "tire_w": 0.30,
        "wheel_sides": 12,
        "wheel_style": "steel_hubcap",
        "coat_weight": 0.78,
    }
    mats = make_materials("Semi", spec)
    # Timber wood material
    wood = bpy.data.materials.new("Timber")
    bsdf = wood.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.34, 0.21, 0.10, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.88
    mats["Timber"] = wood

    mat_order = ["Paint_Semi", "Car_Glass", "Trim", "Grille_Dark", "Rim", "Head_Lamp", "Tail_Lamp", "Timber"]
    mb = MeshBuilder(mat_order)

    # Sculpted aero nose / hood + cab + aero roof fairing
    mb.add_tapered_box(
        [(-1.03, -4.34, 0.74), (1.03, -4.34, 0.74), (0.98, -4.34, 1.78), (-0.98, -4.34, 1.78)],
        [(-0.98, -6.16, 0.74), (0.98, -6.16, 0.74), (0.90, -6.12, 1.64), (-0.90, -6.12, 1.64)],
        "Paint_Semi", mirror_x=False,
    )
    mb.add_box((0.0, -3.55, 2.02), (2.34, 2.15, 2.08), "Paint_Semi", mirror_x=False)
    mb.add_tapered_box(
        [(-1.08, -2.55, 3.04), (1.08, -2.55, 3.04), (1.02, -2.65, 3.52), (-1.02, -2.65, 3.52)],
        [(-1.06, -4.42, 3.04), (1.06, -4.42, 3.04), (0.98, -3.85, 3.38), (-0.98, -3.85, 3.38)],
        "Paint_Semi", mirror_x=False,
    )
    # Windshield & side windows
    mb.add_box((0.0, -4.58, 2.38), (2.04, 0.14, 0.68), "Car_Glass", rot_euler=(0.14, 0.0, 0.0), mirror_x=False)
    mb.add_box((1.18, -3.95, 2.36), (0.04, 0.92, 0.62), "Car_Glass")
    # Chrome grille, bumper, dual exhaust stacks, lamps
    mb.add_box((0.0, -6.20, 1.26), (1.36, 0.08, 0.82), "Rim", mirror_x=False)
    mb.add_box((0.0, -6.26, 0.62), (2.42, 0.24, 0.36), "Rim", mirror_x=False)
    mb.add_disc((1.18, -2.52, 2.25), 1.0, 0.075, 8, "Rim", thickness=2.6)
    mb.add_box((0.88, -6.22, 0.98), (0.34, 0.08, 0.20), "Head_Lamp")
    # Long flatbed trailer chassis + timber stake bolsters
    mb.add_box((0.0, 1.70, 0.96), (2.44, 8.95, 0.26), "Trim", mirror_x=False)
    mb.add_box((0.0, 6.20, 0.72), (2.38, 0.14, 0.24), "Trim", mirror_x=False)
    mb.add_box((0.92, 6.25, 0.92), (0.38, 0.08, 0.18), "Tail_Lamp")
    mb.add_box((0.0, -2.65, 1.98), (2.38, 0.16, 1.85), "Trim", mirror_x=False)
    for sy in (-1.4, 0.8, 3.0, 5.2):
        mb.add_box((1.18, sy, 1.92), (0.09, 0.10, 1.75), "Trim")
    body = mb.to_object("Body", mats)

    # Separate removable cargo "Load" mesh (strapped timber logs)
    load_mb = MeshBuilder(mat_order)
    log_y = 1.72
    log_len = 8.40
    for row_z, xs in ((1.38, (-0.72, -0.24, 0.24, 0.72)), (1.82, (-0.48, 0.0, 0.48)), (2.22, (-0.24, 0.24))):
        for lx in xs:
            load_mb.add_disc((lx, log_y, row_z), 1.0, 0.23, 8, "Timber", thickness=log_len, mirror_x=False)
    # Two dark ratchet straps across the logs
    for sy in (-0.3, 3.8):
        load_mb.add_box((0.0, sy, 1.82), (2.06, 0.12, 1.38), "Trim", mirror_x=False)
    load_obj = load_mb.to_object("Load", mats)

    wz = spec["wheel_r"] * math.cos(math.pi / spec["wheel_sides"])
    axle_ys = (-5.20, -2.55, 4.45, 5.55)
    wheels = []
    for ai, ay in enumerate(axle_ys):
        tag = f"Wheel_F{ai}" if ai < 2 else f"Wheel_R{ai}"
        wheels.append(build_wheel(tag + "L", ( 1.08, ay, wz), True, mats, spec))
        wheels.append(build_wheel(tag + "R", (-1.08, ay, wz), False, mats, spec))

    all_objs = [body, load_obj] + wheels
    print(f"SEMI: body={tri_count(body)} load={tri_count(load_obj)} total={sum(tri_count(o) for o in all_objs)}")
    bpy.ops.object.select_all(action="DESELECT")
    for o in all_objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=glb_path, export_format="GLB", use_selection=True,
        export_yup=True, export_apply=True, export_materials="EXPORT",
    )


if __name__ == "__main__":
    build_semi()
