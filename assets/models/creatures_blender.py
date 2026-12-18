# Criaturas raras no Blender (headless):  python creatures_blender.py -- <pasta_saida>
# Gera criaturas.glb com todas juntas. Cada peça se chama <chave>__<Parte>, onde a parte
# Leg/Arm/Wing/Tail é animada pelo jogo e Glow vira neon.
import bpy, bmesh, math, random, sys, os
from mathutils import Vector, Euler

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/criaturas"
ONLY = ARGS[1].split(",") if len(ARGS) > 1 else None
os.makedirs(OUT, exist_ok=True)
random.seed(5)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

COLORS = []  # (r,g,b) 0..1
pending = []  # (obj, color_index, key, part)
OX = 0.0


def col(c):
    c = tuple(round(v / 255, 3) for v in c)
    if c not in COLORS:
        COLORS.append(c)
    return COLORS.index(c)


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def R(x, y, z):  # rig (x, y cima, -z frente) -> Blender, já virado 180° (o importador do Studio vira de novo)
    return Vector((OX - x, z, y))


def D(x, y, z):  # direção
    return Vector((-x, z, y))


KEY = None


def fin(o, c, part="Body"):
    pending.append((o, col(c), KEY, part))
    return o


def apply_mods(o):
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def box(pos, size, c, part="Body", bevel=0.3, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=R(*pos))
    o = bpy.context.active_object
    o.scale = (size[0], size[2], size[1])
    o.rotation_euler = Euler((-rot[0], rot[2], -rot[1]))
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width = min(size) * bevel
        b.segments = 2
        b.limit_method = "NONE"
        apply_mods(o)
    return fin(o, c, part)


def ball(pos, size, c, part="Body", sub=2, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=0.5, location=R(*pos))
    o = bpy.context.active_object
    o.scale = (size[0], size[2], size[1])
    o.rotation_euler = Euler((-rot[0], rot[2], -rot[1]))
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return fin(o, c, part)


def cone(pos, d, length, r1, r2, c, part="Body", verts=8):
    base = R(*pos)
    d = D(*d).normalized()
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=length, location=base + d * (length / 2))
    o = bpy.context.active_object
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    fin(o, c, part)
    tip = base + d * length
    return (OX - tip.x, tip.z, tip.y)


def tube(points, radius, c, part="Body", taper=None):
    cu = bpy.data.curves.new("t", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius
    cu.bevel_resolution = 2
    cu.use_fill_caps = True
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(points) - 1)
    for i, (bp, p) in enumerate(zip(sp.bezier_points, points)):
        bp.co = R(*p)
        bp.handle_left_type = bp.handle_right_type = "AUTO"
        bp.radius = taper[i] if taper else 1
    o = bpy.data.objects.new("t", cu)
    bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    return fin(bpy.context.active_object, c, part)


def sheet(points, thick, c, part="Body"):
    # placa plana (asa, crista) a partir de um contorno
    me = bpy.data.meshes.new("s")
    bm = bmesh.new()
    vs = [bm.verts.new(R(*p)) for p in points]
    bm.faces.new(vs)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("s", me)
    bpy.context.collection.objects.link(o)
    m = o.modifiers.new("s", "SOLIDIFY")
    m.thickness = thick
    m.offset = 0
    apply_mods(o)
    return fin(o, c, part)


def star_sheet(center, r_out, r_in, thick, c, part="Body", n=5, facing="z"):
    cx, cy, cz = center
    pts = []
    for i in range(n * 2):
        a = math.pi / 2 + i * math.pi / n
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r, cz))
    o = sheet(pts, thick, c, part)
    b = o.modifiers.new("b", "BEVEL")
    b.width = thick * 0.35
    b.segments = 2
    apply_mods(o)
    return o


# ======================= DRAGÃO =======================
def dragon(c, a, c2, glow, style):
    belly = c2
    dark = lerp(c, (0, 0, 0), 0.35)
    horn = a if style != "gelo" else (230, 250, 255)
    # corpo
    ball((0, 2.5, 0.2), (2.4, 2.1, 3.6), c)
    ball((0, 2.2, -0.3), (2.0, 1.6, 3.0), belly)
    ball((0, 2.9, 1.3), (2.2, 1.9, 2.4), c)
    # pescoço e cabeça
    tube([(0, 3.0, -1.2), (0, 4.0, -2.1), (0, 4.9, -2.5)], 0.62, c, taper=[1.2, 0.95, 0.8])
    for i, y in enumerate((3.3, 3.9, 4.5)):
        ball((0, y - 0.15, -1.75 - i * 0.32), (0.9, 0.5, 0.7), belly)
    box((0, 5.25, -2.95), (1.4, 1.15, 1.6), c, bevel=0.35)
    box((0, 4.95, -4.0), (1.05, 0.72, 1.3), c, bevel=0.35)
    box((0, 4.62, -3.75), (0.95, 0.35, 1.5), dark, bevel=0.3)
    box((0, 5.6, -3.55), (1.45, 0.28, 0.5), dark, bevel=0.3)  # sobrancelha
    for sx in (-1, 1):
        box((sx * 0.5, 5.35, -3.72), (0.34, 0.3, 0.2), glow, "Glow", bevel=0.2)
        box((sx * 0.25, 5.15, -4.62), (0.14, 0.1, 0.1), dark, bevel=0)
        cone((sx * 0.35, 4.75, -4.45), (0, -1, -0.15), 0.35, 0.09, 0.01, (255, 255, 245), verts=6)
        # chifres
        p = cone((sx * 0.45, 5.75, -2.6), (sx * 0.25, 0.55, 0.8), 0.9, 0.22, 0.14, horn)
        cone(p, (sx * 0.05, 0.25, 1), 0.8, 0.14, 0.01, horn)
        # orelha/crista
        sheet([(sx * 0.7, 5.3, -2.5), (sx * 1.35, 5.6, -1.9), (sx * 0.72, 5.0, -2.0)], 0.06, a)
    # espinhos nas costas
    for i in range(7):
        z = -2.2 + i * 0.72
        y = (5.0 - i * 0.5) if i < 2 else 3.85 - abs(z - 0.5) * 0.25
        cone((0, y - 0.2, z), (0, 1, 0.35), 0.75 - i * 0.04, 0.26, 0.01, a, verts=4)
    # pernas
    for sx in (-1, 1):
        for fz, front in ((-0.9, True), (1.3, False)):
            x = sx * 1.0
            ball((x, 2.0, fz), (1.1, 1.6, 1.2), c, "Leg")
            box((x * 1.05, 0.95, fz - 0.1), (0.72, 1.3, 0.72), c, "Leg", bevel=0.4)
            box((x * 1.05, 0.25, fz - 0.3), (0.95, 0.5, 1.15), dark, "Leg", bevel=0.4)
            for dx in (-0.28, 0, 0.28):
                cone((x * 1.05 + dx, 0.2, fz - 0.88), (0, -0.4, -1), 0.3, 0.09, 0.01, (250, 250, 240), "Leg", 5)
    # cauda (3 peças)
    pts = [(0, 2.7, 2.3), (0, 2.3, 3.6), (0, 1.9, 4.9), (0.35, 1.6, 6.0), (0.7, 1.6, 6.9)]
    tube(pts[0:3], 0.62, c, "Tail", taper=[1.1, 0.85, 0.65])
    tube(pts[2:5], 0.62, c, "Tail", taper=[0.65, 0.45, 0.25])
    sheet([(0.5, 1.6, 6.6), (1.2, 2.3, 7.3), (0.9, 1.6, 7.8), (1.2, 0.9, 7.3)], 0.12, a, "Tail")
    # asas
    for sx in (-1, 1):
        sh = (sx * 0.9, 3.7, -0.1)
        tube([sh, (sx * 2.6, 5.3, 0.3), (sx * 4.6, 5.9, 0.9)], 0.17, dark, "Wing", taper=[1.2, 1, 0.6])
        tip = (sx * 4.6, 5.9, 0.9)
        f1, f2, f3 = (sx * 4.9, 3.4, 2.0), (sx * 3.6, 2.9, 2.6), (sx * 2.1, 3.2, 2.4)
        for f in (f1, f2, f3):
            tube([tip if f is f1 else (sx * 2.6, 5.3, 0.3), f], 0.08, dark, "Wing")
        sheet([sh, (sx * 2.6, 5.3, 0.3), tip, f1, (sx * 4.0, 3.5, 2.1), f2, (sx * 2.8, 3.4, 2.3), f3, (sx * 1.1, 3.4, 1.4)], 0.07, lerp(a, c, 0.55), "Wing")
    if style == "inferno":
        for p in ((0, 3.3, -1.0), (0.9, 2.7, 0.4), (-0.9, 2.6, 0.9), (0.5, 3.4, 1.6)):
            box(p, (0.5, 0.12, 0.9), glow, "Glow", bevel=0.2, rot=(0, random.uniform(-1, 1), 0))
    if style == "gelo":
        for p, d in (((0.7, 3.7, 0.9), (0.6, 1, 0.2)), ((-0.7, 3.6, 1.3), (-0.6, 1, 0.3)), ((0, 3.9, 0.5), (0, 1, 0.1))):
            cone(p, d, 1.0, 0.25, 0.01, (215, 250, 255), verts=6)
    if style == "celestial":
        for p in ((0.95, 2.9, 0.2), (-0.95, 3.0, 0.8), (0.9, 2.5, 1.6), (-0.85, 2.4, -0.4)):
            star_sheet(p, 0.32, 0.14, 0.06, glow, "Glow")
        bpy.ops.mesh.primitive_torus_add(major_radius=0.85, minor_radius=0.07, major_segments=24, minor_segments=6, location=R(0, 6.6, -2.8))
        fin(bpy.context.active_object, glow, "Glow")


# ======================= ENT =======================
def ent(c, a, c2, glow):
    bark2 = lerp(c, (0, 0, 0), 0.3)
    for sx in (-1, 1):
        box((sx * 0.8, 1.4, 0), (1.0, 2.0, 1.1), c, "Leg", bevel=0.3)
        for k in range(3):
            cone((sx * 0.8, 0.35, 0), (sx * math.cos(k * 2.1), -0.3, math.sin(k * 2.1)), 0.9, 0.28, 0.06, bark2, "Leg", 6)
    box((0, 3.6, 0), (2.4, 3.0, 1.8), c, bevel=0.25)
    box((0, 5.3, 0.1), (2.9, 1.2, 2.1), bark2, bevel=0.25)
    for i in range(6):
        tube([(-1.0 + i * 0.4, 2.3, -0.92), (-0.9 + i * 0.36 + random.uniform(-0.2, 0.2), 3.8, -0.95), (-1.0 + i * 0.4, 5.0, -0.92)], 0.07, bark2)
    ball((0, 3.7, -0.92), (0.8, 0.8, 0.35), glow, "Glow")
    # rosto
    box((0, 6.4, -0.2), (1.8, 1.6, 1.5), c, bevel=0.3)
    for sx in (-1, 1):
        box((sx * 0.42, 6.55, -0.97), (0.38, 0.28, 0.1), glow, "Glow", bevel=0.2)
    box((0, 6.95, -0.98), (1.4, 0.22, 0.2), bark2, bevel=0.2)
    box((0, 5.95, -0.97), (0.7, 0.15, 0.1), (40, 25, 15), bevel=0)
    # copa
    random.seed(3)
    for _ in range(26):
        p = (random.uniform(-2.2, 2.2), random.uniform(7.0, 8.8), random.uniform(-0.9, 1.4))
        s = random.uniform(0.9, 1.6)
        ball(p, (s * 1.2, s * 0.8, s), random.choice([c2, a, lerp(c2, a, 0.5)]), sub=1, rot=(random.uniform(0, 3), random.uniform(0, 3), 0))
    for sx in (-1, 1):
        tube([(sx * 1.2, 5.6, 0), (sx * 1.9, 4.3, -0.2), (sx * 2.0, 2.8, -0.5)], 0.42, c, "Arm", taper=[1.2, 1, 0.8])
        for k in range(3):
            cone((sx * 2.0, 2.8, -0.5), ((k - 1) * 0.5, -1, -0.3), 0.8, 0.16, 0.03, bark2, "Arm", 6)
        for _ in range(3):
            ball((sx * 1.9, 5.7 + random.uniform(-0.2, 0.3), random.uniform(-0.3, 0.5)), (0.9, 0.6, 0.8), a, "Arm", sub=1)


# ======================= YETI (pet) =======================
def yeti_pet(c, a, c2, glow):
    skin = (95, 160, 225)
    for sx in (-1, 1):
        ball((sx * 0.8, 1.2, 0), (1.3, 1.9, 1.3), c, "Leg")
        box((sx * 0.85, 0.22, -0.25), (1.05, 0.44, 1.5), skin, "Leg", bevel=0.4)
    ball((0, 3.3, 0), (3.0, 3.2, 2.4), c)
    ball((0, 3.0, -0.75), (1.8, 2.0, 1.1), c2)
    random.seed(9)
    for _ in range(18):
        ball((random.uniform(-1.4, 1.4), random.uniform(2.0, 4.6), random.uniform(-0.6, 1.1)), (0.9, 0.7, 0.9), random.choice([c, c2]), sub=1, rot=(random.uniform(0, 3), random.uniform(0, 3), 0))
    ball((0, 5.4, -0.2), (2.2, 2.0, 2.0), c)
    box((0, 5.3, -1.05), (1.5, 1.2, 0.5), skin, bevel=0.4)
    box((0, 5.95, -1.2), (1.8, 0.35, 0.45), c2, bevel=0.4)
    for sx in (-1, 1):
        box((sx * 0.38, 5.6, -1.33), (0.32, 0.25, 0.1), glow, "Glow", bevel=0.2)
        cone((sx * 0.3, 4.95, -1.33), (0, -1, 0), 0.3, 0.09, 0.01, (255, 255, 250), verts=6)
        p = cone((sx * 0.85, 6.1, -0.2), (sx * 0.9, 0.6, 0.1), 0.7, 0.24, 0.16, (210, 235, 255))
        cone(p, (sx * 0.1, 1, 0.1), 0.6, 0.16, 0.01, (210, 235, 255))
    box((0, 4.85, -1.28), (0.9, 0.3, 0.1), (60, 20, 40), bevel=0)
    for sx in (-1, 1):
        ball((sx * 1.75, 3.9, 0), (1.3, 1.4, 1.3), c, "Arm")
        ball((sx * 1.95, 2.6, -0.1), (1.1, 1.8, 1.1), c, "Arm")
        box((sx * 2.0, 1.45, -0.2), (1.05, 0.9, 1.05), skin, "Arm", bevel=0.4)
    for p, d in (((0, 4.6, 1.0), (0, 1, 0.6)), ((0.7, 4.3, 0.9), (0.5, 1, 0.5)), ((-0.7, 4.3, 0.9), (-0.5, 1, 0.5))):
        cone(p, d, 1.1, 0.24, 0.01, a, verts=6)


# ======================= TRICERATOPS =======================
def tricera(c, a, c2, glow):
    dark = lerp(c, (0, 0, 0), 0.35)
    ball((0, 2.4, 0.3), (2.7, 2.3, 4.2), c)
    ball((0, 2.0, 0.0), (2.2, 1.6, 3.4), c2)
    random.seed(4)
    for _ in range(9):
        box((random.uniform(-1.0, 1.0), random.uniform(3.1, 3.5), random.uniform(-1.2, 1.9)), (0.45, 0.1, 0.9), glow, "Glow", bevel=0.2, rot=(0, random.uniform(-1, 1), 0))
    for i in range(5):
        cone((0, 3.4, -1.0 + i * 0.8), (0, 1, 0.3), 0.6, 0.22, 0.01, a, verts=4)
    # cabeça
    box((0, 2.6, -2.5), (1.5, 1.3, 1.6), c, bevel=0.35)
    box((0, 2.2, -3.4), (1.0, 0.9, 1.1), c, bevel=0.35)
    cone((0, 2.4, -3.9), (0, -0.5, -1), 0.5, 0.25, 0.01, dark, verts=6)
    for sx in (-1, 1):
        box((sx * 0.55, 2.95, -3.0), (0.3, 0.28, 0.2), glow, "Glow", bevel=0.2)
        cone((sx * 0.45, 3.2, -2.9), (sx * 0.1, 0.45, -1), 1.6, 0.2, 0.01, (245, 235, 210))
    cone((0, 2.7, -3.75), (0, 0.6, -1), 0.7, 0.18, 0.01, (245, 235, 210))
    # gola
    pts = []
    for i in range(11):
        ang = math.pi * (i / 10)
        r = 1.8 + (0.25 if i % 2 else 0)
        pts.append((math.cos(ang) * r, 3.1 + math.sin(ang) * r * 0.9, -2.0 + math.sin(ang) * 0.4))
    sheet(pts + [(-1.0, 2.2, -2.1), (1.0, 2.2, -2.1)], 0.18, c)
    for i in range(0, 11, 2):
        ang = math.pi * (i / 10)
        cone((math.cos(ang) * 1.95, 3.1 + math.sin(ang) * 1.75, -2.0 + math.sin(ang) * 0.4), (math.cos(ang), math.sin(ang), 0.2), 0.5, 0.14, 0.01, a, verts=5)
    ball((0, 3.6, -2.05), (1.4, 1.0, 0.15), glow, "Glow")
    for sx in (-1, 1):
        for fz in (-1.2, 1.6):
            box((sx * 1.05, 1.2, fz), (0.9, 1.9, 0.9), c, "Leg", bevel=0.4)
            box((sx * 1.05, 0.2, fz - 0.1), (1.05, 0.4, 1.15), dark, "Leg", bevel=0.4)
    tube([(0, 2.4, 2.3), (0, 2.0, 3.6), (0, 1.5, 4.6)], 0.62, c, "Tail", taper=[1.1, 0.7, 0.2])


# ======================= ESTRELA VIVA =======================
def estrela(c, a, c2, glow):
    star_sheet((0, 2.6, 0), 2.6, 1.15, 1.0, c)
    star_sheet((0, 2.6, -0.45), 1.9, 0.85, 0.35, lerp(c, (255, 255, 255), 0.35))
    for sx in (-1, 1):
        ball((sx * 0.5, 2.9, -0.7), (0.5, 0.7, 0.25), (30, 30, 50))
        ball((sx * 0.45, 3.05, -0.8), (0.18, 0.22, 0.1), (255, 255, 255))
        ball((sx * 1.05, 2.35, -0.66), (0.42, 0.22, 0.1), (255, 150, 170))
    tube([(-0.35, 2.3, -0.68), (0, 2.1, -0.72), (0.35, 2.3, -0.68)], 0.06, (60, 30, 40))
    for i in range(6):
        ang = i * math.pi / 3
        star_sheet((math.cos(ang) * 3.4, 2.6 + math.sin(ang) * 3.0, 0.3), 0.35, 0.15, 0.12, glow, "Glow")
    bpy.ops.mesh.primitive_torus_add(major_radius=3.0, minor_radius=0.06, major_segments=32, minor_segments=6, location=R(0, 2.6, 0.3), rotation=(math.pi / 2, 0, 0))
    fin(bpy.context.active_object, a, "Glow")


CREATURES = [
    ("dragao_esmeralda", lambda: dragon((60, 180, 80), (255, 210, 60), (180, 240, 150), (255, 230, 90), "esmeralda")),
    ("ent_ancestral", lambda: ent((110, 78, 50), (110, 240, 90), (70, 140, 55), (140, 255, 110))),
    ("yeti", lambda: yeti_pet((235, 240, 250), (120, 200, 255), (200, 215, 235), (90, 230, 255))),
    ("dragao_gelo", lambda: dragon((150, 210, 255), (215, 250, 255), (225, 245, 255), (120, 240, 255), "gelo")),
    ("triceratops_lava", lambda: tricera((95, 45, 35), (255, 140, 30), (150, 80, 55), (255, 140, 30))),
    ("dragao_inferno", lambda: dragon((110, 25, 25), (255, 110, 20), (60, 20, 20), (255, 140, 30), "inferno")),
    ("estrela_viva", lambda: estrela((255, 220, 40), (120, 230, 255), (255, 255, 255), (120, 230, 255))),
    ("dragao_celestial", lambda: dragon((130, 200, 255), (230, 250, 255), (255, 255, 255), (255, 240, 150), "celestial")),
]

groups_ox = {}
for i, (k, fn) in enumerate(CREATURES):
    if ONLY and k not in ONLY:
        continue
    KEY = k
    OX = i * 16.0
    groups_ox[k] = OX
    fn()

# ---------------- textura (paleta) e UVs ----------------
PW = len(COLORS)
img = bpy.data.images.new("criaturas_palette", width=PW * 4, height=4)
px = []
for y in range(4):
    for cc in COLORS:
        for _ in range(4):
            px += [cc[0], cc[1], cc[2], 1.0]
img.pixels = px
img.filepath_raw = os.path.join(OUT, "criaturas_palette.png")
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
    bsdf.inputs["Roughness"].default_value = 0.6
    if emit:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 3.0
    return m


MAT, MAT_E = make_mat("Criatura"), make_mat("CriaturaGlow", True)
groups = {}
for o, ci, k, part in pending:
    u = (ci * 4 + 2) / (PW * 4)
    if not o.data.uv_layers:
        o.data.uv_layers.new()
    for loop in o.data.uv_layers.active.data:
        loop.uv = (u, 0.5)
    o.data.materials.clear()
    o.data.materials.append(MAT_E if part == "Glow" else MAT)
    # pernas/braços: cada uma separada (pelo lado/frente); o resto junta por tipo
    if part in ("Leg", "Arm", "Wing"):
        c = o.matrix_world @ (sum((v.co for v in o.data.vertices), Vector()) / max(1, len(o.data.vertices)))
        sub = ("R" if (c.x - groups_ox[k]) < 0 else "L") + ("" if part != "Leg" else ("F" if c.y < 0 else "B"))
        name = f"{k}__{part}{sub}"
    elif part == "Tail":
        name = f"{k}__Tail{len([1 for g in groups if g.startswith(k + '__Tail')])}"  # cada pedaço separado
    else:
        name = f"{k}__{part}"
    groups.setdefault(name, []).append(o)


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
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40)) if hasattr(bpy.ops.object, "shade_smooth_by_angle") else bpy.ops.object.shade_flat()
    return o


final = [join(objs, n) for n, objs in groups.items()]
bpy.ops.object.select_all(action="DESELECT")
for o in final:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "criaturas.glb"), export_format="GLB", use_selection=True, export_apply=True)
print("PARTS", len(final))

# ---------------- prévia ----------------
world = bpy.data.worlds.new("w")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.75, 1.0, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
bpy.ops.mesh.primitive_plane_add(size=400, location=(60, 0, 0))
gm = bpy.data.materials.new("ground")
gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.5, 0.25, 1)
bpy.context.active_object.data.materials.append(gm)
bpy.ops.object.light_add(type="SUN")
sun = bpy.context.active_object
sun.data.energy = 3.5
sun.rotation_euler = Euler((math.radians(50), 0, math.radians(-30)))
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = int(os.environ.get("SAMPLES", "24"))
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 600, 600
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
for k, ox in groups_ox.items():
    # frente da criatura = -Y no Blender (vira +Z... depois do import)
    target = Vector((ox, 0, 3.2))
    pos = target + Vector(tuple(float(v) for v in os.environ.get("CAM", "9,-15,5").split(",")))
    cam.location = pos
    cam.rotation_euler = (target - pos).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, f"{k}.png")
    bpy.ops.render.render(write_still=True)
print("DONE")
