# Boss Dragão a partir de "BGE Dragon 2.0" by DennisH2010 (Blend Swap 70067), CC-BY 3.0.
# Uso: python boss_dragao_blender.py -- "BGE Dragon 2.07.blend" <pasta>
# Gera dragao.glb no layout do rig do BossService (frente = +y do Blender, L = x<0):
#   body (tronco, pescoço, cabeça, cauda, asas) / armL armR (patas da frente) / legL legR (patas de trás)
#   Glow_body = olhos (neon def.eye), Lava_* = garras, barriga e veias das asas (neon def.accent).
# As asas vêm abertas no modelo original: aqui são dobradas para cima e para trás (pose ameaçadora).
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix
SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
os.makedirs(OUT, exist_ok=True)
H = float(os.environ.get("ALTURA", "19"))  # altura final (medidas do rig)
WING_UP = math.radians(float(os.environ.get("ASA_SOBE", "42")))
WING_BACK = math.radians(float(os.environ.get("ASA_TRAS", "38")))
WING_TIP = math.radians(float(os.environ.get("ASA_PONTA", "45")))
bpy.ops.wm.open_mainfile(filepath=SRC, load_ui=False, use_scripts=False)
sc = bpy.context.scene
arm = bpy.data.objects["a.001"]
o = bpy.data.objects["Cube.001"]
for x in list(sc.objects):
    if x not in (arm, o):
        bpy.data.objects.remove(x)

# ---------- pose: tudo em repouso, só as asas dobradas ----------
for pb in arm.pose.bones:
    for c in pb.constraints:
        c.mute = True
    pb.matrix_basis = Matrix()
arm.data.pose_position = "POSE"
bpy.context.view_layer.update()


def rot_bone(name, R):
    pb = arm.pose.bones[name]
    h = pb.head.copy()
    pb.matrix = Matrix.Translation(h) @ R @ Matrix.Translation(-h) @ pb.matrix
    bpy.context.view_layer.update()


for side, sx in (("L", 1), ("R", -1)):
    # armadura em espaço do armature (antes de girar 180°): cabeça em -y, asa L em +x
    rot_bone("w_C_" + side, Matrix.Rotation(sx * WING_BACK, 4, "Z") @ Matrix.Rotation(-sx * WING_UP, 4, "Y"))
    for tip in ("w3_", "w6_"):
        rot_bone(tip + side, Matrix.Rotation(sx * WING_TIP, 4, "Z"))

bpy.context.view_layer.objects.active = o
o.select_set(True)
for m in list(o.modifiers):
    if m.type == "ARMATURE":
        bpy.ops.object.modifier_apply(modifier=m.name)
    else:
        o.modifiers.remove(m)
bpy.data.objects.remove(arm)
o.parent = None
o.data.transform(o.matrix_world)
o.matrix_world = Matrix()
# frente para +y, chão em z=0, altura H
o.data.transform(Matrix.Rotation(math.pi, 4, "Z"))
vs = [v.co for v in o.data.vertices]
mnz = min(v.z for v in vs); mxz = max(v.z for v in vs)
k = H / (mxz - mnz)
o.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation((0, 0, -mnz)))

# ---------- grupo de cada face pelo osso dominante ----------
vgname = {vg.index: vg.name for vg in o.vertex_groups}


def bone_group(bn):
    if bn.startswith(("upper_arm", "ik_underarm", "Hand", "front_", "Helper")):
        return "arm"
    if bn.startswith(("Oberschenkel", "lowerleg", "kneecap", "back_")):
        return "leg"
    return "body"


def is_claw_bone(bn):
    return bn.startswith(("front_", "back_")) and bn[-3] == "3" if len(bn) > 3 else False


vert_info = []
for v in o.data.vertices:
    best, bw = None, 0
    for g in v.groups:
        n = vgname.get(g.group)
        if n and g.weight > bw:
            best, bw = n, g.weight
    vert_info.append(best or "")

me = o.data
eye_mat = [i for i, m in enumerate(me.materials) if m and m.name.startswith("EYES")]
wing_mat = [i for i, m in enumerate(me.materials) if m and m.name == "Game_dragon.003"]
face_key = []
for f in me.polygons:
    from collections import Counter
    cnt = Counter(bone_group(vert_info[i]) for i in f.vertices)
    g = cnt.most_common(1)[0][0]
    bones = [vert_info[i] for i in f.vertices]
    if f.material_index in eye_mat:
        key = "eye"
    elif g == "body":
        key = "body"
    else:
        side = "L" if f.center.x < 0 else "R"
        key = g + side
    face_key.append(key)

# ---------- paleta ----------
PAL = {"scale": (0.55, 0.10, 0.06), "scale2": (0.38, 0.06, 0.04), "belly": (0.95, 0.60, 0.20), "horn": (0.15, 0.10, 0.08),
       "wing": (0.30, 0.05, 0.05), "wing2": (0.80, 0.28, 0.08), "claw": (0.12, 0.08, 0.07), "glow": (1, 1, 1), "lava": (1, 1, 1)}
for n, c in list(PAL.items()):
    if n not in ("glow", "lava"):
        PAL[n + "~1"] = tuple(v * 0.8 for v in c)
        PAL[n + "~2"] = tuple(min(1, v * 1.22 + 0.02) for v in c)
NAMES = list(PAL); PW = len(NAMES)
img = bpy.data.images.new("dragao_palette", PW * 4, 4)
px = []
for y in range(4):
    for n in NAMES:
        px += [*PAL[n], 1.0] * 4
img.pixels = px
mat = bpy.data.materials.new("dragao"); mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Closest"
bsdf = mat.node_tree.nodes["Principled BSDF"]; bsdf.inputs["Roughness"].default_value = 0.75
mat.node_tree.links.new(tex.outputs[0], bsdf.inputs["Base Color"])
rnd = random.Random(11)


def separate(src, keys, wanted, name):
    bm = bmesh.new(); bm.from_mesh(src.data)
    bm.faces.ensure_lookup_table()
    kill = [f for f in bm.faces if keys[f.index] not in wanted]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    me2 = bpy.data.meshes.new(name); bm.to_mesh(me2); bm.free()
    for m in src.data.materials:
        me2.materials.append(m)
    ob = bpy.data.objects.new(name, me2); sc.collection.objects.link(ob)
    return ob


def facet(p, target, angle=5):
    bm = bmesh.new(); bm.from_mesh(p.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.02 * H / 19)
    bm.to_mesh(p.data); bm.free()
    bpy.context.view_layer.objects.active = p
    n = len(p.data.polygons) * 2
    if n > target:
        m = p.modifiers.new("d", "DECIMATE"); m.ratio = target / n
        bpy.ops.object.modifier_apply(modifier="d")
    bm = bmesh.new(); bm.from_mesh(p.data)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(angle), verts=bm.verts, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(p.data); bm.free()


def paint(p, pick, vary=True):
    me = p.data
    if not me.uv_layers:
        me.uv_layers.new()
    me.materials.clear(); me.materials.append(mat)
    uv = me.uv_layers.active.data
    for f in me.polygons:
        n = pick(f)
        if vary and n not in ("glow", "lava"):
            r = rnd.random(); n = n if r < 0.5 else n + ("~1" if r < 0.78 else "~2")
        u = (NAMES.index(n) * 4 + 2) / (PW * 4)
        for li in f.loop_indices:
            uv[li].uv = (u, 0.5)
        f.use_smooth = False


def split(p, test, name):
    bm = bmesh.new(); bm.from_mesh(p.data); bm.faces.ensure_lookup_table()
    keys = ["y" if test(f) else "n" for f in p.data.polygons]
    bm.free()
    if "y" not in keys:
        return None
    new = separate(p, keys, {"y"}, name)
    old = separate(p, keys, {"n"}, p.name + "_tmp")
    oldname = p.name; old_data = p.data
    p.data = old.data; bpy.data.objects.remove(old); bpy.data.meshes.remove(old_data)
    p.name = oldname
    return new


# corpo inteiro (inclui asas); patas separadas
body = separate(o, face_key, {"body"}, "body")
eyes = separate(o, face_key, {"eye"}, "Glow_body")
limbs = {g: separate(o, face_key, {g}, g) for g in ("armL", "armR", "legL", "legR")}
bpy.data.objects.remove(o)

# asas: faces largas fora do tronco (|x| grande)
bw = max(abs(v.co.x) for v in body.data.vertices)
# cabeça um pouco maior (leitura de longe), com transição suave pelo pescoço
ec = sum((v.co for v in eyes.data.vertices), Vector()) / len(eyes.data.vertices)
HEAD = float(os.environ.get("CABECA", "1.5"))
for ob in (body, eyes):
    for v in ob.data.vertices:
        w = min(1, max(0, (v.co.y - (ec.y - 0.16 * H)) / (0.08 * H)))
        if w > 0:
            v.co = ec + (v.co - ec) * (1 + (HEAD - 1) * w)
wings = split(body, lambda f: abs(f.center.x) > 0.13 * H, "wings")
# proporções de boss: tronco e patas mais grossos, asas um pouco menores
FAT = float(os.environ.get("GROSSO", "1.4")); WS = float(os.environ.get("ASA_ESCALA", "0.58"))
for v in body.data.vertices:
    v.co.x *= FAT
for v in eyes.data.vertices:
    v.co.x *= FAT
for p in limbs.values():
    cx = sum(v.co.x for v in p.data.vertices) / len(p.data.vertices)
    for v in p.data.vertices:
        v.co.x = cx * FAT + (v.co.x - cx) * 1.3
for side in (-1, 1):
    vs = [v for v in wings.data.vertices if v.co.x * side > 0]
    root = min(vs, key=lambda v: abs(v.co.x)).co.copy()
    root2 = Vector((root.x * FAT, root.y, root.z))
    for v in vs:
        v.co = root2 + (v.co - root) * WS
# a cauda fina some no decimate do corpo inteiro: faceta separada
tail = split(body, lambda f: f.center.y < -0.2 * H, "body.tail")
# raiz da cauda mais grossa: engrossa em volta da linha central, mais perto do corpo
TB = float(os.environ.get("CAUDA_GROSSA", "3.0")); TL = float(os.environ.get("CAUDA_COMPR", "0.55"))
tys = [v.co.y for v in tail.data.vertices]; t_lo, t_hi = min(tys), max(tys)
cen = {}
for v in tail.data.vertices:
    b = int((v.co.y - t_lo) / (0.03 * H)); a = cen.setdefault(b, [Vector(), 0]); a[0] += v.co; a[1] += 1
for v in tail.data.vertices:
    b = int((v.co.y - t_lo) / (0.03 * H)); c0 = cen[b][0] / cen[b][1]
    w = max(0.0, (v.co.y - t_lo) / (t_hi - t_lo)) ** 1.3
    f = 1 + (TB - 1) * w
    v.co.x = c0.x + (v.co.x - c0.x) * f; v.co.z = c0.z + (v.co.z - c0.z) * f
for v in tail.data.vertices:
    v.co.y = t_hi - (t_hi - v.co.y) * TL
facet(tail, 700, 6)
facet(body, 2000, 6)
facet(wings, 900, 4)
by = [v.co.y for v in body.data.vertices]
head_y = max(by)


def body_pick(f):
    c, n = f.center, f.normal
    if c.y > head_y - 0.10 * H and c.z > 0.80 * H and n.z > 0.5 and abs(c.x) < 0.05 * H:
        return "horn"
    if n.z < -0.45:
        return "belly"
    if c.z > 0.55 * H and n.z > 0.7 and abs(c.x) < 0.03 * H:
        return "horn"  # espinhos do dorso
    return "scale" if rnd.random() < 0.7 else "scale2"


paint(body, body_pick)
ty = min(v.co.y for v in tail.data.vertices)
paint(tail, lambda f: "horn" if f.center.y < ty + 0.04 * H else ("belly" if f.normal.z < -0.5 else body_pick(f)))
# espinhos da cauda em brasa
bins = {}
for f in tail.data.polygons:
    b = int(f.center.y / (0.05 * H)); lo, hi = bins.get(b, (1e9, -1e9)); bins[b] = (min(lo, f.center.z), max(hi, f.center.z))
def spike(f):
    lo, hi = bins[int(f.center.y / (0.05 * H))]
    return f.center.z > lo + 0.8 * (hi - lo)
spk = split(tail, spike, "Lava_body.t")
if spk:
    paint(spk, lambda f: "lava")
rb = random.Random(5)
torso = sorted(f.center.z for f in body.data.polygons if -0.25 * H < f.center.y < 0.3 * H and abs(f.center.x) < 0.1 * H)
zb = torso[len(torso) // 4] if torso else 0
belly = split(body, lambda f: -0.25 * H < f.center.y < 0.3 * H and abs(f.center.x) < 0.1 * H and f.center.z < zb and rb.random() < 0.55, "Lava_body")
if belly:
    paint(belly, lambda f: "lava")
def wing_pick(f):
    c = f.center
    sx = 1 if c.x > 0 else -1
    a = math.atan2(c.z - 0.6 * H, abs(c.x) - 0.1 * H)
    vein = (a * 7.0) % 1.0 < 0.22
    if vein:
        return "claw"
    if f.normal.z <= 0:
        return "wing2"
    return "wing" if rnd.random() < 0.6 else "scale2"
paint(wings, wing_pick)
back = split(body, lambda f: -0.22 * H < f.center.y < 0.35 * H and f.normal.z > 0.35 and abs(f.center.x) < 0.09 * H
             and ((f.center.y / H) * 9.0 + abs(f.center.x) / H * 14.0) % 1.0 < 0.2, "Lava_body.b")
if back:
    paint(back, lambda f: "lava")
wings.name = "body.w"

facet(eyes, 40, 3)
for e in [eyes]:
    c = sum((v.co for v in e.data.vertices), Vector()) / len(e.data.vertices)
    e.data.transform(Matrix.Translation(c) @ Matrix.Scale(1.9, 4) @ Matrix.Translation(-c))
paint(eyes, lambda f: "glow", False)

for g, p in limbs.items():
    facet(p, 700, 6)
    zmin = min(v.co.z for v in p.data.vertices)
    paint(p, lambda f: "belly" if f.normal.z < -0.6 else ("scale" if rnd.random() < 0.6 else "scale2"))
    claw = split(p, lambda f, z=zmin: f.center.z < z + 0.018 * H, "Lava_" + g)
    if claw:
        paint(claw, lambda f: "lava")


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for x in objs:
        x.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    r = bpy.context.active_object; r.name = name; r.data.name = name
    return r


groups = {}
for x in [x for x in sc.objects if x.type == "MESH" and x.name.split(".")[0] in ("body", "Glow_body", "armL", "armR", "legL", "legR", "Lava_body", "Lava_armL", "Lava_armR", "Lava_legL", "Lava_legR")]:
    groups.setdefault(x.name.split(".")[0], []).append(x)
final = [join(v, k) for k, v in groups.items()]
# altura final = H, pés no chão
zs = [v.co.z for x in final for v in x.data.vertices]
k2 = H / (max(zs) - min(zs)); z0 = min(zs)
for x in final:
    x.data.transform(Matrix.Scale(k2, 4) @ Matrix.Translation((0, 0, -z0)))
    bm = bmesh.new(); bm.from_mesh(x.data)
    bmesh.ops.delete(bm, geom=[e for e in bm.edges if not e.link_faces], context="EDGES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(x.data); bm.free(); x.data.validate()
mn = Vector((1e9,) * 3); mx = -mn; tris = 0
for x in final:
    tris += len(x.data.polygons)
    for v in x.data.vertices:
        mn = Vector(map(min, mn, v.co)); mx = Vector(map(max, mx, v.co))
    print("G", x.name, len(x.data.polygons))
c = (mn + mx) / 2
print(f"BBOX dragao: height = {mx.z - mn.z:.2f}, center = Vector3.new({c.x:.2f}, {c.z:.2f}, {-c.y:.2f}) tris = {tris} width = {mx.x - mn.x:.2f} length = {mx.y - mn.y:.2f}")
for x in list(bpy.data.objects):
    if x not in final:
        bpy.data.objects.remove(x)
bpy.ops.object.select_all(action="DESELECT")
for x in final:
    x.select_set(True)
img.filepath_raw = os.path.join(OUT, "dragao_palette.png"); img.file_format = "PNG"; img.save()
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "dragao.glb"), export_format="GLB", use_selection=True)
