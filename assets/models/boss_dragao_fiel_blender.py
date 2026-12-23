# Boss Dragão FIEL ao modelo baixado: "BGE Dragon 2.0" by DennisH2010 (Blend Swap 70067), CC-BY 3.0.
# Mantém a malha original (sem decimar) e o ESQUELETO original (limpo), muda só as cores:
# a textura original vira tons de vermelho. O cliente (BeastClient) anima os ossos: voo, pouso,
# bater de asas, andar, cauda e fogo.
# Uso: python boss_dragao_fiel_blender.py -- "BGE Dragon 2.07.blend" <pasta>
# Peças: body*/arm*/leg* (malhas com pele no esqueleto, cada uma <= 20 mil triângulos), Glow_body = olhos (rígidos).
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix
from collections import Counter, defaultdict
SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=SRC, load_ui=False, use_scripts=False)
sc = bpy.context.scene
arm = next(o for o in sc.objects if o.type == "ARMATURE")
o = bpy.data.objects["Cube.001"]
for x in list(sc.objects):
    if x not in (o, arm):
        bpy.data.objects.remove(x)
# pose da foto do download (em pé, asas erguidas) vira a pose de repouso
arm.data.pose_position = "POSE"
act = bpy.data.actions.get("Cycles_pose")
if act:
    arm.animation_data_create(); arm.animation_data.action = act; sc.frame_set(int(act.frame_range[0]))
bpy.context.view_layer.update()
for m in list(o.modifiers):
    if m.type in ("SUBSURF", "EDGE_SPLIT"):
        o.modifiers.remove(m)
bpy.context.view_layer.objects.active = o
for m in list(o.modifiers):
    bpy.ops.object.modifier_apply(modifier=m.name)
mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
bpy.ops.object.select_all(action="DESELECT"); bpy.context.view_layer.objects.active = arm; arm.select_set(True)
bpy.ops.object.mode_set(mode="POSE"); bpy.ops.pose.select_all(action="SELECT"); bpy.ops.pose.armature_apply()
bpy.ops.object.mode_set(mode="OBJECT")
arm.animation_data_clear()
for c in arm.pose.bones:
    c.custom_shape = None
    for k in list(c.constraints):
        c.constraints.remove(k)

# ---- esqueleto limpo: ossos que o cliente anima; o resto passa o peso para o ancestral mantido ----
KEEP = ["pelvic_2", "pelvic_1", "paunch", "breast", "ACT_neck_4", "ACT_neck_3", "ACT_neck_2", "ACT_neck_1", "IK_head", "Bone",
        "tail_1", "tail_2", "tail_3", "ik_ACT_tail_5"]
for s in ("L", "R"):
    KEEP += [f"Oberschenkel_{s}", f"lowerleg_{s}", f"back_food_{s}", f"upper_arm_{s}", f"ik_underarm_{s}", f"Hand_{s}", f"w_C_{s}"]
    KEEP += [f"w{i}_{s}" for i in range(1, 10)]
NEWPARENT = {"IK_head": "ACT_neck_1"}
for s in ("L", "R"):
    NEWPARENT[f"Hand_{s}"] = f"ik_underarm_{s}"; NEWPARENT[f"back_food_{s}"] = f"lowerleg_{s}"; NEWPARENT[f"w_C_{s}"] = "breast"
RENAME = {"pelvic_2": "Hips", "pelvic_1": "Spine1", "paunch": "Spine2", "breast": "Chest", "ACT_neck_4": "Neck4", "ACT_neck_3": "Neck3",
          "ACT_neck_2": "Neck2", "ACT_neck_1": "Neck1", "IK_head": "Head", "Bone": "Jaw", "tail_1": "Tail1", "tail_2": "Tail2",
          "tail_3": "Tail3", "ik_ACT_tail_5": "Tail4"}
for s in ("L", "R"):
    RENAME.update({f"Oberschenkel_{s}": f"Thigh_{s}", f"lowerleg_{s}": f"Shin_{s}", f"back_food_{s}": f"Foot_{s}",
                   f"upper_arm_{s}": f"UpperArm_{s}", f"ik_underarm_{s}": f"Forearm_{s}", f"Hand_{s}": f"Hand_{s}", f"w_C_{s}": f"WingRoot_{s}"})
    for i in range(1, 10):
        RENAME[f"w{i}_{s}"] = f"Wing{i}_{s}"
bones = {b.name: b for b in arm.data.bones}
def kept_ancestor(name):
    b = bones.get(name)
    while b is not None:
        if b.name in KEEP:
            return b.name
        b = bones.get(NEWPARENT.get(b.name, "")) or b.parent
    side = "L" if name.endswith("_L") or "_L." in name else ("R" if name.endswith("_R") or "_R." in name else None)
    if name.startswith(("front_", "Hand")) and side:
        return f"Hand_{side}"
    if name.startswith(("back_", "kneecap")) and side:
        return f"Foot_{side}" if False else f"back_food_{side}"
    return "breast"
# pesos: soma no osso mantido
gidx = {g.index: g.name for g in o.vertex_groups}
target = {n: kept_ancestor(n) for n in gidx.values()}
newv = defaultdict(dict)
for v in o.data.vertices:
    acc = defaultdict(float)
    for g in v.groups:
        acc[target[gidx[g.group]]] += g.weight
    newv[v.index] = acc
for g in list(o.vertex_groups):
    o.vertex_groups.remove(g)
groups = {n: o.vertex_groups.new(name=RENAME.get(n, n)) for n in KEEP}
for vi, acc in newv.items():
    tot = sum(acc.values()) or 1
    top = sorted(acc.items(), key=lambda kv: -kv[1])[:4]
    t4 = sum(w for _, w in top) or 1
    for n, w in top:
        if w / t4 > 0.01:
            groups[n].add([vi], w / t4, "REPLACE")
    if not acc:
        groups["breast"].add([vi], 1.0, "REPLACE")
# ossos: reparentar e apagar os outros
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
eb = arm.data.edit_bones
for n, p in NEWPARENT.items():
    eb[n].use_connect = False; eb[n].parent = eb[p]
for b in list(eb):
    if b.name not in KEEP:
        eb.remove(b)
for b in eb:
    if b.parent is None and b.name != "pelvic_2":
        b.parent = eb["pelvic_2"]
for n, new in RENAME.items():
    eb[n].name = new
bpy.ops.object.mode_set(mode="OBJECT")
for b in arm.data.bones:
    b.use_deform = True

# ---- textura recolorida (detalhes da original) ----
src = bpy.data.images["Dragon_ground_color.jpg"]
W = 1024; src.scale(W, W); px = list(src.pixels)
lo, hi = (0.10, 0.01, 0.01), (0.95, 0.22, 0.05)
out = [0.0] * len(px)
for i in range(0, len(px), 4):
    t = min(1.0, (0.3 * px[i] + 0.59 * px[i + 1] + 0.11 * px[i + 2]) * 2.2) ** 1.1
    out[i:i + 4] = [lo[0] + (hi[0] - lo[0]) * t, lo[1] + (hi[1] - lo[1]) * t, lo[2] + (hi[2] - lo[2]) * t, 1.0]
img = bpy.data.images.new("dragao_cor", W, W); img.pixels = out
uvname = None
for n in bpy.data.materials["Game_dragon.002"].node_tree.nodes:
    if n.type == "ATTRIBUTE" and any(l.to_node.type == "TEX_IMAGE" and l.to_node.image == src for ou in n.outputs for l in ou.links):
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
me.materials.clear(); me.materials.append(mat)
for p in me.polygons:
    p.material_index = 0; p.use_smooth = True

# ---- girar (cabeça para +y) e escalar para 19 de altura, malha e esqueleto juntos ----
head_y = sum((me.vertices[i].co for f in eye_faces for i in me.polygons[f].vertices), Vector()).y
mesh_y = sum((v.co for v in me.vertices), Vector()).y / len(me.vertices) * sum(len(me.polygons[f].vertices) for f in eye_faces)
R = Matrix.Rotation(math.pi, 4, "Z") if head_y < mesh_y else Matrix.Identity(4)
me.transform(o.matrix_world); o.matrix_world = Matrix.Identity(4)
me.transform(R)
zs = [v.co.z for v in me.vertices]; s = 19.0 / (max(zs) - min(zs))
M = Matrix.Translation((0, 0, -min(zs) * s)) @ Matrix.Scale(s, 4)
me.transform(M)
arm.matrix_world = M @ R @ arm.matrix_world
bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True); bpy.context.view_layer.objects.active = arm
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

# ---- separar em peças (<= 20 mil triângulos), todas com pele no mesmo esqueleto ----
vg = []
names = {g.index: g.name for g in o.vertex_groups}
def grp(bn):
    if bn.startswith(("UpperArm", "Forearm", "Hand")):
        return "arm" + bn[-1]
    if bn.startswith(("Thigh", "Shin", "Foot")):
        return "leg" + bn[-1]
    if bn.startswith("Wing"):
        return "bodyWing" + bn[-1]
    if bn.startswith("Tail"):
        return "bodyTail"
    return "body"
for v in me.vertices:
    best = max(v.groups, key=lambda g: g.weight, default=None)
    vg.append(grp(names[best.group]) if best else "body")
face_grp = {p.index: ("Glow_body" if p.index in eye_faces else Counter(vg[i] for i in p.vertices).most_common(1)[0][0]) for p in me.polygons}
parts = []
for g in sorted(set(face_grp.values())):
    c = o.copy(); c.data = me.copy(); c.name = g; c.data.name = g; sc.collection.objects.link(c)
    bm = bmesh.new(); bm.from_mesh(c.data); bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if face_grp[f.index] != g], context="FACES")
    bm.to_mesh(c.data); bm.free()
    if g.startswith("Glow"):
        c.vertex_groups.clear()
    else:
        c.parent = arm
        mod = c.modifiers.new("Armature", "ARMATURE"); mod.object = arm
    t = sum(len(p.vertices) - 2 for p in c.data.polygons); print("PART", g, t); assert t <= 20000, g
    parts.append(c)
bpy.data.objects.remove(o)
mn = Vector((1e9,) * 3); mx = -mn
for c in parts:
    for v in c.data.vertices:
        mn = Vector(map(min, mn, v.co)); mx = Vector(map(max, mx, v.co))
ctr = (mn + mx) / 2
print("BONES", len(arm.data.bones), [b.name for b in arm.data.bones])
print(f"BBOX dragao: height = {mx.z - mn.z:.2f}, center = Vector3.new({ctr.x:.2f}, {ctr.z:.2f}, {-ctr.y:.2f}) size {mx - mn}")
arm.name = "DragaoRig"
for ob in list(bpy.data.objects):
    if ob is not arm and ob not in parts:
        bpy.data.objects.remove(ob)
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True)
for c in parts:
    c.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "dragao.glb"), export_format="GLB", use_selection=True,
                          export_skins=True, export_animations=False, export_image_format="JPEG")
# prévia
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.6, 0.75, 1, 1)
sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN")); sun.data.energy = 3.5; sun.rotation_euler = (0.9, 0, 0.6); sc.collection.objects.link(sun)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
sc.render.engine = "CYCLES"; sc.cycles.samples = int(os.environ.get("SAMPLES", "16")); sc.render.resolution_x = sc.render.resolution_y = 500; sc.render.resolution_percentage = 100
size = max(mx - mn)
for nm, d in (("frente", Vector((0.35, 1, 0.35))), ("lado", Vector((1, -0.2, 0.3)))):
    cam.location = ctr + d.normalized() * size * 1.7; cam.rotation_euler = (ctr - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, "dragao_" + nm + ".png"); bpy.ops.render.render(write_still=True)
