# Boss Serpente FIEL ao modelo baixado: "Monster Cobra" by Calore (Blend Swap 70690), CC-BY 3.0.
# Mantém a malha original (sem decimar), muda só as cores (azul-gelo). Ganha uma ESPINHA de ossos:
# a malha sai reta (o Curve modifier do arquivo original é retirado) e o cliente (BeastClient) curva
# a espinha: rastejar em S (ondulação lateral), enrolar, erguer o pescoço e dar o bote.
# Uso: python boss_serpente_fiel_blender.py -- "Monster Cobra.blend" <pasta>
# Peças: body (malha com pele, ossos S01 = ponta da cauda ... Snn = cabeça), Glow_body = olhos (rígidos).
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix
SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
os.makedirs(OUT, exist_ok=True)
NB = int(os.environ.get("OSSOS", "26"))
bpy.ops.wm.open_mainfile(filepath=SRC, load_ui=False, use_scripts=False)
sc = bpy.context.scene
o = bpy.data.objects["Cube"]
for x in list(sc.objects):
    if x.type != "CURVE" and x != o:
        bpy.data.objects.remove(x)
dg = bpy.context.evaluated_depsgraph_get()
coiled = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg); coiled.transform(o.matrix_world)
COMP = float(os.environ.get("COMPRIMENTO", "80"))  # comprimento da cobra esticada (rig, escala 1)
for m in o.modifiers:
    if m.type == "CURVE":
        m.show_viewport = False
dg = bpy.context.evaluated_depsgraph_get(); dg.update()
me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg); me.transform(o.matrix_world)
for x in list(sc.objects):
    bpy.data.objects.remove(x)
# eixo do corpo = maior extensão; cabeça = lado dos olhos (ilhas pequenas)
bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
seen = set(); isl = []
for f in bm.faces:
    if f in seen:
        continue
    st = [f]; seen.add(f); g = []
    while st:
        x = st.pop(); g.append(x.index)
        for e in x.edges:
            for y in e.link_faces:
                if y not in seen:
                    seen.add(y); st.append(y)
    isl.append(g)
bm.free()
big = max(isl, key=len); eye = {i for g in isl if g is not big for i in g}
co = [v.co for v in me.vertices]
ext = [max(c[i] for c in co) - min(c[i] for c in co) for i in range(3)]
ax = ext.index(max(ext))
eyec = sum((me.vertices[i].co for f in eye for i in me.polygons[f].vertices), Vector()) / sum(len(me.polygons[f].vertices) for f in eye)
mid = (max(c[ax] for c in co) + min(c[ax] for c in co)) / 2
sign = 1 if eyec[ax] > mid else -1
# levar o corpo para o eixo +y (cabeça em +y), deitado no chão, centrado, na escala do boss
R = Matrix.Identity(4)
if ax == 0:
    R = Matrix.Rotation(-sign * math.pi / 2, 4, "Z")
elif ax == 1 and sign < 0:
    R = Matrix.Rotation(math.pi, 4, "Z")
elif ax == 2:
    R = Matrix.Rotation(sign * -math.pi / 2, 4, "X")
me.transform(R)
co = [v.co for v in me.vertices]; me.transform(Matrix.Scale(COMP / (max(c.y for c in co) - min(c.y for c in co)), 4))
co = [v.co for v in me.vertices]
mn = Vector(map(min, *co)); mx = Vector(map(max, *co))
me.transform(Matrix.Translation((-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -mn.z)))
co = [v.co for v in me.vertices]; y0 = min(c.y for c in co); y1 = max(c.y for c in co); L = y1 - y0
# linha central por fatias
cent = []
for i in range(NB + 1):
    y = y0 + L * i / NB
    near = [c for c in co if abs(c.y - y) < L / NB * 0.6] or [Vector((0, y, 0))]
    cent.append(Vector((sum(c.x for c in near) / len(near), y, sum(c.z for c in near) / len(near))))
# cores
PAL = [("dorso", (0.10, 0.30, 0.75)), ("faixa", (0.03, 0.08, 0.30)), ("barriga", (0.80, 0.92, 1.0)), ("olho", (1, 1, 1))]
img = bpy.data.images.new("serpente_pal", len(PAL) * 4, 4)
img.pixels = [c for _y in range(4) for _n, col in PAL for c in (*col, 1.0) * 4]
mat = bpy.data.materials.new("serpente"); mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Closest"
b = mat.node_tree.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = 0.45
mat.node_tree.links.new(tex.outputs[0], b.inputs["Base Color"])
me.materials.clear(); me.materials.append(mat)
uv = (me.uv_layers.new() if not me.uv_layers else me.uv_layers.active).data
for p in me.polygons:
    if p.index in eye:
        k = "olho"
    else:
        t = (p.center.y - y0) / L
        k = "barriga" if p.normal.z < -0.3 else ("faixa" if (t * 14) % 1.0 < 0.22 and t < 0.86 else "dorso")
    u = ([n for n, _ in PAL].index(k) * 4 + 2) / (len(PAL) * 4)
    for li in p.loop_indices:
        uv[li].uv = (u, 0.5)
    p.use_smooth = True
# esqueleto: cadeia da cauda (S01) até a cabeça (Snn)
ad = bpy.data.armatures.new("SerpenteRig"); arm = bpy.data.objects.new("SerpenteRig", ad); sc.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT")
prev = None
for i in range(NB):
    e = ad.edit_bones.new(f"S{i + 1:02d}"); e.head = cent[i]; e.tail = cent[i + 1]; e.roll = 0
    if prev:
        e.parent = prev; e.use_connect = True
    prev = e
bpy.ops.object.mode_set(mode="OBJECT")
parts = []
for name, keep in (("body", lambda i: i not in eye), ("Glow_body", lambda i: i in eye)):
    m2 = me.copy(); bm = bmesh.new(); bm.from_mesh(m2); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.index)], context="FACES"); bm.to_mesh(m2); bm.free()
    ob = bpy.data.objects.new(name, m2); m2.name = name; sc.collection.objects.link(ob); parts.append(ob)
    if name == "body":
        gs = [ob.vertex_groups.new(name=f"S{i + 1:02d}") for i in range(NB)]
        seg = L / NB
        for v in m2.vertices:
            f = (v.co.y - y0) / seg - 0.5  # posição em "centros de osso"
            i0 = max(0, min(NB - 1, math.floor(f))); i1 = min(NB - 1, i0 + 1); w1 = max(0.0, min(1.0, f - i0))
            gs[i0].add([v.index], 1 - w1, "REPLACE")
            if i1 != i0 and w1 > 0:
                gs[i1].add([v.index], w1, "ADD")
        ob.parent = arm; mod = ob.modifiers.new("Armature", "ARMATURE"); mod.object = arm
    t = sum(len(p.vertices) - 2 for p in m2.polygons); print("PART", name, t); assert t <= 20000
co = [v.co for ob in parts for v in ob.data.vertices]
mn = Vector(map(min, *co)); mx = Vector(map(max, *co)); ctr = (mn + mx) / 2
print(f"BBOX serpente: height = {mx.z - mn.z:.2f}, center = Vector3.new({ctr.x:.2f}, {ctr.z:.2f}, {-ctr.y:.2f}) size {mx - mn} comprimento {L:.2f}")
bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True)
for ob in parts:
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "serpente.glb"), export_format="GLB", use_selection=True, export_skins=True, export_animations=False)
# prévia: espinha curvada como no jogo (S no chão + pescoço erguido), para testar a pele
bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="POSE")
for i, pb in enumerate(arm.pose.bones):
    pb.rotation_mode = "XYZ"
    t = i / NB
    pb.rotation_euler = (0, 0, math.sin(t * math.pi * 3) * 0.35 if t < 0.7 else 0)
    if 0.7 <= t < 0.85:
        pb.rotation_euler.x = 0.45
    elif t >= 0.85:
        pb.rotation_euler.x = -0.35
bpy.ops.object.mode_set(mode="OBJECT")
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.75, 1, 1)
sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.5; sun.rotation_euler = (0.9, 0, 0.6); sc.collection.objects.link(sun)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = "CYCLES"; sc.cycles.samples = int(os.environ.get("SAMPLES", "12")); sc.render.resolution_x = 900; sc.render.resolution_y = 450
c0 = Vector((0, 0, 3)); cam.location = c0 + Vector((L * 0.9, -L * 0.5, L * 0.5)); cam.rotation_euler = (c0 - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.filepath = os.path.join(OUT, "serpente_pele.png"); bpy.ops.render.render(write_still=True)
