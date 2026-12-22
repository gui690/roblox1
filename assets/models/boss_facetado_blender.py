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
    "gorila": {"fur": (0.13, 0.115, 0.11), "fur2": (0.19, 0.17, 0.16), "silver": (0.62, 0.62, 0.66), "skin": (0.42, 0.34, 0.31),
               "skin2": (0.25, 0.20, 0.19), "leaf": (0.25, 0.60, 0.18), "tooth": (0.95, 0.93, 0.85), "mouth": (0.35, 0.05, 0.08), "dark": (0.04, 0.03, 0.03),
               "glow": (1.0, 0.75, 0.15), "lava": (0.35, 0.85, 0.20)},
    "mamute": {"fur": (0.45, 0.30, 0.20), "fur2": (0.36, 0.23, 0.15), "fur3": (0.55, 0.40, 0.28), "snow": (0.93, 0.96, 1.0),
               "ice": (0.60, 0.86, 1.0), "tusk": (0.96, 0.94, 0.86), "skin": (0.30, 0.22, 0.18), "dark": (0.06, 0.05, 0.05),
               "glow": (0.35, 0.90, 1.0), "lava": (0.55, 0.85, 1.0)},
    "dragao": {"scale": (0.55, 0.10, 0.06), "scale2": (0.38, 0.06, 0.04), "belly": (0.95, 0.60, 0.20), "horn": (0.15, 0.10, 0.08),
               "wing": (0.45, 0.08, 0.05), "claw": (0.95, 0.92, 0.82), "dark": (0.06, 0.03, 0.03),
               "glow": (1.0, 0.85, 0.20), "lava": (1.0, 0.40, 0.05)},
    "polvo": {"skin": (0.32, 0.15, 0.62), "skin2": (0.22, 0.10, 0.45), "spot": (0.95, 0.45, 0.85), "sucker": (0.90, 0.70, 0.95),
              "eye": (0.98, 0.95, 1.0), "dark": (0.03, 0.02, 0.06), "glow": (0.40, 1.0, 1.0), "lava": (0.95, 0.40, 1.0)},
    "tartaruga": {"skin": (0.35, 0.55, 0.30), "skin2": (0.25, 0.42, 0.22), "shell": (0.55, 0.44, 0.20), "shell2": (0.16, 0.11, 0.06),
                  "moss": (0.30, 0.65, 0.20), "leaf": (0.40, 0.80, 0.25), "wood": (0.35, 0.22, 0.12), "stone": (0.50, 0.50, 0.48),
                  "flower": (0.95, 0.40, 0.70), "dark": (0.05, 0.05, 0.04), "glow": (0.50, 1.0, 0.35), "lava": (0.45, 1.0, 0.40)},
    "serpente": {"scale": (0.42, 0.70, 0.95), "scale2": (0.12, 0.26, 0.62), "belly": (0.90, 0.96, 1.0), "ice": (0.75, 0.95, 1.0),
                 "ice2": (0.50, 0.80, 1.0), "gold": (0.95, 0.76, 0.25), "dark": (0.05, 0.08, 0.18),
                 "glow": (0.40, 0.95, 1.0), "lava": (0.70, 0.95, 1.0)},
    "aranha": {"shell": (0.10, 0.06, 0.18), "shell2": (0.18, 0.10, 0.30), "leg": (0.14, 0.08, 0.24), "joint": (0.30, 0.16, 0.50),
               "eye": (0.95, 0.85, 1.0), "dark": (0.02, 0.01, 0.04), "glow": (0.85, 0.40, 1.0), "lava": (0.60, 0.20, 1.0)},
    "cerbero": {"fur": (0.12, 0.08, 0.08), "fur2": (0.20, 0.12, 0.10), "skin": (0.30, 0.10, 0.08), "bone": (0.88, 0.80, 0.65),
                "metal": (0.30, 0.28, 0.28), "mouth": (0.45, 0.05, 0.05), "dark": (0.03, 0.02, 0.02),
                "glow": (1.0, 0.85, 0.20), "lava": (1.0, 0.35, 0.05)},
}
PALETTE = dict(PALETTES[STYLE])
# estilo facetado: cada cor ganha 2 tons (mais escuro / mais claro) sorteados por face
FACET = os.environ.get("FACET", "1") == "1"
NOVAR = {"glow", "lava", "dark", "tooth", "mouth", "claw", "eye"}
if FACET:
    for n, c in list(PALETTE.items()):
        if n not in NOVAR:
            PALETTE[n + "~1"] = tuple(min(1.0, v * 0.80) for v in c)
            PALETTE[n + "~2"] = tuple(min(1.0, v * 1.18 + 0.015) for v in c)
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



# ======================= escultura por volumes (metaballs) =======================
# Cada grupo animado (body/legL/legR/armL/armR) é um metaball próprio: os volumes do
# grupo se fundem num corpo liso, viram malha, são simplificados e pintados por região.
K = 0.574
MB = {}      # grupo -> (objeto metaball, lista de regiões de pintura)


def _mb(g):
    if g not in MB:
        d = bpy.data.metaballs.new("MB" + g)
        d.resolution = 0.24
        d.render_resolution = 0.24
        d.threshold = 0.6
        o = bpy.data.objects.new("MB" + g, d)
        scene.collection.objects.link(o)
        MB[g] = (o, [])
    return MB[g]


def _rq(rot):
    return Euler((rot[0], -rot[2], rot[1])).to_quaternion()


def E(g, col, c, s, rot=(0, 0, 0), k=2.0, paint=True):
    """elipsoide com meia-medidas s (rig: x, y cima, z trás)"""
    o, regs = _mb(g)
    e = o.data.elements.new()
    e.type = "ELLIPSOID"
    e.co = R(*c)
    r = max(s)
    e.radius = r / K
    e.size_x, e.size_y, e.size_z = s[0] / r, s[2] / r, s[1] / r
    q = _rq(rot)
    e.rotation = q
    e.stiffness = k
    if paint:
        regs.append(("e", R(*c), Vector((s[0], s[2], s[1])), q.inverted(), col, 0.0))


def Cp(g, col, pts, radii, k=2.0, sub=3):
    """corrente de cápsulas que afina (pts/radii no rig)"""
    o, regs = _mb(g)
    for i in range(len(pts) - 1):
        a, b = Vector(R(*pts[i])), Vector(R(*pts[i + 1]))
        for j in range(sub):
            t0, t1 = j / sub, (j + 1) / sub
            p0, p1 = a.lerp(b, t0), a.lerp(b, t1)
            r = radii[i] + (radii[i + 1] - radii[i]) * (t0 + t1) / 2
            e = o.data.elements.new()
            e.type = "CAPSULE"
            e.co = (p0 + p1) / 2
            e.radius = r / K
            e.size_x = max(0.001, (p1 - p0).length / 2)
            e.rotation = Vector((1, 0, 0)).rotation_difference((p1 - p0).normalized())
            e.stiffness = k
            regs.append(("c", p0, p1, r, col, 0.0))


def P(g, col, c, s, rot=(0, 0, 0), bias=0.35):
    """só pintura: uma região elipsoidal que ganha das outras perto dela"""
    _mb(g)[1].append(("e", R(*c), Vector((s[0], s[2], s[1])), _rq(rot).inverted(), col, bias))


def _score(reg, p):
    if reg[0] == "e":
        d = reg[3] @ (p - reg[1])
        return Vector((d.x / reg[2].x, d.y / reg[2].y, d.z / reg[2].z)).length - reg[5]
    a, b, r = reg[1], reg[2], reg[3]
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(1e-6, ab.length_squared)))
    return (p - (a + ab * t)).length / r - reg[5]


def sculpt_all(budget):
    for g, (o, regs) in MB.items():
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        bpy.ops.object.convert(target="MESH")
        m = bpy.context.active_object
        m.name = "S_" + g
        tris = sum(len(f.vertices) - 2 for f in m.data.polygons)
        tgt = budget.get(g, budget.get("*", 1500))
        if tris > tgt:
            d = m.modifiers.new("d", "DECIMATE")
            d.ratio = tgt / tris
            apply_mods(m)
        me = m.data
        if not me.uv_layers:
            me.uv_layers.new()
        uv = me.uv_layers.active.data
        mw = m.matrix_world
        for f in me.polygons:
            p = mw @ f.center
            best = min(regs, key=lambda r: _score(r, p))
            i = NAMES.index(best[4])
            u = (i * 4 + 2) / (PW * 4)
            for li in f.loop_indices:
                uv[li].uv = (u, 0.5)
        me.materials.clear()
        me.materials.append(MAT)
        buckets[""].setdefault(g, []).append(m)


def eye(g, c, r, look, color="glow", pupil="dark", lid=None):
    """olho mirado: globo brilhante + pupila apontando para 'look' (+ pálpebra opcional)"""
    blob(g, c, (r * 2, r * 2, r * 2), color, sub=2)
    d = Vector(look).normalized()
    pc = Vector(c) + d * r * 0.78
    blob(g, tuple(pc), (r * 0.8, r * 1.1, r * 0.8), pupil, sub=1)
    if lid:
        blob(g, (c[0], c[1] + r * 0.55, c[2]), (r * 2.3, r * 1.0, r * 2.2), lid, sub=1, rot=(-0.25, 0, 0))


def smooth(pts, n=3):
    """curva Catmull-Rom passando pelos pontos"""
    P0 = [Vector(p) for p in pts]
    out = []
    for i in range(len(P0) - 1):
        a = P0[max(0, i - 1)]
        b, c = P0[i], P0[i + 1]
        d = P0[min(len(P0) - 1, i + 2)]
        for j in range(n):
            t = j / n
            out.append(tuple(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (-a + 3 * b - 3 * c + d) * t ** 3)))
    out.append(tuple(P0[-1]))
    return out


def horn(g, pts, r0, r1, color, verts=7):
    """chifre: tubo que afina, ponta fina (curva suave)"""
    if len(pts) > 2:
        pts = smooth(pts)
    n = len(pts) - 1
    for i in range(n):
        a, b = Vector(pts[i]), Vector(pts[i + 1])
        ra = r0 + (r1 - r0) * i / n
        rb = r0 + (r1 - r0) * (i + 1) / n
        rcone(g, tuple(a), tuple(b - a), (b - a).length * 1.04, ra, rb, color, verts)


def wing(g, root, pts, color, bone, thick=0.25):
    """asa de membrana: leque de triângulos entre os dedos + ossos"""
    for p in pts:
        horn(g, [root, p], 0.45, 0.12, bone, 5)
    tri = [root] + list(pts)
    for i in range(1, len(tri) - 1):
        mesh = bpy.data.meshes.new("w")
        mesh.from_pydata([R(*root), R(*tri[i]), R(*tri[i + 1])], [], [(0, 1, 2)])
        o = bpy.data.objects.new("w", mesh)
        scene.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o
        sol = o.modifiers.new("s", "SOLIDIFY")
        sol.thickness = thick
        apply_mods(o)
        finish(o, g, color)

def tube(group, pts, radii, color, verts=8):
    for i in range(len(pts) - 1):
        a, b = Vector(pts[i]), Vector(pts[i + 1])
        rcone(group, tuple(a), tuple(b - a), (b - a).length, radii[i], radii[i + 1], color, verts)
    for p, r in zip(pts[1:-1], radii[1:-1]):
        blob(group, p, (r * 2, r * 2, r * 2), color, sub=1)


# ======================= GORILA: braços enormes, cabeça baixa, costas prateadas =======================
def gorila():
    for sx, g in ((-1, "legL"), (1, "legR")):
        Cp(g, "fur", [(sx * 2.6, 5.6, 1.8), (sx * 2.9, 2.8, 1.5), (sx * 2.9, 1.2, 1.0)], [1.7, 1.45, 1.3])
        E(g, "skin2", (sx * 2.9, 0.6, 0.4), (1.35, 0.6, 1.9))
        E(g, "fur", (sx * 2.7, 4.6, 2.4), (1.7, 1.6, 1.4))
    E("body", "fur", (0, 6.4, 1.6), (2.9, 2.2, 2.4))
    E("body", "fur", (0, 8.4, 0.4), (3.6, 2.6, 3.2), (-0.3, 0, 0))
    E("body", "fur", (0, 10.8, -1.4), (5.0, 3.2, 3.6), (-0.35, 0, 0))
    E("body", "fur", (0, 12.7, -0.2), (4.0, 1.7, 2.8), (-0.2, 0, 0))  # trapézio
    E("body", "fur", (0, 12.0, -5.0), (2.15, 2.1, 2.0))  # crânio
    E("body", "fur", (0.25, 13.5, -4.0), (0.9, 1.0, 1.9), (0.3, 0, 0))  # crista (um pouco torta)
    E("body", "skin", (0, 10.9, -6.6), (1.7, 1.35, 1.1))  # focinho
    E("body", "skin2", (0, 12.55, -6.35), (2.2, 0.55, 0.8), (0, 0, 0.05))  # sobrancelha pesada
    P("body", "silver", (0, 12.0, 1.6), (4.6, 3.0, 3.2))
    P("body", "silver", (0, 9.4, 2.6), (3.0, 2.0, 2.2), bias=0.2)
    P("body", "skin", (0, 10.2, -4.9), (3.0, 2.2, 0.9))  # peito
    P("body", "skin", (0, 11.4, -6.8), (1.7, 1.8, 0.9), bias=0.5)  # cara
    for sx, g in ((-1, "armL"), (1, "armR")):
        E(g, "fur", (sx * 5.3, 11.4, -1.3), (2.5, 2.4, 2.5))
        E(g, "fur", (sx * 5.6, 11.6, -1.2), (1.6, 1.4, 1.6))
        Cp(g, "fur", [(sx * 5.7, 10.8, -1.5), (sx * 6.6, 7.2, -2.4)], [2.1, 1.45])
        Cp(g, "fur2", [(sx * 6.6, 7.2, -2.4), (sx * 6.55, 4.8, -2.95), (sx * 6.2, 2.1, -3.4)], [1.45, 1.95, 1.3])
        E(g, "skin", (sx * 6.1, 1.15, -3.7), (1.75, 1.15, 2.0))  # punho
        P(g, "skin2", (sx * 6.0, 0.6, -4.6), (1.5, 0.8, 0.8), bias=0.4)
        torus(g, (sx * 6.55, 5.0, -2.9), 2.15, 0.32, "lava", rot=(0, 0, 0.1 * sx))
    eye("body", (-0.8, 12.0, -6.95), 0.36, (-0.15, -0.1, -1))
    eye("body", (0.8, 12.05, -6.95), 0.36, (0.1, -0.1, -1))
    blob("body", (-0.35, 11.2, -7.6), (0.45, 0.3, 0.3), "skin2", sub=1)
    blob("body", (0.38, 11.2, -7.6), (0.42, 0.3, 0.3), "skin2", sub=1)
    chunk("body", (0, 10.2, -7.55), (1.9, 0.35, 0.4), "mouth", bevel=0.2, jitter=0)
    rcone("body", (-0.75, 10.35, -7.6), (0, -1, -0.15), 0.7, 0.2, 0.03, "tooth")
    rcone("body", (0.7, 10.35, -7.6), (0, -1, -0.15), 0.6, 0.18, 0.03, "tooth")



# ======================= MAMUTE: corcova alta, cabeça em domo, presas enormes =======================
def mamute():
    for sx, lg, ag in ((-1, "legL", "armL"), (1, "legR", "armR")):
        for g, z, r in ((lg, 6.0, 2.0), (ag, -5.0, 2.15)):
            Cp(g, "fur2", [(sx * 3.4, 9.2, z), (sx * 3.5, 4.6, z), (sx * 3.5, 1.2, z)], [r * 1.15, r * 0.9, r * 0.95])
            P(g, "fur", (sx * 3.4, 8.6, z), (r * 1.3, 2.2, r * 1.3), bias=0.1)
            E(g, "skin", (sx * 3.5, 0.55, z - 0.2), (r * 1.0, 0.6, r * 1.0))
            for k in (-0.8, 0, 0.8):
                blob(g, (sx * 3.5 + k, 0.45, z - r * 0.95), (0.7, 0.55, 0.4), "tusk", sub=1)
    E("body", "fur", (0, 10.6, 1.0), (5.0, 4.4, 7.4))
    E("body", "fur", (0, 13.4, -2.8), (3.9, 3.0, 4.0))  # corcova
    E("body", "fur", (0, 10.0, 5.8), (4.3, 3.8, 2.8))  # anca
    E("body", "fur", (0, 12.3, -8.4), (3.4, 3.6, 3.0))  # cabeça
    E("body", "fur3", (0, 15.3, -8.0), (2.4, 1.8, 2.2))  # domo
    for sx in (-1, 1):
        E("body", "fur2", (sx * 3.3, 11.8, -6.8), (0.55, 2.4, 1.9), (0, 0, sx * 0.15))  # orelhas
    Cp("body", "fur2", smooth([(0, 11.2, -10.9), (0, 8.8, -12.9), (0, 6.4, -13.8), (0, 4.4, -14.0), (0, 3.2, -15.0), (0, 3.6, -16.2)], 2), [1.3, 1.2, 1.1, 1.0, 0.9, 0.8, 0.72, 0.66, 0.6, 0.55, 0.5])
    P("body", "fur2", (0, 7.0, 1.0), (5.2, 1.8, 7.8), bias=0.2)  # saia de pelo
    P("body", "snow", (0, 15.6, -1.6), (3.4, 1.2, 4.6), bias=0.3)
    P("body", "snow", (0, 13.9, 3.6), (3.2, 1.0, 3.0), bias=0.25)
    P("body", "skin", (0, 3.4, -15.6), (1.0, 1.0, 1.0), bias=0.3)
    E("body", "fur2", (0, 10.2, 8.4), (0.6, 0.6, 0.6))
    Cp("body", "fur2", [(0, 10.2, 8.4), (0, 7.8, 9.6), (0, 6.2, 9.6)], [0.55, 0.4, 0.3])
    blob("body", (0, 5.9, 9.6), (1.0, 1.4, 1.0), "fur3", sub=1)
    eye("body", (-2.3, 13.1, -10.75), 0.45, (-0.5, -0.1, -1), lid="fur3")
    eye("body", (2.3, 13.0, -10.75), 0.45, (0.5, -0.15, -1), lid="fur3")
    # presas: saem do crânio, curvam para cima e para dentro; não são cópias
    horn("body", [(-1.7, 10.2, -10.8), (-2.6, 7.4, -12.8), (-3.0, 6.4, -15.4), (-2.2, 7.4, -17.6), (-0.9, 9.4, -18.2)], 1.0, 0.18, "tusk", 9)
    horn("body", [(1.7, 10.2, -10.8), (2.5, 7.6, -12.6), (3.1, 6.7, -15.1), (2.5, 7.8, -17.3), (1.2, 9.8, -17.8)], 0.95, 0.18, "tusk", 9)
    crystals("body", (0.6, 15.6, -1.4), (0, 1, 0.2), 3, 2.0, "lava", 0.5)
    crystals("body", (-0.8, 14.3, 3.0), (0, 1, 0.5), 2, 1.6, "ice", 0.5)


# ======================= DRAGÃO: pescoço longo, asas grandes, espinhos de lava =======================
def dragao():
    for sx, lg, ag in ((-1, "legL", "armL"), (1, "legR", "armR")):
        E(lg, "scale", (sx * 3.0, 7.0, 4.9), (1.7, 2.6, 2.5))
        Cp(lg, "scale2", [(sx * 3.3, 5.8, 5.8), (sx * 3.3, 2.8, 6.6), (sx * 3.3, 1.0, 5.6)], [1.25, 0.95, 0.85])
        E(lg, "scale2", (sx * 3.3, 0.5, 4.9), (1.15, 0.5, 1.6))
        Cp(ag, "scale", [(sx * 3.0, 7.8, -4.2), (sx * 3.4, 4.3, -4.9), (sx * 3.4, 1.0, -5.3)], [1.35, 1.0, 0.9])
        E(ag, "scale2", (sx * 3.4, 0.5, -5.9), (1.1, 0.5, 1.4))
        for g, z in ((lg, 3.5), (ag, -7.1)):
            for k in (-0.7, 0, 0.7):
                rcone(g, (sx * 3.3 + k, 0.5, z + 0.5), (0, -0.35, -1), 0.9, 0.26, 0.03, "claw")
    E("body", "scale", (0, 8.2, 0.4), (3.5, 3.0, 5.6))
    E("body", "scale", (0, 8.9, -3.4), (3.4, 3.2, 3.0))
    E("body", "scale", (0, 8.1, 4.2), (3.1, 2.8, 2.7))
    Cp("body", "scale", [(0, 9.8, -5.0), (0, 12.6, -7.0), (0, 14.9, -8.6)], [2.1, 1.6, 1.35])
    E("body", "scale", (0, 15.6, -10.0), (1.8, 1.55, 2.1))  # crânio
    E("body", "scale", (0, 15.0, -12.3), (1.3, 1.05, 1.9))  # focinho
    E("body", "scale2", (0, 14.0, -11.6), (1.15, 0.55, 2.0), (0.15, 0, 0))  # mandíbula
    Cp("body", "scale", [(0, 8.2, 6.4), (0, 7.2, 9.6), (1.2, 5.4, 12.6), (2.8, 3.4, 15.0), (4.0, 2.2, 16.8)], [2.0, 1.5, 1.05, 0.65, 0.3])
    P("body", "belly", (0, 6.3, -0.6), (2.4, 1.5, 6.0))
    P("body", "belly", (0, 11.6, -8.0), (1.3, 3.0, 1.1), (0.6, 0, 0))
    P("body", "belly", (0, 13.8, -12.0), (1.0, 0.5, 1.8), bias=0.2)
    P("body", "scale2", (0, 10.9, 0.5), (1.2, 0.8, 6.2), bias=0.3)  # faixa escura no dorso
    blob("body", (0, 14.45, -11.8), (1.9, 0.4, 3.0), "lava", sub=1)  # brasa na boca
    for sx in (-1, 1):
        rcone("body", (sx * 0.75, 14.6, -13.7), (0, -1, -0.2), 0.75, 0.2, 0.03, "claw")
        rcone("body", (sx * 1.1, 14.7, -12.4), (0, -1, 0), 0.6, 0.18, 0.03, "claw")
    eye("body", (-1.25, 16.05, -11.6), 0.36, (-0.4, 0, -1), color="glow", pupil="dark", lid="scale2")
    eye("body", (1.25, 16.0, -11.6), 0.36, (0.4, 0, -1), color="glow", pupil="dark", lid="scale2")
    horn("body", [(-1.1, 16.6, -9.4), (-1.8, 17.8, -8.2), (-2.1, 18.6, -6.4), (-1.9, 18.9, -5.0)], 0.5, 0.05, "horn")
    horn("body", [(1.1, 16.6, -9.4), (1.7, 17.6, -8.0), (2.2, 18.2, -6.6), (2.3, 18.7, -5.3)], 0.48, 0.05, "horn")
    for k in range(9):
        z = -6.6 + k * 2.2
        y = (10.8 if z < 5 else 10.2 - (z - 5) * 0.45) + (0.6 if -5 < z < 3 else 0)
        if z < -4:
            y = 11.0 + (-4 - z) * 1.1
        rcone("body", (0, y, z), (0, 1, 0.45), 2.0 - abs(k - 3) * 0.18, 0.55, 0.04, "lava")
    for sx in (-1, 1):
        root = (sx * 2.4, 10.8, -2.4)
        elbow = (sx * 7.2, 15.2, -1.4)
        tips = [(sx * 13.6, 16.6, 1.0), (sx * 13.0, 10.2, 3.4), (sx * 10.0, 7.6, 4.6), (sx * 5.8, 8.4, 3.6)]
        horn("body", [root, elbow], 0.75, 0.45, "horn")
        wing("body", elbow, tips, "wing", "horn")
        wing("body", root, [elbow, tips[-1]], "wing", "horn", 0.25)
    rcone("body", (4.0, 2.2, 16.8), (1, 0.4, 0.8), 1.8, 0.8, 0.04, "lava")


# ======================= POLVO: manto enorme, olhões, tentáculos que enrolam =======================
def polvo():
    E("body", "skin", (0, 15.0, 1.6), (4.6, 5.6, 4.8), (0.3, 0, 0))
    E("body", "skin", (0, 10.6, -0.2), (4.3, 3.1, 3.9))
    E("body", "skin2", (0, 8.6, 0), (3.4, 1.4, 3.2))
    rnd = random.Random(5)
    for _ in range(9):
        a = rnd.uniform(0, 6.28)
        h = rnd.uniform(12.5, 19.0)
        P("body", "spot", (math.cos(a) * 4.4, h, 1.6 + math.sin(a) * 4.6), (0.9, 0.9, 0.9), bias=0.6)
    P("body", "skin2", (0, 9.4, -3.6), (3.0, 1.2, 1.0), bias=0.2)
    for sx in (-1, 1):
        E("body", "skin2", (sx * 2.5, 11.5, -2.7), (1.8, 1.8, 1.2))  # órbita
    eye("body", (-2.5, 11.6, -3.5), 1.25, (-0.35, -0.15, -1), color="eye", pupil="dark")
    eye("body", (2.5, 11.4, -3.5), 1.2, (0.35, -0.2, -1), color="eye", pupil="dark")
    blob("body", (-2.2, 12.1, -4.6), (0.4, 0.4, 0.3), "glow", sub=1)
    blob("body", (2.8, 11.9, -4.55), (0.4, 0.4, 0.3), "glow", sub=1)
    torus("body", (0, 21.6, 2.4), 3.2, 0.24, "glow", rot=(math.radians(-15), 0, 0))
    for i in range(8):
        a = math.radians(22.5 + i * 45)
        ca, sa = math.cos(a), math.sin(a)
        g = ("armL" if ca < 0 else "armR") if sa < 0 else ("legL" if ca < 0 else "legR")
        x0, z0 = ca * 2.6, sa * 2.6
        curl = 1 if i % 2 == 0 else -1
        pts = [(x0, 9.0, z0), (ca * 5.4, 6.4, sa * 5.0), (ca * 7.6, 3.4, sa * 7.0), (ca * 9.4, 1.6, sa * 8.6),
               (ca * 10.8 - sa * curl * 0.8, 1.8, sa * 9.8 + ca * curl * 0.8), (ca * 10.6 - sa * curl * 1.8, 3.0, sa * 9.6 + ca * curl * 1.8)]
        Cp(g, "skin", pts, [1.45, 1.15, 0.9, 0.65, 0.42, 0.22])
        for k in (1, 2, 3):
            p = pts[k]
            P(g, "sucker", (p[0], p[1] - 0.6, p[2]), (0.7, 0.5, 0.7), bias=0.5)
        blob(g, pts[-1], (0.6, 0.6, 0.6), "lava", sub=1)


# ======================= TARTARUGA: casco-montanha com floresta, patas de pilar =======================
def tartaruga():
    for sx, lg, ag in ((-1, "legL", "armL"), (1, "legR", "armR")):
        for g, z in ((lg, 5.2), (ag, -5.0)):
            Cp(g, "skin", [(sx * 5.6, 6.6, z), (sx * 6.3, 3.2, z), (sx * 6.3, 1.0, z)], [2.2, 2.05, 2.2])
            E(g, "skin2", (sx * 6.3, 0.55, z - 0.4), (2.4, 0.6, 2.6))
            for k in (-1.2, 0, 1.2):
                rcone(g, (sx * 6.3 + k, 0.55, z - 2.6), (0, -0.25, -1), 0.8, 0.4, 0.05, "dark")
    E("body", "shell2", (0, 9.8, 0), (7.6, 4.8, 8.6))  # domo (frestas escuras)
    E("body", "shell2", (0, 7.6, 0), (8.4, 1.5, 9.2))  # aba do casco
    E("body", "skin2", (0, 6.3, 0), (6.4, 1.8, 7.4))  # barriga
    for (x, z) in ((0, 0), (-4.0, -3.6), (4.0, -3.6), (-4.0, 3.6), (4.0, 3.6), (0, -6.0), (0, 6.0), (-6.2, 0), (6.2, 0)):
        y = 9.8 + 4.8 * math.sqrt(max(0, 1 - (x / 7.6) ** 2 - (z / 8.6) ** 2))
        P("body", "shell", (x, y, z), (1.75, 1.6, 1.75), bias=0.3)
    Cp("body", "skin", [(0, 7.0, -7.6), (0, 8.4, -10.2)], [2.3, 1.95])
    E("body", "skin", (0, 9.0, -11.8), (2.3, 2.1, 2.7))
    E("body", "skin2", (0, 8.3, -13.9), (1.5, 1.2, 1.2))  # bico
    P("body", "dark", (0, 7.7, -14.4), (1.6, 0.35, 0.9), bias=0.4)
    E("body", "skin", (0, 6.6, 8.6), (1.0, 0.8, 1.6))
    eye("body", (-1.6, 9.8, -13.4), 0.42, (-0.6, 0, -1), lid="skin2")
    eye("body", (1.55, 9.7, -13.4), 0.42, (0.6, 0, -1), lid="skin2")
    # floresta nas costas
    tufts("body", (0, 14.2, 0), 4.2, 16, ["moss", "leaf"], 0.55)
    for (x, z, h, s) in ((-2.0, -1.5, 5.5, 1.0), (2.6, 1.2, 6.5, 1.15), (0.2, 3.6, 4.2, 0.8)):
        tube("body", [(x, 13.6, z), (x + 0.3, 13.6 + h * 0.6, z), (x, 13.6 + h, z)], [0.55 * s, 0.42 * s, 0.32 * s], "wood")
        blob("body", (x, 13.6 + h + 1.2 * s, z), (4.0 * s, 3.2 * s, 4.0 * s), "leaf", sub=2)
        blob("body", (x + 0.7, 13.6 + h + 2.4 * s, z - 0.4), (2.6 * s, 2.2 * s, 2.6 * s), "moss", sub=2)
    for (x, z) in ((-4.2, 2.2), (3.6, -3.2)):
        chunk("body", (x, 13.2, z), (2.4, 1.9, 2.1), "stone", bevel=0.3, jitter=0.4)
    for (x, z) in ((-3.0, -3.2), (4.0, 3.0), (-1.0, 5.0)):
        blob("body", (x, 13.9, z), (0.5, 1.4, 0.5), "wood", sub=1)
        blob("body", (x, 14.8, z), (1.3, 0.6, 1.3), "lava", sub=1)  # cogumelos brilhantes
    blob("body", (-3.4, 14.2, 2.4), (0.9, 0.9, 0.9), "flower", sub=1)


# ======================= SERPENTE: naja de gelo com capuz aberto =======================
def serpente():
    pts = [(0, 2.4, 6.0), (3.4, 2.6, 3.2), (3.0, 3.2, -1.0), (0.4, 6.0, -2.8), (0, 10.6, -3.2), (0, 14.6, -2.2)]
    Cp("body", "scale", pts, [2.6, 2.85, 2.85, 2.55, 2.2, 1.95])
    E("body", "scale", (0, 16.3, -3.4), (2.3, 1.75, 2.6))
    E("body", "scale", (0, 15.7, -6.0), (1.65, 1.1, 2.0))
    E("body", "scale2", (0, 14.8, -5.2), (1.3, 0.55, 1.9), (0.1, 0, 0))
    E("body", "scale2", (0, 13.4, -1.4), (5.0, 4.2, 1.1), (-0.2, 0, 0), k=2.6)  # capuz
    P("body", "belly", (0, 10.0, -5.4), (1.5, 6.0, 1.2))
    P("body", "belly", (0, 3.0, 0), (3.0, 0.9, 6.0), bias=0.0)
    P("body", "ice2", (-1.9, 14.0, -1.0), (0.8, 1.0, 0.6), bias=0.6)  # olhos falsos no capuz (atrás)
    P("body", "ice2", (1.9, 14.0, -1.0), (0.8, 1.0, 0.6), bias=0.6)
    P("body", "belly", (0, 13.0, -2.5), (3.4, 3.2, 0.6), bias=0.15)
    P("body", "ice2", (-2.6, 13.2, -2.4), (0.9, 1.4, 0.6), bias=0.7)
    P("body", "ice2", (2.6, 13.2, -2.4), (0.9, 1.4, 0.6), bias=0.7)
    for k in range(len(pts) - 1):
        a, b = Vector(pts[k]), Vector(pts[k + 1])
        P("body", "scale2", tuple(a.lerp(b, 0.5) + Vector((0, 2.2, 0.6))), (1.0, 0.6, 1.0), bias=0.4)
    tail = [(0, 2.4, 6.0), (-3.6, 1.9, 8.6), (-5.6, 1.4, 12.4), (-4.4, 1.0, 16.0), (-1.6, 0.8, 17.6)]
    Cp("legL", "scale", tail, [2.6, 2.1, 1.55, 1.0, 0.4])
    P("legL", "belly", (-3.6, 0.6, 10.0), (3.0, 0.8, 6.0), bias=0.0)
    crystals("legL", (-1.6, 1.3, 17.6), (1, 0.6, 0.6), 4, 1.6, "lava")
    eye("body", (-1.6, 16.75, -5.3), 0.42, (-0.6, -0.1, -1), lid="scale2")
    eye("body", (1.6, 16.7, -5.3), 0.42, (0.6, -0.1, -1), lid="scale2")
    for sx in (-1, 1):
        rcone("body", (sx * 0.85, 14.8, -7.4), (0, -1, -0.15), 1.4, 0.28, 0.03, "ice")
    blob("body", (0, 14.95, -6.6), (1.6, 0.3, 1.6), "dark", sub=1)
    for k, ang in enumerate((-50, -25, 0, 25, 50)):
        a = math.radians(ang)
        rcone("body", (math.sin(a) * 1.4, 17.3, -2.9 + abs(math.sin(a)) * 0.4), (math.sin(a) * 0.6, 1, 0.35), 2.4 - abs(ang) / 40, 0.4, 0.03, "lava", 5)
    for k in range(len(pts) - 1):
        a, b = Vector(pts[k]), Vector(pts[k + 1])
        p = a.lerp(b, 0.5)
        rcone("body", (p.x, p.y + 2.5, p.z + 0.6), (0, 1, 0.45), 2.6, 0.65, 0.04, "ice")
    for k, (x, y) in enumerate(((-3.6, 15.6), (3.6, 15.6), (-4.2, 12.6), (4.2, 12.6))):
        rcone("body", (x, y, -1.4), (x * 0.3, 0.6, 0.3), 1.2, 0.35, 0.03, "ice2")


# ======================= ARANHA: abdome gigante com olho, patas compridas =======================
def aranha():
    E("body", "shell", (0, 10.2, 5.2), (5.0, 4.4, 5.6), (0.35, 0, 0))
    E("body", "shell2", (0, 8.3, -2.8), (3.3, 2.5, 3.5))
    E("body", "shell2", (0, 8.3, 0.9), (1.4, 1.4, 1.4))
    P("body", "joint", (0, 13.4, 3.0), (1.4, 0.8, 2.0), bias=0.4)
    P("body", "joint", (0, 13.6, 6.6), (2.0, 1.0, 1.2), bias=0.4)
    P("body", "joint", (0, 12.4, 9.2), (1.2, 1.2, 0.8), bias=0.4)
    P("body", "dark", (0, 6.0, 5.6), (3.0, 1.2, 3.6), bias=0.1)
    eye("body", (0, 9.0, -6.0), 1.15, (0, -0.1, -1), color="eye", pupil="glow")
    for (x, y, r) in ((-1.9, 10.2, 0.45), (1.9, 10.2, 0.45), (-1.1, 10.9, 0.35), (1.1, 10.9, 0.35), (-2.5, 9.0, 0.3), (2.5, 9.0, 0.3)):
        blob("body", (x, y, -5.4), (r * 2, r * 2, r * 1.6), "glow", sub=1)
    torus("body", (0, 16.4, 4.0), 3.4, 0.26, "glow", rot=(math.radians(60), 0, 0))
    for sx, g in ((-1, "legL"), (1, "legR")):
        for i in range(4):
            z = -4.2 + i * 2.0
            knee = (sx * (8.6 + (i % 2) * 0.6), 13.2 - i * 0.4, z - 1.6 + i * 1.2)
            ankle = (sx * (11.4 + (i % 2) * 0.4), 5.0, z - 2.6 + i * 2.0)
            foot = (sx * (12.2 + (i % 2) * 0.4), 0.3, z - 3.0 + i * 2.2)
            Cp(g, "leg", [(sx * 2.4, 8.6, z * 0.6 - 1.4), knee, ankle, foot], [0.95, 0.75, 0.5, 0.18])
            P(g, "joint", knee, (0.9, 0.9, 0.9), bias=0.3)
            P(g, "joint", ankle, (0.7, 0.7, 0.7), bias=0.3)
            blob(g, foot, (0.5, 0.5, 0.5), "lava", sub=1)
    for sx, g in ((-1, "armL"), (1, "armR")):
        Cp(g, "joint", [(sx * 1.2, 7.4, -5.2), (sx * 1.6, 5.6, -7.2), (sx * 0.7, 4.2, -7.9)], [0.85, 0.6, 0.12])
        Cp(g, "shell2", [(sx * 2.6, 8.0, -4.6), (sx * 4.2, 9.6, -7.4), (sx * 3.6, 6.4, -9.0)], [0.5, 0.4, 0.2])


# ======================= CÉRBERO: três cabeças, peito largo, espinhos de lava =======================
def cerbero():
    for sx, lg, ag in ((-1, "legL", "armL"), (1, "legR", "armR")):
        E(lg, "fur", (sx * 3.1, 7.4, 5.2), (1.7, 2.6, 2.5))
        Cp(lg, "fur2", [(sx * 3.2, 6.0, 6.0), (sx * 3.2, 3.0, 6.8), (sx * 3.2, 1.0, 5.8)], [1.25, 0.9, 0.9])
        E(lg, "fur2", (sx * 3.2, 0.5, 5.0), (1.2, 0.5, 1.6))
        Cp(ag, "fur", [(sx * 3.2, 8.4, -4.4), (sx * 3.4, 4.3, -4.9), (sx * 3.4, 1.0, -5.1)], [1.6, 1.2, 1.05])
        E(ag, "fur2", (sx * 3.4, 0.5, -5.8), (1.25, 0.5, 1.5))
        for g, z in ((lg, 3.6), (ag, -7.0)):
            for k in (-0.7, 0, 0.7):
                rcone(g, (sx * 3.2 + k, 0.5, z + 0.3), (0, -0.35, -1), 0.9, 0.26, 0.03, "bone")
    E("body", "fur", (0, 9.6, -2.4), (3.8, 3.6, 3.4))
    E("body", "fur", (0, 9.2, 1.6), (3.0, 2.7, 4.6))
    E("body", "fur", (0, 8.9, 5.2), (2.8, 2.6, 2.4))
    P("body", "skin", (0, 7.2, 0.4), (2.2, 1.2, 5.6))
    P("body", "fur2", (0, 12.0, 0.6), (1.4, 0.8, 5.0), bias=0.3)
    Cp("body", "fur", [(0, 9.8, 6.8), (0, 11.4, 9.4), (0.6, 13.6, 10.6)], [0.95, 0.65, 0.45])
    rcone("body", (0.6, 13.6, 10.6), (0.2, 1, 0.3), 2.2, 0.9, 0.05, "lava")
    heads = ((-3.5, 12.6, -7.0, -0.4), (0, 14.4, -8.2, 0.0), (3.5, 12.9, -7.2, 0.4))
    for hx, hy, hz, yaw in heads:
        Cp("body", "fur", [(hx * 0.35, 10.6, -4.4), (hx, hy - 1.2, hz + 1.6)], [2.0, 1.5])
        E("body", "fur", (hx, hy, hz), (1.6, 1.5, 1.7), (0, yaw, 0))
        fx, fz = hx + math.sin(yaw) * 2.0, hz - math.cos(yaw) * 2.0
        E("body", "fur2", (fx, hy - 0.5, fz), (1.0, 0.85, 1.4), (0, yaw, 0))
        E("body", "skin", (fx, hy - 1.15, fz + 0.2), (0.9, 0.4, 1.3), (0.25, yaw, 0))
        blob("body", (fx, hy - 0.85, fz - 0.1), (1.5, 0.3, 2.0), "lava", sub=1, rot=(0, -yaw, 0))
        for sx in (-1, 1):
            ex = hx + math.cos(yaw) * sx * 0.75 + math.sin(yaw) * 1.1
            ez = hz - math.cos(yaw) * 1.1 + math.sin(yaw) * sx * 0.75 * -1
            eye("body", (ex, hy + 0.45, ez), 0.3, (math.sin(yaw) + sx * 0.3, 0, -math.cos(yaw)), lid="fur")
            rcone("body", (hx + math.cos(yaw) * sx * 0.9, hy + 1.0, hz + 0.4), (sx * 0.45, 1, 0.5), 1.8, 0.55, 0.04, "fur2", 4)
            tx = fx + math.cos(yaw) * sx * 0.55 + math.sin(yaw) * 0.9
            tz = fz - math.cos(yaw) * 0.9
            rcone("body", (tx, hy - 0.9, tz), (0, -1, -0.15), 0.7, 0.2, 0.03, "bone")
    torus("body", (0, 11.2, -4.6), 3.6, 0.5, "metal", rot=(math.radians(70), 0, 0))
    for a in range(10):
        ang = math.radians(a * 36)
        rcone("body", (math.cos(ang) * 3.6, 11.2 + math.sin(ang) * 1.2, -4.6 + math.sin(ang) * 1.0), (math.cos(ang), math.sin(ang) * 0.4, -0.2), 1.1, 0.3, 0.03, "bone")
    for k in range(6):
        rcone("body", (0, 12.3 - abs(k - 2) * 0.25, -1.6 + k * 1.6), (0, 1, 0.4), 2.2 - abs(k - 2) * 0.2, 0.6, 0.04, "lava")


BUDGET = {"body": 7000, "*": 1600}
BODIES = {"gorila": gorila, "mamute": mamute, "dragao": dragao, "polvo": polvo, "tartaruga": tartaruga,
          "serpente": serpente, "aranha": aranha, "cerbero": cerbero}

# ======================= GORILA DA SELVA (facetado): punhos enormes, cabeça baixa, cara de guardião =======================
FROT = float(os.environ.get("FROT", "-1"))


def gorila():
    for sx, g in ((-1, "legL"), (1, "legR")):
        Cp(g, "fur", [(sx * 2.6, 5.6, 1.8), (sx * 2.9, 2.8, 1.5), (sx * 2.9, 1.2, 1.0)], [1.7, 1.45, 1.3])
        E(g, "skin2", (sx * 2.9, 0.6, 0.4), (1.35, 0.6, 1.9))
        E(g, "fur", (sx * 2.7, 4.6, 2.4), (1.7, 1.6, 1.4))
    E("body", "fur", (0, 6.4, 1.6), (2.9, 2.2, 2.4))
    E("body", "fur", (0, 8.4, 0.4), (3.6, 2.6, 3.2), (-0.3, 0, 0))
    E("body", "fur", (0, 10.8, -1.4), (5.2, 3.3, 3.6), (-0.35, 0, 0))
    E("body", "fur", (0, 12.8, -0.2), (4.3, 1.8, 2.8), (-0.2, 0, 0))  # trapézio largo
    E("body", "fur", (0, 11.9, -5.0), (2.0, 2.0, 1.9))  # crânio (pequeno)
    E("body", "fur", (0.3, 13.6, -4.2), (0.9, 1.2, 2.0), (0.35, 0, 0))  # crista
    E("body", "skin", (0, 10.9, -6.5), (1.7, 1.35, 1.1))  # focinho
    E("body", "skin2", (0, 12.45, -6.4), (2.3, 0.6, 0.85))  # testa pesada
    P("body", "silver", (0, 12.0, 1.6), (4.8, 3.0, 3.2))
    P("body", "silver", (0, 9.4, 2.6), (3.0, 2.0, 2.2), bias=0.2)
    P("body", "skin", (0, 10.2, -4.9), (3.0, 2.2, 0.9))  # peito
    P("body", "skin", (0, 11.4, -6.8), (1.7, 1.8, 0.9), bias=0.5)  # cara
    # marcas da selva no peito (neon verde)
    for sx in (-1, 1):
        for k in range(3):
            chunk("body", (sx * (0.9 + k * 0.55), 10.6 - k * 0.65, -5.55 + k * 0.25), (0.28, 1.0, 0.18), "lava", rot=(0.2, 0, sx * 0.5), bevel=0.2, jitter=0)
    for sx, g in ((-1, "armL"), (1, "armR")):
        E(g, "fur", (sx * 5.4, 11.4, -1.3), (2.6, 2.5, 2.6))  # ombro
        Cp(g, "fur", [(sx * 5.8, 10.8, -1.5), (sx * 6.7, 7.4, -2.4)], [2.1, 1.6])
        Cp(g, "fur2", [(sx * 6.7, 7.4, -2.4), (sx * 6.8, 4.9, -2.95), (sx * 6.5, 2.4, -3.4)], [1.7, 2.35, 1.8])  # antebraço grosso
        E(g, "skin", (sx * 6.4, 1.45, -3.8), (2.45, 1.5, 2.6))  # punho ENORME
        for k in (-0.9, 0, 0.9):
            E(g, "skin2", (sx * 6.4 + k, 0.55, -5.6), (0.75, 0.6, 0.8))  # nós dos dedos
        torus(g, (sx * 6.8, 5.0, -2.95), 2.75, 0.42, "lava", rot=(0, 0, 0.1 * sx))
        torus(g, (sx * 6.6, 3.4, -3.2), 2.55, 0.3, "leaf", rot=(0, 0, -0.1 * sx))
    # olhos brilhando e sobrancelhas em V (bravo)
    for sx in (-1, 1):
        blob("body", (sx * 0.85, 11.9, -7.15), (0.85, 0.6, 0.55), "glow", sub=1)
        chunk("body", (sx * 0.9, 12.55, -7.25), (1.35, 0.38, 0.6), "dark", rot=(0, 0, FROT * sx * 0.5), bevel=0.15, jitter=0)
    blob("body", (-0.38, 11.15, -7.55), (0.5, 0.32, 0.3), "skin2", sub=1)
    blob("body", (0.4, 11.15, -7.55), (0.45, 0.32, 0.3), "skin2", sub=1)
    chunk("body", (0, 10.15, -7.5), (2.1, 0.5, 0.45), "mouth", bevel=0.2, jitter=0)
    rcone("body", (-0.8, 10.4, -7.6), (0, -1, -0.15), 0.9, 0.24, 0.03, "tooth")
    rcone("body", (0.75, 10.4, -7.6), (0, -1, -0.15), 0.8, 0.22, 0.03, "tooth")


BODIES["gorila"] = gorila
BODIES[STYLE]()
BUDGET = {"body": int(os.environ.get("BODY_TRIS", "2200")), "*": int(os.environ.get("LIMB_TRIS", "420"))}
sculpt_all(BUDGET)


def facet_tones():
    """pedra/pelo lapidado: faces vizinhas com tons um pouco diferentes (determinístico)"""
    for g, objs in buckets[""].items():
        for o in objs:
            me = o.data
            if not me.uv_layers:
                continue
            uv = me.uv_layers.active.data
            for f in me.polygons:
                li = list(f.loop_indices)
                i = min(PW - 1, int(uv[li[0]].uv.x * PW))
                n = NAMES[i]
                if "~" in n or (n + "~1") not in PALETTE:
                    continue
                c = o.matrix_world @ f.center
                h = (int(c.x * 7.3) * 73856093 ^ int(c.y * 7.3) * 19349663 ^ int(c.z * 7.3) * 83492791) % 100
                pick = n if h < 50 else (n + "~1") if h < 76 else (n + "~2")
                j = NAMES.index(pick)
                u = (j * 4 + 2) / (PW * 4)
                for k in li:
                    uv[k].uv = (u, 0.5)


if FACET:
    facet_tones()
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
bpy.ops.mesh.primitive_plane_add(size=90, location=(0, 0, 0))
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
scene.render.resolution_x = scene.render.resolution_y = 600
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
target = Vector((0, 0, 9.0))
for name, pos in (("front", Vector((-24, 40, 18))), ("back", Vector((40, -22, 18)))):
    cam.location = pos
    cam.rotation_euler = (target - pos).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, f"{STYLE}_{name}.png")
    bpy.ops.render.render(write_still=True)
print("DONE")

cam.location = Vector((-4, 16, 12.5))
cam.rotation_euler = (Vector((0, 6.5, 11.3)) - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.render.filepath = os.path.join(OUT, f"{STYLE}_face.png")
bpy.ops.render.render(write_still=True)
