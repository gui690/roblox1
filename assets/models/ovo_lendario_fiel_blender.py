# Ovo Lendário FIEL ao modelo baixado: "Dragon Egg (Scales)" (Blend Swap 93273), CC0.
# A escultura tem ~1 milhão de triângulos: o Roblox aceita no máximo 20 mil por peça, então ela é
# reduzida (decimate que preserva a forma, sem facetar) e dividida em 2 peças; muda só a cor.
# Uso: python ovo_lendario_fiel_blender.py -- "Dragon Egg Models.blend" <pasta>
# Peças: egg_lendario__Top / egg_lendario__Bottom (EggModels.luau pega todas as egg_lendario__*).
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix
SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
os.makedirs(OUT, exist_ok=True)
TRIS = int(os.environ.get("TRIS", "38000"))
bpy.ops.wm.open_mainfile(filepath=SRC, load_ui=False, use_scripts=False)
sc = bpy.context.scene
o = bpy.data.objects["Dragon Egg (Strength 2)"]
for x in list(sc.objects):
    if x != o:
        bpy.data.objects.remove(x)
bpy.context.view_layer.objects.active = o; o.select_set(True)
for m in list(o.modifiers):
    bpy.ops.object.modifier_apply(modifier=m.name)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
t0 = sum(len(p.vertices) - 2 for p in o.data.polygons)
d = o.modifiers.new("d", "DECIMATE"); d.ratio = TRIS / t0; d.use_collapse_triangulate = True
bpy.ops.object.modifier_apply(modifier="d")
me = o.data
zs = [v.co.z for v in me.vertices]; s = 3.0 / (max(zs) - min(zs))
xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]
me.transform(Matrix.Scale(s, 4) @ Matrix.Translation((-(max(xs) + min(xs)) / 2, -(max(ys) + min(ys)) / 2, -min(zs))))
# cor: degradê roxo (base) -> dourado (topo), com as fendas mais escuras (cavidade = vértices mais para dentro)
W = 64
img = bpy.data.images.new("ovo_grad", W, 4)
lo, mid, hi = (0.22, 0.05, 0.45), (0.85, 0.35, 0.65), (1.0, 0.72, 0.15)
row = []
for i in range(W):
    t = i / (W - 1)
    a, b, k = (lo, mid, t / 0.5) if t < 0.5 else (mid, hi, (t - 0.5) / 0.5)
    row += [a[j] + (b[j] - a[j]) * k for j in range(3)] + [1.0]
img.pixels = row * 4
mat = bpy.data.materials.new("ovo"); mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = img
bb = mat.node_tree.nodes["Principled BSDF"]; bb.inputs["Roughness"].default_value = 0.3; bb.inputs["Metallic"].default_value = 0.5
mat.node_tree.links.new(tex.outputs[0], bb.inputs["Base Color"])
me.materials.clear(); me.materials.append(mat)
uv = me.uv_layers.new().data
for p in me.polygons:
    for li in p.loop_indices:
        z = me.vertices[me.loops[li].vertex_index].co.z / 3.0
        uv[li].uv = (min(0.99, max(0.01, z ** 1.2)), 0.5)
    p.use_smooth = True
# 2 peças (cada uma <= 20 mil triângulos)
zc = sorted(p.center.z for p in me.polygons)[len(me.polygons) // 2]
parts = []
for name, keep in (("egg_lendario__Bottom", lambda f: f.calc_center_median().z < zc), ("egg_lendario__Top", lambda f: f.calc_center_median().z >= zc)):
    m2 = me.copy(); bm = bmesh.new(); bm.from_mesh(m2)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f)], context="FACES"); bm.to_mesh(m2); bm.free()
    ob = bpy.data.objects.new(name, m2); m2.name = name; sc.collection.objects.link(ob); parts.append(ob)
    t = sum(len(p.vertices) - 2 for p in m2.polygons); print("PART", name, t); assert t <= 20000
bpy.data.objects.remove(o)
bpy.ops.object.select_all(action="DESELECT")
for ob in parts:
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "ovo_lendario.glb"), export_format="GLB", use_selection=True)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.25, 0.45, 1)
sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.5; sun.rotation_euler = (0.9, 0, 0.6); sc.collection.objects.link(sun)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
cam.location = (0, -7.5, 2.6); cam.rotation_euler = (Vector((0, 0, 1.5)) - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"; sc.cycles.samples = int(os.environ.get("SAMPLES", "16")); sc.render.resolution_x = sc.render.resolution_y = 500; sc.render.resolution_percentage = 100
sc.render.filepath = os.path.join(OUT, "ovo_lendario.png"); bpy.ops.render.render(write_still=True)
