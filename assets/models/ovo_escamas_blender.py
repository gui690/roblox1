# Ovo Lendário de escamas a partir de "Dragon Egg (Scales)" (Blend Swap 93273, CC0).
# Uso: python ovo_escamas_blender.py -- "Dragon Egg Models.blend" <pasta_saida>
# Gera ovo_lendario.glb com as peças do pipeline dos ovos (ReplicatedStorage.EggMeshes):
#   egg_lendario__Body  escamas facetadas douradas/roxas (paleta pixel)
#   egg_lendario__Glow  fendas entre as escamas (o jogo pinta de neon com a cor da criatura)
# e ovo_escamas_preview.png. EggModels usa estas peças para todo ovo de criatura Lendária (raridade 5).
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix

SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
os.makedirs(OUT, exist_ok=True)
TARGET = int(os.environ.get("TRIS", "1900"))
H = 3.0  # altura do ovo no jogo (studs)

bpy.ops.wm.open_mainfile(filepath=SRC, load_ui=False, use_scripts=False)
sc = bpy.context.scene
for o in list(bpy.data.objects):
    if o.name != "Dragon Egg (Strength 2)":
        bpy.data.objects.remove(o)
egg = bpy.data.objects["Dragon Egg (Strength 2)"]
bpy.context.view_layer.objects.active = egg
egg.select_set(True)
# centraliza e põe na altura do jogo (base em z=0)
me = egg.data
me.transform(egg.matrix_world)
egg.matrix_world = Matrix.Identity(4)
vs = [v.co for v in me.vertices]
mn = Vector(map(min, *vs)); mx = Vector(map(max, *vs))
k = H / (mx.z - mn.z)
me.transform(Matrix.Scale(k, 4) @ Matrix.Translation(-Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))))

# low-poly: decimate forte e facetas planas
m = egg.modifiers.new("d", "DECIMATE"); m.ratio = TARGET / (len(me.polygons) * 2)
bpy.ops.object.modifier_apply(modifier="d")
bm = bmesh.new(); bm.from_mesh(me)
bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(float(os.environ.get("ANG", "3"))), verts=bm.verts, edges=bm.edges)
bmesh.ops.triangulate(bm, faces=bm.faces)
bm.to_mesh(me); bm.free()
print("TRIS", len(me.polygons))

# relevo de cada face: distância à superfície lisa do ovo (cópia suavizada da malha)
bm = bmesh.new(); bm.from_mesh(me)
orig = [v.co.copy() for v in bm.verts]
for _ in range(int(os.environ.get("SMOOTH", "25"))):
    bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
bm.normal_update()
disp = [(orig[i] - v.co).dot(v.normal) for i, v in enumerate(bm.verts)]
bm.free()
fdisp = {f.index: sum(disp[i] for i in f.vertices) / len(f.vertices) for f in me.polygons}
# classifica por percentil dentro de faixas de altura (a suavização encolhe mais o topo e a base)
GLOW_Q, GOLD_Q = float(os.environ.get("GLOW_Q", "0.13")), float(os.environ.get("GOLD_Q", "0.5"))
NB = 10
bands = [[] for _ in range(NB)]
for f in me.polygons:
    bands[min(NB - 1, int(f.center.z / H * NB))].append(fdisp[f.index])
cuts = []
for vals in bands:
    vals.sort()
    q = lambda x: vals[min(len(vals) - 1, int(x * len(vals)))] if vals else 0
    cuts.append((q(GLOW_Q), q(GOLD_Q)))
def cut(f):
    return cuts[min(NB - 1, int(f.center.z / H * NB))]

PAL = {"gold": (1.0, 0.66, 0.12), "gold2": (1.0, 0.80, 0.30), "amber": (0.85, 0.42, 0.06),
       "purple": (0.42, 0.12, 0.70), "purple2": (0.26, 0.06, 0.48), "violet": (0.62, 0.30, 0.95), "glow": (1, 1, 1)}
NAMES = list(PAL); PW = len(NAMES)
img = bpy.data.images.new("ovo_lendario_palette", PW * 4, 4)
px = []
for _ in range(4):
    for n in NAMES:
        px += [*PAL[n], 1.0] * 4
img.pixels = px
mat = bpy.data.materials.new("ovo_lendario"); mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Closest"
bsdf = mat.node_tree.nodes["Principled BSDF"]
bsdf.inputs["Roughness"].default_value = 0.45
bsdf.inputs["Metallic"].default_value = 0.35
mat.node_tree.links.new(tex.outputs[0], bsdf.inputs["Base Color"])
me.materials.clear(); me.materials.append(mat)
if not me.uv_layers:
    me.uv_layers.new()
uv = me.uv_layers.active.data
rnd = random.Random(5)
glow_faces = set()
areas = sorted(f.area for f in me.polygons)
AREA_MAX = areas[int(len(areas) * 0.7)]
for f in me.polygons:
    d = fdisp[f.index]
    LOW, HIGH = cut(f)
    t = f.center.z / H
    if d < LOW and f.area < AREA_MAX:
        n = "glow"; glow_faces.add(f.index)
    else:
        # degradê: base roxa -> topo dourado, com as escamas salientes puxando para o dourado
        # fronteira ondulada e limpa (sem faces soltas): roxo embaixo, dourado em cima
        ang = math.atan2(f.center.y, f.center.x)
        edge = 0.47 + 0.05 * math.sin(ang * 5)
        r = rnd.random()
        if t > edge:
            n = "gold" if r < 0.55 else ("gold2" if r < 0.8 else "amber")
        else:
            n = "purple" if r < 0.55 else ("purple2" if r < 0.8 else "violet")
    u = (NAMES.index(n) * 4 + 2) / (PW * 4)
    for li in f.loop_indices:
        uv[li].uv = (u, 0.5)
    f.use_smooth = False

# separa as fendas em egg_lendario__Glow
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT")
for f in me.polygons:
    f.select = f.index in glow_faces
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.separate(type="SELECTED"); bpy.ops.object.mode_set(mode="OBJECT")
egg.name = egg.data.name = "egg_lendario__Body"
glow = [o for o in bpy.data.objects if o is not egg and o.type == "MESH"][0]
glow.name = glow.data.name = "egg_lendario__Glow"
gm = bpy.data.materials.new("ovo_lendario_glow"); gm.use_nodes = True
gb = gm.node_tree.nodes["Principled BSDF"]
gb.inputs["Base Color"].default_value = (1.0, 0.35, 1.0, 1)
gb.inputs["Emission Color"].default_value = (1.0, 0.35, 1.0, 1)
gb.inputs["Emission Strength"].default_value = 1.6
glow.data.materials.clear(); glow.data.materials.append(gm)
print("BODY", len(egg.data.polygons), "GLOW", len(glow.data.polygons))

bpy.ops.object.select_all(action="DESELECT")
egg.select_set(True); glow.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "ovo_lendario.glb"), export_format="GLB", use_selection=True)

# ---------------- prévia ----------------
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.10, 0.12, 0.30, 1)
w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.6
bpy.ops.object.light_add(type="SUN"); sun = bpy.context.active_object
sun.data.energy = 3.2; sun.rotation_euler = (math.radians(50), 0, math.radians(35))
bpy.ops.object.light_add(type="AREA", location=(-3, 3, 4)); rim = bpy.context.active_object
rim.data.energy = 300; rim.data.color = (0.5, 0.8, 1.0); rim.data.size = 3
rim.rotation_euler = (Vector((0, 0, 1.5)) - rim.location).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"
sc.cycles.samples = int(os.environ.get("SAMPLES", "24")); sc.cycles.use_denoising = True
sc.view_settings.view_transform = "Standard"
sc.render.resolution_x = 900; sc.render.resolution_y = 600; sc.render.resolution_percentage = 100
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 50
# dois ovos lado a lado: um de frente e outro girado
egg2 = egg.copy(); glow2 = glow.copy()
for o in (egg2, glow2):
    sc.collection.objects.link(o); o.location = (2.6, 0, 0); o.rotation_euler = (0, 0, math.radians(70))
for o in (egg, glow):
    o.location = (-0.9, 0, 0)
target = Vector((0.4, 0, 1.45)); cam.location = Vector((0.4, -9.5, 2.6))
cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.render.filepath = os.path.join(OUT, "ovo_escamas_preview.png")
bpy.ops.render.render(write_still=True)
