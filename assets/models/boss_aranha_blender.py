# Boss Aranha a partir de "Spider Model" by PIXX0 (Blend Swap 25055), CC-BY 4.0.
# Uso: python boss_aranha_blender.py -- spider.blend <pasta>
# Gera aranha.glb no layout do rig do BossService: body / legL / legR (4 patas cada) / armL / armR (presas),
# Glow_* = olhos (neon def.eye), Lava_* = marcas e garras (neon def.accent).
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix
SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
os.makedirs(OUT, exist_ok=True)
S = float(os.environ.get("ESCALA", "8.5"))
bpy.ops.wm.open_mainfile(filepath=SRC, load_ui=False, use_scripts=False)
sc = bpy.context.scene
for o in list(sc.objects):
    if o.name != "Spider":
        bpy.data.objects.remove(o)
o = bpy.data.objects["Spider"]
bpy.context.view_layer.objects.active = o
o.select_set(True)
for m in list(o.modifiers):
    if m.type == "SUBSURF":
        m.levels = 1
    bpy.ops.object.modifier_apply(modifier=m.name)
# frente da aranha no -y do Blender -> girar 180° (frente do rig = +y do Blender) e escalar
o.data.transform(Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Scale(S, 4))
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.separate(type="LOOSE"); bpy.ops.object.mode_set(mode="OBJECT")

PAL = {"shell": (0.10, 0.06, 0.18), "shell2": (0.20, 0.11, 0.33), "leg": (0.13, 0.08, 0.22), "joint": (0.30, 0.16, 0.50),
       "under": (0.05, 0.03, 0.09), "fang": (0.85, 0.80, 0.92), "glow": (1, 1, 1), "lava": (1, 1, 1)}
for n, c in list(PAL.items()):
    if n not in ("glow", "lava"):
        PAL[n + "~1"] = tuple(v * 0.82 for v in c)
        PAL[n + "~2"] = tuple(min(1, v * 1.2 + 0.02) for v in c)
NAMES = list(PAL); PW = len(NAMES)
img = bpy.data.images.new("aranha_palette", PW * 4, 4)
px = []
for y in range(4):
    for n in NAMES:
        px += [*PAL[n], 1.0] * 4
img.pixels = px
mat = bpy.data.materials.new("aranha"); mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Closest"
bsdf = mat.node_tree.nodes["Principled BSDF"]; bsdf.inputs["Roughness"].default_value = 0.8
mat.node_tree.links.new(tex.outputs[0], bsdf.inputs["Base Color"])
rnd = random.Random(7)


def centroid(p):
    return sum((v.co for v in p.data.vertices), Vector()) / len(p.data.vertices)


def facet(p, target, angle=6):
    if len(p.data.polygons) > target:
        m = p.modifiers.new("d", "DECIMATE"); m.ratio = target / (len(p.data.polygons) * 2)
        bpy.context.view_layer.objects.active = p; bpy.ops.object.modifier_apply(modifier="d")
    bm = bmesh.new(); bm.from_mesh(p.data)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(angle), verts=bm.verts, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(p.data); bm.free()


def paint(p, pick):
    me = p.data
    if not me.uv_layers:
        me.uv_layers.new()
    me.materials.clear(); me.materials.append(mat)
    uv = me.uv_layers.active.data
    for f in me.polygons:
        n = pick(f)
        if n not in ("glow", "lava"):
            r = rnd.random(); n = n if r < 0.5 else n + ("~1" if r < 0.78 else "~2")
        u = (NAMES.index(n) * 4 + 2) / (PW * 4)
        for li in f.loop_indices:
            uv[li].uv = (u, 0.5)
        f.use_smooth = False


def split(p, test, name):
    """move as faces que passam no teste para um objeto novo"""
    bpy.ops.object.select_all(action="DESELECT"); p.select_set(True); bpy.context.view_layer.objects.active = p
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT")
    for f in p.data.polygons:
        f.select = test(f)
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.separate(type="SELECTED"); bpy.ops.object.mode_set(mode="OBJECT")
    new = [x for x in bpy.context.selected_objects if x != p][0]
    new.name = name
    return new


parts = [x for x in sc.objects if x.type == "MESH"]
body = max(parts, key=lambda x: len(x.data.vertices) if abs(centroid(x).x) < 0.5 * S and len(x.data.polygons) < 4000 and (max(v.co.y for v in x.data.vertices) - min(v.co.y for v in x.data.vertices)) > S else 0)
eyes = [x for x in parts if x is not body and abs(centroid(x).x) < 0.3 * S]
legs = [x for x in parts if x is not body and x not in eyes]
# presas: frente-baixo da cabeça
fy = max(v.co.y for v in body.data.vertices)
fangs = split(body, lambda f: f.center.y > 0.40 * S and f.center.z < 0.76 * S, "fangs")
bpy.ops.object.select_all(action="DESELECT"); fangs.select_set(True); bpy.context.view_layer.objects.active = fangs
bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.separate(type="LOOSE"); bpy.ops.object.mode_set(mode="OBJECT")
fang_parts = [x for x in sc.objects if x.name.startswith("fangs")]
print("partes", len(parts), "olhos", len(eyes), "patas", len(legs), "presas", len(fang_parts))

# corpo: facetar e pintar (cabeça mais clara, barriga escura, marca de runa no abdome)
facet(body, 1000, 8)
def body_pick(f):
    c, n = f.center, f.normal
    if n.z < -0.35:
        return "under"
    if c.y > 0.25 * S:
        return "shell2"
    return "shell"
paint(body, body_pick)
mark = split(body, lambda f: f.center.y < -0.25 * S and f.normal.z > 0.45 and abs(f.center.x) < 0.16 * S and ((-f.center.y / S) * 3.2 + abs(f.center.x) / S * 4.5) % 1.0 < 0.28, "Lava_body")
paint(mark, lambda f: "lava")
body.name = "body"
fang_parts = [fangs, split(fangs, lambda f: f.center.x > 0, "fangsR")]
for fp in fang_parts:
    facet(fp, 80)
    paint(fp, lambda f: "fang" if f.center.z < 0.62 * S else "shell2")
    fp.name = "armL" if centroid(fp).x < 0 else "armR"
# olhos maiores e neon
for e in eyes:
    c = centroid(e)
    e.data.transform(Matrix.Translation(c) @ Matrix.Scale(1.45, 4) @ Matrix.Translation(-c))
    facet(e, 40, 3)
    paint(e, lambda f: "glow")
    e.name = "Glow_body"
# patas: facetas, juntas mais claras, garras em brasa
for lg in legs:
    facet(lg, 260)
    paint(lg, lambda f: "under" if f.normal.z < -0.5 else ("joint" if f.center.z > 0.80 * S else "leg"))
# numera as patas da frente (1) para trás (4) em cada lado e corta cada uma em 2 segmentos:
# _A = fêmur (quadril -> joelho), _B = tíbia (joelho -> pé). Imprime quadril, joelho e pé (coordenadas do rig).
def rig(v):
    return f"V({v.x:.2f}, {v.z:.2f}, {-v.y:.2f})"
for sx, side in ((-1, "legL"), (1, "legR")):
    mine = sorted([lg for lg in legs if (centroid(lg).x < 0) == (sx < 0)], key=lambda lg: -centroid(lg).y)
    for i, lg in enumerate(mine, 1):
        nm = f"{side}{i}"
        vs = [v.co.copy() for v in lg.data.vertices]
        foot = max(vs, key=lambda v: abs(v.x))
        hip0 = min(vs, key=lambda v: abs(v.x))
        dirh = Vector((foot.x - hip0.x, foot.y - hip0.y, 0)).normalized()
        hd = lambda v: (v - hip0).dot(dirh)
        top = max(vs, key=lambda v: v.z)  # joelho = ponto mais alto da pata
        kd = hd(top)
        # quadril de verdade: onde a pata sai do corpo (~1 stud do centro)
        near = [v for v in vs if 0.9 < abs(v.x) < 1.4] or vs
        hip = sum(near, Vector()) / len(near)
        kn = [v for v in vs if abs(hd(v) - kd) < 0.35] or [top]
        knee = sum(kn, Vector()) / len(kn)
        print(f"LEG {nm} = {{ {rig(hip)}, {rig(knee)}, {rig(foot)} }},")
        tib = split(lg, lambda f, kd=kd, hip0=hip0, dirh=dirh: (f.center - hip0).dot(dirh) > kd, nm + "_B")
        claw = split(tib, lambda f: f.center.z < 0.10 * S, "Lava_" + nm + "_B")
        paint(claw, lambda f: "lava")
        lg.name = nm + "_A"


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
for x in [x for x in sc.objects if x.type == "MESH"]:
    key = x.name.split(".")[0]
    groups.setdefault(key, []).append(x)
final = [join(v, k) for k, v in groups.items()]
mn = Vector((1e9,) * 3); mx = -mn; tris = 0
for x in final:
    tris += len(x.data.polygons)
    for v in x.data.vertices:
        w = x.matrix_world @ v.co; mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    print("G", x.name, len(x.data.polygons))
c = (mn + mx) / 2
print(f"BBOX aranha: height = {mx.z - mn.z:.2f}, center = Vector3.new({c.x:.2f}, {c.z:.2f}, {-c.y:.2f}) tris = {tris} width = {mx.x - mn.x:.2f}")
bpy.ops.object.select_all(action="DESELECT")
for x in final:
    x.select_set(True)
img.filepath_raw = os.path.join(OUT, "aranha_palette.png"); img.file_format = "PNG"; img.save()
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "aranha.glb"), export_format="GLB", use_selection=True)

# prévia
for x in final:
    if x.name.startswith(("Glow", "Lava")):
        m2 = bpy.data.materials.new("e"); m2.use_nodes = True; b2 = m2.node_tree.nodes["Principled BSDF"]
        col = (0.75, 0.25, 1.0, 1) if x.name.startswith("Glow") else (0.9, 0.2, 1.0, 1)
        b2.inputs["Base Color"].default_value = col; b2.inputs["Emission Color"].default_value = col; b2.inputs["Emission Strength"].default_value = 2.5
        x.data.materials.clear(); x.data.materials.append(m2)
bpy.ops.mesh.primitive_plane_add(size=200); g = bpy.context.active_object
gm = bpy.data.materials.new("g"); gm.use_nodes = True; gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.16, 0.14, 0.2, 1); g.data.materials.append(gm)
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.22, 0.18, 0.32, 1)
bpy.ops.object.light_add(type="SUN"); sun = bpy.context.active_object; sun.rotation_euler = (0.85, 0, 2.9); sun.data.energy = 3.5
sc.render.engine = "CYCLES"; sc.cycles.samples = int(os.environ.get("SAMPLES", "20")); sc.cycles.use_denoising = True
sc.render.resolution_x = sc.render.resolution_y = 700
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 35
tgt = Vector((0, 0, 0.55 * S))
for n, p in {"frente": (0, 2.9, 0.9), "q34": (2.2, 2.2, 1.3), "lado": (3.1, 0, 0.7), "close": (0.5, 1.5, 0.95)}.items():
    cam.location = Vector(p) * S
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(OUT, f"aranha_{n}.png"); bpy.ops.render.render(write_still=True)
print("DONE")
