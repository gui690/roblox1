# Criaturas Celestiais pagas (Blender headless): corpo arredondado, cara agressiva.
#   python celestiais_blender.py -- <pasta_saida>
# Gera celestiais.glb: peças <chave>__Body / __LegLF.. / __ArmL / __WingL / __Tail / __Glow (neon na cor de destaque).
import bpy, math, random, sys, os
from mathutils import Vector, Euler

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/cel"
ONLY = ARGS[1:]  # opcional: só estas chaves (prévia)
os.makedirs(OUT, exist_ok=True)
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
STYLE = "celestiais"
PALETTE = {
    "fur": (0.98, 0.66, 0.16), "fur2": (0.72, 0.38, 0.06), "fur3": (1.0, 0.90, 0.62), "mane": (0.95, 0.30, 0.06), "mane2": (0.62, 0.12, 0.04),
    "nose": (0.25, 0.10, 0.08), "mouth": (0.40, 0.04, 0.08), "tooth": (0.97, 0.95, 0.88), "claw": (0.96, 0.92, 0.80), "dark": (0.03, 0.02, 0.05),
    "glow": (1.0, 1.0, 1.0),
    "scale": (0.26, 0.15, 0.62), "scale2": (0.13, 0.07, 0.36), "belly": (0.72, 0.62, 0.98), "horn": (0.86, 0.94, 1.0), "wing": (0.18, 0.30, 0.78),
    "crystal": (0.35, 0.90, 1.0),
    "feather": (0.98, 0.24, 0.52), "feather2": (1.0, 0.55, 0.18), "feather3": (0.45, 0.04, 0.20), "flame": (1.0, 0.86, 0.25), "beak": (1.0, 0.78, 0.20),
    "leg": (0.30, 0.08, 0.12),
    "skin": (0.20, 0.08, 0.40), "skin2": (0.07, 0.03, 0.15), "skin3": (0.42, 0.20, 0.70), "sucker": (0.98, 0.45, 0.85),
}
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


# ---- deslocamento por criatura (todas no mesmo arquivo, lado a lado) ----
OX = 0.0
LIDROT = float(os.environ.get("LIDROT", "-1"))
BROWROT = float(os.environ.get("BROWROT", "1"))


def R(x, y, z):  # rig Roblox (x, y cima, -z frente) -> Blender, deslocado em x
    return Vector((x + OX, -z, y))


def bones(g, root, pts, r0, r1, color):
    for p in pts:
        horn(g, [root, p], r0, r1, color, 6)


def membrane(g, root, pts, color, thick=0.12):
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


def brows(g, y, z, sp, col, w=0.9, tilt=0.5):
    """sobrancelhas franzidas: a ponta de dentro mais baixa (cara de bravo)"""
    for sx in (-1, 1):
        E(g, col, (sx * sp, y, z), (w, 0.3, 0.45), (0, 0, BROWROT * sx * tilt), k=2.6)


def angry_eyes(g, y, z, sp, r):
    for sx in (-1, 1):
        eye(g, (sx * sp, y, z), r, (sx * 0.1, -0.15, -1), "glow", "dark")
        # pálpebra de cima cortando o olho na diagonal
        blob(g, (sx * (sp + r * 0.1), y + r * 0.7, z - r * 0.1), (r * 2.7, r * 0.85, r * 2.0), "dark", sub=1, rot=(0, 0, LIDROT * sx * 0.5))


def fangs(g, pts, d, L, r, col="tooth"):
    for p in pts:
        rcone(g, p, d, L, r, 0.03, col, 7)


# ======================= LEÃO SOLAR =======================
def cel_leao():
    K = "cel_leao__"
    for sx, s in ((1, "L"), (-1, "R")):
        for z, fb in ((-2.4, "F"), (2.5, "B")):
            g = K + "Leg" + s + fb
            Cp(g, "fur", [(sx * 1.9, 4.3, z), (sx * 2.05, 1.3, z - 0.1)], [1.35, 1.1])
            E(g, "fur3", (sx * 2.05, 0.6, z - 0.45), (1.2, 0.62, 1.4))
            for k in (-0.45, 0, 0.45):
                rcone(g, (sx * 2.05 + k, 0.45, z - 1.65), (0, -0.4, -1), 0.5, 0.17, 0.02, "claw", 6)
    g = K + "Body"
    E(g, "fur", (0, 4.9, 0.6), (2.9, 2.45, 3.4))
    E(g, "fur", (0, 5.3, -1.9), (2.7, 2.5, 2.2))
    P(g, "fur3", (0, 3.0, -0.6), (2.2, 1.0, 3.4), bias=0.25)
    # juba enorme e redonda (anel de lobos + parte de trás)
    for i in range(14):
        a = i / 14 * math.tau
        r = 2.55 + 0.25 * (i % 2)
        E(g, "mane" if i % 2 else "mane2", (math.cos(a) * r, 7.6 + math.sin(a) * r, -3.5), (1.15, 1.15, 1.35), k=2.2)
    E(g, "mane2", (0, 7.4, -2.4), (3.0, 2.9, 1.6))
    # cabeça
    E(g, "fur", (0, 7.5, -4.5), (2.0, 1.9, 1.7))
    E(g, "fur3", (0, 6.55, -6.0), (1.35, 0.95, 0.95))
    P(g, "fur", (0, 7.6, -5.7), (1.9, 1.8, 1.0), bias=0.45)
    P(g, "fur3", (0, 6.5, -6.4), (1.3, 0.9, 0.8), bias=0.55)
    for sx in (-1, 1):
        E(g, "fur2", (sx * 1.7, 9.3, -4.1), (0.55, 0.5, 0.35))  # orelhas
    blob(g, (0, 7.15, -6.9), (0.85, 0.5, 0.5), "nose", sub=2)
    brows(g, 8.45, -6.05, 0.74, "mane2", w=1.0, tilt=0.55)
    for sx in (-1, 1):
        P(g, "mane2", (sx * 0.74, 8.5, -6.2), (0.9, 0.3, 0.5), (0, 0, sx * 0.55), bias=0.7)
    angry_eyes(g, 7.85, -6.05, 0.72, 0.3)
    chunk(g, (0, 6.0, -6.75), (1.9, 0.7, 0.7), "mouth", bevel=0.35, jitter=0)
    fangs(g, [(-0.62, 6.5, -7.05), (0.62, 6.5, -7.05)], (0, -1, -0.1), 0.85, 0.22)
    fangs(g, [(-0.2, 6.45, -7.12), (0.2, 6.45, -7.12)], (0, -1, -0.1), 0.35, 0.12)
    fangs(g, [(-0.45, 5.75, -7.0), (0.45, 5.75, -7.0)], (0, 1, -0.1), 0.4, 0.13)
    # raios de sol saindo da juba (neon)
    for i in range(10):
        a = i / 10 * math.tau + 0.3
        base = (math.cos(a) * 3.5, 7.6 + math.sin(a) * 3.5, -3.0)
        rcone(g, base, (math.cos(a), math.sin(a), 0.15), 1.6, 0.36, 0.03, "glow", 6)
    g = K + "Tail"
    Cp(g, "fur", smooth([(0, 5.6, 3.7), (0, 6.6, 5.2), (0, 8.2, 5.8), (0, 9.2, 5.2)], 2), [0.38, 0.34, 0.3, 0.28, 0.26, 0.25, 0.25])
    E(g, "mane", (0, 9.4, 5.0), (0.75, 0.9, 0.75))


# ======================= DRAGÃO ASTRAL =======================
def cel_dragao():
    K = "cel_dragao__"
    for sx, s in ((1, "L"), (-1, "R")):
        for z, fb in ((-2.2, "F"), (2.4, "B")):
            g = K + "Leg" + s + fb
            Cp(g, "scale", [(sx * 1.9, 4.0, z), (sx * 2.1, 1.2, z - 0.1)], [1.3, 1.05])
            E(g, "scale2", (sx * 2.1, 0.55, z - 0.4), (1.15, 0.55, 1.35))
            for k in (-0.45, 0, 0.45):
                rcone(g, (sx * 2.1 + k, 0.4, z - 1.6), (0, -0.4, -1), 0.6, 0.18, 0.02, "claw", 6)
    g = K + "Body"
    E(g, "scale", (0, 4.7, 0.5), (2.8, 2.5, 3.4))
    E(g, "scale", (0, 5.2, -1.8), (2.5, 2.4, 2.0))
    P(g, "belly", (0, 3.6, -1.6), (1.9, 1.7, 3.2), bias=0.3)
    E(g, "scale", (0, 6.9, -3.4), (1.5, 1.5, 1.4))  # pescoço curto
    E(g, "scale", (0, 8.1, -4.6), (2.0, 1.7, 1.8))  # cabeça
    E(g, "scale", (0, 7.5, -6.4), (1.35, 1.0, 1.4))  # focinho
    P(g, "belly", (0, 6.9, -6.6), (1.2, 0.5, 1.4), bias=0.35)
    P(g, "scale2", (0, 9.5, -4.0), (2.0, 0.6, 1.8), bias=0.2)
    for sx in (-1, 1):
        blob(g, (sx * 0.45, 7.95, -7.7), (0.3, 0.22, 0.22), "dark", sub=1)  # narinas
        # chifres curvos para trás (o da esquerda um pouco maior)
        L = 1.0 if sx < 0 else 0.85
        horn(g, [(sx * 1.05, 9.2, -4.1), (sx * 1.6, 10.2 * L + 0.8, -3.3), (sx * 1.9, 10.6 * L + 0.9, -2.0), (sx * 1.7, 10.3 * L + 0.9, -1.0)], 0.5, 0.05, "horn", 8)
        horn(g, [(sx * 1.85, 7.9, -4.2), (sx * 2.7, 8.2, -3.6), (sx * 3.1, 8.3, -2.8)], 0.3, 0.04, "horn", 6)  # espinhos da bochecha
    brows(g, 9.0, -6.35, 0.82, "scale2", w=1.0, tilt=0.55)
    angry_eyes(g, 8.45, -6.5, 0.82, 0.32)
    chunk(g, (0, 6.85, -7.0), (1.6, 0.45, 1.2), "mouth", bevel=0.3, jitter=0)
    fangs(g, [(-0.6, 7.1, -7.6), (0.6, 7.1, -7.6), (-0.25, 7.1, -7.75), (0.25, 7.1, -7.75)], (0, -1, -0.15), 0.55, 0.15)
    # espinhos das costas (cristal) e estrelas (neon)
    for i, z in enumerate((-3.6, -2.0, -0.4, 1.2, 2.8)):
        y = 7.6 - 0.1 * i if z < -2.5 else 7.1 - 0.15 * i
        rcone(g, (0, y, z), (0, 1, 0.35), 1.3 - 0.12 * i, 0.5, 0.06, "crystal", 7)
    for p in ((1.6, 6.2, -0.4), (-1.9, 5.6, 1.0), (1.2, 5.4, 2.4), (-1.0, 6.8, -1.6), (2.1, 4.6, 1.4), (-2.2, 4.4, -0.6)):
        blob(g, p, (0.3, 0.3, 0.3), "glow", sub=1)
    for sx, s in ((1, "L"), (-1, "R")):
        g = K + "Wing" + s
        root = (sx * 1.7, 6.8, -0.6)
        tips = [(sx * 5.6, 11.0, 0.4), (sx * 7.0, 8.6, 1.4), (sx * 6.4, 6.0, 2.2), (sx * 4.2, 5.2, 2.0)]
        bones(g, root, tips[:3], 0.32, 0.08, "horn")
        membrane(g, root, tips, "wing", 0.14)
        E(g, "scale", root, (0.6, 0.6, 0.6))
    g = K + "Tail"
    Cp(g, "scale", smooth([(0, 4.5, 3.4), (0, 4.0, 5.4), (0, 4.4, 7.2), (0, 5.4, 8.2)], 2), [1.15, 0.95, 0.8, 0.62, 0.5, 0.4, 0.34])
    rcone(g, (0, 5.4, 8.2), (0, 0.6, 1), 1.3, 0.7, 0.05, "crystal", 7)


# ======================= FÊNIX ESTELAR =======================
def cel_fenix():
    K = "cel_fenix__"
    for sx, s in ((1, "L"), (-1, "R")):
        g = K + "Leg" + s
        Cp(g, "feather", [(sx * 1.0, 3.6, 0.4)], [0.0]) if False else None
        E(g, "feather", (sx * 1.0, 3.4, 0.4), (0.8, 0.9, 0.8))
        Cp(g, "leg", [(sx * 1.0, 3.0, 0.4), (sx * 1.05, 0.7, 0.2)], [0.55, 0.42])
        for k in (-0.5, 0, 0.5):
            rcone(g, (sx * 1.05 + k * 0.6, 0.35, -0.1 + abs(k) * 0.2), (k * 0.5, -0.3, -1), 0.75, 0.16, 0.02, "dark", 6)
    g = K + "Body"
    E(g, "feather", (0, 5.0, 0.5), (2.3, 2.5, 2.5))
    P(g, "feather2", (0, 4.9, -1.6), (1.8, 2.0, 1.2), bias=0.3)
    E(g, "feather", (0, 6.9, -0.7), (1.5, 1.4, 1.4))
    E(g, "feather", (0, 8.3, -1.3), (1.8, 1.7, 1.7))  # cabeça
    P(g, "feather3", (0, 9.3, -1.0), (1.7, 0.7, 1.6), bias=0.15)
    # bico curvo e afiado
    horn(g, [(0, 8.15, -2.8), (0, 8.0, -3.8), (0, 7.4, -4.3), (0, 6.9, -4.1)], 0.6, 0.05, "beak", 8)
    horn(g, [(0, 7.55, -2.9), (0, 7.3, -3.5), (0, 7.15, -3.7)], 0.35, 0.05, "beak", 6)
    brows(g, 9.0, -2.55, 0.72, "feather3", w=0.85, tilt=0.6)
    angry_eyes(g, 8.5, -2.75, 0.72, 0.29)
    # crista de fogo (neon)
    for x, h in ((0, 1.0), (-0.6, 0.85), (0.6, 0.9)):
        Cp(g, "flame", smooth([(x, 9.4, -1.5), (x * 1.4, 9.6 + 1.6 * h, -0.9), (x * 1.8, 9.6 + 2.4 * h, 0.4)], 2), [0.55, 0.48, 0.38, 0.26, 0.15])
        blob(g, (x * 1.8, 9.6 + 2.4 * h, 0.45), (0.35, 0.35, 0.35), "glow", sub=1)
    for sx, s in ((1, "L"), (-1, "R")):
        g = K + "Wing" + s
        root = (sx * 2.0, 6.2, 0.2)
        E(g, "feather", root, (0.9, 0.9, 0.9))
        E(g, "feather", (sx * 3.6, 8.0, 0.6), (1.8, 1.5, 0.45), (0, 0, sx * 0.5))
        E(g, "feather2", (sx * 4.4, 6.6, 1.0), (1.6, 1.1, 0.4), (0, 0, sx * 0.2))
        for i in range(6):
            tip = (sx * (4.6 + i * 0.5), 10.4 - i * 1.35, 0.6 + i * 0.35)
            col = "feather" if i < 2 else "feather2" if i < 4 else "flame"
            Cp(g, col, [root, tip], [0.75, 0.22])
    g = K + "Tail"
    for i in range(-2, 3):
        col = "flame" if abs(i) == 2 else "feather2" if abs(i) == 1 else "feather"
        Cp(g, col, smooth([(0, 4.4, 2.6), (i * 0.7, 3.6, 4.6), (i * 1.3, 3.4, 6.6)], 2), [0.6, 0.5, 0.4, 0.3, 0.22])


# ======================= KRAKEN DO VAZIO =======================
def cel_kraken():
    K = "cel_kraken__"
    g = K + "Body"
    E(g, "skin", (0, 7.6, 0.9), (2.5, 3.1, 2.6), (-0.35, 0, 0))  # manto
    E(g, "skin", (0, 5.0, -0.5), (2.8, 2.4, 2.5))  # cabeça
    P(g, "skin3", (0, 9.4, 1.8), (2.4, 1.6, 2.2), bias=0.2)
    P(g, "skin3", (0, 4.2, -2.4), (2.0, 1.2, 0.8), bias=0.3)
    brows(g, 6.55, -2.75, 1.05, "skin2", w=1.1, tilt=0.6)
    angry_eyes(g, 5.85, -2.75, 1.05, 0.48)
    # bocão redondo com dentes
    torus(g, (0, 3.85, -2.75), 0.75, 0.3, "skin2", rot=(math.pi / 2, 0, 0))
    blob(g, (0, 3.85, -2.7), (1.3, 1.3, 0.4), "mouth", sub=2)
    for i in range(8):
        a = i / 8 * math.tau
        p = (math.cos(a) * 0.62, 3.85 + math.sin(a) * 0.62, -2.95)
        rcone(g, p, (-math.cos(a), -math.sin(a), -0.2), 0.45, 0.13, 0.02, "tooth", 6)
    # cristas do manto e manchas (neon)
    for i, (y, z) in enumerate(((10.4, 0.6), (9.6, 2.3), (8.2, 3.3))):
        rcone(g, (0, y, z), (0, 0.7, 0.7), 1.1 - 0.15 * i, 0.45, 0.05, "skin2", 7)
    for p in ((1.6, 8.0, 0.2), (-1.7, 7.4, 0.8), (1.2, 9.4, 1.6), (-1.0, 9.0, 0.0), (2.0, 6.6, 1.6), (-2.1, 6.2, 1.2), (0.0, 8.6, -1.2)):
        blob(g, p, (0.38, 0.38, 0.38), "glow", sub=1)
    # tentáculos: 4 em baixo (Leg) e 2 erguidos na frente, ameaçando (Arm)
    for sx, s in ((1, "L"), (-1, "R")):
        for fb, z, out in (("F", -1.0, 1.0), ("B", 1.2, 0.8)):
            g = K + "Leg" + s + fb
            pts = smooth([(sx * 1.4, 3.6, z), (sx * 2.8 * out, 1.4, z * 1.4), (sx * 4.2 * out, 0.5, z * 2.2), (sx * 5.2 * out, 1.4, z * 2.6)], 2)
            Cp(g, "skin", pts, [0.85, 0.75, 0.62, 0.5, 0.4, 0.3, 0.2])
            for p in pts[1:-1]:
                blob(g, (p[0], p[1] - 0.45, p[2]), (0.35, 0.2, 0.35), "sucker", sub=1)
        g = K + "Arm" + s
        pts = smooth([(sx * 1.5, 4.0, -1.8), (sx * 2.6, 5.4, -3.6), (sx * 3.0, 7.8, -4.2), (sx * 2.4, 9.0, -3.2)], 2)
        Cp(g, "skin", pts, [0.8, 0.7, 0.58, 0.46, 0.36, 0.27, 0.2])
        for p in pts[1:-1]:
            blob(g, (p[0] - sx * 0.1, p[1], p[2] - 0.45), (0.32, 0.32, 0.2), "sucker", sub=1)


ORDER = ["cel_dragao", "cel_leao", "cel_fenix", "cel_kraken"]
for i, key in enumerate(ORDER):
    if ONLY and key not in ONLY:
        continue
    OX = i * 30.0
    globals()[key]()
sculpt_all({"*": 500, **{k + "__Body": 3500 for k in ORDER}})

# ---------------- juntar por peça ----------------
def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    o.data.name = name
    bpy.ops.object.shade_flat()
    return o


groups = {}
for prefix, gs in buckets.items():
    for g, objs in gs.items():
        name = g if prefix == "" else g.split("__")[0] + "__Glow"
        groups.setdefault(name, []).extend(objs)
final = [join(objs, n) for n, objs in groups.items()]
print("PARTS", sorted(o.name for o in final))
bpy.ops.object.select_all(action="DESELECT")
for o in final:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "celestiais.glb"), export_format="GLB", use_selection=True, export_apply=True)

# ---------------- prévia ----------------
FACE = {"cel_dragao": (8.0, -5.5), "cel_leao": (7.4, -5.5), "cel_fenix": (8.3, -2.0), "cel_kraken": (5.4, -2.0)}
world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.75, 1.0, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.8
bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0))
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
scene.cycles.samples = int(os.environ.get("SAMPLES", "24"))
scene.cycles.use_denoising = True
scene.render.resolution_x = scene.render.resolution_y = 500
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
for i, key in enumerate(ORDER):
    if ONLY and key not in ONLY:
        continue
    target = Vector((i * 30.0, 0, 5.5))
    for name, off in (("front", Vector((-9, 17, 5))), ("back", Vector((15, -10, 7)))):
        cam.location = target + off
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT, f"{key}_{name}.png")
        bpy.ops.render.render(write_still=True)
    fy, fz = FACE[key]
    ft = Vector((i * 30.0, -fz, fy))
    cam.location = ft + Vector((-3, 9, 1.0))
    cam.rotation_euler = (ft - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, f"{key}_face.png")
    bpy.ops.render.render(write_still=True)
print("DONE")
