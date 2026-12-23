# Boss Dragão FIEL ao modelo baixado: "BGE Dragon 2.0" by DennisH2010 (Blend Swap 70067), CC-BY 3.0.
# Mantém a malha original (sem decimar), muda só as cores: a textura original vira tons de vermelho.
# Uso: python boss_dragao_fiel_blender.py -- "BGE Dragon 2.07.blend" <pasta>
# Peças: body*/armL/armR/legL/legR (grupos do rig), Glow_body = olhos. Frente no +y do Blender.
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix
SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
os.makedirs(OUT, exist_ok=True)
POSE = os.environ.get("POSE", "POSE")
bpy.ops.wm.open_mainfile(filepath=SRC, load_ui=False, use_scripts=False)
sc = bpy.context.scene
arm = next(o for o in sc.objects if o.type == "ARMATURE")
arm.data.pose_position = POSE
ACT = os.environ.get("ACAO", "Cycles_pose")
if POSE == "POSE" and ACT in bpy.data.actions:
    arm.animation_data_create(); arm.animation_data.action = bpy.data.actions[ACT]
    r = bpy.data.actions[ACT].frame_range; sc.frame_set(int(os.environ.get("QUADRO", r[0])))
o = bpy.data.objects["Cube.001"]
for x in list(sc.objects):
    if x not in (o, arm):
        bpy.data.objects.remove(x)
bpy.context.view_layer.objects.active = o; o.select_set(True)
for m in list(o.modifiers):
    if m.type == "SUBSURF":
        o.modifiers.remove(m)
    elif m.type == "EDGE_SPLIT":
        o.modifiers.remove(m)
    else:
        bpy.ops.object.modifier_apply(modifier=m.name)
o.parent = None
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.data.objects.remove(arm)

# textura de cor original -> recolorida para vermelho/laranja mantendo os detalhes (luminância)
src = bpy.data.images["Dragon_ground_color.jpg"]
W = 1024
src.scale(W, W)
px = list(src.pixels)
lo, hi = (0.10, 0.01, 0.01), (0.95, 0.22, 0.05)
out = [0.0] * len(px)
for i in range(0, len(px), 4):
    r, g, b = px[i], px[i + 1], px[i + 2]
    l = min(1.0, (0.3 * r + 0.59 * g + 0.11 * b) * 2.2)
    t = l ** 1.1
    out[i:i + 4] = [lo[0] + (hi[0] - lo[0]) * t, lo[1] + (hi[1] - lo[1]) * t, lo[2] + (hi[2] - lo[2]) * t, 1.0]
img = bpy.data.images.new("dragao_cor", W, W); img.pixels = out
img.filepath_raw = os.path.join(OUT, "dragao_cor.png"); img.file_format = "PNG"; img.save()
uvname = None
for n in bpy.data.materials["Game_dragon.002"].node_tree.nodes:
    if n.type == "ATTRIBUTE" and any(l.to_node.type == "TEX_IMAGE" and l.to_node.image == bpy.data.images.get("Dragon_ground_color.jpg") for out_ in n.outputs for l in out_.links):
        uvname = n.attribute_name
me = o.data
if uvname and uvname in me.uv_layers:
    me.uv_layers.active = me.uv_layers[uvname]
for u in [u for u in me.uv_layers if u.name != me.uv_layers.active.name]:
    me.uv_layers.remove(u)
mat = bpy.data.materials.new("dragao"); mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = img
bsdf = mat.node_tree.nodes["Principled BSDF"]; bsdf.inputs["Roughness"].default_value = 0.6
mat.node_tree.links.new(tex.outputs[0], bsdf.inputs["Base Color"])
eye_idx = [i for i, m in enumerate(me.materials) if m and "EYES" in m.name]
eye_faces = {p.index for p in me.polygons if p.material_index in eye_idx}

# grupo de cada vértice pelo osso de maior peso
names = [g.name for g in o.vertex_groups]
def grp(bone):
    s = "R" if bone.endswith("_R") else "L"
    if bone.startswith(("upper_arm", "ik_underarm", "Hand", "front_")):
        return "arm" + s
    if bone.startswith(("Oberschenkel", "lowerleg", "back_", "kneecap")):
        return "leg" + s
    if bone.startswith("w") and bone[1:2].isdigit() or bone.startswith("w_C"):
        return "bodyWing"
    if bone.startswith(("tail", "ik_ACT_tail")):
        return "bodyTail"
    return "body"
vg = []
for v in me.vertices:
    best = max(v.groups, key=lambda g: g.weight, default=None)
    vg.append(grp(names[best.group]) if best else "body")
face_grp = {}
from collections import Counter
for p in me.polygons:
    face_grp[p.index] = "Glow_body" if p.index in eye_faces else Counter(vg[i] for i in p.vertices).most_common(1)[0][0]
me.materials.clear(); me.materials.append(mat)
for p in me.polygons:
    p.material_index = 0; p.use_smooth = True

# frente: cabeça no +y? (osso head)
head = [me.vertices[i].co for p in me.polygons if face_grp[p.index] == "Glow_body" for i in p.vertices]
hy = sum(v.y for v in head) / max(1, len(head))
cy = sum(v.co.y for v in me.vertices) / len(me.vertices)
if hy < cy:
    me.transform(Matrix.Rotation(math.pi, 4, "Z"))
# escala para ~19 de altura (mesma do rig)
zs = [v.co.z for v in me.vertices]; s = 19.0 / (max(zs) - min(zs))
me.transform(Matrix.Translation((0, 0, -min(zs) * s)) @ Matrix.Scale(s, 4))

# separar por grupo
parts = []
for g in sorted(set(face_grp.values())):
    c = o.copy(); c.data = me.copy(); c.name = g; sc.collection.objects.link(c)
    bm = bmesh.new(); bm.from_mesh(c.data); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if face_grp[f.index] != g], context="FACES")
    bm.to_mesh(c.data); bm.free(); c.data.name = g
    parts.append(c)
bpy.data.objects.remove(o)
for c in parts:
    t = sum(len(p.vertices) - 2 for p in c.data.polygons); print("PART", c.name, t)
    assert t <= 20000, c.name
mn = Vector((1e9,) * 3); mx = -mn
for c in parts:
    for v in c.data.vertices:
        mn = Vector(map(min, mn, v.co)); mx = Vector(map(max, mx, v.co))
ctr = (mn + mx) / 2
print(f"BBOX dragao: height = {mx.z - mn.z:.2f}, center = Vector3.new({ctr.x:.2f}, {ctr.z:.2f}, {-ctr.y:.2f}) size {mx - mn}")
bpy.ops.object.select_all(action="DESELECT")
for c in parts:
    c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "dragao.glb"), export_format="GLB", use_selection=True, export_image_format="JPEG")
# prévia
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.75, 1, 1)
sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.5; sun.rotation_euler = (0.9, 0, 0.6); sc.collection.objects.link(sun)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = "CYCLES"; sc.cycles.samples = int(os.environ.get("SAMPLES", "16")); sc.render.resolution_x = sc.render.resolution_y = 500; sc.render.resolution_percentage = 100
size = max(mx - mn)
for nm, d in (("frente", Vector((0.35, 1, 0.35))), ("lado", Vector((1, -0.2, 0.3)))):
    cam.location = ctr + d.normalized() * size * 1.7; cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, "dragao_" + nm + ".png"); bpy.ops.render.render(write_still=True)
