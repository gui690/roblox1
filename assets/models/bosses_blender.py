# Gera yeti / magma / cosmic no Blender (headless):
#   python bosses_blender.py -- <pasta_saida> <estilo>
# Peças: body/armL/armR/legL/legR, Glow_<grupo> (cor dos olhos), Lava_<grupo> (cor de destaque)
import bpy, math, random, sys, os
from mathutils import Vector, Euler

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/boss"
STYLE = ARGS[1] if len(ARGS) > 1 else "yeti"
os.makedirs(OUT, exist_ok=True)
random.seed(11)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

PALETTES = {
    "yeti": {
        "fur": (0.93, 0.96, 1.0), "fur2": (0.82, 0.89, 0.97), "fur3": (0.68, 0.79, 0.92),
        "skin": (0.40, 0.66, 0.92), "skin2": (0.27, 0.48, 0.78), "ice": (0.55, 0.86, 1.0),
        "ice2": (0.80, 0.96, 1.0), "mouth": (0.20, 0.05, 0.12), "tooth": (0.98, 0.98, 0.95),
        "glow": (0.25, 0.87, 1.0), "lava": (0.55, 0.85, 1.0),
    },
    "magma": {
        "rock": (0.17, 0.13, 0.12), "rock2": (0.25, 0.19, 0.17), "rock3": (0.10, 0.08, 0.08),
        "ash": (0.34, 0.27, 0.23), "horn": (0.22, 0.16, 0.13), "bone": (0.80, 0.70, 0.55),
        "gold": (0.85, 0.58, 0.15), "dark": (0.05, 0.03, 0.03),
        "glow": (1.0, 0.9, 0.25), "lava": (1.0, 0.43, 0.04),
    },
    "cosmic": {
        "void": (0.18, 0.10, 0.35), "void2": (0.27, 0.15, 0.48), "void3": (0.10, 0.06, 0.22),
        "gold": (0.92, 0.74, 0.32), "gold2": (0.70, 0.50, 0.20), "dark": (0.04, 0.03, 0.08),
        "crystal": (0.75, 0.45, 1.0), "glow": (0.47, 1.0, 1.0), "lava": (0.75, 0.35, 1.0),
    },
}
PALETTE = PALETTES[STYLE]
NAMES = list(PALETTE)
PW = len(NAMES)
img = bpy.data.images.new(STYLE + "_palette", width=PW * 4, height=4)
px = []
for y in range(4):
    for n in NAMES:
        c = PALETTE[n]
        for _ in range(4):
            px += [c[0], c[1], c[2], 1.0]
img.pixels = px
img.filepath_raw = os.path.join(OUT, STYLE + "_palette.png")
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
    bsdf.inputs["Roughness"].default_value = 0.75
    if emit:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 4.0
    return m


MAT = make_mat(STYLE)
MAT_E = make_mat(STYLE + "Glow", emit=True)


def R(x, y, z):  # rig Roblox (x, y cima, -z frente) -> Blender
    return Vector((x, -z, y))


buckets = {"": {}, "Glow_": {}, "Lava_": {}}


def finish(o, group, color):
    kind = "Glow_" if color == "glow" else "Lava_" if color == "lava" else ""
    i = NAMES.index(color)
    u = (i * 4 + 2) / (PW * 4)
    if not o.data.uv_layers:
        o.data.uv_layers.new()
    for loop in o.data.uv_layers.active.data:
        loop.uv = (u, 0.5)
    o.data.materials.clear()
    o.data.materials.append(MAT_E if kind else MAT)
    buckets[kind].setdefault(group, []).append(o)
    return o


def apply_mods(o):
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def chunk(group, rpos, rsize, color, rot=(0, 0, 0), bevel=0.22, jitter=0.05):
    bpy.ops.mesh.primitive_cube_add(size=1, location=R(*rpos))
    o = bpy.context.active_object
    o.scale = (rsize[0], rsize[2], rsize[1])
    o.rotation_euler = Euler([r + random.uniform(-jitter, jitter) for r in (rot[0], rot[2], rot[1])])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        b = o.modifiers.new("b", "BEVEL")
        b.width = min(rsize) * bevel
        b.segments = 1
        b.limit_method = "NONE"
        apply_mods(o)
    return finish(o, group, color)


def blob(group, rpos, rsize, color, sub=2, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=0.5, location=R(*rpos))
    o = bpy.context.active_object
    o.scale = (rsize[0], rsize[2], rsize[1])
    o.rotation_euler = Euler((rot[0], rot[2], rot[1]))
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return finish(o, group, color)


def tufts(group, rpos, r, n, colors, flat=0.7):
    for _ in range(n):
        p = R(*rpos) + Vector([random.uniform(-r, r) * 0.6 for _ in range(2)] + [random.uniform(-r, r) * 0.35])
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1, location=p)
        o = bpy.context.active_object
        s = r * random.uniform(0.5, 0.85)
        o.scale = (s * random.uniform(0.9, 1.3), s * random.uniform(0.9, 1.3), s * flat)
        o.rotation_euler = Euler([random.uniform(0, 6.28) for _ in range(3)])
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        finish(o, group, random.choice(colors))


def cone(group, base, d, length, r1, r2, color, verts=6):
    d = d.normalized()
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=length, location=base + d * (length / 2))
    o = bpy.context.active_object
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    finish(o, group, color)
    return base + d * length


def rcone(group, rbase, rdir, length, r1, r2, color, verts=6):
    return cone(group, R(*rbase), R(*rdir), length, r1, r2, color, verts)


def torus(group, rpos, major, minor, color, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=20, minor_segments=6,
                                     location=R(*rpos), rotation=(rot[0], rot[2], rot[1]))
    o = bpy.context.active_object
    return finish(o, group, color)


def crystals(group, rpos, rdir, n, size, color, spread=0.6):
    base = R(*rpos)
    d0 = R(*rdir).normalized()
    for i in range(n):
        d = (d0 + Vector([random.uniform(-spread, spread) for _ in range(3)])).normalized()
        L = size * random.uniform(0.7, 1.3)
        cone(group, base + Vector([random.uniform(-0.4, 0.4) for _ in range(3)]) * size, d, L, L * 0.22, 0.02, color, 6)


def plated(group, rpos, rsize, rocks, rot=(0, 0, 0)):
    # núcleo de lava + placas de rocha com frestas
    x, y, z = rpos
    sx, sy, sz = rsize
    chunk(group, rpos, (sx * 0.9, sy * 0.9, sz * 0.9), "lava", rot, bevel=0.1, jitter=0)
    for axis in range(3):
        for sgn in (-1, 1):
            # 2x2 placas em cada face
            dims = [sx, sy, sz]
            other = [a for a in range(3) if a != axis]
            for i in (-1, 1):
                for j in (-1, 1):
                    c = [x, y, z]
                    c[axis] += sgn * dims[axis] * 0.36
                    c[other[0]] += i * dims[other[0]] * 0.245
                    c[other[1]] += j * dims[other[1]] * 0.245
                    s = [0, 0, 0]
                    s[axis] = dims[axis] * 0.3
                    s[other[0]] = dims[other[0]] * 0.45
                    s[other[1]] = dims[other[1]] * 0.45
                    chunk(group, c, s, random.choice(rocks), rot, bevel=0.18, jitter=0.07)


ARM_X, LEG_X = 5.4, 2.2
SIDES = ((-1, "legL", "armL"), (1, "legR", "armR"))


# ======================= YETI =======================
def yeti():
    F = ["fur", "fur2", "fur", "fur3"]
    for side, lg, _ in SIDES:
        x = side * LEG_X
        blob(lg, (x, 3.5, 0), (3.6, 3.6, 3.6), "fur")
        tufts(lg, (x, 3.2, 0), 1.9, 9, F)
        blob(lg, (x, 1.7, 0), (3.0, 2.6, 3.0), "fur2")
        chunk(lg, (x, 0.6, -0.5), (3.6, 1.2, 4.6), "skin", bevel=0.3)
        for dx in (-1.05, 0, 1.05):
            rcone(lg, (x + dx, 0.5, -2.7), (0, -0.3, -1), 0.9, 0.3, 0.04, "ice2")
    # tronco
    blob("body", (0, 5.6, 0.2), (6.0, 3.2, 4.6), "fur2")
    blob("body", (0, 7.6, -0.2), (7.0, 4.0, 5.2), "fur")
    blob("body", (0, 10.0, -0.2), (9.4, 5.0, 6.2), "fur")
    blob("body", (0, 11.6, 1.2), (8.0, 3.4, 5.0), "fur2")
    tufts("body", (0, 10.4, -1.0), 3.6, 22, F)
    tufts("body", (0, 7.4, -0.8), 2.8, 12, F)
    tufts("body", (0, 11.8, 1.6), 3.2, 14, F)
    tufts("body", (0, 5.2, -0.4), 2.4, 8, F)
    # peito azul (pele)
    for sx in (-1, 1):
        chunk("body", (sx * 1.7, 9.6, -3.2), (3.0, 2.6, 0.8), "skin", rot=(-0.12, 0, sx * 0.06), bevel=0.35)
    chunk("body", (0, 7.2, -2.9), (3.6, 2.4, 0.7), "skin2", bevel=0.35)
    # cabeça
    blob("body", (0, 12.5, -2.5), (4.6, 4.2, 4.2), "fur")
    tufts("body", (0, 14.0, -2.0), 2.0, 10, F)
    chunk("body", (0, 12.4, -4.45), (3.4, 2.9, 0.7), "skin", bevel=0.35)  # rosto
    chunk("body", (0, 13.5, -4.75), (3.8, 0.7, 0.8), "fur2", bevel=0.3)  # sobrancelha
    for sx in (-1, 1):
        chunk("body", (sx * 0.9, 12.95, -4.85), (1.0, 0.5, 0.3), "glow", rot=(0, sx * -0.15, 0), bevel=0.1, jitter=0)
    chunk("body", (0, 12.35, -4.95), (0.9, 0.7, 0.5), "skin2", bevel=0.3)  # nariz
    chunk("body", (0, 11.25, -4.7), (2.6, 1.3, 0.6), "mouth", bevel=0.2, jitter=0)  # boca aberta
    chunk("body", (0, 10.5, -4.2), (3.0, 0.7, 1.2), "skin", bevel=0.3)  # queixo
    for sx in (-1, 1):
        rcone("body", (sx * 0.9, 11.95, -4.95), (0, -1, -0.1), 0.85, 0.26, 0.03, "tooth")
        rcone("body", (sx * 0.85, 10.75, -4.95), (0, 1, -0.1), 0.55, 0.2, 0.03, "tooth")
    # cristais de gelo nas costas e ombros
    crystals("body", (0, 12.2, 2.8), (0, 0.6, 1), 7, 2.4, "ice")
    crystals("body", (-2.6, 11.4, 2.6), (-0.5, 0.5, 1), 4, 1.8, "ice2")
    crystals("body", (2.6, 11.4, 2.6), (0.5, 0.5, 1), 4, 1.8, "ice2")
    crystals("body", (0, 8.4, 2.9), (0, 0.2, 1), 4, 1.5, "ice")
    for side, _, ag in SIDES:
        x = side * ARM_X
        blob(ag, (x, 10.9, 0), (4.4, 4.2, 4.4), "fur")
        tufts(ag, (x, 11.4, 0.2), 2.4, 12, F)
        crystals(ag, (x + side * 0.6, 12.6, 0.6), (side * 0.6, 1, 0.3), 5, 2.0, "ice")
        blob(ag, (x, 8.0, 0), (3.4, 3.6, 3.4), "fur2")
        tufts(ag, (x, 8.2, 0.2), 1.8, 7, F)
        chunk(ag, (x, 5.4, -0.2), (3.6, 3.2, 3.6), "skin", bevel=0.3)
        chunk(ag, (x, 2.8, -0.4), (4.5, 3.4, 4.5), "skin", bevel=0.3)
        chunk(ag, (x, 4.3, -0.2), (4.0, 1.0, 4.0), "ice2", bevel=0.25)  # bracelete de gelo
        for dx in (-1.35, 0, 1.35):
            chunk(ag, (x + dx, 1.0, -1.8), (1.1, 1.3, 1.1), "skin2", bevel=0.3)
            rcone(ag, (x + dx, 3.6, -2.4), (0, 0.4, -1), 1.2, 0.35, 0.03, "ice")
        crystals(ag, (x - side * 0.5, 4.8, 1.8), (0, 0.3, 1), 3, 1.4, "ice")


# ======================= MAGMA =======================
def magma():
    RK = ["rock", "rock2", "rock3", "rock2"]
    for side, lg, _ in SIDES:
        x = side * LEG_X
        plated(lg, (x, 3.4, 0), (3.5, 3.3, 3.5), RK)
        plated(lg, (x, 1.6, 0), (3.1, 2.4, 3.1), RK)
        chunk(lg, (x, 0.6, -0.5), (4.0, 1.3, 4.6), "rock3", bevel=0.25)
        for dx in (-1.1, 0, 1.1):
            rcone(lg, (x + dx, 0.5, -2.7), (0, -0.2, -1), 0.9, 0.32, 0.05, "bone")
    plated("body", (0, 5.5, 0.2), (5.8, 2.8, 4.4), RK)
    plated("body", (0, 7.4, -0.3), (6.6, 3.4, 5.0), RK)
    plated("body", (0, 9.9, -0.2), (8.8, 4.6, 5.8), RK, rot=(-0.15, 0, 0))
    plated("body", (0, 11.6, 1.2), (7.8, 2.8, 4.6), RK)
    # cinto de ouro + fivela
    chunk("body", (0, 5.0, 0.2), (6.4, 0.9, 5.0), "gold", bevel=0.2, jitter=0)
    chunk("body", (0, 5.0, -2.6), (1.8, 1.6, 0.6), "gold", bevel=0.25, jitter=0)
    chunk("body", (0, 5.0, -2.95), (0.8, 0.8, 0.3), "lava", rot=(0, 0, math.pi / 4), bevel=0, jitter=0)
    # gema no peito
    chunk("body", (0, 9.8, -3.3), (1.6, 1.6, 0.6), "gold", rot=(0, 0, math.pi / 4), bevel=0.2, jitter=0)
    chunk("body", (0, 9.8, -3.55), (1.0, 1.0, 0.5), "lava", rot=(0, 0, math.pi / 4), bevel=0.3, jitter=0)
    # cabeça
    plated("body", (0, 12.4, -2.6), (4.2, 3.8, 3.8), RK)
    chunk("body", (0, 13.45, -4.4), (4.4, 0.9, 0.9), "rock3")
    chunk("body", (0, 11.2, -4.3), (3.2, 1.4, 1.2), "rock2")
    chunk("body", (0, 11.3, -4.95), (2.2, 0.35, 0.15), "lava", bevel=0, jitter=0)
    for sx in (-1, 1):
        chunk("body", (sx * 0.98, 12.85, -4.6), (1.15, 0.55, 0.3), "glow", rot=(0, sx * -0.18, 0), bevel=0.1, jitter=0)
        rcone("body", (sx * 0.6, 11.0, -4.95), (0, 1, -0.2), 0.6, 0.2, 0.03, "bone")
    # chifres grandes curvos
    for sx in (-1, 1):
        p = R(sx * 1.9, 13.6, -2.6)
        p = cone("body", p, Vector((sx * 1.0, 0.1, 0.35)), 1.8, 0.75, 0.55, "horn", 8)
        p = cone("body", p, Vector((sx * 0.5, 0.1, 1.0)), 1.8, 0.55, 0.32, "horn", 8)
        cone("body", p, Vector((-sx * 0.2, -0.3, 1.0)), 1.4, 0.32, 0.04, "bone", 8)
    # chamas na cabeça e nas costas
    crystals("body", (0, 14.4, -1.8), (0, 0, 1), 6, 2.0, "lava", 0.35)
    crystals("body", (0, 12.4, 2.6), (0, 0.6, 1), 6, 2.2, "lava", 0.4)
    crystals("body", (0, 9.2, 3.0), (0, 0.3, 1), 4, 1.6, "lava", 0.4)
    for side, _, ag in SIDES:
        x = side * ARM_X
        plated(ag, (x, 10.8, 0), (4.0, 3.8, 4.0), RK)
        crystals(ag, (x, 12.6, 0.2), (side * 0.3, 0, 1), 5, 2.0, "lava", 0.4)
        rcone(ag, (x + side * 1.6, 11.6, 0), (side, 0.4, 0), 1.6, 0.5, 0.04, "horn", 8)
        plated(ag, (x, 8.0, 0), (3.1, 3.4, 3.1), RK)
        plated(ag, (x, 5.4, -0.2), (3.9, 3.4, 3.9), RK)
        plated(ag, (x, 2.8, -0.4), (4.7, 3.5, 4.7), RK)
        chunk(ag, (x, 6.6, -0.2), (4.3, 0.8, 4.3), "gold", bevel=0.2, jitter=0)  # bracelete
        for dx in (-1.4, 0, 1.4):
            chunk(ag, (x + dx, 1.0, -1.8), (1.1, 1.4, 1.1), "rock3", bevel=0.25)
            rcone(ag, (x + dx, 3.4, -2.4), (0, 0.5, -1), 1.0, 0.3, 0.03, "bone")


# ======================= GUARDIÃO CELESTIAL =======================
def star(group, rpos, r, color, depth=0.4):
    c = R(*rpos)
    for i in range(5):
        a = math.radians(90 + i * 72)
        d = Vector((math.cos(a), 0, math.sin(a)))
        cone(group, c, d, r, r * 0.38, 0.02, color, 4)
    chunk(group, rpos, (r * 0.6, r * 0.6, depth), color, rot=(0, 0, math.pi / 4), bevel=0.15, jitter=0)


def cosmic():
    V = ["void", "void2", "void"]
    for side, lg, _ in SIDES:
        x = side * LEG_X
        chunk(lg, (x, 3.4, 0), (3.4, 3.2, 3.4), "void2", bevel=0.3)
        chunk(lg, (x, 1.7, 0), (3.0, 2.4, 3.0), "void3", bevel=0.3)
        chunk(lg, (x, 0.65, -0.5), (3.9, 1.3, 4.5), "void2", bevel=0.3)
        chunk(lg, (x, 3.6, -1.75), (2.4, 2.2, 0.5), "gold", bevel=0.25)  # joelheira
        chunk(lg, (x, 3.6, -2.0), (0.8, 0.8, 0.3), "lava", rot=(0, 0, math.pi / 4), bevel=0, jitter=0)
        torus(lg, (x, 1.6, 0), 1.75, 0.18, "lava", rot=(math.pi / 2, 0, 0))
    chunk("body", (0, 5.4, 0.2), (5.6, 2.6, 4.2), "void3", bevel=0.3)
    chunk("body", (0, 7.2, -0.3), (6.4, 3.4, 4.8), "void", bevel=0.3)
    chunk("body", (0, 9.8, -0.2), (8.6, 4.4, 5.6), "void", rot=(-0.15, 0, 0), bevel=0.3)
    chunk("body", (0, 11.5, 1.2), (7.6, 2.8, 4.4), "void2", bevel=0.3)
    # peitoral dourado com estrela
    for sx in (-1, 1):
        chunk("body", (sx * 2.2, 10.3, -2.95), (3.4, 2.6, 0.6), "void2", rot=(-0.15, 0, sx * 0.1), bevel=0.3)
        chunk("body", (sx * 2.2, 11.6, -2.8), (3.6, 0.4, 0.7), "gold", rot=(-0.15, 0, sx * 0.1), bevel=0.2)
    star("body", (0, 9.6, -3.45), 1.7, "glow")
    chunk("body", (0, 5.2, 0.2), (6.0, 0.8, 4.6), "gold", bevel=0.2, jitter=0)  # cinto
    for sx in (-1, 0, 1):
        chunk("body", (sx * 1.8, 7.4, -2.75), (1.2, 1.2, 0.3), "crystal", rot=(0, 0, math.pi / 4), bevel=0.2, jitter=0)
    # cabeça (elmo)
    chunk("body", (0, 12.4, -2.6), (4.2, 3.8, 3.8), "void", bevel=0.3)
    chunk("body", (0, 13.6, -2.6), (4.5, 1.0, 4.1), "gold", bevel=0.25)
    chunk("body", (0, 11.2, -4.25), (3.2, 1.4, 1.2), "void2", bevel=0.3)
    chunk("body", (0, 12.9, -4.55), (3.6, 0.9, 0.5), "dark", bevel=0.2, jitter=0)  # visor
    for sx in (-1, 1):
        chunk("body", (sx * 0.95, 12.9, -4.75), (1.15, 0.45, 0.3), "glow", rot=(0, sx * -0.18, 0), bevel=0.1, jitter=0)
        rcone("body", (sx * 2.1, 13.3, -2.6), (sx * 0.8, 1, 0.2), 1.6, 0.35, 0.03, "gold", 4)
    rcone("body", (0, 14.0, -4.2), (0, 1, -0.25), 2.6, 0.45, 0.02, "crystal", 6)  # chifre de cristal
    torus("body", (0, 16.0, -1.8), 2.0, 0.2, "glow", rot=(math.radians(15), 0, 0))  # auréola
    # asas de cristal
    for sx in (-1, 1):
        for k, (L, a) in enumerate(((6.5, 0.55), (5.5, 0.95), (4.2, 1.35))):
            d = Vector((sx * math.cos(a - 0.3), 0, math.sin(a)))
            base = R(sx * 1.6, 11.6 - k * 0.6, 3.0)
            o = cone("body", base, Vector((d.x, d.y + 0.35, d.z)), L, 0.75, 0.02, "crystal", 4)
            # brilho interno
            cone("body", base + Vector((0, 0.15, 0)), Vector((d.x, d.y + 0.35, d.z)), L * 0.7, 0.3, 0.02, "lava", 4)
    for side, _, ag in SIDES:
        x = side * ARM_X
        chunk(ag, (x, 10.8, 0), (3.9, 3.7, 3.9), "void2", bevel=0.3)
        chunk(ag, (x + side * 0.4, 12.0, 0), (4.6, 1.4, 4.6), "gold", rot=(0, 0, side * 0.25), bevel=0.25)  # ombreira
        rcone(ag, (x + side * 1.2, 12.6, 0), (side * 0.5, 1, 0), 2.0, 0.5, 0.03, "crystal", 6)
        rcone(ag, (x + side * 0.2, 12.6, 1.2), (side * 0.2, 1, 0.5), 1.4, 0.35, 0.03, "crystal", 6)
        chunk(ag, (x, 8.0, 0), (3.0, 3.4, 3.0), "void3", bevel=0.3)
        chunk(ag, (x, 5.4, -0.2), (3.9, 3.4, 3.9), "void", bevel=0.3)
        chunk(ag, (x, 2.8, -0.4), (4.7, 3.5, 4.7), "void2", bevel=0.3)
        torus(ag, (x, 4.7, -0.3), 2.55, 0.22, "lava", rot=(math.pi / 2, 0, 0))
        torus(ag, (x, 6.2, -0.2), 2.2, 0.18, "lava", rot=(math.pi / 2, 0, 0))
        chunk(ag, (x, 3.0, -2.8), (2.4, 2.0, 0.4), "gold", bevel=0.25)
        star(ag, (x, 3.0, -3.05), 0.8, "glow", 0.25)
        for dx in (-1.4, 0, 1.4):
            chunk(ag, (x + dx, 1.0, -1.8), (1.1, 1.4, 1.1), "void3", bevel=0.3)


{"yeti": yeti, "magma": magma, "cosmic": cosmic}[STYLE]()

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
for prefix, groups in buckets.items():
    for g, objs in groups.items():
        final.append(join(objs, prefix + g))

# caixa (coordenadas do rig) para Config.BossModels
mn = Vector((1e9, 1e9, 1e9))
mx = -mn
for o in final:
    for v in o.data.vertices:
        w = o.matrix_world @ v.co
        mn = Vector(map(min, mn, w))
        mx = Vector(map(max, mx, w))
c = (mn + mx) / 2
print(f"BBOX {STYLE}: height = {mx.z - mn.z:.2f}, center = Vector3.new({c.x:.2f}, {c.z:.2f}, {-c.y:.2f})")

bpy.ops.object.select_all(action="DESELECT")
for o in final:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, STYLE + ".glb"), export_format="GLB", use_selection=True, export_apply=True)

# ---------------- prévia ----------------
world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.75, 1.0, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
gm = bpy.data.materials.new("ground")
gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.35, 0.3, 1)
bpy.context.active_object.data.materials.append(gm)
bpy.ops.object.light_add(type="SUN", location=(10, -10, 20))
sun = bpy.context.active_object
sun.data.energy = 3.5
sun.rotation_euler = Euler((math.radians(50), 0, math.radians(35)))
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = int(os.environ.get("SAMPLES", "32"))
scene.cycles.use_denoising = True
scene.render.resolution_x = scene.render.resolution_y = 700
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
target = Vector((0, 0, 8.6))
for name, pos in (("front", Vector((14, 36, 12))), ("back", Vector((-16, -34, 13)))):
    cam.location = pos
    cam.rotation_euler = (target - pos).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, f"{STYLE}_{name}.png")
    bpy.ops.render.render(write_still=True)
print("DONE")
