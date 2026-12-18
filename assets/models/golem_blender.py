import bpy, bmesh, math, random, sys, os
from mathutils import Vector, Euler, Matrix

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/golem"
os.makedirs(OUT, exist_ok=True)
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

# ---------------- paleta (textura única) ----------------
PALETTE = {
    "wood": (0.55, 0.30, 0.13), "wood2": (0.66, 0.38, 0.17), "wood3": (0.40, 0.21, 0.09),
    "woodlight": (0.78, 0.50, 0.26), "leaf": (0.30, 0.68, 0.16), "leaf2": (0.45, 0.80, 0.20),
    "leaf3": (0.18, 0.48, 0.10), "vine": (0.16, 0.42, 0.10), "dark": (0.08, 0.05, 0.04),
    "glow": (0.55, 1.0, 0.25),
}
NAMES = list(PALETTE)
PW = len(NAMES)
img = bpy.data.images.new("golem_palette", width=PW * 4, height=4)
px = []
for y in range(4):
    for i, n in enumerate(NAMES):
        c = PALETTE[n]
        for _ in range(4):
            px += [c[0], c[1], c[2], 1.0]
img.pixels = px
img.filepath_raw = os.path.join(OUT, "golem_palette.png")
img.file_format = "PNG"
img.save()

def make_mat(name, emit=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    if emit:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 4.0
    return m

MAT = make_mat("Golem")
MAT_GLOW = make_mat("GolemGlow", emit=True)

# rig (Roblox: x, y=cima, z=-frente) -> Blender (x, -z, y)
def R(x, y, z):
    return Vector((x, -z, y))

parts = {}  # group -> [objs]
glows = {}

def set_uv(obj, color):
    i = NAMES.index(color)
    u = (i * 4 + 2) / (PW * 4)
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new()
    for loop in me.uv_layers.active.data:
        loop.uv = (u, 0.5)

def finish(obj, group, color, glow=False):
    set_uv(obj, color)
    obj.data.materials.clear()
    obj.data.materials.append(MAT_GLOW if glow else MAT)
    (glows if glow else parts).setdefault(group, []).append(obj)
    return obj

def apply_mods(obj):
    bpy.context.view_layer.objects.active = obj
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)

def block(group, pos, size, color, rot=(0, 0, 0), bevel=0.22, jitter=0.05, glow=False):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    o = bpy.context.active_object
    o.scale = size
    o.rotation_euler = Euler((rot[0] + random.uniform(-jitter, jitter), rot[1] + random.uniform(-jitter, jitter), rot[2] + random.uniform(-jitter, jitter)))
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        b = o.modifiers.new("b", "BEVEL")
        b.width = min(size) * bevel
        b.segments = 1
        b.limit_method = "NONE"
        apply_mods(o)
    return finish(o, group, color, glow)

def chunk(group, rpos, rsize, color, rot=(0, 0, 0), **kw):
    # posição/tamanho em coordenadas do rig (Roblox)
    return block(group, R(*rpos), Vector((rsize[0], rsize[2], rsize[1])), color, rot, **kw)

def leafy(group, rpos, r, n=4):
    for i in range(n):
        p = R(*rpos) + Vector((random.uniform(-r, r) * 0.6, random.uniform(-r, r) * 0.6, random.uniform(-r, r) * 0.3))
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1, location=p)
        o = bpy.context.active_object
        s = r * random.uniform(0.5, 0.85)
        o.scale = (s * random.uniform(0.9, 1.3), s * random.uniform(0.9, 1.3), s * random.uniform(0.55, 0.8))
        o.rotation_euler = Euler([random.uniform(0, 6.28) for _ in range(3)])
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        finish(o, group, random.choice(["leaf", "leaf2", "leaf3"]))

def cone(group, base, direction, length, r1, r2, color, glow=False):
    d = direction.normalized()
    mid = base + d * (length / 2)
    bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=r1, radius2=r2, depth=length, location=mid)
    o = bpy.context.active_object
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    finish(o, group, color, glow)
    return base + d * length

def hexrune(group, rpos, r, normal_rot=(0, 0, 0)):
    # hexágono de 6 barras brilhantes virado para a frente
    c = R(*rpos)
    for i in range(6):
        a = math.radians(i * 60)
        mid = c + Vector((math.cos(a) * r * 0.866, 0, math.sin(a) * r * 0.866))
        bpy.ops.mesh.primitive_cube_add(size=1, location=mid)
        o = bpy.context.active_object
        o.scale = (0.24, 0.2, r * 1.06)
        o.rotation_euler = Euler((0, -a, 0))
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        finish(o, group, "glow", glow=True)
    chunk(group, rpos, (r * 0.5, r * 0.5, 0.16), "glow", rot=(0, 0, math.pi / 4), bevel=0, jitter=0, glow=True)

def vine(group, rpoints, radius=0.14):
    cu = bpy.data.curves.new("vine", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = 1
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(rpoints) - 1)
    for bp, rp in zip(sp.bezier_points, rpoints):
        bp.co = R(*rp)
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    o = bpy.data.objects.new("vine", cu)
    bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    o = bpy.context.active_object
    finish(o, group, "vine")

# ---------------- corpo ----------------
SX = 5.4
for side, g in ((-1, "legL"), (1, "legR")):
    x = side * 2.2
    chunk(g, (x, 3.4, 0), (3.4, 3.2, 3.4), "wood")
    chunk(g, (x, 1.7, 0), (3.0, 2.4, 3.0), "wood3")
    chunk(g, (x, 0.65, -0.5), (3.9, 1.4, 4.5), "wood2")
    chunk(g, (x + side * 0.3, 3.6, -1.6), (2.0, 1.8, 0.8), "woodlight", rot=(0.1, 0, side * 0.1))
    leafy(g, (x, 3.6, -1.6), 1.4, 6)
    leafy(g, (x, 1.2, 1.4), 0.9, 2)
    for dx in (-1.1, 0, 1.1):
        chunk(g, (x + dx, 0.35, -2.85), (0.9, 0.7, 0.9), "wood3", bevel=0.25)

chest_rot = (-0.15, 0, 0)
chunk("body", (0, 5.4, 0.2), (5.6, 2.6, 4.2), "wood3")
chunk("body", (0, 7.2, -0.3), (6.4, 3.4, 4.8), "wood")
chunk("body", (0, 9.8, -0.2), (8.6, 4.4, 5.6), "wood", rot=chest_rot)
# placas do peito
for sx in (-1, 1):
    chunk("body", (sx * 2.1, 10.2, -2.9), (3.6, 2.6, 0.7), "wood2", rot=(-0.15, 0, sx * 0.08))
chunk("body", (0, 7.4, -2.75), (4.4, 2.2, 0.6), "woodlight")
chunk("body", (0, 11.5, 1.2), (7.6, 2.8, 4.4), "wood2")
# cabeça
chunk("body", (0, 12.4, -2.6), (4.2, 3.8, 3.8), "wood")
chunk("body", (0, 13.45, -4.35), (4.4, 0.9, 0.8), "wood3")  # sobrancelha
chunk("body", (0, 11.2, -4.25), (3.2, 1.4, 1.2), "wood2")  # mandíbula
chunk("body", (0, 12.2, -4.6), (0.8, 0.9, 0.6), "wood2")  # nariz
chunk("body", (0, 11.25, -4.9), (2.0, 0.25, 0.1), "dark", bevel=0)
for sx in (-1, 1):
    chunk("body", (sx * 0.98, 12.85, -4.55), (1.15, 0.55, 0.3), "glow", rot=(0, sx * -0.18, 0), bevel=0.1, jitter=0, glow=True)
# chifres
for sx in (-1, 1):
    p = R(sx * 1.6, 13.9, -2.4)
    p = cone("body", p, Vector((sx * 0.8, 0.0, 0.6)), 1.6, 0.55, 0.42, "wood2")
    p = cone("body", p, Vector((sx * 0.25, 0.1, 1.0)), 1.5, 0.42, 0.28, "wood2")
    cone("body", p, Vector((-sx * 0.25, 0.05, 1.0)), 1.1, 0.28, 0.06, "wood3")
# folhas
leafy("body", (0, 14.6, -2.4), 2.3, 12)
leafy("body", (0, 15.4, -1.6), 1.6, 6)
leafy("body", (-1.7, 14.2, -1.6), 1.4, 3)
leafy("body", (1.7, 14.2, -1.6), 1.4, 3)
leafy("body", (0, 12.9, 2.0), 2.6, 12)
leafy("body", (0, 10.6, 3.0), 2.2, 8)
leafy("body", (-3.2, 11.6, 0.4), 1.8, 6)
leafy("body", (3.2, 11.6, 0.4), 1.8, 6)
leafy("body", (-2.6, 9.2, -3.2), 0.9, 3)
leafy("body", (2.8, 8.4, -3.1), 0.9, 3)
leafy("body", (0, 5.8, -2.4), 1.6, 8)
leafy("body", (-2.6, 5.6, -1.8), 1.1, 4)
leafy("body", (2.4, 6.2, -2.2), 0.9, 2)
# runa do peito
hexrune("body", (0, 9.7, -3.3), 1.35)
# cipós
vine("body", [(-4.0, 11.6, -2.5), (-2.2, 9.4, -3.3), (-0.6, 7.6, -3.0), (1.8, 6.0, -2.6)])
vine("body", [(3.9, 11.2, -2.2), (3.2, 8.5, -3.0), (2.6, 6.6, -2.7)])
vine("body", [(-3.0, 6.0, -2.4), (0, 5.5, -2.5), (3.0, 6.0, -2.4)], 0.18)

for side, g in ((-1, "armL"), (1, "armR")):
    x = side * SX
    chunk(g, (x, 10.8, 0), (3.9, 3.7, 3.9), "wood2")
    chunk(g, (x, 8.0, 0), (3.0, 3.4, 3.0), "wood3")
    chunk(g, (x, 5.4, -0.2), (3.9, 3.4, 3.9), "wood")
    chunk(g, (x, 2.8, -0.4), (4.7, 3.5, 4.7), "wood2")
    chunk(g, (x + side * 0.4, 3.4, -2.6), (2.4, 1.6, 0.6), "woodlight")
    for dx in (-1.4, 0, 1.4):
        chunk(g, (x + dx, 1.0, -1.8), (1.1, 1.4, 1.1), "wood3", bevel=0.25)
    leafy(g, (x, 12.6, 0.2), 2.3, 11)
    leafy(g, (x + side * 1.6, 11.6, -0.6), 1.3, 4)
    leafy(g, (x + side * 0.6, 6.4, 1.0), 1.4, 5)
    leafy(g, (x - side * 1.4, 4.4, -1.6), 1.0, 3)
    leafy(g, (x, 4.6, 1.8), 1.2, 4)
    hexrune(g, (x, 2.9, -2.85), 0.95)
    vine(g, [(x - 1.6, 9.6, -1.3), (x, 7.6, -1.7), (x + 1.7, 6.2, -1.3), (x + 1.2, 4.2, -2.2)])

# ---------------- juntar por grupo ----------------
def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    o.data.name = name
    bpy.ops.object.shade_flat()
    return o

final = []
for g, objs in parts.items():
    final.append(join(objs, g))
for g, objs in glows.items():
    final.append(join(objs, "Glow_" + g))

# ---------------- exportar ----------------
bpy.ops.object.select_all(action="DESELECT")
for o in final:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "golem.glb"), export_format="GLB", use_selection=True, export_apply=True)
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "golem.fbx"), use_selection=True, path_mode="COPY", embed_textures=True, apply_unit_scale=True, axis_forward="-Z", axis_up="Y")

# ---------------- render de prévia ----------------
world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.75, 1.0, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
ground = bpy.context.active_object
gm = bpy.data.materials.new("ground")
gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.25, 0.6, 0.15, 1)
ground.data.materials.append(gm)
bpy.ops.object.light_add(type="SUN", location=(10, -10, 20))
sun = bpy.context.active_object
sun.data.energy = 3.5
sun.rotation_euler = Euler((math.radians(50), 0, math.radians(35)))

scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = int(os.environ.get("SAMPLES", "48"))
scene.cycles.use_denoising = True
scene.render.resolution_x = 900
scene.render.resolution_y = 900
cam_data = bpy.data.cameras.new("cam")
cam_data.lens = 50
cam = bpy.data.objects.new("cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
target = Vector((0, 0, 8.2))
for name, pos in (("front", Vector((14, 34, 12))), ("side", Vector((36, 8, 10)))):
    cam.location = pos
    cam.rotation_euler = (target - pos).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, f"golem_{name}.png")
    bpy.ops.render.render(write_still=True)
print("DONE")
