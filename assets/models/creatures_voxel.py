# Criaturas em estilo voxel (cubinhos), feitas no Blender headless:
#   python creatures_voxel.py -- <pasta_saida> [chave1,chave2,...]
# Cada criatura é descrita com formas simples (elipsoide, caixa, cone, tubo, placa) em
# coordenadas do rig (x, y para cima, frente = -z). As formas viram uma grade de cubinhos.
# Peças exportadas: <chave>__Body, __Glow, __Leg.., __Arm.., __Wing.., __Tail.. (animadas no jogo).
import bpy, bmesh, math, random, sys, os
from mathutils import Vector, Euler

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARGS[0] if ARGS else "/tmp/criaturas"
ONLY = ARGS[1].split(",") if len(ARGS) > 1 and ARGS[1] else None
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

V = 0.17  # tamanho do cubinho
WHITE, BLACK = (255, 255, 255), (25, 22, 28)


def lerp(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def dark(c, t=0.35):
    return lerp(c, (0, 0, 0), t)


def light(c, t=0.35):
    return lerp(c, (255, 255, 255), t)


# ---------------- formas ----------------
class Shape:
    def __init__(self, lo, hi, inside, color, part, noise=True):
        self.lo, self.hi, self.inside, self.color, self.part, self.noise = lo, hi, inside, color, part, noise


SHAPES = []


def add(lo, hi, f, c, part, noise=True):
    SHAPES.append(Shape(Vector(lo), Vector(hi), f, c, part, noise))


def E(c, r, color, part="Body", noise=True):
    c, r = Vector(c), Vector(r)
    add(c - r, c + r, lambda p: ((p.x - c.x) / r.x) ** 2 + ((p.y - c.y) / r.y) ** 2 + ((p.z - c.z) / r.z) ** 2 <= 1, color, part, noise)


def B(c, h, color, part="Body", noise=True, rot=None):
    c, h = Vector(c), Vector(h)
    if rot:
        m = Euler(rot).to_matrix()
        mi = m.inverted()
        ext = max(h) * 1.75
        add(c - Vector((ext,) * 3), c + Vector((ext,) * 3),
            lambda p: all(abs(v) <= hh for v, hh in zip(mi @ (p - c), h)), color, part, noise)
    else:
        add(c - h, c + h, lambda p: abs(p.x - c.x) <= h.x and abs(p.y - c.y) <= h.y and abs(p.z - c.z) <= h.z, color, part, noise)


def C(a, b, r1, r2, color, part="Body", noise=True):
    a, b = Vector(a), Vector(b)
    ab = b - a
    L2 = max(1e-6, ab.length_squared)
    m = max(r1, r2)

    def f(p):
        t = (p - a).dot(ab) / L2
        if t < 0 or t > 1:
            return False
        return (p - (a + ab * t)).length <= r1 + (r2 - r1) * t

    add(Vector(map(min, a, b)) - Vector((m,) * 3), Vector(map(max, a, b)) + Vector((m,) * 3), f, color, part, noise)


def T(points, radii, color, part="Body", noise=True):
    for i in range(len(points) - 1):
        C(points[i], points[i + 1], radii[i], radii[i + 1], color, part, noise)
    for p, r in zip(points[1:-1], radii[1:-1]):
        E(p, (r, r, r), color, part, noise)


def S(points, thick, color, part="Body", noise=True):
    # placa a partir de um contorno (quase plano), com espessura
    pts = [Vector(p) for p in points]
    n = Vector((0, 0, 0))
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
    n.normalize()
    o = sum(pts, Vector()) / len(pts)
    u = (pts[0] - o)
    u = (u - n * u.dot(n)).normalized()
    w = n.cross(u)
    poly = [((p - o).dot(u), (p - o).dot(w)) for p in pts]

    def f(p):
        d = p - o
        if abs(d.dot(n)) > thick / 2:
            return False
        x, y = d.dot(u), d.dot(w)
        inside = False
        for i in range(len(poly)):
            x1, y1 = poly[i]
            x2, y2 = poly[(i + 1) % len(poly)]
            if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
                inside = not inside
        return inside

    lo = Vector(map(min, *pts)) - Vector((thick,) * 3)
    hi = Vector(map(max, *pts)) + Vector((thick,) * 3)
    add(lo, hi, f, color, part, noise)


def STAR(c, r_out, r_in, thick, color, part="Body", noise=True, n=5):
    cx, cy, cz = c
    pts = []
    for i in range(n * 2):
        a = math.pi / 2 + i * math.pi / n
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r, cz))
    S(pts, thick, color, part, noise)


def RING(c, R, r, color, part="Glow", axis="z", n=40):
    pts = []
    for i in range(n + 1):
        a = i * 2 * math.pi / n
        if axis == "z":
            pts.append((c[0] + math.cos(a) * R, c[1] + math.sin(a) * R, c[2]))
        else:
            pts.append((c[0] + math.cos(a) * R, c[1], c[2] + math.sin(a) * R))
    for i in range(n):
        C(pts[i], pts[i + 1], r, r, color, part, False)


def eyes(x, y, z, size=1, pupil=BLACK, side=False):
    # olho fofo: branco 2x2 com pupila; side=True põe nas laterais da cabeça
    s = V * size
    for sx in (-1, 1):
        if side:
            B((sx * x, y, z), (V * 0.6, s, s), WHITE, noise=False)
            B((sx * (x + V * 0.3), y - s * 0.25, z - s * 0.3), (V * 0.6, s * 0.65, s * 0.65), pupil, noise=False)
        else:
            B((sx * x, y, z), (s, s, V * 0.6), WHITE, noise=False)
            B((sx * x, y - s * 0.25, z - V * 0.3), (s * 0.65, s * 0.65, V * 0.6), pupil, noise=False)


# ======================= criaturas =======================
def dragon(c, a, belly, glow, style):
    dk = dark(c)
    horn = a if style != "gelo" else (230, 250, 255)
    claw = (245, 240, 225)
    # pernas primeiro (o corpo cobre o topo delas)
    for sx, nx in ((-1, "L"), (1, "R")):
        for fz, nz in ((-1.0, "F"), (1.15, "B")):
            part = "Leg" + nx + nz
            E((sx * 0.85, 1.75, fz), (0.48, 0.7, 0.58), c, part)
            C((sx * 0.9, 1.5, fz), (sx * 0.92, 0.3, fz - 0.05), 0.33, 0.29, c, part)
            B((sx * 0.92, 0.17, fz - 0.22), (0.36, 0.17, 0.45), dk, part)
            for dx in (-0.2, 0.2):
                B((sx * 0.92 + dx, 0.1, fz - 0.72), (0.08, 0.1, 0.1), claw, part, False)
    # corpo
    E((0, 2.25, 0.1), (1.2, 1.0, 1.95), c)
    E((0, 1.75, -0.1), (0.85, 0.55, 1.6), belly)
    T([(0, 2.6, -1.3), (0, 3.4, -1.95), (0, 4.15, -2.25)], [0.62, 0.52, 0.46], c)
    T([(0, 2.4, -1.45), (0, 3.25, -2.15), (0, 3.85, -2.4)], [0.42, 0.36, 0.3], belly)
    # cabeça
    B((0, 4.45, -2.55), (0.58, 0.48, 0.62), c)
    B((0, 4.25, -3.4), (0.42, 0.3, 0.42), c)
    B((0, 3.98, -3.25), (0.36, 0.1, 0.5), dk)
    B((0, 4.78, -2.95), (0.62, 0.1, 0.2), dk)  # sobrancelha
    eyes(0.56, 4.5, -2.95, 1.0, pupil=(BLACK if style == "esmeralda" else dark(glow, 0.5)), side=True)
    for sx in (-1, 1):
        B((sx * 0.17, 4.38, -3.83), (0.06, 0.06, 0.04), BLACK, noise=False)
        B((sx * 0.25, 3.95, -3.72), (0.05, 0.1, 0.05), WHITE, noise=False)
        T([(sx * 0.35, 4.85, -2.35), (sx * 0.55, 5.35, -1.85), (sx * 0.5, 5.7, -1.35)], [0.17, 0.12, 0.05], horn)
        S([(sx * 0.6, 4.6, -2.3), (sx * 1.15, 4.95, -1.85), (sx * 0.62, 4.3, -1.95)], 0.18, a)
    # espinhos das costas
    for i, (y, z) in enumerate(((4.75, -2.25), (4.05, -1.9), (3.35, -1.2), (3.2, -0.4), (3.25, 0.4), (3.05, 1.2), (2.7, 1.9))):
        C((0, y - 0.2, z), (0, y + 0.35, z + 0.25), 0.2, 0.04, a)
    # cauda
    T([(0, 2.4, 1.85), (0, 2.05, 2.9), (0, 1.75, 3.7)], [0.55, 0.42, 0.32], c, "Tail0")
    T([(0, 1.75, 3.7), (0.15, 1.5, 4.5), (0.4, 1.45, 5.1)], [0.32, 0.22, 0.12], c, "Tail1")
    S([(0.3, 1.45, 4.9), (0.75, 1.95, 5.4), (0.55, 1.45, 5.8), (0.75, 0.95, 5.4)], 0.2, a, "Tail1")
    # asas
    for sx, nx in ((-1, "L"), (1, "R")):
        part = "Wing" + nx
        sh, el, tip = (sx * 0.75, 3.05, -0.3), (sx * 1.9, 4.6, -0.1), (sx * 2.9, 5.7, 0.3)
        T([sh, el, tip], [0.17, 0.14, 0.08], dk, part)
        f1, f2, f3 = (sx * 3.5, 3.9, 0.9), (sx * 2.6, 3.4, 1.2), (sx * 1.5, 3.1, 1.1)
        S([sh, el, tip, f1, (sx * 2.95, 3.85, 1.0), f2, (sx * 2.0, 3.45, 1.15), f3, (sx * 0.9, 2.95, 0.8)], 0.3, lerp(a, c, 0.5), part)
        for f in (f1, f2):
            T([el if f is f2 else tip, f], [0.07, 0.05], dk, part)
    if style == "inferno":
        for p in ((0.75, 2.6, -0.6), (-0.8, 2.4, 0.3), (0.7, 2.3, 0.9), (-0.5, 2.9, -0.2), (0.3, 3.0, 0.5)):
            B(p, (0.2, 0.12, 0.3), glow, "Glow", False)
    if style == "gelo":
        for p, d in (((0.55, 2.9, -0.3), (0.5, 0.9, 0.2)), ((-0.6, 2.9, 0.4), (-0.5, 0.9, 0.3)), ((0, 3.1, 0.9), (0, 1, 0.2))):
            C(p, tuple(p[i] + d[i] for i in range(3)), 0.2, 0.04, (200, 245, 255), noise=False)
    if style == "celestial":
        for p in ((0.95, 2.4, -0.2), (-0.95, 2.5, 0.6), (0.9, 2.2, 1.2)):
            B(p, (0.12, 0.12, 0.12), glow, "Glow", False)
        RING((0, 5.95, -2.4), 0.6, 0.06, glow, "Glow", axis="y")


def ent(c, a, leaf, glow):
    bark = dark(c, 0.3)
    for sx, nx in ((-1, "L"), (1, "R")):
        part = "Leg" + nx
        C((sx * 0.55, 1.3, 0), (sx * 0.6, 0.2, 0), 0.42, 0.46, c, part)
        for k in range(3):
            ang = k * 2.1 + 0.4
            C((sx * 0.6, 0.35, 0), (sx * 0.6 + math.cos(ang) * 0.6, 0.05, math.sin(ang) * 0.6), 0.2, 0.08, bark, part)
    B((0, 2.3, 0), (0.95, 1.2, 0.8), c)
    for i in range(5):
        x = -0.7 + i * 0.35
        B((x, 2.2, -0.8), (0.05, 1.05, 0.05), bark)
    B((0, 3.6, 0), (1.05, 0.25, 0.88), bark)
    E((0, 2.0, -0.78), (0.28, 0.28, 0.12), glow, "Glow", False)
    # rosto
    B((0, 4.1, -0.05), (0.75, 0.55, 0.7), c)
    for sx in (-1, 1):
        B((sx * 0.3, 4.2, -0.77), (0.12, 0.09, 0.05), glow, "Glow", False)
    B((0, 4.45, -0.77), (0.55, 0.07, 0.08), bark)
    B((0, 3.82, -0.77), (0.25, 0.05, 0.05), BLACK, noise=False)
    # copa
    rnd = random.Random(3)
    for _ in range(16):
        p = (rnd.uniform(-1.4, 1.4), rnd.uniform(4.9, 6.0), rnd.uniform(-0.7, 0.9))
        s = rnd.uniform(0.55, 0.85)
        E(p, (s * 1.2, s * 0.8, s), rnd.choice([leaf, a, lerp(leaf, a, 0.5)]))
    for sx, nx in ((-1, "L"), (1, "R")):
        part = "Arm" + nx
        T([(sx * 0.9, 3.3, 0), (sx * 1.4, 2.6, -0.1), (sx * 1.5, 1.8, -0.3)], [0.27, 0.23, 0.2], c, part)
        for k in range(3):
            C((sx * 1.5, 1.8, -0.3), (sx * 1.5 + (k - 1) * 0.3, 1.25, -0.5), 0.1, 0.04, bark, part)
        E((sx * 1.3, 3.5, 0.1), (0.45, 0.35, 0.45), a, part)


def yeti(c, a, c2, glow):
    skin = (100, 165, 225)
    for sx, nx in ((-1, "L"), (1, "R")):
        part = "Leg" + nx
        E((sx * 0.55, 0.85, 0), (0.45, 0.7, 0.45), c, part)
        B((sx * 0.58, 0.15, -0.15), (0.36, 0.15, 0.5), skin, part)
    E((0, 2.2, 0), (1.2, 1.3, 0.95), c)
    E((0, 2.05, -0.48), (0.78, 0.9, 0.55), c2)
    E((0, 3.55, -0.1), (0.85, 0.75, 0.78), c)
    B((0, 3.45, -0.72), (0.52, 0.4, 0.12), skin)
    B((0, 3.92, -0.78), (0.62, 0.1, 0.12), c2)
    eyes(0.25, 3.6, -0.86, 1.0)
    B((0, 3.18, -0.86), (0.3, 0.1, 0.05), (70, 20, 45), noise=False)
    for sx in (-1, 1):
        B((sx * 0.2, 3.27, -0.87), (0.05, 0.06, 0.05), WHITE, noise=False)
        T([(sx * 0.6, 4.05, -0.1), (sx * 1.0, 4.35, 0), (sx * 1.05, 4.75, 0.1)], [0.15, 0.12, 0.04], (220, 240, 255))
    for p, d in (((0, 3.3, 0.6), (0, 0.8, 0.5)), ((0.5, 2.9, 0.75), (0.4, 0.7, 0.4)), ((-0.5, 2.9, 0.75), (-0.4, 0.7, 0.4))):
        C(p, tuple(p[i] + d[i] for i in range(3)), 0.2, 0.04, a, noise=False)
    for sx, nx in ((-1, "L"), (1, "R")):
        part = "Arm" + nx
        T([(sx * 1.05, 2.9, 0), (sx * 1.35, 2.0, -0.1), (sx * 1.4, 1.2, -0.2)], [0.42, 0.38, 0.36], c, part)
        E((sx * 1.42, 0.95, -0.25), (0.34, 0.3, 0.34), skin, part)


def tricera(c, a, c2, glow):
    dk = dark(c)
    bone = (240, 228, 200)
    for sx, nx in ((-1, "L"), (1, "R")):
        for fz, nz in ((-0.9, "F"), (1.3, "B")):
            part = "Leg" + nx + nz
            C((sx * 0.75, 1.5, fz), (sx * 0.78, 0.3, fz), 0.4, 0.36, c, part)
            B((sx * 0.78, 0.15, fz - 0.1), (0.42, 0.15, 0.45), dk, part)
    E((0, 1.95, 0.3), (1.15, 0.95, 1.85), c)
    E((0, 1.55, 0.2), (0.85, 0.5, 1.5), c2)
    rnd = random.Random(4)
    for _ in range(8):
        B((rnd.uniform(-0.7, 0.7), 2.82, rnd.uniform(-0.8, 1.5)), (0.12, 0.1, 0.25), glow, "Glow", False)
    for i in range(4):
        C((0, 2.75, -0.6 + i * 0.6), (0, 3.15, -0.45 + i * 0.6), 0.16, 0.04, a)
    # cabeça
    B((0, 1.95, -2.15), (0.62, 0.56, 0.55), c)
    B((0, 1.7, -2.85), (0.44, 0.4, 0.35), c)
    C((0, 1.65, -3.1), (0, 1.35, -3.5), 0.3, 0.06, dk)
    eyes(0.62, 2.15, -2.35, 1.0, side=True)
    for sx in (-1, 1):
        C((sx * 0.32, 2.45, -2.4), (sx * 0.42, 2.85, -3.5), 0.15, 0.04, bone)
    C((0, 2.0, -3.05), (0, 2.4, -3.4), 0.14, 0.04, bone)
    # gola (inclinada para trás)
    pts = []
    for i in range(13):
        ang = math.pi * (i / 12)
        r = 1.4 + (0.14 if i % 2 else 0)
        pts.append((math.cos(ang) * r * 1.05, 2.2 + math.sin(ang) * r * 1.0, -1.75 + math.sin(ang) * r * 0.3))
    S(pts, 0.4, c2)
    for i in range(1, 12, 2):
        p = pts[i]
        B(p, (0.12, 0.12, 0.12), a)
    tube_c = c
    T([(0, 2.0, 2.0), (0, 1.75, 2.9), (0, 1.4, 3.6)], [0.48, 0.3, 0.1], tube_c, "Tail0")


def estrela(c, a, c2, glow):
    STAR((0, 2.6, 0), 2.4, 1.1, 0.9, c)
    STAR((0, 2.6, -0.35), 1.7, 0.78, 0.4, light(c, 0.3))
    eyes(0.45, 2.85, -0.62, 1.4)
    for sx in (-1, 1):
        B((sx * 0.95, 2.35, -0.6), (0.18, 0.09, 0.05), (255, 150, 170), noise=False)
    B((0, 2.2, -0.62), (0.3, 0.06, 0.05), (90, 40, 50), noise=False)
    for sx in (-1, 1):
        B((sx * 0.22, 2.3, -0.62), (0.06, 0.08, 0.05), (90, 40, 50), noise=False)
    for i in range(6):
        ang = i * math.pi / 3
        STAR((math.cos(ang) * 3.1, 2.6 + math.sin(ang) * 2.8, 0.3), 0.38, 0.17, 0.25, glow, "Glow", False)


CREATURES = [
    ("dragao_esmeralda", lambda: dragon((60, 180, 80), (255, 210, 60), (180, 240, 150), (255, 230, 90), "esmeralda")),
    ("ent_ancestral", lambda: ent((110, 78, 50), (110, 240, 90), (70, 150, 55), (140, 255, 110))),
    ("yeti", lambda: yeti((235, 240, 250), (120, 200, 255), (205, 218, 238), (90, 230, 255))),
    ("dragao_gelo", lambda: dragon((150, 210, 255), (215, 250, 255), (225, 245, 255), (120, 240, 255), "gelo")),
    ("triceratops_lava", lambda: tricera((110, 52, 40), (255, 140, 30), (160, 90, 60), (255, 140, 30))),
    ("dragao_inferno", lambda: dragon((120, 30, 30), (255, 120, 30), (70, 25, 25), (255, 140, 30), "inferno")),
    ("estrela_viva", lambda: estrela((255, 215, 40), (120, 230, 255), WHITE, (120, 230, 255))),
    ("dragao_celestial", lambda: dragon((120, 110, 230), (255, 225, 120), (200, 200, 255), (255, 240, 150), "celestial")),
]

# ---------------- voxelizar ----------------
COLORS = []


def col_index(c):
    c = tuple(max(0, min(255, int(round(v)))) for v in c)
    if c not in COLORS:
        COLORS.append(c)
    return COLORS.index(c)


def h3(i, j, k):
    n = (i * 73856093) ^ (j * 19349663) ^ (k * 83492791)
    return (n & 0xFFFF) / 65535


meshes = []  # (nome, ox, {cell: color_index})
for idx, (key, fn) in enumerate(CREATURES):
    if ONLY and key not in ONLY:
        continue
    SHAPES.clear()
    fn()
    grid = {}  # cell -> (part, colorindex)
    for s in SHAPES:
        i0, j0, k0 = (math.floor(v / V) for v in s.lo)
        i1, j1, k1 = (math.ceil(v / V) for v in s.hi)
        for i in range(i0, i1 + 1):
            for j in range(j0, j1 + 1):
                for k in range(k0, k1 + 1):
                    p = Vector(((i + 0.5) * V, (j + 0.5) * V, (k + 0.5) * V))
                    if s.inside(p):
                        cc = s.color
                        if s.noise:
                            r = h3(i, j, k)
                            f = 0.92 if r < 0.12 else 1.07 if r > 0.88 else 1.0
                            cc = tuple(v * f for v in cc)
                        grid[(i, j, k)] = (s.part, col_index(cc))
    parts = {}
    for cell, (part, ci) in grid.items():
        parts.setdefault(part, {})[cell] = ci
    for part, cells in parts.items():
        meshes.append((f"{key}__{part}", idx * 14.0, cells))
    print(key, {p: len(c) for p, c in parts.items()})

# ---------------- textura e malhas ----------------
PW = len(COLORS)
img = bpy.data.images.new("voxel_palette", width=PW * 4, height=4)
px = []
for _ in range(4):
    for c in COLORS:
        px += [c[0] / 255, c[1] / 255, c[2] / 255, 1.0] * 4
img.pixels = px
img.filepath_raw = os.path.join(OUT, "voxel_palette.png")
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
    bsdf.inputs["Roughness"].default_value = 0.85
    if emit:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = 2.5
    return m


MAT, MAT_E = make_mat("Voxel"), make_mat("VoxelGlow", True)
DIRS = [((1, 0, 0), [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)]),
        ((-1, 0, 0), [(0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)]),
        ((0, 1, 0), [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)]),
        ((0, -1, 0), [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)]),
        ((0, 0, 1), [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)]),
        ((0, 0, -1), [(0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)])]
final = []
tris = {}
for name, ox, cells in meshes:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    vcache = {}

    def vert(i, j, k):
        key = (i, j, k)
        v = vcache.get(key)
        if v is None:
            # rig -> Blender, virado 180° (o importador do Studio vira de volta)
            v = bm.verts.new((ox - i * V, k * V, j * V))
            vcache[key] = v
        return v

    for (i, j, k), ci in cells.items():
        u = (ci * 4 + 2) / (PW * 4)
        for (dx, dy, dz), corners in DIRS:
            if (i + dx, j + dy, k + dz) in cells:
                continue
            f = bm.faces.new([vert(i + a, j + b, k + c) for a, b, c in corners])
            for lp in f.loops:
                lp[uv].uv = (u, 0.5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(MAT_E if name.endswith("__Glow") else MAT)
    tris[name] = len(me.polygons) * 2
    final.append(o)
print("MAX TRIS", max(tris.items(), key=lambda kv: kv[1]))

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
bpy.ops.mesh.primitive_plane_add(size=600, location=(60, 0, 0))
gm = bpy.data.materials.new("ground")
gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.3, 0.55, 0.2, 1)
bpy.context.active_object.data.materials.append(gm)
bpy.ops.object.light_add(type="SUN")
sun = bpy.context.active_object
sun.data.energy = 3.2
sun.rotation_euler = Euler((math.radians(45), 0, math.radians(-30)))
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = int(os.environ.get("SAMPLES", "16"))
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 600, 600
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam_off = Vector(tuple(float(v) for v in os.environ.get("CAM", "10,-13,8").split(",")))
for idx, (key, fn) in enumerate(CREATURES):
    if ONLY and key not in ONLY:
        continue
    target = Vector((idx * 14.0, 0, 2.6))
    cam.location = target + cam_off
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, f"{key}.png")
    bpy.ops.render.render(write_still=True)
print("DONE")
