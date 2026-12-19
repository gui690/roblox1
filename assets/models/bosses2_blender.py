# Chefes com corpos diferentes (Blender headless):
#   python bosses2_blender.py -- <pasta_saida> <estilo>
# Grupos animados no jogo (BossService, PLANS): body / armL / armR / legL / legR.
#   biped: legs = pernas, arms = braços          quad: legs = patas de trás, arms = patas da frente
#   serpent: legL = cauda                         spider: legL/legR = patas de cada lado, arms = presas
#   float: arms/legs = tentáculos
# Peças "Glow_*" = cor dos olhos (neon), "Lava_*" = cor de destaque (neon).
import bpy, math, random, sys, os
from mathutils import Vector, Euler

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/boss2"
STYLE = ARGS[1] if len(ARGS) > 1 else "gorila"
os.makedirs(OUT, exist_ok=True)
random.seed(21)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

PALETTES = {
    "gorila": {"fur": (0.16, 0.14, 0.13), "fur2": (0.24, 0.21, 0.19), "silver": (0.70, 0.70, 0.72), "skin": (0.30, 0.24, 0.22),
               "skin2": (0.20, 0.16, 0.15), "leaf": (0.25, 0.60, 0.18), "tooth": (0.95, 0.93, 0.85), "mouth": (0.35, 0.05, 0.08), "dark": (0.04, 0.03, 0.03),
               "glow": (1.0, 0.75, 0.15), "lava": (0.35, 0.85, 0.20)},
    "mamute": {"fur": (0.45, 0.30, 0.20), "fur2": (0.36, 0.23, 0.15), "fur3": (0.55, 0.40, 0.28), "snow": (0.93, 0.96, 1.0),
               "ice": (0.60, 0.86, 1.0), "tusk": (0.96, 0.94, 0.86), "skin": (0.30, 0.22, 0.18), "dark": (0.06, 0.05, 0.05),
               "glow": (0.35, 0.90, 1.0), "lava": (0.55, 0.85, 1.0)},
    "dragao": {"scale": (0.55, 0.10, 0.06), "scale2": (0.38, 0.06, 0.04), "belly": (0.95, 0.60, 0.20), "horn": (0.15, 0.10, 0.08),
               "wing": (0.45, 0.08, 0.05), "claw": (0.95, 0.92, 0.82), "dark": (0.06, 0.03, 0.03),
               "glow": (1.0, 0.85, 0.20), "lava": (1.0, 0.40, 0.05)},
    "polvo": {"skin": (0.32, 0.15, 0.62), "skin2": (0.22, 0.10, 0.45), "spot": (0.95, 0.45, 0.85), "sucker": (0.90, 0.70, 0.95),
              "eye": (0.98, 0.95, 1.0), "dark": (0.03, 0.02, 0.06), "glow": (0.40, 1.0, 1.0), "lava": (0.95, 0.40, 1.0)},
    "tartaruga": {"skin": (0.35, 0.55, 0.30), "skin2": (0.25, 0.42, 0.22), "shell": (0.40, 0.28, 0.16), "shell2": (0.30, 0.20, 0.12),
                  "moss": (0.30, 0.65, 0.20), "leaf": (0.40, 0.80, 0.25), "wood": (0.35, 0.22, 0.12), "stone": (0.50, 0.50, 0.48),
                  "flower": (0.95, 0.40, 0.70), "dark": (0.05, 0.05, 0.04), "glow": (0.50, 1.0, 0.35), "lava": (0.45, 1.0, 0.40)},
    "serpente": {"scale": (0.55, 0.80, 0.98), "scale2": (0.35, 0.60, 0.90), "belly": (0.88, 0.95, 1.0), "ice": (0.75, 0.95, 1.0),
                 "ice2": (0.50, 0.80, 1.0), "gold": (0.95, 0.76, 0.25), "dark": (0.05, 0.08, 0.18),
                 "glow": (0.40, 0.95, 1.0), "lava": (0.70, 0.95, 1.0)},
    "aranha": {"shell": (0.10, 0.06, 0.18), "shell2": (0.18, 0.10, 0.30), "leg": (0.14, 0.08, 0.24), "joint": (0.30, 0.16, 0.50),
               "eye": (0.95, 0.85, 1.0), "dark": (0.02, 0.01, 0.04), "glow": (0.85, 0.40, 1.0), "lava": (0.60, 0.20, 1.0)},
    "cerbero": {"fur": (0.12, 0.08, 0.08), "fur2": (0.20, 0.12, 0.10), "skin": (0.30, 0.10, 0.08), "bone": (0.88, 0.80, 0.65),
                "metal": (0.30, 0.28, 0.28), "mouth": (0.45, 0.05, 0.05), "dark": (0.03, 0.02, 0.02),
                "glow": (1.0, 0.85, 0.20), "lava": (1.0, 0.35, 0.05)},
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



def tube(group, pts, radii, color, verts=8):
    for i in range(len(pts) - 1):
        a, b = Vector(pts[i]), Vector(pts[i + 1])
        rcone(group, tuple(a), tuple(b - a), (b - a).length, radii[i], radii[i + 1], color, verts)
    for p, r in zip(pts[1:-1], radii[1:-1]):
        blob(group, p, (r * 2, r * 2, r * 2), color, sub=1)


def eyes_on(group, x, y, z, s, color="glow", pupil="dark"):
    for sx in (-1, 1):
        chunk(group, (sx * x, y, z), (s, s * 0.8, 0.4), color, bevel=0.1, jitter=0)
        chunk(group, (sx * x, y, z - 0.15), (s * 0.35, s * 0.6, 0.3), pupil, bevel=0, jitter=0)


# ======================= GORILA (bípede, anda nos nós dos dedos) =======================
def gorila():
    F = ["fur", "fur2", "fur"]
    for side, lg in ((-1, "legL"), (1, "legR")):
        x = side * 2.6
        blob(lg, (x, 4.2, 1.8), (3.4, 3.6, 3.6), "fur")
        blob(lg, (x, 2.0, 1.6), (2.8, 3.0, 2.8), "fur2")
        chunk(lg, (x, 0.5, 0.8), (3.0, 1.0, 3.6), "skin", bevel=0.3)
    # tronco curvado para a frente
    blob("body", (0, 7.0, 1.2), (7.0, 5.0, 6.0), "fur")
    blob("body", (0, 10.0, -0.6), (9.6, 6.4, 7.0), "fur")
    blob("body", (0, 11.6, 1.4), (7.6, 3.6, 5.6), "silver")  # costas prateadas
    blob("body", (0, 9.4, -3.6), (6.4, 4.4, 1.6), "skin")  # peito
    tufts("body", (0, 12.6, 0.2), 3.0, 14, F)
    # cabeça baixa e à frente
    blob("body", (0, 11.4, -4.6), (4.6, 4.6, 4.2), "fur")
    blob("body", (0, 13.4, -4.4), (3.4, 1.8, 3.2), "fur2")  # crista
    chunk("body", (0, 11.0, -6.5), (3.6, 3.0, 1.0), "skin", bevel=0.35)
    chunk("body", (0, 12.3, -6.9), (3.8, 0.8, 0.9), "skin2", bevel=0.3)  # sobrancelha
    eyes_on("body", 0.9, 11.8, -7.05, 0.9)
    chunk("body", (0, 10.9, -7.1), (1.6, 0.8, 0.6), "skin2", bevel=0.3)  # nariz
    chunk("body", (0, 9.8, -6.8), (2.8, 1.2, 0.8), "mouth", bevel=0.2, jitter=0)
    for sx in (-1, 1):
        rcone("body", (sx * 1.0, 10.3, -7.1), (0, -1, -0.2), 0.9, 0.3, 0.04, "tooth")
    # braços enormes até o chão
    for side, ag in ((-1, "armL"), (1, "armR")):
        x = side * 5.2
        blob(ag, (x, 11.2, -1.4), (4.6, 4.6, 4.6), "fur")
        tufts(ag, (x, 11.6, -1.2), 2.2, 8, F)
        tube(ag, [(x, 10.2, -1.6), (x + side * 0.6, 6.4, -2.6), (x + side * 0.4, 2.2, -3.0)], [2.0, 1.7, 1.5], "fur2")
        chunk(ag, (x + side * 0.4, 0.9, -3.2), (3.6, 1.8, 3.4), "skin", bevel=0.35)
        for dx in (-1.1, 0, 1.1):
            chunk(ag, (x + side * 0.4 + dx, 0.5, -4.7), (0.9, 0.9, 1.0), "skin2", bevel=0.3)
        # braçadeira de folhas
        tufts(ag, (x + side * 0.5, 5.0, -2.6), 1.4, 6, ["leaf"])
        chunk(ag, (x + side * 0.5, 5.0, -2.6), (3.4, 0.8, 3.4), "lava", bevel=0.2, jitter=0)


# ======================= MAMUTE (4 patas) =======================
def mamute():
    F = ["fur", "fur2", "fur3"]
    for side, lg, ag in ((-1, "legL", "armL"), (1, "legR", "armR")):
        x = side * 3.4
        for g, z in ((lg, 6.0), (ag, -5.0)):
            tube(g, [(x, 8.5, z), (x, 4.0, z), (x, 1.2, z)], [2.0, 1.8, 1.9], "fur2")
            tufts(g, (x, 6.0, z), 1.6, 5, F)
            chunk(g, (x, 0.5, z), (3.8, 1.0, 3.8), "skin", bevel=0.3)
            for dx in (-0.9, 0.9):
                chunk(g, (x + dx, 0.5, z - 1.8), (0.9, 0.7, 0.5), "tusk", bevel=0.3, jitter=0)
    blob("body", (0, 10.5, 0.5), (10.0, 9.0, 16.0), "fur")
    blob("body", (0, 13.8, -3.0), (8.0, 4.0, 7.0), "fur3")  # corcova
    tufts("body", (0, 13.6, 1.0), 4.2, 22, F)
    tufts("body", (0, 7.4, 0.5), 4.0, 16, F)
    blob("body", (0, 14.6, -2.0), (6.0, 1.4, 8.0), "snow")  # neve nas costas
    crystals("body", (0, 14.0, 4.0), (0, 1, 0.3), 5, 2.2, "ice")
    # cabeça, orelhas, tromba e presas
    blob("body", (0, 12.0, -8.6), (6.4, 6.6, 5.4), "fur")
    blob("body", (0, 14.6, -8.6), (4.4, 2.4, 3.6), "fur3")
    for sx in (-1, 1):
        chunk("body", (sx * 3.8, 11.6, -7.8), (1.0, 4.4, 3.4), "fur2", rot=(0, sx * 0.3, 0), bevel=0.35)
    eyes_on("body", 1.7, 12.8, -11.2, 0.9)
    tube("body", [(0, 10.6, -11.0), (0, 7.4, -12.4), (0, 4.4, -12.2), (0, 2.6, -11.0)], [1.5, 1.2, 0.9, 0.7], "fur2")
    for sx in (-1, 1):
        tube("body", [(sx * 1.6, 9.6, -10.8), (sx * 2.4, 6.4, -13.4), (sx * 2.0, 5.4, -15.8), (sx * 1.0, 6.6, -17.2)], [0.75, 0.65, 0.5, 0.15], "tusk")
    tube("body", [(0, 10.5, 8.4), (0, 8.0, 10.0), (0, 6.0, 10.4)], [0.6, 0.4, 0.3], "fur2")  # rabo


# ======================= DRAGÃO DE MAGMA (4 patas + asas) =======================
def dragao():
    S = ["scale", "scale2"]
    for side, lg, ag in ((-1, "legL", "armL"), (1, "legR", "armR")):
        x = side * 3.0
        blob(lg, (x, 6.6, 4.6), (3.8, 4.4, 4.8), "scale")
        tube(lg, [(x, 5.6, 5.0), (x + side * 0.3, 2.8, 6.0), (x + side * 0.3, 1.0, 4.8)], [1.5, 1.1, 1.0], "scale2")
        tube(ag, [(x, 7.4, -4.2), (x + side * 0.4, 4.0, -4.6), (x + side * 0.4, 1.0, -5.0)], [1.4, 1.1, 1.0], "scale")
        for g, z in ((lg, 3.6), (ag, -6.2)):
            chunk(g, (x, 0.5, z + 0.6), (2.6, 1.0, 2.8), "scale2", bevel=0.3)
            for dx in (-0.8, 0, 0.8):
                rcone(g, (x + dx, 0.5, z - 0.6), (0, -0.3, -1), 1.0, 0.3, 0.04, "claw")
    blob("body", (0, 8.2, 0.0), (7.4, 6.2, 12.0), "scale")
    blob("body", (0, 6.8, -0.6), (5.8, 3.6, 10.4), "belly")
    for k in range(7):  # espinhos de lava nas costas
        z = -5.0 + k * 1.9
        rcone("body", (0, 11.0 - abs(k - 3) * 0.2, z), (0, 1, 0.3), 2.2 - abs(k - 3) * 0.2, 0.6, 0.04, "lava")
    # pescoço e cabeça
    tube("body", [(0, 9.0, -5.0), (0, 12.0, -7.6), (0, 14.4, -9.0)], [2.4, 1.9, 1.7], "scale")
    chunk("body", (0, 15.0, -10.4), (3.4, 2.6, 3.6), "scale", bevel=0.3)
    chunk("body", (0, 14.2, -13.0), (2.6, 1.6, 3.0), "scale2", bevel=0.3)  # focinho
    chunk("body", (0, 13.3, -12.6), (2.4, 0.5, 2.6), "lava", bevel=0.1, jitter=0)  # boca de fogo
    for sx in (-1, 1):
        chunk("body", (sx * 1.25, 15.6, -11.8), (0.9, 0.5, 0.6), "glow", rot=(0, sx * 0.3, 0), bevel=0.1, jitter=0)
        tube("body", [(sx * 1.2, 16.0, -9.6), (sx * 1.8, 17.6, -8.0), (sx * 1.9, 18.6, -6.4)], [0.5, 0.35, 0.05], "horn")
        rcone("body", (sx * 0.7, 13.4, -14.3), (0, -1, -0.1), 0.7, 0.2, 0.03, "claw")
    # asas grandes abertas
    for sx in (-1, 1):
        base = (sx * 2.6, 10.6, -1.5)
        tip = (sx * 13.0, 16.0, 1.0)
        tube("body", [base, (sx * 7.0, 14.0, -1.0), tip], [0.7, 0.5, 0.2], "horn")
        for k, (ex, ey, ez) in enumerate(((sx * 12.0, 8.0, 3.0), (sx * 9.0, 6.6, 4.0), (sx * 5.0, 7.4, 3.4))):
            tube("body", [(sx * 7.0, 14.0, -1.0), (ex, ey, ez)], [0.35, 0.15], "horn")
        for a, b, c in (((sx * 7.0, 14.0, -1.0), tip, (sx * 12.0, 8.0, 3.0)), ((sx * 7.0, 14.0, -1.0), (sx * 12.0, 8.0, 3.0), (sx * 9.0, 6.6, 4.0)),
                        ((sx * 7.0, 14.0, -1.0), (sx * 9.0, 6.6, 4.0), (sx * 5.0, 7.4, 3.4)), (base, (sx * 7.0, 14.0, -1.0), (sx * 5.0, 7.4, 3.4))):
            mesh = bpy.data.meshes.new("w")
            mesh.from_pydata([R(*a), R(*b), R(*c)], [], [(0, 1, 2)])
            o = bpy.data.objects.new("w", mesh)
            scene.collection.objects.link(o)
            sol = o.modifiers.new("s", "SOLIDIFY")
            sol.thickness = 0.3
            bpy.context.view_layer.objects.active = o
            o.select_set(True)
            apply_mods(o)
            finish(o, "body", "wing")
    # cauda
    tube("body", [(0, 8.0, 5.6), (0, 6.6, 9.6), (sx * 0, 4.0, 13.0), (2.0, 2.4, 15.6)], [2.4, 1.7, 1.1, 0.5], "scale")
    rcone("body", (2.0, 2.4, 15.6), (1, 0.3, 1), 1.8, 0.9, 0.04, "lava")


# ======================= POLVO CÓSMICO (flutua, 8 tentáculos) =======================
def polvo():
    blob("body", (0, 14.0, 0.8), (9.0, 11.0, 9.0), "skin", sub=3)
    blob("body", (0, 9.6, 0.0), (8.0, 5.0, 7.6), "skin2", sub=3)
    rnd = random.Random(3)
    for _ in range(14):
        a = rnd.uniform(0, 6.28)
        h = rnd.uniform(10.0, 18.0)
        r = 4.3 * math.sqrt(max(0.05, 1 - ((h - 14) / 5.6) ** 2))
        blob("body", (math.cos(a) * r, h, math.sin(a) * r + 0.8), (1.2, 1.2, 1.2), "spot", sub=1)
    for sx in (-1, 1):  # olhões
        blob("body", (sx * 2.4, 11.4, -3.4), (3.0, 3.4, 1.6), "eye", sub=2)
        blob("body", (sx * 2.4, 11.4, -4.1), (1.4, 2.2, 0.6), "dark", sub=2)
        blob("body", (sx * 2.1, 12.2, -4.3), (0.5, 0.5, 0.3), "eye", sub=1)
    torus("body", (0, 20.4, 0.8), 3.4, 0.25, "glow", rot=(math.radians(15), 0, 0))
    groups = ["armL", "armR", "legL", "legR"]
    for i in range(8):
        a = math.radians(22.5 + i * 45)
        g = ("armL" if math.cos(a) < 0 else "armR") if math.sin(a) < 0 else ("legL" if math.cos(a) < 0 else "legR")
        x0, z0 = math.cos(a) * 3.0, math.sin(a) * 3.0
        pts = [(x0, 8.4, z0), (x0 * 1.9, 5.4, z0 * 1.9), (x0 * 2.6, 2.6, z0 * 2.4), (x0 * 3.4, 1.0, z0 * 3.0)]
        tube(g, pts, [1.3, 1.0, 0.7, 0.3], "skin")
        for k in range(3):
            p = Vector(pts[k + 1])
            blob(g, (p.x, p.y - 0.4, p.z), (0.6, 0.4, 0.6), "sucker", sub=1)
        blob(g, pts[-1], (0.7, 0.7, 0.7), "lava", sub=1)


# ======================= TARTARUGA COLOSSAL (4 patas, floresta nas costas) =======================
def tartaruga():
    for side, lg, ag in ((-1, "legL", "armL"), (1, "legR", "armR")):
        x = side * 5.4
        for g, z in ((lg, 5.2), (ag, -5.0)):
            tube(g, [(x, 6.0, z), (x + side * 0.6, 3.0, z), (x + side * 0.6, 1.0, z)], [2.2, 2.0, 2.0], "skin")
            chunk(g, (x + side * 0.6, 0.5, z - 0.6), (4.0, 1.0, 4.0), "skin2", bevel=0.3)
            for dx in (-1.2, 0, 1.2):
                rcone(g, (x + side * 0.6 + dx, 0.5, z - 2.6), (0, -0.2, -1), 0.8, 0.35, 0.05, "dark")
    blob("body", (0, 6.0, 0), (13.0, 3.0, 15.0), "skin2")
    blob("body", (0, 8.4, 0), (14.6, 9.6, 16.6), "shell", sub=3)
    for (x, z) in ((0, 0), (-3.6, -3.8), (3.6, -3.8), (-3.6, 3.8), (3.6, 3.8), (0, -6.4), (0, 6.4), (-5.6, 0), (5.6, 0)):
        y = 8.4 + 4.6 * math.sqrt(max(0, 1 - (x / 7.3) ** 2 - (z / 8.3) ** 2))
        chunk("body", (x, y, z), (2.6, 0.6, 2.6), "shell2", rot=(0, 0.785, 0), bevel=0.2, jitter=0)
        chunk("body", (x, y + 0.2, z), (1.2, 0.5, 1.2), "lava", rot=(0, 0.785, 0), bevel=0, jitter=0)
    # mini floresta nas costas
    tufts("body", (0, 12.8, 0), 4.0, 18, ["moss", "leaf"])
    for (x, z, h) in ((-2.0, -1.5, 5.0), (2.4, 1.0, 6.0), (0.2, 3.4, 4.0)):
        tube("body", [(x, 12.4, z), (x, 12.4 + h, z)], [0.5, 0.35], "wood")
        blob("body", (x, 12.4 + h + 1.2, z), (3.6, 3.0, 3.6), "leaf", sub=1)
        blob("body", (x + 0.6, 12.4 + h + 2.2, z - 0.4), (2.4, 2.0, 2.4), "moss", sub=1)
    for (x, z) in ((-4.0, 2.0), (3.4, -3.0)):
        chunk("body", (x, 12.0, z), (2.2, 1.8, 2.0), "stone", bevel=0.3, jitter=0.4)
        blob("body", (x + 0.8, 13.0, z), (0.8, 0.8, 0.8), "flower", sub=1)
    # cabeça
    tube("body", [(0, 7.0, -7.8), (0, 7.8, -10.4)], [2.4, 2.2], "skin")
    blob("body", (0, 8.4, -12.0), (4.6, 4.0, 4.6), "skin")
    chunk("body", (0, 7.2, -14.0), (3.4, 0.5, 1.0), "dark", bevel=0.1, jitter=0)
    eyes_on("body", 1.4, 9.2, -14.1, 1.0)
    tufts("body", (0, 10.0, -11.6), 1.6, 5, ["moss"])
    rcone("body", (0, 6.6, 8.2), (0, -0.3, 1), 2.4, 0.9, 0.05, "skin")


# ======================= SERPENTE DO GELO (sem patas) =======================
def serpente():
    # corpo no chão em S + pescoço erguido
    body = [(0, 2.4, 6.0), (3.4, 2.4, 3.2), (3.0, 3.0, -1.0), (0, 6.0, -3.0), (0, 11.0, -3.4), (0, 15.0, -2.0)]
    rads = [2.6, 2.8, 2.8, 2.6, 2.3, 2.1]
    tube("body", body, rads, "scale", 10)
    for k in range(len(body) - 1):
        a, b = Vector(body[k]), Vector(body[k + 1])
        for t in (0.25, 0.75):
            p = a.lerp(b, t)
            rcone("body", (p.x, p.y + rads[k] * 0.8, p.z + 0.3), (0, 1, 0.4), 2.0, 0.55, 0.04, "ice")
    tail = [(0, 2.4, 6.0), (-3.6, 1.8, 8.6), (-5.6, 1.4, 12.4), (-4.4, 1.0, 16.0), (-1.6, 0.8, 17.6)]
    tube("legL", tail, [2.6, 2.1, 1.6, 1.0, 0.4], "scale", 10)
    crystals("legL", (-1.6, 1.4, 17.6), (1, 0.6, 0.6), 4, 1.6, "ice2")
    # cabeça com coroa de gelo
    chunk("body", (0, 16.4, -3.2), (4.0, 3.0, 4.4), "scale", bevel=0.35)
    chunk("body", (0, 15.6, -6.0), (3.2, 2.0, 3.2), "scale2", bevel=0.35)
    chunk("body", (0, 14.7, -5.6), (3.0, 0.5, 3.0), "dark", bevel=0.1, jitter=0)
    for sx in (-1, 1):
        chunk("body", (sx * 1.5, 17.0, -5.1), (0.9, 0.6, 0.6), "glow", rot=(0, sx * 0.3, 0), bevel=0.1, jitter=0)
        rcone("body", (sx * 0.8, 14.8, -7.2), (0, -1, -0.2), 1.3, 0.3, 0.03, "ice")
        # nadadeira/leque lateral
        rcone("body", (sx * 2.0, 16.6, -2.6), (sx * 1, 0.6, 0.4), 3.6, 0.6, 0.04, "ice2", 4)
        rcone("body", (sx * 2.0, 15.6, -2.2), (sx * 1, 0.1, 0.5), 3.0, 0.5, 0.04, "ice", 4)
    torus("body", (0, 18.2, -3.0), 1.8, 0.28, "gold")
    for a in range(6):
        ang = math.radians(a * 60)
        rcone("body", (math.cos(ang) * 1.7, 18.3, -3.0 + math.sin(ang) * 1.7), (0, 1, 0), 1.6 if a % 2 == 0 else 1.0, 0.35, 0.03, "ice2", 4)
    # barriga clara
    for k in range(len(body) - 1):
        a, b = Vector(body[k]), Vector(body[k + 1])
        p = a.lerp(b, 0.5)
        blob("body", (p.x, p.y - rads[k] * 0.6, p.z - 0.6), (rads[k] * 1.6, rads[k] * 0.9, 2.4), "belly", sub=1)


# ======================= ARANHA DO ABISMO (8 patas) =======================
def aranha():
    blob("body", (0, 9.6, 4.6), (10.0, 8.6, 11.0), "shell", sub=3)  # abdome
    blob("body", (0, 8.4, -3.0), (7.0, 5.6, 7.0), "shell2", sub=3)  # cabeça-tórax
    for k in range(4):
        blob("body", (0, 13.4 - k * 0.6, 1.6 + k * 2.4), (2.6 - k * 0.3, 1.0, 1.6), "lava", sub=1)
    # olho gigante + olhinhos
    blob("body", (0, 9.2, -6.2), (3.4, 3.4, 1.4), "eye", sub=2)
    blob("body", (0, 9.2, -6.8), (1.6, 1.6, 0.5), "glow", sub=2)
    chunk("body", (0, 9.2, -7.05), (0.4, 1.3, 0.3), "dark", bevel=0, jitter=0)
    for (x, y) in ((-2.4, 10.8), (2.4, 10.8), (-1.6, 11.8), (1.6, 11.8), (-2.8, 8.6), (2.8, 8.6)):
        blob("body", (x, y, -5.8), (0.7, 0.7, 0.5), "glow", sub=1)
    torus("body", (0, 16.0, 3.0), 4.4, 0.3, "glow", rot=(math.radians(70), 0, 0))
    for side, g in ((-1, "legL"), (1, "legR")):
        for i in range(4):
            z = -4.6 + i * 2.2
            knee = (side * 9.0, 13.0 - i * 0.3, z - 1.4 + i * 0.9)
            foot = (side * 12.5, 0.6, z - 2.4 + i * 1.8)
            tube(g, [(side * 2.6, 8.4, z), knee, foot], [0.9, 0.7, 0.25], "leg")
            blob(g, knee, (1.4, 1.4, 1.4), "joint", sub=1)
    for side, g in ((-1, "armL"), (1, "armR")):
        tube(g, [(side * 1.2, 7.2, -5.6), (side * 1.6, 5.4, -7.6), (side * 0.8, 4.0, -8.4)], [0.8, 0.6, 0.1], "joint")


# ======================= CÉRBERO (4 patas, 3 cabeças) =======================
def cerbero():
    F = ["fur", "fur2"]
    for side, lg, ag in ((-1, "legL", "armL"), (1, "legR", "armR")):
        x = side * 3.2
        blob(lg, (x, 7.4, 5.2), (3.6, 4.4, 4.6), "fur")
        tube(lg, [(x, 6.4, 5.6), (x, 3.0, 6.4), (x, 1.0, 5.4)], [1.4, 1.0, 1.0], "fur2")
        tube(ag, [(x, 8.0, -4.4), (x, 4.0, -4.8), (x, 1.0, -5.0)], [1.6, 1.3, 1.1], "fur")
        for g, z in ((lg, 4.4), (ag, -5.8)):
            chunk(g, (x, 0.5, z), (2.6, 1.0, 2.8), "fur2", bevel=0.3)
            for dx in (-0.8, 0, 0.8):
                rcone(g, (x + dx, 0.5, z - 1.4), (0, -0.3, -1), 0.9, 0.3, 0.04, "bone")
    blob("body", (0, 9.0, 0.4), (7.6, 7.0, 13.0), "fur")
    blob("body", (0, 7.4, -0.4), (6.0, 4.0, 10.0), "skin")
    for k in range(6):
        rcone("body", (0, 12.2 - abs(k - 2) * 0.3, -3.0 + k * 1.8), (0, 1, 0.4), 2.4, 0.7, 0.04, "lava")
    tube("body", [(0, 9.4, 6.4), (0, 11.0, 9.4), (0, 13.6, 10.6)], [1.0, 0.7, 0.5], "fur")
    rcone("body", (0, 13.6, 10.6), (0, 1, 0.3), 2.2, 1.0, 0.05, "lava")
    # coleira de espinhos
    torus("body", (0, 11.2, -5.0), 3.6, 0.55, "metal", rot=(math.radians(70), 0, 0))
    for a in range(8):
        ang = math.radians(a * 45)
        rcone("body", (math.cos(ang) * 3.6, 11.2 + math.sin(ang) * 1.2, -5.0 + math.sin(ang) * 1.0), (math.cos(ang), math.sin(ang) * 0.4, -0.2), 1.2, 0.35, 0.03, "bone")
    # três cabeças
    for hx, hz, hy, yaw in ((-3.4, -7.4, 13.0, -0.35), (0, -8.4, 14.6, 0), (3.4, -7.4, 13.0, 0.35)):
        tube("body", [(hx * 0.4, 10.4, -4.6), (hx, hy - 1.4, hz + 1.4)], [1.9, 1.5], "fur")
        chunk("body", (hx, hy, hz), (3.0, 2.6, 3.0), "fur", rot=(0, yaw, 0), bevel=0.3)
        fx, fz = hx + math.sin(-yaw) * 2.2, hz - math.cos(yaw) * 2.2
        chunk("body", (fx, hy - 0.6, fz), (2.0, 1.4, 2.0), "fur2", rot=(0, yaw, 0), bevel=0.3)
        chunk("body", (fx, hy - 1.2, fz - 0.2), (1.8, 0.4, 1.8), "mouth", rot=(0, yaw, 0), bevel=0.1, jitter=0)
        for sx in (-1, 1):
            chunk("body", (hx + sx * 0.8, hy + 0.5, hz - 1.5), (0.7, 0.45, 0.4), "glow", rot=(0, yaw, 0), bevel=0.1, jitter=0)
            rcone("body", (hx + sx * 0.9, hy + 1.2, hz + 0.4), (sx * 0.4, 1, 0.5), 1.6, 0.5, 0.04, "fur2", 4)
            rcone("body", (fx + sx * 0.6, hy - 1.0, fz - 0.9), (0, -1, -0.2), 0.7, 0.22, 0.03, "bone")
        crystals("body", (hx, hy + 1.4, hz + 0.6), (0, 1, 0.4), 3, 1.6, "lava", 0.4)


{"gorila": gorila, "mamute": mamute, "dragao": dragao, "polvo": polvo, "tartaruga": tartaruga,
 "serpente": serpente, "aranha": aranha, "cerbero": cerbero}[STYLE]()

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
target = Vector((0, 0, 9.0))
for name, pos in (("front", Vector((-26, 46, 22))), ("back", Vector((-16, -34, 13)))):
    cam.location = pos
    cam.rotation_euler = (target - pos).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, f"{STYLE}_{name}.png")
    bpy.ops.render.render(write_still=True)
print("DONE")
