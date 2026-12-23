# Boss Serpente FIEL ao modelo baixado: "Monster Cobra" by Calore (Blend Swap 70690), CC-BY 3.0.
# Mantém a malha original (modificadores aplicados, sem decimar); muda só as cores (paleta de gelo).
# Uso: python boss_serpente_fiel_blender.py -- "Monster Cobra.blend" <pasta>
# Peças: body (corpo), Glow_body (olhos). Frente no +y do Blender.
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix
SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=SRC, load_ui=False, use_scripts=False)
sc = bpy.context.scene
o = bpy.data.objects["Cube"]
for x in list(sc.objects):
    if x.type != "CURVE" and x != o:
        bpy.data.objects.remove(x)
dg = bpy.context.evaluated_depsgraph_get()
me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
me.transform(o.matrix_world)
for x in list(sc.objects):
    bpy.data.objects.remove(x)
# ilhas: a maior é o corpo, as pequenas são os olhos
bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
isl = {}; seen = set()
for f in bm.faces:
    if f in seen:
        continue
    st = [f]; seen.add(f); grp = []
    while st:
        x = st.pop(); grp.append(x.index)
        for e in x.edges:
            for y in e.link_faces:
                if y not in seen:
                    seen.add(y); st.append(y)
    isl[len(isl)] = grp
big = max(isl.values(), key=len)
eye = {i for g in isl.values() if g is not big for i in g}
bm.free()
# cabeça = ponto mais alto; frente para +y
zs = [v.co.z for v in me.vertices]; top = max(me.vertices, key=lambda v: v.co.z).co.copy()
eyec = sum((me.vertices[i].co for p in me.polygons if p.index in eye for i in p.vertices), Vector()) / max(1, sum(len(me.polygons[i].vertices) for i in eye))
ang = math.atan2(eyec.x - top.x, eyec.y - top.y) if eye else 0
me.transform(Matrix.Rotation(ang, 4, "Z"))
zs = [v.co.z for v in me.vertices]; s = 20.0 / (max(zs) - min(zs))
me.transform(Matrix.Translation((0, 0, -min(zs) * s)) @ Matrix.Scale(s, 4))
xs = [v.co.x for v in me.vertices]; ys = [v.co.y for v in me.vertices]
me.transform(Matrix.Translation((-(max(xs) + min(xs)) / 2, -(max(ys) + min(ys)) / 2, 0)))
# paleta de gelo (textura em faixas), cada face pega a cor da região
PAL = [("dorso", (0.10, 0.30, 0.75)), ("dorso2", (0.06, 0.20, 0.55)), ("faixa", (0.03, 0.08, 0.30)),
       ("barriga", (0.80, 0.92, 1.0)), ("olho", (1, 1, 1))]
img = bpy.data.images.new("serpente_pal", len(PAL) * 4, 4)
img.pixels = [c for _y in range(4) for _n, col in PAL for c in (*col, 1.0) * 4]
mat = bpy.data.materials.new("serpente"); mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Closest"
b = mat.node_tree.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.45
mat.node_tree.links.new(tex.outputs[0], b.inputs["Base Color"])
me.materials.clear(); me.materials.append(mat)
uv = (me.uv_layers.new() if not me.uv_layers else me.uv_layers.active).data
rnd = random.Random(3)
for p in me.polygons:
    if p.index in eye:
        k = "olho"
    else:
        under = p.normal.z < -0.35 or (p.center.z > 6 and p.normal.y > 0.55)  # barriga e frente do pescoço/capuz
        band = math.sin(p.center.x * 0.9 + p.center.y * 0.9 + p.center.z * 0.7) > 0.72
        k = "barriga" if under else ("faixa" if band else "dorso")
    u = ([n for n, _ in PAL].index(k) * 4 + 2) / (len(PAL) * 4)
    for li in p.loop_indices:
        uv[li].uv = (u, 0.5)
    p.use_smooth = True
parts = []
for name, keep in (("body", lambda i: i not in eye), ("Glow_body", lambda i: i in eye)):
    m2 = me.copy(); bm = bmesh.new(); bm.from_mesh(m2); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.index)], context="FACES"); bm.to_mesh(m2); bm.free()
    ob = bpy.data.objects.new(name, m2); m2.name = name; sc.collection.objects.link(ob); parts.append(ob)
    t = sum(len(p.vertices) - 2 for p in m2.polygons); print("PART", name, t); assert t <= 20000
mn = Vector((1e9,) * 3); mx = -mn
for ob in parts:
    for v in ob.data.vertices:
        mn = Vector(map(min, mn, v.co)); mx = Vector(map(max, mx, v.co))
ctr = (mn + mx) / 2
print(f"BBOX serpente: height = {mx.z - mn.z:.2f}, center = Vector3.new({ctr.x:.2f}, {ctr.z:.2f}, {-ctr.y:.2f}) size {mx - mn}")
bpy.ops.object.select_all(action="DESELECT")
for ob in parts:
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "serpente.glb"), export_format="GLB", use_selection=True)
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.75, 1, 1)
sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.5; sun.rotation_euler = (0.9, 0, 0.6); sc.collection.objects.link(sun)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = "CYCLES"; sc.cycles.samples = int(os.environ.get("SAMPLES", "16")); sc.render.resolution_x = sc.render.resolution_y = 500; sc.render.resolution_percentage = 100
size = max(mx - mn)
for nm, d in (("frente", Vector((0.25, 1, 0.3))), ("lado", Vector((1, -0.2, 0.3)))):
    cam.location = ctr + d.normalized() * size * 1.7; cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, "serpente_" + nm + ".png"); bpy.ops.render.render(write_still=True)
