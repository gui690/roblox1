# Boss Serpente (cobra de gelo) a partir de "Monster Cobra" by Calore (Blend Swap 70690), CC-BY 3.0.
# Uso: python boss_serpente_blender.py -- "Monster Cobra.blend" <pasta>
# Gera serpente.glb no layout do rig do BossService (tudo no grupo body):
# body = corpo facetado, Glow_body = olhos (neon def.eye), Lava_body = marcas do capuz e presas (neon def.accent).
# Também gera serpente_preview.png (frente + lado).
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix
SRC, OUT = sys.argv[sys.argv.index("--") + 1:]
os.makedirs(OUT, exist_ok=True)
H = float(os.environ.get("ALTURA", "20"))  # altura final (studs do rig, escala 1)
PREVIEW = os.environ.get("PREVIEW", "1") == "1"
bpy.ops.wm.open_mainfile(filepath=SRC, load_ui=False, use_scripts=False)
sc = bpy.context.scene
for o in list(sc.objects):
    if o.type in ("LIGHT", "CAMERA"):
        bpy.data.objects.remove(o)
o = bpy.data.objects["Cube"]
curve = bpy.data.objects["NurbsPath"]
me = o.data

# ---- 1) pose mais imponente, antes do modificador de curva ----
# malha crua: comprimento em y (cauda -27.8 -> cabeça -2.75), largura em x (espelhada), espessura em z (barriga em z<0)
def smoothstep(a, b, x):
    t = min(1, max(0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)
# grupos de vértice (sobrevivem aos modificadores) para saber onde fica cada região depois
gh = o.vertex_groups.new(name="head"); gk = o.vertex_groups.new(name="hood"); gb = o.vertex_groups.new(name="belly"); gu = o.vertex_groups.new(name="u")
for v in me.vertices:
    gu.add([v.index], (v.co.y + 28) / 26, "REPLACE")
    if v.co.y > -3.9:
        gh.add([v.index], 1.0, "REPLACE")
    if -6.8 < v.co.y < -4.0:
        gk.add([v.index], 1.0, "REPLACE")
    if v.normal.z < -0.55:
        gb.add([v.index], 1.0, "REPLACE")
ZC = -0.11
for v in me.vertices:
    y = v.co.y
    thick = 1.75 - 0.45 * (1 - smoothstep(-28, -16, y))  # cauda mais fina
    hood = 1 + 1.35 * math.exp(-((y + 5.0) / 1.0) ** 2)  # capuz bem aberto
    head = 1 + 0.85 * smoothstep(-4.4, -3.4, y)
    v.co.x *= thick * hood * head
    v.co.z = ZC + (v.co.z - ZC) * thick * head
# pescoço mais alto: estica só a parte erguida da curva
for s in curve.data.splines:
    for p in s.points:
        if p.co.z > 0.02:
            p.co.z *= 1.55

bpy.context.view_layer.objects.active = o
o.select_set(True)
for m in list(o.modifiers):
    bpy.ops.object.modifier_apply(modifier=m.name)
bpy.data.objects.remove(curve)
o.data.transform(o.matrix_world)
o.matrix_world = Matrix()

# escala/centro: altura H, apoiada no chão, centro xy na origem
vs = [v.co for v in o.data.vertices]
mn = Vector(map(min, *vs)); mx = Vector(map(max, *vs))
k = H / (mx.z - mn.z)
c = (mn + mx) / 2
o.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation(Vector((-c.x, -c.y, -mn.z))))

def wpos(group):
    gi = o.vertex_groups[group].index
    pts = [v.co.copy() for v in o.data.vertices if any(g.group == gi and g.weight > 0.5 for g in v.groups)]
    return pts
head_pts = wpos("head")
hc = sum(head_pts, Vector()) / len(head_pts)
tip = max(head_pts, key=lambda p: p.y)  # focinho (frente = +y)
top = max(head_pts, key=lambda p: p.z)

# ---- 2) facetar ----
def facet(p, target, angle=6):
    if len(p.data.polygons) > target:
        m = p.modifiers.new("d", "DECIMATE"); m.ratio = target / len(p.data.polygons)
        bpy.context.view_layer.objects.active = p; bpy.ops.object.modifier_apply(modifier="d")
    bm = bmesh.new(); bm.from_mesh(p.data)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(angle), verts=bm.verts, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(p.data); bm.free()
facet(o, int(os.environ.get("TRIS", "1700")), 5)

# ---- 3) paleta (textura de paleta como a aranha) ----
PAL = {"scale": (0.42, 0.70, 0.95), "scale2": (0.12, 0.26, 0.62), "belly": (0.90, 0.96, 1.0), "ice": (0.75, 0.95, 1.0),
       "dark": (0.06, 0.12, 0.32), "fang": (0.92, 0.96, 1.0), "glow": (1, 1, 1), "lava": (1, 1, 1)}
for n, col in list(PAL.items()):
    if n not in ("glow", "lava"):
        PAL[n + "~1"] = tuple(v * 0.84 for v in col)
        PAL[n + "~2"] = tuple(min(1, v * 1.15 + 0.02) for v in col)
NAMES = list(PAL); PW = len(NAMES)
img = bpy.data.images.new("serpente_palette", PW * 4, 4)
px = []
for _ in range(4):
    for n in NAMES:
        px += [*PAL[n], 1.0] * 4
img.pixels = px
mat = bpy.data.materials.new("serpente"); mat.use_nodes = True
tex = mat.node_tree.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.interpolation = "Closest"
bsdf = mat.node_tree.nodes["Principled BSDF"]; bsdf.inputs["Roughness"].default_value = 0.6
mat.node_tree.links.new(tex.outputs[0], bsdf.inputs["Base Color"])
rnd = random.Random(11)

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

def fw(f, group):
    gi = o.vertex_groups[group].index
    tot = 0
    for vi in f.vertices:
        for g in o.data.vertices[vi].groups:
            if g.group == gi:
                tot += g.weight
    return tot / len(f.vertices)

hood_pts = wpos("hood")
kc = sum(hood_pts, Vector()) / len(hood_pts)
hwk = max(abs(p.x - kc.x) for p in hood_pts)
hzk = max(abs(p.z - kc.z) for p in hood_pts)
def body_pick(f):
    u = fw(f, "u")
    if fw(f, "head") > 0.5:
        # cabeça clara para destacar do capuz escuro atrás
        return "scale" if f.normal.z > 0.5 else "ice"
    if fw(f, "hood") > 0.5:
        # frente do capuz escura com chevrons claros; costas do capuz azul-escuro
        if fw(f, "belly") > 0.5:
            return "belly" if ((f.center.z - kc.z) / hzk * 2.2) % 1.0 < 0.25 else "dark"
        return "scale2"
    if fw(f, "belly") > 0.5:
        return "belly"
    band = (u * 16) % 1.0  # faixas ao longo do corpo
    return "scale2" if band < 0.28 else ("ice" if band > 0.88 else "scale")
paint(o, body_pick)

def split(p, test, name):
    bpy.ops.object.select_all(action="DESELECT"); p.select_set(True); bpy.context.view_layer.objects.active = p
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="DESELECT"); bpy.ops.object.mode_set(mode="OBJECT")
    n = 0
    for f in p.data.polygons:
        f.select = test(f); n += f.select
    if not n:
        return None
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.separate(type="SELECTED"); bpy.ops.object.mode_set(mode="OBJECT")
    new = [x for x in bpy.context.selected_objects if x is not p][0]
    new.name = name
    return new

# marcas do capuz: duas manchas de "óculos" nas costas do capuz -> Lava_body
def hood_mark(f):
    if fw(f, "hood") < 0.5 or fw(f, "belly") > 0.3 or f.normal.y > -0.2:
        return False
    d = f.center - kc
    return min(math.hypot(d.x - sx * 0.48 * hwk, d.z - 0.15 * hzk) for sx in (-1, 1)) < 0.24 * hwk
mark = split(o, hood_mark, "Lava_body")
if mark:
    paint(mark, lambda f: "lava")
o.name = "body"; o.data.name = "body"

# ---- 4) olhos e presas (peças novas, facetadas) ----
ys = sorted(p.y for p in head_pts)
yb, yf = ys[int(len(ys) * 0.05)], ys[int(len(ys) * 0.9)]  # nuca e ponta do focinho (sem a língua)
fwd = Vector((0, 1, 0)); side = Vector((1, 0, 0))
def ico(name, pos, r, sub=1, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=pos)
    e = bpy.context.active_object; e.name = name
    e.scale = scale; bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return e
def hit(origin, direction):
    ok, loc, nrm, _ = o.ray_cast(origin, direction)
    return (loc, nrm) if ok else (None, None)
# altura do topo da cabeça na região dos olhos
ey = yb + (yf - yb) * 0.55
ztop, _ = hit(Vector((hc.x, ey, H * 1.5)), Vector((0, 0, -1)))
ez = (ztop.z if ztop else top.z) - 0.035 * H
for sx in (-1, 1):
    loc, nrm = hit(Vector((hc.x + sx * H, ey, ez)), Vector((-sx, 0, 0)))
    if loc is None:
        continue
    e = ico("Glow_body", loc - Vector((sx * 0.006 * H, 0, 0)), 0.03 * H, 1, (0.85, 1.35, 0.7))
    paint(e, lambda f: "glow")
    # sobrancelha brava: cunha escura inclinada para o focinho, logo acima do olho
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc + Vector((-sx * 0.004 * H, 0.004 * H, 0.03 * H)))
    br = bpy.context.active_object; br.name = "body"
    br.scale = (0.034 * H, 0.085 * H, 0.02 * H); br.rotation_euler = (math.radians(-32), 0, math.radians(sx * 16))
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    paint(br, lambda f: "dark")
# presas: cones descendo da frente da boca
fy = yb + (yf - yb) * 0.9
mz = ez - 0.045 * H
for sx in (-1, 1):
    pos = Vector((hc.x + sx * 0.03 * H, fy, mz))
    bpy.ops.mesh.primitive_cone_add(vertices=5, radius1=0.013 * H, radius2=0.0, depth=0.07 * H, location=pos - Vector((0, 0, 0.03 * H)))
    fg = bpy.context.active_object; fg.rotation_euler = (math.pi + 0.3, 0, 0); bpy.ops.object.transform_apply(rotation=True)
    fg.name = "Lava_body"; paint(fg, lambda f: "lava")

# ---- 5) juntar por nome e exportar ----
def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for x in objs:
        x.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    r = bpy.context.active_object; r.name = name; r.data.name = name
    for f in r.data.polygons:
        f.use_smooth = False
    return r
groups = {}
for x in [x for x in sc.objects if x.type == "MESH"]:
    groups.setdefault(x.name.split(".")[0], []).append(x)
final = [join(v, kk) for kk, v in groups.items()]
for x in final:
    x.vertex_groups.clear()
mn = Vector((1e9,) * 3); mx = -mn; tris = 0
for x in final:
    tris += len(x.data.polygons)
    for v in x.data.vertices:
        w = x.matrix_world @ v.co; mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
    print("G", x.name, len(x.data.polygons))
c = (mn + mx) / 2
print(f"BBOX serpente: height = {mx.z - mn.z:.2f}, center = Vector3.new({c.x:.2f}, {c.z:.2f}, {-c.y:.2f}) tris = {tris} width = {mx.x - mn.x:.2f}")
bpy.ops.object.select_all(action="DESELECT")
for x in final:
    x.select_set(True)
img.filepath_raw = os.path.join(OUT, "serpente_palette.png"); img.file_format = "PNG"; img.save()
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "serpente.glb"), export_format="GLB", use_selection=True)

# ---- 6) prévia (frente + lado) ----
if PREVIEW:
    for x in final:
        if x.name.startswith(("Glow", "Lava")):
            m2 = bpy.data.materials.new("neon" + x.name); m2.use_nodes = True
            b2 = m2.node_tree.nodes["Principled BSDF"]
            col = (0.4, 1.0, 1.0, 1) if x.name.startswith("Glow") else (0.55, 0.9, 1.0, 1)
            b2.inputs["Emission Color"].default_value = col; b2.inputs["Emission Strength"].default_value = 6
            b2.inputs["Base Color"].default_value = col
            x.data.materials.clear(); x.data.materials.append(m2)
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.5, 0.65, 0.85, 1)
    w.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.7
    bpy.ops.mesh.primitive_plane_add(size=200)
    gm = bpy.data.materials.new("g"); gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.35, 0.4, 1)
    bpy.context.active_object.data.materials.append(gm)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(50), 0, math.radians(30)); sc.collection.objects.link(sun)
    sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = int(os.environ.get("SAMPLES", "24"))
    sc.cycles.use_denoising = True
    sc.render.resolution_x = sc.render.resolution_y = 600; sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "Standard"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.lens = 40
    tgt = Vector((0, 0, H * 0.45))
    shots = []
    for nm, pos in (("front", Vector((H * 0.55, H * 1.7, H * 0.75))), ("side", Vector((H * 1.8, -H * 0.2, H * 0.6)))):
        cam.location = pos; cam.rotation_euler = (tgt - pos).to_track_quat("-Z", "Y").to_euler()
        f = os.path.join(OUT, f"serpente_{nm}.png"); sc.render.filepath = f; bpy.ops.render.render(write_still=True); shots.append(f)
    a = bpy.data.images.load(shots[0]); b = bpy.data.images.load(shots[1])
    out = bpy.data.images.new("prev", 1200, 600)
    pa = list(a.pixels); pb = list(b.pixels); po = [0.0] * (1200 * 600 * 4)
    for y in range(600):
        po[(y * 1200) * 4:(y * 1200 + 600) * 4] = pa[y * 600 * 4:(y + 1) * 600 * 4]
        po[(y * 1200 + 600) * 4:(y * 1200 + 1200) * 4] = pb[y * 600 * 4:(y + 1) * 600 * 4]
    out.pixels = po; out.filepath_raw = os.path.join(OUT, "serpente_preview.png"); out.file_format = "PNG"; out.save()
