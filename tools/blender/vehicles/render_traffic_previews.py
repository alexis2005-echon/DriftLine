"""Contact sheet of every traf_*.glb. Run: python render_traffic_previews.py out.png [kind ...]   (pip install bpy pillow)"""
import glob
import math
import os
import sys
import tempfile
import bpy
from mathutils import Vector
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
DIR = os.environ.get("TRAF_OUT", os.path.join(HERE, "..", "..", "..", "assets", "models", "traffic"))
COLS = ["#b3261e", "#dfe3e8", "#2f5d8c", "#20242b", "#7d868f", "#c9a24a", "#2e6b4f", "#dfe3e8", "#8c3b2a"]
W, H = 560, 360


def lin(h):
    f = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(f(int(h[i:i + 2], 16) / 255) for i in (1, 3, 5)) + (1.0,)


def shot(path, colour, az, out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    sc = bpy.context.scene
    sc.render.engine, sc.cycles.samples, sc.cycles.use_denoising = "CYCLES", 24, True
    sc.render.resolution_x, sc.render.resolution_y = W, H
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.62, 0.70, 0.80, 1)
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    sun.data.energy, sun.data.angle = 3.0, 0.1
    sun.rotation_euler = (math.radians(42), math.radians(15), math.radians(az * 0.5 + 150 if az > 90 else 150))
    sc.collection.objects.link(sun)
    pts = []
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            continue
        for k in (o.data.shape_keys.key_blocks[1:] if o.data.shape_keys else []):
            k.value = 0.0
        pts += [o.matrix_world @ Vector(c) for c in o.bound_box]
        for key, c in (("HeadLamp", (1, 0.97, 0.85, 1)), ("TailLamp", (0.55, 0.01, 0.01, 1))):
            if o.name.startswith(key):
                m = bpy.data.materials.new(key)
                m.use_nodes = True
                m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = c
                o.data.materials.clear()
                o.data.materials.append(m)
    for m in bpy.data.materials:
        if m.name.startswith("Traf_Paint"):
            m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = lin(colour)
    bpy.ops.mesh.primitive_plane_add(size=200)
    g = bpy.data.materials.new("g")
    g.use_nodes = True
    g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.25, 0.26, 0.28, 1)
    bpy.context.object.data.materials.append(g)
    lo, hi = (Vector(tuple(f(p[i] for p in pts) for i in range(3))) for f in (min, max))
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    cam.data.lens = 62
    sc.collection.objects.link(cam)
    sc.camera = cam
    a, e = math.radians(az), math.radians(15)
    v = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
    cam.location = (lo + hi) / 2 + v * (hi - lo).length * 1.55
    cam.rotation_euler = (-v).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)
    return Image.open(out).convert("RGB")


def main():
    kinds = sys.argv[2:] or sorted(os.path.basename(p)[:-4] for p in glob.glob(os.path.join(DIR, "traf_*.glb")))
    tmp = os.path.join(tempfile.mkdtemp(), "v.png")
    per = 3
    sheet = Image.new("RGB", (W * 2 * per, H * math.ceil(len(kinds) / per)))
    for i, k in enumerate(kinds):
        for j, az in enumerate((-38, 142)):
            sheet.paste(shot(os.path.join(DIR, k + ".glb"), COLS[i % len(COLS)], az, tmp), ((i % per * 2 + j) * W, i // per * H))
    sheet.save(sys.argv[1])


if __name__ == "__main__":
    main()
