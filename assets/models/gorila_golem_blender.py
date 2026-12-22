# Gorila Golem low-poly (peças grandes facetadas). Blender headless:
#   python gorila_golem_blender.py -- <pasta> [selva|gelo|magma]
# Grupos do rig (BossService): body / armL / armR / legL / legR. Glow_* = olhos (def.eye), Lava_* = runas (def.accent).
import bpy, bmesh, math, random, sys, os
from mathutils import Vector, Euler, Matrix

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/golem"
VAR = ARGS[1] if len(ARGS) > 1 else "selva"
STYLE = "gorila" if VAR == "selva" else "gorila_" + VAR
os.makedirs(OUT, exist_ok=True)
random.seed(11)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

PALS = {
    "selva": {"stone": (0.56, 0.56, 0.54), "stone2": (0.44, 0.44, 0.43), "stone3": (0.30, 0.30, 0.30), "moss": (0.32, 0.62, 0.16),
              "moss2": (0.20, 0.44, 0.10), "dark": (0.10, 0.10, 0.10), "glow": (0.35, 1.0, 0.45), "lava": (1.0, 0.82, 0.18)},
    "gelo": {"stone": (0.52, 0.66, 0.82), "stone2": (0.38, 0.52, 0.72), "stone3": (0.24, 0.34, 0.52), "moss": (0.88, 0.95, 1.0),
             "moss2": (0.62, 0.86, 1.0), "dark": (0.06, 0.10, 0.20), "glow": (0.40, 0.95, 1.0), "lava": (0.35, 0.75, 1.0)},
    "magma": {"stone": (0.20, 0.17, 0.18), "stone2": (0.14, 0.12, 0.13), "stone3": (0.08, 0.07, 0.08), "moss": (0.30, 0.10, 0.06),
              "moss2": (0.18, 0.06, 0.04), "dark": (0.03, 0.02, 0.02), "glow": (1.0, 0.62, 0.12), "lava": (1.0, 0.36, 0.05)},
}
PALETTE = dict(PALS[VAR])
NOVAR = {"glow", "lava", "dark"}
for n, c in list(PALETTE.items()):
    if n not in NOVAR:
        PALETTE[n + "~1"] = tuple(min(1.0, v * 0.86) for v in c)
        PALETTE[n + "~2"] = tuple(min(1.0, v * 1.12 + 0.01) for v in c)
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



# ----------------------- primitivas low-poly -----------------------
def tone(o, color):
    """cada face com um tom da mesma cor (pedra lapidada)"""
    if color in NOVAR:
        return
    uv = o.data.uv_layers.active.data
    for f in o.data.polygons:
        r = random.random()
        n = color if r < 0.5 else color + ("~1" if r < 0.78 else "~2")
        u = (NAMES.index(n) * 4 + 2) / (PW * 4)
        for li in f.loop_indices:
            uv[li].uv = (u, 0.5)


def _place(o, rpos, rot):
    o.rotation_euler = Euler((rot[0], rot[2], rot[1]))
    o.location = R(*rpos)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def blk(g, rpos, size, color, rot=(0, 0, 0), taper=(1, 1), bevel=0.12, jit=0.06):
    """bloco facetado: caixa com topo afinado (taper x, z), chanfro de 1 segmento e vértices puxados"""
    sx, sy, sz = size
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * sx, v.co.y * sz, v.co.z * sy))  # blender: x, y(=fundo), z(=cima)
        if v.co.z > 0:
            v.co.x *= taper[0]
            v.co.y *= taper[1]
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(size) * bevel, segments=1, affect="EDGES", profile=0.5)
    for v in bm.verts:
        v.co += Vector([random.uniform(-jit, jit) * s for s in (sx, sz, sy)])
    me = bpy.data.meshes.new("b")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("b", me)
    scene.collection.objects.link(o)
    _place(o, rpos, rot)
    finish(o, g, color)
    tone(o, color)
    return o


def rock(g, rpos, size, color, rot=(0, 0, 0), sub=1, jit=0.1):
    """pedra facetada: icosfera (detalhe 1) achatada e irregular"""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=0.5)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[2], v.co.z * size[1]))
        v.co += Vector([random.uniform(-jit, jit) * s for s in (size[0], size[2], size[1])])
    me = bpy.data.meshes.new("r")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("r", me)
    scene.collection.objects.link(o)
    _place(o, rpos, rot)
    finish(o, g, color)
    tone(o, color)
    return o


def pillar(g, rpos, h, r, color, sides=6, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r, radius2=r * 0.85, depth=h)
    me = bpy.data.meshes.new("p")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("p", me)
    scene.collection.objects.link(o)
    _place(o, rpos, rot)
    finish(o, g, color)
    tone(o, color)
    return o


def rune(g, c, s, face=(0, 0, -1), color="lava"):
    """runa própria: haste + dois traços em V + ponto, numa face (normal = face)"""
    x, y, z = c
    if face[2] != 0:  # face de frente/trás (plano xy)
        d = 0.09 * (1 if face[2] > 0 else -1)
        blk(g, (x, y, z + d), (0.16 * s, 1.0 * s, 0.12), color, bevel=0, jit=0)
        blk(g, (x - 0.22 * s, y + 0.12 * s, z + d), (0.14 * s, 0.6 * s, 0.12), color, rot=(0, 0, 0.7), bevel=0, jit=0)
        blk(g, (x + 0.22 * s, y + 0.12 * s, z + d), (0.14 * s, 0.6 * s, 0.12), color, rot=(0, 0, -0.7), bevel=0, jit=0)
        blk(g, (x, y - 0.62 * s, z + d), (0.22 * s, 0.22 * s, 0.12), color, bevel=0, jit=0)
    else:  # face lateral (plano yz)
        d = 0.09 * (1 if face[0] > 0 else -1)
        blk(g, (x + d, y, z), (0.12, 1.0 * s, 0.16 * s), color, bevel=0, jit=0)
        blk(g, (x + d, y + 0.12 * s, z - 0.22 * s), (0.12, 0.6 * s, 0.14 * s), color, rot=(0.7, 0, 0), bevel=0, jit=0)
        blk(g, (x + d, y + 0.12 * s, z + 0.22 * s), (0.12, 0.6 * s, 0.14 * s), color, rot=(-0.7, 0, 0), bevel=0, jit=0)


def shrine(g, base, s=1.0):
    """mini santuário: base, pilar de 6 lados com runa, tampa"""
    x, y, z = base
    blk(g, (x, y + 0.25 * s, z), (1.4 * s, 0.5 * s, 1.4 * s), "stone2", bevel=0.15, jit=0.04)
    pillar(g, (x, y + 1.4 * s, z), 1.9 * s, 0.42 * s, "stone")
    blk(g, (x, y + 2.55 * s, z), (1.2 * s, 0.45 * s, 1.2 * s), "stone3", taper=(0.7, 0.7), bevel=0.15, jit=0.04)
    rune(g, (x, y + 1.45 * s, z - 0.4 * s), 0.55 * s)


def accent(g, rpos, size):
    """cobertura do bioma no topo das pedras: musgo (selva), gelo com cristais (gelo), brasas (magma)"""
    rock(g, rpos, size, "moss", jit=0.12)
    if VAR == "gelo":
        for i in range(3):
            a = random.uniform(0, 6.28)
            p = (rpos[0] + math.cos(a) * size[0] * 0.25, rpos[1] + size[1] * 0.3, rpos[2] + math.sin(a) * size[2] * 0.25)
            rcone(g, p, (random.uniform(-0.3, 0.3), 1, random.uniform(-0.3, 0.3)), random.uniform(1.0, 1.8), 0.35, 0.02, "moss2", 5)
    elif VAR == "magma":
        for i in range(2):
            p = (rpos[0] + random.uniform(-0.6, 0.6) * size[0] * 0.4, rpos[1] + size[1] * 0.2, rpos[2] + random.uniform(-0.6, 0.6) * size[2] * 0.4)
            rock(g, p, (0.5, 0.35, 0.5), "lava", jit=0.05)


def crack(g, a, b, w=0.18):
    """rachadura de lava (só magma): faixa fina brilhando"""
    if VAR != "magma":
        return
    a, b = Vector(a), Vector(b)
    d = b - a
    rcone(g, tuple(a), tuple(d), d.length, w, w * 0.6, "lava", 4)


# ----------------------- o gorila golem -----------------------
def golem():
    # pernas curtas e grossas
    for sx, g in ((-1, "legL"), (1, "legR")):
        blk(g, (sx * 2.7, 4.3, 1.8), (2.5, 3.0, 2.5), "stone2", rot=(0.15, 0, 0), taper=(0.9, 0.9))
        blk(g, (sx * 2.9, 1.3, 1.3), (2.9, 2.6, 3.3), "stone", taper=(0.85, 0.85))
        crack(g, (sx * 2.9, 2.2, -0.4), (sx * 3.4, 0.6, -0.3))
    b = "body"
    blk(b, (0, 6.3, 1.5), (4.8, 2.6, 3.4), "stone2", taper=(1.15, 1.05))  # quadril
    blk(b, (0, 9.7, -0.3), (7.2, 5.0, 5.0), "stone", rot=(-0.5, 0, 0), taper=(1.3, 1.1))  # tronco (abre nos ombros)
    for sx in (-1, 1):
        blk(b, (sx * 1.3, 9.6, -3.1), (2.4, 2.6, 1.3), "stone2", rot=(-0.45, 0, sx * 0.08), taper=(1.1, 1))  # peitorais
    blk(b, (0, 7.6, -2.4), (3.4, 1.6, 1.2), "stone3", rot=(-0.3, 0, 0))  # abdome
    rock(b, (0, 12.0, 0.9), (6.4, 3.0, 4.8), "stone", jit=0.08)  # corcova das costas
    rune(b, (0, 7.75, -3.05), 0.7)  # runa na barriga
    crack(b, (-2.2, 11.0, -2.4), (-0.6, 8.4, -3.4))
    crack(b, (1.8, 10.8, -2.5), (2.4, 8.0, -2.6))
    # cabeça pequena e baixa, entre os ombros
    blk(b, (0, 11.1, -4.8), (2.8, 2.5, 2.6), "stone", rot=(-0.15, 0, 0), taper=(0.85, 0.9))
    blk(b, (0, 9.85, -5.3), (2.5, 1.0, 2.1), "stone3", taper=(1.1, 1))  # mandíbula
    for sx in (-1, 1):
        blk(b, (sx * 0.72, 12.05, -6.05), (1.35, 0.45, 0.8), "stone3", rot=(0, 0, -sx * 0.42), bevel=0.15, jit=0.02)  # sobrancelha em V
        blk(b, (sx * 0.66, 11.45, -6.12), (0.62, 0.34, 0.2), "glow", bevel=0.1, jit=0)  # olho
        blk(b, (sx * 0.55, 9.55, -6.3), (0.22, 0.5, 0.22), "stone", taper=(0.3, 0.3), rot=(math.pi, 0, 0), bevel=0, jit=0.02)  # presas
    blk(b, (0, 13.0, -4.0), (1.1, 1.7, 3.2), "stone2", rot=(-0.25, 0, 0), taper=(0.25, 0.85), bevel=0.1)  # crista
    accent(b, (0, 12.4, -4.5), (2.8, 0.9, 2.4))
    accent(b, (0, 13.3, 0.6), (4.8, 1.0, 3.6))
    for i, (y, z) in enumerate(((13.8, -1.4), (14.0, 0.6), (13.6, 2.4))):
        blk(b, (0, y, z), (0.9, 1.6 - 0.2 * i, 1.2), "stone2", rot=(-0.4, 0, 0), taper=(0.2, 0.5), bevel=0.08)  # espinhos de pedra nas costas
    shrine(b, (-2.3, 13.0, 2.0), 0.85)
    shrine(b, (2.4, 12.9, 2.3), 0.75)
    # braços: ombro-pedra, braço, antebraço grosso, punho-bloco no chão
    for sx, g in ((-1, "armL"), (1, "armR")):
        rock(g, (sx * 5.3, 11.6, -1.0), (3.8, 3.3, 3.5), "stone", jit=0.09)
        accent(g, (sx * 5.3, 13.0, -0.9), (3.5, 1.0, 3.2))
        accent(g, (sx * 6.5, 3.15, -3.0), (2.6, 0.5, 2.4)) if VAR != "magma" else None
        shrine(g, (sx * 5.9, 13.2, 0.2), 0.6)
        blk(g, (sx * 6.0, 8.9, -2.0), (2.3, 4.0, 2.3), "stone2", rot=(0.12, 0, sx * 0.12), taper=(1.1, 1.1))
        blk(g, (sx * 6.4, 5.2, -2.9), (3.2, 4.8, 3.1), "stone", taper=(0.72, 0.75))  # antebraço (mais grosso que a cabeça)
        blk(g, (sx * 6.4, 1.55, -3.6), (4.1, 3.1, 4.1), "stone", taper=(0.92, 0.92), bevel=0.14)  # punho-bloco
        for k in (-1.2, 0, 1.2):
            blk(g, (sx * 6.4 + k, 0.75, -5.55), (1.0, 0.9, 0.7), "stone2", bevel=0.2)  # nós dos dedos
        rune(g, (sx * 6.4, 2.15, -5.7), 0.75)
        rune(g, (sx * 8.5, 1.8, -3.6), 0.6, face=(sx, 0, 0))
        crack(g, (sx * 7.6, 5.8, -4.2), (sx * 6.0, 3.4, -4.6))


golem()

# ----------------------- juntar, caixa, exportar -----------------------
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


final = []
for prefix, groups in buckets.items():
    for g, objs in groups.items():
        final.append(join(objs, prefix + g))
mn = Vector((1e9,) * 3); mx = -mn
tris = 0
for o in final:
    tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
    for v in o.data.vertices:
        w = o.matrix_world @ v.co
        mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
c = (mn + mx) / 2
print(f"BBOX {STYLE}: height = {mx.z - mn.z:.2f}, center = Vector3.new({c.x:.2f}, {c.z:.2f}, {-c.y:.2f}) tris = {tris}")
bpy.ops.object.select_all(action="DESELECT")
for o in final:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, STYLE + ".glb"), export_format="GLB", use_selection=True, export_apply=True)

# ----------------------- cenário do bioma (só prévia) -----------------------
SCN = {"selva": {"sky": (0.20, 0.50, 1.0), "g": [(0.30, 0.62, 0.20), (0.26, 0.55, 0.17), (0.36, 0.70, 0.24)], "plant": (0.18, 0.50, 0.14), "leaf": (0.40, 0.75, 0.22), "ruin": (0.55, 0.55, 0.52)},
       "gelo": {"sky": (0.62, 0.80, 1.0), "g": [(0.88, 0.94, 1.0), (0.78, 0.88, 0.98), (0.95, 0.98, 1.0)], "plant": (0.55, 0.80, 0.95), "leaf": (1.0, 1.0, 1.0), "ruin": (0.55, 0.66, 0.80)},
       "magma": {"sky": (0.45, 0.22, 0.18), "g": [(0.12, 0.10, 0.10), (0.18, 0.13, 0.12), (0.09, 0.07, 0.07)], "plant": (0.25, 0.10, 0.06), "leaf": (1.0, 0.45, 0.10), "ruin": (0.22, 0.18, 0.18)}}[VAR]


def mat(col, emit=0.0):
    m = bpy.data.materials.new("m")
    m.use_nodes = True
    bs = m.node_tree.nodes["Principled BSDF"]
    bs.inputs["Base Color"].default_value = (*col, 1)
    bs.inputs["Roughness"].default_value = 0.9
    if emit:
        bs.inputs["Emission Color"].default_value = (*col, 1)
        bs.inputs["Emission Strength"].default_value = emit
    return m


def add(o, m):
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = False


rnd = random.Random(5)
gm = [mat(c) for c in SCN["g"]]
bpy.ops.mesh.primitive_grid_add(x_subdivisions=26, y_subdivisions=26, size=90, location=(0, 0, 0))
gr = bpy.context.active_object
for v in gr.data.vertices:
    d = Vector((v.co.x, v.co.y)).length
    v.co.z = rnd.uniform(-0.25, 0.25) + (0 if d < 14 else (d - 14) * 0.08)
for m in gm:
    gr.data.materials.append(m)
for p in gr.data.polygons:
    p.material_index = rnd.randrange(3)
m_pl, m_lf, m_ru = mat(SCN["plant"]), mat(SCN["leaf"], 0.3 if VAR == "magma" else 0), mat(SCN["ruin"])
for i in range(26):  # plantas / cristais / rochas de basalto
    a = rnd.uniform(math.pi * 1.05, math.pi * 1.95); d = rnd.uniform(14, 36)
    x, y = math.cos(a) * d, math.sin(a) * d
    if VAR == "selva" and i % 2:
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=rnd.uniform(1.2, 2.6), location=(x, y, 1.0))
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=6, radius1=rnd.uniform(0.6, 1.4), radius2=0, depth=rnd.uniform(2.5, 6), location=(x, y, 1.5))
    add(bpy.context.active_object, m_pl)
for x, y, h in ((-16, -24, 9), (-9, -30, 5), (13, -27, 11), (22, -20, 4), (-26, -14, 6)):  # ruínas ao fundo
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=1.3, depth=h, location=(x, y, h / 2))
    add(bpy.context.active_object, m_ru)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, h + 0.4))
    bpy.context.active_object.scale = (3.2, 3.2, 0.8)
    add(bpy.context.active_object, m_ru)
for i in range(30):  # folhas / neve / brasas no ar
    bpy.ops.mesh.primitive_plane_add(size=rnd.uniform(0.25, 0.5), location=(rnd.uniform(-14, 14), rnd.uniform(-8, 12), rnd.uniform(2, 16)),
                                     rotation=(rnd.uniform(0, 3), rnd.uniform(0, 3), rnd.uniform(0, 3)))
    add(bpy.context.active_object, m_lf)
world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (*SCN["sky"], 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
bpy.ops.object.light_add(type="SUN"); sun = bpy.context.active_object
sun.data.energy = 4.0 if VAR != "magma" else 1.5
sun.rotation_euler = Euler((math.radians(50), 0, math.radians(200)))
if VAR == "magma":
    bpy.ops.object.light_add(type="POINT", location=(0, -6, 3)); bpy.context.active_object.data.energy = 3000
    bpy.context.active_object.data.color = (1.0, 0.45, 0.15)
scene.render.engine = "CYCLES"; scene.cycles.device = "CPU"
try:
    scene.view_settings.look = "AgX - Punchy"
except Exception:
    pass
scene.cycles.samples = int(os.environ.get("SAMPLES", "24")); scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 800, 800
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
cam.data.lens = 35
VIEWS = {"hero": ((-5, 25, 2.6), (0, 0, 8.4)), "front": ((0, 26, 8), (0, 0, 7.5)), "side": ((27, 0, 8), (0, 0, 7.5)),
         "back": ((-14, -22, 10), (0, 0, 8)), "q34": ((17, 19, 11), (0, 0, 7.5))}
for name in os.environ.get("VIEWS", "hero,front,side,back,q34").split(","):
    p, t = VIEWS[name]
    cam.location = Vector(p)
    cam.rotation_euler = (Vector(t) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, f"{STYLE}_{name}.png")
    bpy.ops.render.render(write_still=True)
print("DONE")
