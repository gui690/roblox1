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
    "colosso": {
        "wood": (0.42, 0.27, 0.15), "wood2": (0.33, 0.21, 0.12), "wood3": (0.25, 0.16, 0.09),
        "moss": (0.30, 0.62, 0.18), "moss2": (0.20, 0.48, 0.14), "leaf": (0.42, 0.78, 0.22),
        "stone": (0.45, 0.45, 0.42), "dark": (0.06, 0.05, 0.03),
        "glow": (0.45, 1.0, 0.35), "lava": (0.35, 1.0, 0.30),
    },
    "monarca": {
        "ice": (0.62, 0.85, 1.0), "ice2": (0.82, 0.95, 1.0), "ice3": (0.38, 0.62, 0.92),
        "robe": (0.16, 0.30, 0.68), "robe2": (0.24, 0.42, 0.82), "skin": (0.72, 0.85, 0.98),
        "hair": (0.55, 0.78, 1.0), "gold": (0.95, 0.76, 0.25), "dark": (0.05, 0.08, 0.18),
        "glow": (0.55, 0.95, 1.0), "lava": (0.70, 0.95, 1.0),
    },
    "devastador": {
        "rock": (0.14, 0.09, 0.08), "rock2": (0.22, 0.13, 0.11), "rock3": (0.08, 0.05, 0.05),
        "horn": (0.95, 0.72, 0.18), "horn2": (0.75, 0.50, 0.12), "bone": (0.85, 0.75, 0.60),
        "dark": (0.04, 0.02, 0.02), "glow": (1.0, 0.85, 0.2), "lava": (1.0, 0.25, 0.03),
    },
    "abismo": {
        "void": (0.10, 0.05, 0.20), "void2": (0.17, 0.09, 0.32), "void3": (0.05, 0.03, 0.10),
        "shell": (0.30, 0.16, 0.50), "eye": (0.95, 0.85, 1.0), "pupil": (0.03, 0.01, 0.06),
        "dark": (0.02, 0.01, 0.04), "glow": (0.85, 0.40, 1.0), "lava": (0.65, 0.25, 1.0),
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


# ======================= COLOSSO DA NATUREZA =======================
def rune(group, rpos, size, facing=-1):
    x, y, z = rpos
    chunk(group, (x, y, z), (size, size, 0.3), "glow", rot=(0, 0, math.pi / 4), bevel=0, jitter=0)
    chunk(group, (x, y, z + facing * 0.05), (size * 0.55, size * 0.55, 0.32), "moss2", rot=(0, 0, math.pi / 4), bevel=0, jitter=0)


def colosso():
    W = ["wood", "wood2", "wood3", "wood2"]
    M = ["moss", "moss2", "leaf"]
    for side, lg, _ in SIDES:
        x = side * LEG_X
        chunk(lg, (x, 3.5, 0), (3.6, 3.4, 3.6), "wood2", bevel=0.25, jitter=0.1)
        chunk(lg, (x, 1.6, 0), (3.2, 2.6, 3.2), "wood", bevel=0.25, jitter=0.1)
        # raízes no lugar dos pés
        for a in range(5):
            ang = math.radians(-150 + a * 30)
            rcone(lg, (x, 0.9, -0.3), (math.cos(ang), -0.35, math.sin(ang) * 0.9 - 0.4), 2.6, 0.55, 0.08, "wood3", 6)
        tufts(lg, (x, 4.6, 0), 1.5, 5, M)
        rune(lg, (x, 3.4, -1.85), 0.9)
    chunk("body", (0, 5.6, 0.2), (6.2, 3.0, 4.6), "wood2", bevel=0.25, jitter=0.1)
    chunk("body", (0, 7.6, -0.2), (7.2, 3.8, 5.2), "wood", bevel=0.25, jitter=0.1)
    chunk("body", (0, 10.1, -0.2), (9.8, 5.0, 6.2), "wood", rot=(-0.12, 0, 0), bevel=0.22, jitter=0.12)
    chunk("body", (0, 11.8, 1.3), (8.4, 3.2, 5.0), "wood2", bevel=0.25, jitter=0.1)
    # cascas soltas
    for _ in range(14):
        sx = random.uniform(-4.2, 4.2)
        sy = random.uniform(5.5, 12)
        chunk("body", (sx, sy, -3.0 + random.uniform(-0.2, 0.3)), (random.uniform(1, 2), random.uniform(1.2, 2.4), 0.5), random.choice(W), bevel=0.2, jitter=0.15)
    rune("body", (0, 9.6, -3.5), 2.2)
    for sx in (-1, 1):
        rune("body", (sx * 2.8, 7.2, -2.9), 0.9)
    # musgo nos ombros e costas
    tufts("body", (0, 12.8, 0.8), 3.4, 18, M)
    tufts("body", (0, 9.0, 2.6), 2.8, 10, M)
    # pedras grudadas
    for p in ((-3.4, 12.6, 1.4), (3.2, 12.4, 2.2), (0, 7.2, 3.0)):
        chunk("body", p, (2.0, 1.7, 1.8), "stone", bevel=0.3, jitter=0.4)
    # cabeça de tronco com galhos (chifres)
    chunk("body", (0, 12.6, -2.6), (4.4, 4.2, 4.0), "wood2", bevel=0.25)
    chunk("body", (0, 13.9, -4.5), (4.6, 0.9, 0.9), "wood3", bevel=0.2)
    chunk("body", (0, 12.9, -4.6), (3.2, 1.1, 0.4), "dark", bevel=0.1, jitter=0)
    for sx in (-1, 1):
        chunk("body", (sx * 0.95, 12.95, -4.8), (1.1, 0.6, 0.3), "glow", rot=(0, sx * -0.15, 0), bevel=0.1, jitter=0)
    chunk("body", (0, 11.2, -4.5), (2.6, 0.6, 0.5), "glow", bevel=0.1, jitter=0)  # boca brilhando
    tufts("body", (0, 15.0, -2.4), 2.2, 10, M)
    for sx in (-1, 1):
        p = R(sx * 1.6, 14.6, -2.4)
        p = cone("body", p, Vector((sx * 0.7, 0.2, 1.0)), 2.6, 0.55, 0.32, "wood", 6)
        q = cone("body", p, Vector((sx * 1.0, 0.1, 0.6)), 2.0, 0.32, 0.12, "wood", 6)
        cone("body", p, Vector((sx * 0.1, -0.2, 1.0)), 1.6, 0.25, 0.06, "wood2", 6)
        tufts("body", ((q.x), 16.0, -(q.y)), 1.0, 3, M)
    for side, _, ag in SIDES:
        x = side * ARM_X
        chunk(ag, (x, 10.9, 0), (4.6, 4.4, 4.6), "wood", bevel=0.22, jitter=0.12)
        tufts(ag, (x, 12.7, 0.2), 2.2, 9, M)
        chunk(ag, (x + side * 0.4, 12.9, -0.2), (2.4, 1.6, 2.2), "stone", bevel=0.3, jitter=0.3)
        chunk(ag, (x, 8.0, 0), (3.2, 3.6, 3.2), "wood2", bevel=0.25, jitter=0.1)
        chunk(ag, (x, 5.4, -0.2), (4.0, 3.4, 4.0), "wood", bevel=0.25, jitter=0.1)
        chunk(ag, (x, 2.8, -0.4), (5.2, 3.6, 5.0), "wood2", bevel=0.22, jitter=0.12)
        rune(ag, (x, 5.6, -2.25), 1.2)
        rune(ag, (x, 2.8, -2.95), 1.5)
        for dx in (-1.5, 0, 1.5):
            rcone(ag, (x + dx, 1.2, -1.6), (0, -1, -0.5), 1.8, 0.5, 0.1, "wood3", 6)
        tufts(ag, (x, 4.2, 1.6), 1.4, 4, M)


# ======================= MONARCA DO GELO =======================
def monarca():
    for side, lg, _ in SIDES:
        x = side * LEG_X * 0.8
        # vestido em placas de gelo no lugar das pernas
        chunk(lg, (x, 3.6, 0), (3.4, 3.2, 3.6), "robe", bevel=0.25, jitter=0.04)
        chunk(lg, (x * 1.1, 1.6, 0), (4.0, 3.0, 4.4), "robe2", bevel=0.25, jitter=0.04)
        for a in range(4):
            ang = math.radians(-135 + a * 90)
            rcone(lg, (x + math.cos(ang) * 1.2, 2.4, math.sin(ang) * 1.2), (math.cos(ang) * 0.3, -1, math.sin(ang) * 0.3), 2.6, 0.9, 0.05, "ice", 4)
        chunk(lg, (x, 3.0, -2.1), (2.2, 2.6, 0.4), "ice2", bevel=0.25)
    chunk("body", (0, 5.6, 0.2), (6.0, 2.8, 4.6), "robe", bevel=0.3)
    chunk("body", (0, 5.4, 0.2), (6.4, 0.8, 5.0), "gold", bevel=0.2, jitter=0)
    chunk("body", (0, 7.6, -0.1), (5.0, 3.4, 4.0), "robe2", bevel=0.3)
    chunk("body", (0, 10.0, -0.1), (7.4, 4.2, 4.8), "robe", rot=(-0.1, 0, 0), bevel=0.3)
    # corpete de gelo com joia
    chunk("body", (0, 9.6, -2.6), (4.2, 3.8, 0.6), "ice2", rot=(-0.1, 0, 0), bevel=0.3)
    chunk("body", (0, 10.2, -3.0), (1.2, 1.2, 0.5), "glow", rot=(0, 0, math.pi / 4), bevel=0.2, jitter=0)
    chunk("body", (0, 10.2, -2.85), (1.8, 1.8, 0.4), "gold", rot=(0, 0, math.pi / 4), bevel=0.2, jitter=0)
    # gola alta de cristais
    for a in range(9):
        ang = math.radians(200 + a * 17.5)
        rcone("body", (math.cos(ang) * 3.0, 11.8, math.sin(ang) * 1.6 + 0.8), (math.cos(ang) * 0.5, 1, math.sin(ang) * 0.3 + 0.3), 3.2, 0.5, 0.04, "ice", 4)
    # cabeça (rosto azul-claro, cabelo de gelo)
    chunk("body", (0, 13.0, -1.6), (3.2, 3.6, 3.2), "skin", bevel=0.35)
    chunk("body", (0, 13.6, -0.6), (3.8, 3.4, 3.0), "hair", bevel=0.35)
    chunk("body", (0, 12.0, 1.0), (3.6, 4.4, 1.6), "hair", rot=(0.2, 0, 0), bevel=0.35)
    for sx in (-1, 1):
        chunk("body", (sx * 0.72, 13.15, -3.22), (0.8, 0.5, 0.2), "glow", rot=(0, sx * -0.12, 0), bevel=0.1, jitter=0)
        chunk("body", (sx * 1.8, 12.6, -1.6), (0.8, 3.6, 2.4), "hair", bevel=0.35)
    chunk("body", (0, 12.2, -3.2), (1.0, 0.25, 0.2), "ice3", bevel=0, jitter=0)
    # coroa
    torus("body", (0, 15.0, -1.4), 1.8, 0.3, "gold")
    for a in range(7):
        ang = math.radians(a * 51.4)
        h = 1.6 if a % 2 == 0 else 1.0
        rcone("body", (math.cos(ang) * 1.7, 15.1, -1.4 + math.sin(ang) * 1.7), (0, 1, 0), h, 0.32, 0.03, "gold", 4)
    rcone("body", (0, 15.2, -3.2), (0, 1, -0.1), 2.4, 0.45, 0.04, "ice2", 4)
    chunk("body", (0, 15.4, -3.15), (0.7, 0.7, 0.4), "glow", rot=(0, 0, math.pi / 4), bevel=0, jitter=0)
    # asas de cristal
    for sx in (-1, 1):
        for k, (L, a) in enumerate(((7.5, 0.45), (6.2, 0.85), (4.6, 1.25), (3.4, 1.6))):
            d = Vector((sx * math.cos(a - 0.25), -0.2, math.sin(a)))
            base = R(sx * 1.4, 11.2 - k * 0.5, 2.4)
            cone("body", base, Vector((d.x, d.y + 0.45, d.z)), L, 0.8, 0.02, "ice", 4)
            cone("body", base + Vector((0, 0.15, 0)), Vector((d.x, d.y + 0.45, d.z)), L * 0.6, 0.3, 0.02, "lava", 4)
    for side, _, ag in SIDES:
        x = side * ARM_X
        chunk(ag, (x, 11.0, 0), (3.6, 3.2, 3.6), "robe2", bevel=0.3)
        crystals(ag, (x, 12.4, 0), (side * 0.6, 1, 0), 5, 2.2, "ice")
        chunk(ag, (x + side * 0.3, 12.2, 0), (4.2, 1.0, 4.2), "gold", rot=(0, 0, side * 0.25), bevel=0.25)
        chunk(ag, (x, 8.2, 0), (2.6, 3.4, 2.6), "skin", bevel=0.3)
        chunk(ag, (x, 5.6, -0.2), (3.2, 3.2, 3.2), "ice3", bevel=0.3)
        chunk(ag, (x, 6.6, -0.2), (3.6, 0.7, 3.6), "gold", bevel=0.2, jitter=0)
        # mãos de garra de gelo
        chunk(ag, (x, 3.2, -0.4), (4.0, 3.0, 4.0), "ice", bevel=0.3)
        for dx in (-1.3, 0, 1.3):
            rcone(ag, (x + dx, 2.0, -1.6), (0, -0.8, -1), 2.4, 0.5, 0.03, "ice2", 4)
        crystals(ag, (x, 4.0, 1.6), (0, 0.4, 1), 3, 1.6, "ice2")


# ======================= DEVASTADOR INFERNAL =======================
def devastador():
    RK = ["rock", "rock2", "rock3", "rock2"]
    for side, lg, _ in SIDES:
        x = side * LEG_X
        plated(lg, (x, 3.5, 0), (3.8, 3.4, 3.8), RK)
        plated(lg, (x, 1.6, 0), (3.3, 2.6, 3.3), RK)
        chunk(lg, (x, 0.6, -0.6), (4.4, 1.3, 5.0), "rock3", bevel=0.25)
        for dx in (-1.2, 0, 1.2):
            rcone(lg, (x + dx, 0.5, -3.0), (0, -0.2, -1), 1.1, 0.36, 0.05, "bone")
        rcone(lg, (x + side * 1.6, 3.6, 0), (side, 0.3, 0), 1.4, 0.45, 0.04, "horn", 6)
    plated("body", (0, 5.6, 0.2), (6.4, 3.0, 4.8), RK)
    plated("body", (0, 7.6, -0.3), (7.4, 3.6, 5.4), RK)
    plated("body", (0, 10.2, -0.2), (10.4, 5.0, 6.4), RK, rot=(-0.15, 0, 0))
    plated("body", (0, 12.0, 1.4), (9.0, 3.0, 5.0), RK)
    # costelas de osso no peito
    for k in range(3):
        for sx in (-1, 1):
            chunk("body", (sx * 1.9, 8.6 + k * 1.25, -3.1 - k * 0.15), (2.8, 0.45, 0.5), "bone", rot=(0, 0, sx * 0.25), bevel=0.2, jitter=0)
    chunk("body", (0, 10.0, -3.35), (1.4, 4.4, 0.6), "bone", bevel=0.2, jitter=0)
    # cabeça
    plated("body", (0, 12.8, -2.6), (4.4, 3.8, 3.8), RK)
    chunk("body", (0, 13.9, -4.55), (4.8, 1.0, 1.0), "rock3")
    chunk("body", (0, 11.4, -4.5), (3.6, 1.6, 1.4), "rock2")
    chunk("body", (0, 11.5, -5.2), (2.6, 0.45, 0.2), "lava", bevel=0, jitter=0)
    for sx in (-1, 1):
        chunk("body", (sx * 1.05, 13.25, -4.75), (1.25, 0.55, 0.3), "glow", rot=(0, sx * -0.2, 0), bevel=0.1, jitter=0)
        rcone("body", (sx * 0.7, 11.2, -5.2), (0, 1, -0.2), 0.8, 0.24, 0.03, "bone")
    # chifres dourados enormes em espiral
    for sx in (-1, 1):
        p = R(sx * 2.0, 14.0, -2.6)
        p = cone("body", p, Vector((sx * 1.0, 0.0, 0.5)), 2.4, 0.95, 0.75, "horn2", 8)
        p = cone("body", p, Vector((sx * 0.6, 0.1, 1.0)), 2.4, 0.75, 0.5, "horn", 8)
        p = cone("body", p, Vector((-sx * 0.2, -0.1, 1.0)), 2.0, 0.5, 0.28, "horn", 8)
        cone("body", p, Vector((-sx * 0.7, -0.3, 0.4)), 1.4, 0.28, 0.03, "horn", 8)
    # chamas
    crystals("body", (0, 14.8, -1.6), (0, 0, 1), 7, 2.4, "lava", 0.35)
    crystals("body", (0, 12.8, 2.8), (0, 0.6, 1), 8, 2.8, "lava", 0.45)
    crystals("body", (0, 9.4, 3.2), (0, 0.3, 1), 5, 2.0, "lava", 0.4)
    # pedras flutuando em volta dos ombros
    for side, _, ag in SIDES:
        x = side * ARM_X
        plated(ag, (x, 11.0, 0), (4.6, 4.2, 4.6), RK)
        crystals(ag, (x, 13.0, 0.2), (side * 0.3, 0, 1), 6, 2.4, "lava", 0.4)
        for k in range(3):
            rcone(ag, (x + side * (1.2 + k * 0.4), 12.6 - k * 1.2, -0.6 + k * 0.6), (side, 0.5, 0), 1.8, 0.55, 0.04, "horn", 6)
        chunk(ag, (x + side * 2.2, 14.4, 1.0), (1.4, 1.3, 1.4), "rock2", bevel=0.25, jitter=0.5)
        plated(ag, (x, 8.0, 0), (3.4, 3.6, 3.4), RK)
        plated(ag, (x, 5.4, -0.2), (4.2, 3.4, 4.2), RK)
        plated(ag, (x, 2.8, -0.4), (5.2, 3.6, 5.2), RK)
        chunk(ag, (x, 6.6, -0.2), (4.6, 0.8, 4.6), "horn2", bevel=0.2, jitter=0)
        for dx in (-1.5, 0, 1.5):
            chunk(ag, (x + dx, 1.0, -2.0), (1.2, 1.5, 1.2), "rock3", bevel=0.25)
            rcone(ag, (x + dx, 1.2, -2.6), (0, -0.5, -1), 1.4, 0.4, 0.03, "bone")


# ======================= ABISMO CÓSMICO =======================
def abismo():
    for side, lg, _ in SIDES:
        x = side * LEG_X
        chunk(lg, (x, 3.4, 0), (3.2, 3.2, 3.2), "void2", bevel=0.3)
        chunk(lg, (x, 1.6, 0), (2.6, 2.4, 2.6), "void3", bevel=0.3)
        # pernas de garra (3 pontas)
        for a in (-0.6, 0, 0.6):
            rcone(lg, (x, 1.2, 0), (math.sin(a), -0.6, -math.cos(a)), 3.0, 0.55, 0.03, "shell", 5)
        rcone(lg, (x, 1.2, 0.2), (0, -0.6, 1), 2.0, 0.45, 0.03, "shell", 5)
        torus(lg, (x, 3.0, 0), 1.75, 0.2, "lava", rot=(math.pi / 2, 0, 0))
    chunk("body", (0, 5.6, 0.2), (5.6, 2.8, 4.2), "void3", bevel=0.3)
    chunk("body", (0, 7.6, -0.2), (6.6, 3.6, 5.0), "void", bevel=0.3)
    chunk("body", (0, 10.4, -0.2), (9.0, 5.4, 6.0), "void", rot=(-0.12, 0, 0), bevel=0.3)
    # carapaça em placas
    for k in range(4):
        chunk("body", (0, 8.0 + k * 1.6, 2.8 + k * 0.1), (7.4 - k * 0.8, 1.4, 1.4), "shell", rot=(0.3, 0, 0), bevel=0.3, jitter=0)
    # olho gigante no peito
    blob("body", (0, 10.4, -3.0), (4.4, 4.4, 1.8), "dark", sub=3)
    blob("body", (0, 10.4, -3.4), (3.6, 3.6, 1.4), "eye", sub=3)
    blob("body", (0, 10.4, -4.0), (1.9, 1.9, 0.6), "glow", sub=3)
    chunk("body", (0, 10.4, -4.25), (0.5, 1.6, 0.3), "pupil", bevel=0, jitter=0)
    for sx in (-1, 1):  # pálpebras
        chunk("body", (0, 10.4 + sx * 2.2, -3.6), (5.0, 0.9, 1.4), "shell", rot=(sx * 0.3, 0, 0), bevel=0.3, jitter=0)
    # cabeça pontuda (capuz)
    chunk("body", (0, 13.6, -1.0), (4.6, 3.2, 4.4), "void2", bevel=0.3)
    rcone("body", (0, 14.8, -1.0), (0, 1, 0.15), 4.4, 2.0, 0.03, "void2", 4)
    for sx in (-1, 0, 1):
        chunk("body", (sx * 1.0, 13.4, -3.25), (0.6, 0.6, 0.3), "glow", rot=(0, 0, math.pi / 4), bevel=0, jitter=0)
    # auréola dupla
    torus("body", (0, 17.6, 0.4), 4.6, 0.28, "glow", rot=(math.radians(70), 0, 0))
    torus("body", (0, 17.6, 0.4), 3.6, 0.14, "lava", rot=(math.radians(70), 0, 0))
    # espinhos das costas
    for k in range(5):
        a = math.radians(-60 + k * 30)
        rcone("body", (math.sin(a) * 3.2, 12.6, 2.6), (math.sin(a), 0.7, 0.6), 4.0 - abs(k - 2) * 0.6, 0.6, 0.03, "shell", 5)
    for side, _, ag in SIDES:
        x = side * ARM_X
        chunk(ag, (x, 11.0, 0), (3.8, 3.6, 3.8), "void2", bevel=0.3)
        rcone(ag, (x + side * 1.0, 12.6, 0), (side * 0.4, 1, 0.1), 2.8, 0.7, 0.03, "shell", 5)
        rcone(ag, (x + side * 0.2, 12.6, 1.2), (side * 0.2, 1, 0.6), 2.0, 0.5, 0.03, "shell", 5)
        chunk(ag, (x, 8.0, 0), (2.8, 3.4, 2.8), "void3", bevel=0.3)
        chunk(ag, (x, 5.4, -0.2), (3.6, 3.2, 3.6), "void", bevel=0.3)
        torus(ag, (x, 6.4, -0.2), 2.1, 0.18, "lava", rot=(math.pi / 2, 0, 0))
        chunk(ag, (x, 3.2, -0.4), (4.0, 3.0, 4.0), "void2", bevel=0.3)
        # garras longas curvas
        for dx in (-1.4, 0, 1.4):
            p = R(x + dx, 2.0, -1.6)
            p = cone(ag, p, R(0, -0.4, -1), 2.2, 0.55, 0.35, "shell", 5)
            cone(ag, p, R(0, -1, -0.3), 1.8, 0.35, 0.02, "glow", 5)
        blob(ag, (x, 3.4, -2.2), (1.4, 1.4, 0.6), "glow", sub=2)


{"yeti": yeti, "magma": magma, "cosmic": cosmic, "colosso": colosso, "monarca": monarca, "devastador": devastador, "abismo": abismo}[STYLE]()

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
