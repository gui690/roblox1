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

V0 = V = 0.2
VOXH = float(os.environ.get("VOXH", "24"))  # cubinhos de altura por criatura (menor = mais pixelado)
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
        # olho preto com brilho branco (estilo pixel)
        if side:
            B((sx * x, y, z), (V * 0.6, s, s), pupil, noise=False)
            B((sx * (x + V * 0.25), y + s * 0.5, z - s * 0.5), (V * 0.6, V * 0.45, V * 0.45), WHITE, noise=False)
        else:
            B((sx * x, y, z), (s, s, V * 0.6), pupil, noise=False)
            B((sx * x + sx * s * 0.5, y + s * 0.5, z - V * 0.25), (V * 0.45, V * 0.45, V * 0.6), WHITE, noise=False)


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

# ======================= geradores genéricos =======================
def quad(c, a, c2, L=1.4, W=0.72, H=0.68, legH=1.1, legR=0.27, hd=0.5, sn=0.5, neck=0.0, ears="point",
         tail="short", horn=None, mane=None, spikes=0, wings=None, stars=None, lava=None, spots=None,
         trunk=False, fangs=False, hoof=None, earC=None, sideEyes=None):
    dk = dark(c, 0.4)
    by = legH + H * 0.55
    for sx, nx in ((-1, "L"), (1, "R")):
        for fz, nz in ((-L * 0.58, "F"), (L * 0.6, "B")):
            part = "Leg" + nx + nz
            C((sx * W * 0.55, by, fz), (sx * W * 0.58, 0.2, fz), legR, legR * 0.85, c, part)
            B((sx * W * 0.58, 0.12, fz - 0.05), (legR * 1.05, 0.12, legR * 1.25), hoof or dk, part)
    E((0, by, 0), (W, H, L), c)
    E((0, by - H * 0.35, -0.05), (W * 0.78, H * 0.6, L * 0.82), c2)
    hz = -L - hd * 0.2 - neck * 0.5
    hy = by + H * 0.55 + neck
    if neck > 0:
        C((0, by + H * 0.2, -L * 0.75), (0, hy - hd * 0.2, hz + hd * 0.2), hd * 0.75, hd * 0.6, c)
    else:
        E((0, by + H * 0.3, -L * 0.8), (W * 0.75, H * 0.75, L * 0.35), c)
    B((0, hy, hz), (hd, hd * 0.9, hd), c)
    sz0 = hz - hd - sn * 0.5 + 0.08
    B((0, hy - hd * 0.3, sz0), (hd * 0.58, hd * 0.45, sn * 0.5 + 0.08), c2 if c2 != c else light(c, 0.2))
    B((0, hy - hd * 0.05, hz - hd - sn + 0.02), (V * 0.5, V * 0.5, V * 0.5), (70, 45, 50), noise=False)
    side = sn > 0.35 if sideEyes is None else sideEyes
    if side:
        eyes(hd, hy + hd * 0.2, hz - hd * 0.35, 1.0, side=True)
    else:
        eyes(hd * 0.42, hy + hd * 0.25, hz - hd, 1.0)
    if fangs:
        for sx in (-1, 1):
            B((sx * hd * 0.3, hy - hd * 0.8, sz0 - sn * 0.3), (0.05, 0.1, 0.05), WHITE, noise=False)
    ec = earC or c
    for sx in (-1, 1):
        ex, ey, ez = sx * hd * 0.6, hy + hd * 0.75, hz + hd * 0.25
        if ears == "point":
            C((ex, ey, ez), (sx * hd * 0.8, ey + hd * 0.95, ez + 0.05), hd * 0.33, 0.04, ec)
        elif ears == "long":
            B((sx * hd * 0.42, ey + hd * 1.05, ez), (hd * 0.22, hd * 1.05, hd * 0.12), c)
            B((sx * hd * 0.42, ey + hd * 1.05, ez - hd * 0.1), (hd * 0.1, hd * 0.85, 0.05), a, noise=False)
        elif ears == "round":
            E((sx * hd * 0.75, ey, ez), (hd * 0.3, hd * 0.3, hd * 0.15), ec)
        elif ears == "big":
            E((sx * hd * 1.15, hy - hd * 0.1, hz + hd * 0.4), (hd * 0.18, hd * 0.95, hd * 0.8), ec)
    if horn == "antler":
        for sx in (-1, 1):
            b0 = (sx * hd * 0.45, hy + hd * 0.85, hz + hd * 0.1)
            b1 = (sx * hd * 1.2, hy + hd * 2.0, hz + hd * 0.4)
            b2 = (sx * hd * 1.5, hy + hd * 3.0, hz + hd * 0.1)
            T([b0, b1, b2], [0.11, 0.09, 0.06], a)
            T([b1, (sx * hd * 0.9, hy + hd * 2.8, hz - hd * 0.3)], [0.08, 0.05], a)
            T([b1, (sx * hd * 2.0, hy + hd * 2.2, hz + hd * 0.6)], [0.08, 0.05], a)
    elif horn == "uni":
        C((0, hy + hd * 0.8, hz - hd * 0.4), (0, hy + hd * 2.8, hz - hd * 1.3), 0.16, 0.02, (255, 220, 120))
    elif horn == "horns":
        for sx in (-1, 1):
            T([(sx * hd * 0.45, hy + hd * 0.8, hz), (sx * hd * 0.8, hy + hd * 1.5, hz + hd * 0.4), (sx * hd * 0.7, hy + hd * 2.0, hz + hd * 0.9)], [0.13, 0.09, 0.03], a)
    elif horn == "tusk":
        tl = 1.0 if not trunk else 1.6
        for sx in (-1, 1):
            p0 = (sx * hd * 0.45, hy - hd * 0.65, sz0 - sn * 0.2)
            T([p0, (sx * hd * 0.6, hy - hd * 0.9 - 0.2 * tl, p0[2] - 0.4 * tl), (sx * hd * 0.5, hy - hd * 0.3, p0[2] - 0.75 * tl)], [0.1, 0.08, 0.03], (245, 240, 225))
    if trunk:
        T([(0, hy - hd * 0.3, hz - hd - sn), (0, hy - hd * 1.4, hz - hd - sn - 0.25), (0, hy - hd * 2.4, hz - hd - sn - 0.1)], [hd * 0.35, hd * 0.28, hd * 0.22], c)
    if mane:
        E((0, by + H * 0.75, -L * 0.55), (W * 0.55, H * 0.55, L * 0.45), mane)
        E((0, hy + hd * 0.6, hz + hd * 0.6), (hd * 0.45, hd * 0.6, hd * 0.6), mane)
    for i in range(spikes):
        z = -L * 0.6 + i * (1.6 * L / max(1, spikes - 1))
        C((0, by + H * 0.85, z), (0, by + H * 1.5, z + 0.2), 0.17, 0.03, a)
    ty, tz = by + H * 0.25, L * 0.92
    if tail == "bushy":
        T([(0, ty, tz), (0, ty + 0.4, tz + 0.7), (0, ty + 0.1, tz + 1.4)], [0.22, 0.38, 0.32], c, "Tail0")
        E((0, ty + 0.05, tz + 1.6), (0.25, 0.25, 0.3), c2, "Tail0")
    elif tail == "puff":
        E((0, ty + 0.1, tz + 0.15), (0.3, 0.3, 0.3), c2, "Tail0")
    elif tail == "short":
        C((0, ty, tz), (0, ty - 0.3, tz + 0.5), 0.15, 0.06, c, "Tail0")
    elif tail == "long":
        T([(0, ty, tz), (0, ty + 0.2, tz + 0.8), (0, ty + 0.8, tz + 1.3)], [0.12, 0.1, 0.08], c, "Tail0")
    elif tail == "mane":
        T([(0, ty, tz), (0, ty - 0.3, tz + 0.6), (0, ty - 1.0, tz + 0.8)], [0.2, 0.22, 0.12], mane or a, "Tail0")
    elif tail == "croc":
        T([(0, by, tz - 0.2), (0, by - 0.25, tz + 0.9)], [H * 0.6, H * 0.4], c, "Tail0")
        T([(0, by - 0.25, tz + 0.9), (0, 0.45, tz + 2.0)], [H * 0.4, 0.08], c, "Tail1")
    elif tail == "flame":
        T([(0, ty, tz), (0, ty + 0.4, tz + 0.6), (0, ty + 1.0, tz + 0.9)], [0.12, 0.1, 0.06], c, "Tail0")
        E((0, ty + 1.1, tz + 0.95), (0.22, 0.35, 0.22), lava or a, "Tail0", False)
    elif tail == "tuft":
        T([(0, ty, tz), (0, ty - 0.2, tz + 0.9), (0, ty + 0.2, tz + 1.4)], [0.1, 0.08, 0.06], c, "Tail0")
        E((0, ty + 0.25, tz + 1.5), (0.18, 0.25, 0.22), a, "Tail0")
    if wings:
        for sx, nx in ((-1, "L"), (1, "R")):
            sh = (sx * W * 0.75, by + H * 0.65, -L * 0.25)
            pts = [sh, (sx * (W + 1.0), by + H + 1.4, -L * 0.3), (sx * (W + 2.2), by + H + 1.9, -L * 0.1),
                   (sx * (W + 2.0), by + H + 1.2, L * 0.2), (sx * (W + 1.5), by + H + 0.6, L * 0.35),
                   (sx * (W + 0.8), by + H + 0.2, L * 0.4), (sx * W * 0.7, by + H * 0.6, L * 0.25)]
            S(pts, 0.3, wings, "Wing" + nx)
            for k in range(3):
                t = 0.35 + k * 0.25
                S([(sx * (W + 0.3), by + H * 0.9, -L * 0.1 + k * 0.1), (sx * (W + 2.1 * t + 0.2), by + H + 1.7 * t, -L * 0.05 + k * 0.2),
                   (sx * (W + 2.1 * t), by + H + 1.2 * t, L * 0.1 + k * 0.2)], 0.32, light(wings, 0.25), "Wing" + nx)
    rnd = random.Random(len(SHAPES))
    if stars:
        for _ in range(6):
            B((rnd.choice((-1, 1)) * W * rnd.uniform(0.75, 0.95), by + rnd.uniform(-0.2, 0.5), rnd.uniform(-L * 0.7, L * 0.7)), (0.09, 0.09, 0.09), stars, "Glow", False)
    if lava:
        for _ in range(6):
            B((rnd.uniform(-W * 0.6, W * 0.6), by + H * 0.92, rnd.uniform(-L * 0.6, L * 0.7)), (0.12, 0.08, 0.28), lava, "Glow", False)
    if spots:
        for _ in range(8):
            B((rnd.choice((-1, 1)) * W * 0.9, by + rnd.uniform(-0.1, 0.5), rnd.uniform(-L * 0.6, L * 0.7)), (0.12, 0.12, 0.12), spots, noise=False)


def bird(c, a, c2, tufts=False, disc=False, crest=0, fan=None, flames=None, stars=None, spread=None, penguin=False):
    feet = a
    for sx, nx in ((-1, "L"), (1, "R")):
        part = "Leg" + nx
        if not penguin:
            C((sx * 0.32, 0.9, 0), (sx * 0.34, 0.2, -0.05), 0.09, 0.08, feet, part, False)
        B((sx * 0.34, 0.1, -0.2), (0.2, 0.1, 0.3), feet, part, False)
    by = 0.9 if penguin else 1.35
    E((0, by + 0.95, 0), (0.85, 1.05, 0.75), c)
    E((0, by + 0.8, -0.35), (0.6, 0.85, 0.45), c2)
    E((0, by + 2.25, -0.1), (0.7, 0.62, 0.62), c)
    if disc:
        E((0, by + 2.2, -0.55), (0.55, 0.45, 0.15), c2)
    eyes(0.27, by + 2.35, -0.7, 1.1, pupil=(BLACK if not stars else dark(stars, 0.4)))
    C((0, by + 2.15, -0.7), (0, by + 2.0, -1.15), 0.18, 0.03, a)
    if tufts:
        for sx in (-1, 1):
            C((sx * 0.4, by + 2.7, -0.1), (sx * 0.6, by + 3.2, 0.0), 0.16, 0.03, c)
    for k in range(crest):
        C((0, by + 2.75, 0.0 + k * 0.2), (0, by + 3.4 - k * 0.1, 0.25 + k * 0.35), 0.13, 0.03, a)
    for sx, nx in ((-1, "L"), (1, "R")):
        part = "Wing" + nx
        if spread:
            S([(sx * 0.6, by + 1.5, 0.0), (sx * 1.6, by + 2.6, -0.1), (sx * 2.8, by + 3.0, 0.1), (sx * 2.5, by + 2.2, 0.3),
               (sx * 2.1, by + 1.6, 0.4), (sx * 1.5, by + 1.2, 0.45), (sx * 0.7, by + 1.0, 0.3)], 0.3, spread, part)
            S([(sx * 1.0, by + 1.8, 0.05), (sx * 2.6, by + 2.7, 0.2), (sx * 1.9, by + 1.6, 0.35)], 0.32, a, part)
        elif penguin:
            C((sx * 0.8, by + 1.5, 0), (sx * 1.15, by + 0.5, -0.05), 0.2, 0.12, c, part)
        else:
            E((sx * 0.82, by + 1.05, 0.12), (0.2, 0.72, 0.5), dark(c, 0.12), part)
    if fan:
        S([(0, by + 0.6, 0.6), (-0.9, by + 1.6, 1.4), (-0.3, by + 1.9, 1.55), (0.3, by + 1.9, 1.55), (0.9, by + 1.6, 1.4)], 0.3, fan, "Tail0")
    else:
        S([(0, by + 0.5, 0.55), (-0.4, by + 0.2, 1.2), (0.4, by + 0.2, 1.2)], 0.3, dark(c, 0.15), "Tail0")
    rnd = random.Random(7)
    if flames:
        for _ in range(5):
            x = rnd.uniform(-0.5, 0.5)
            C((x, by + 2.6, rnd.uniform(-0.1, 0.3)), (x * 1.3, by + 3.3 + rnd.uniform(0, 0.4), 0.4), 0.13, 0.03, flames, "Glow", False)
    if stars:
        for _ in range(5):
            B((rnd.choice((-1, 1)) * rnd.uniform(0.55, 0.75), by + rnd.uniform(0.4, 1.6), rnd.uniform(-0.3, 0.3)), (0.08, 0.08, 0.08), stars, "Glow", False)


def serpent(c, a, c2, frill=None, bands=None):
    pts = [(0, 3.2, -1.3), (0, 2.2, -0.8), (0, 1.2, -0.2), (0.6, 0.55, 0.6), (0.2, 0.45, 1.6), (-0.8, 0.45, 2.1), (-1.4, 0.45, 1.2), (-1.0, 0.4, 0.2)]
    rad = [0.5, 0.55, 0.6, 0.6, 0.52, 0.42, 0.3, 0.14]
    T(pts[0:4], rad[0:4], c)
    T(pts[3:6], rad[3:6], c, "Tail0")
    T(pts[5:8], rad[5:8], c, "Tail1")
    T([(0, 2.9, -1.6), (0, 2.0, -1.1), (0, 1.0, -0.5)], [0.3, 0.35, 0.35], c2)
    B((0, 3.45, -1.55), (0.52, 0.42, 0.55), c)
    B((0, 3.3, -2.2), (0.36, 0.25, 0.3), c)
    eyes(0.5, 3.6, -1.8, 1.0, side=True, pupil=dark(a, 0.3))
    C((0, 3.15, -2.45), (0, 3.05, -2.75), 0.05, 0.05, (230, 60, 80), noise=False)
    if frill:
        for sx in (-1, 1):
            S([(sx * 0.4, 3.6, -1.3), (sx * 1.3, 4.3, -1.0), (sx * 1.5, 3.4, -0.9), (sx * 1.2, 2.6, -0.9), (sx * 0.4, 2.9, -1.1)], 0.25, frill)
    if bands:
        for i in range(2, 7):
            p = pts[i]
            E(p, (rad[i] + 0.04, 0.16, rad[i] + 0.04), bands, "Glow" if i >= 0 else "Body", False)


def sapo(c, a, c2):
    for sx, nx in ((-1, "L"), (1, "R")):
        E((sx * 0.85, 0.55, 0.5), (0.4, 0.55, 0.75), c, "Leg" + nx + "B")
        B((sx * 1.0, 0.1, -0.1), (0.35, 0.1, 0.45), dark(c, 0.2), "Leg" + nx + "B")
        C((sx * 0.6, 0.9, -0.6), (sx * 0.7, 0.15, -0.9), 0.15, 0.13, c, "Leg" + nx + "F")
    E((0, 1.2, 0.1), (1.1, 0.85, 1.05), c)
    E((0, 0.95, -0.35), (0.85, 0.6, 0.7), c2)
    for sx in (-1, 1):
        E((sx * 0.55, 2.0, -0.35), (0.38, 0.38, 0.38), c)
    eyes(0.55, 2.05, -0.72, 1.2)
    B((0, 1.35, -1.02), (0.6, 0.05, 0.05), dark(c, 0.5), noise=False)
    for sx in (-1, 1):
        B((sx * 0.75, 1.55, -0.85), (0.13, 0.08, 0.05), (255, 150, 150), noise=False)
    rnd = random.Random(2)
    for _ in range(6):
        B((rnd.uniform(-0.8, 0.8), 1.9, rnd.uniform(0.1, 0.8)), (0.12, 0.05, 0.12), a, noise=False)


def foca(c, a, c2):
    E((0, 1.0, 0.2), (0.95, 0.9, 1.5), c)
    T([(0, 0.8, 1.4), (0, 0.5, 2.3)], [0.6, 0.3], c, "Tail0")
    for sx in (-1, 1):
        S([(sx * 0.2, 0.4, 2.2), (sx * 0.9, 0.2, 2.8), (sx * 0.3, 0.3, 2.6)], 0.3, dark(c, 0.15), "Tail0")
    E((0, 2.0, -1.0), (0.75, 0.7, 0.7), c)
    E((0, 1.8, -1.55), (0.42, 0.3, 0.25), c2)
    B((0, 1.95, -1.82), (0.12, 0.08, 0.05), BLACK, noise=False)
    eyes(0.32, 2.25, -1.62, 1.3)
    for sx, nx in ((-1, "L"), (1, "R")):
        C((sx * 0.8, 0.9, -0.7), (sx * 1.4, 0.15, -0.6), 0.2, 0.15, dark(c, 0.15), "Leg" + nx)
    rnd = random.Random(5)
    for _ in range(6):
        B((rnd.uniform(-0.7, 0.7), 1.8, rnd.uniform(-0.3, 1.2)), (0.1, 0.05, 0.1), a, noise=False)


def lesma(c, a, c2):
    E((0, 0.55, 0.3), (0.8, 0.55, 1.9), c)
    E((0, 1.5, 0.4), (0.9, 0.95, 0.9), dark(a, 0.25))
    for i in range(3):
        RING((0, 1.5, 0.4), 0.85 - i * 0.25, 0.09, c2, "Glow", axis="z", n=24)
    E((0, 1.1, -1.4), (0.5, 0.55, 0.5), c)
    for sx in (-1, 1):
        C((sx * 0.25, 1.5, -1.5), (sx * 0.4, 2.3, -1.6), 0.07, 0.06, c)
        E((sx * 0.4, 2.35, -1.6), (0.14, 0.14, 0.14), WHITE, noise=False)
        E((sx * 0.4, 2.35, -1.72), (0.07, 0.07, 0.05), BLACK, noise=False)
    for p in ((0.5, 0.15, 1.4), (-0.6, 0.15, 0.9), (0.2, 0.1, -0.5)):
        E(p, (0.15, 0.1, 0.25), c2, "Glow", False)
    T([(0, 0.3, 1.9), (0, 0.15, 2.6)], [0.4, 0.1], c, "Tail0")


def slime(c, a, c2):
    E((0, 1.2, 0), (1.25, 1.15, 1.2), c)
    E((0, 0.35, 0), (1.35, 0.35, 1.3), dark(c, 0.15))
    E((-0.45, 1.85, -0.7), (0.25, 0.2, 0.15), light(c, 0.6), noise=False)
    STAR((0, 1.2, 0), 0.6, 0.27, 0.35, a, "Glow", False)
    eyes(0.38, 1.4, -1.15, 1.3)
    B((0, 0.95, -1.18), (0.22, 0.05, 0.05), dark(c, 0.6), noise=False)
    rnd = random.Random(1)
    for _ in range(5):
        B((rnd.uniform(-1, 1), rnd.uniform(0.6, 1.9), rnd.choice((-1, 1)) * 1.05), (0.07, 0.07, 0.07), light(a, 0.4), "Glow", False)


def golem(c, a, c2):
    for sx, nx in ((-1, "L"), (1, "R")):
        B((sx * 0.55, 0.65, 0), (0.42, 0.65, 0.45), c, "Leg" + nx)
        B((sx * 0.58, 0.12, -0.1), (0.48, 0.13, 0.55), dark(c, 0.3), "Leg" + nx)
    B((0, 2.1, 0), (1.0, 0.95, 0.75), c)
    B((0, 2.9, 0.05), (1.15, 0.45, 0.85), c2)
    B((0, 3.65, -0.15), (0.55, 0.45, 0.5), c)
    for sx in (-1, 1):
        B((sx * 0.22, 3.7, -0.66), (0.12, 0.07, 0.05), a, "Glow", False)
    B((0, 2.1, -0.76), (0.32, 0.32, 0.05), a, "Glow", False)
    rnd = random.Random(8)
    for _ in range(7):
        B((rnd.uniform(-0.8, 0.8), rnd.uniform(1.4, 2.8), -0.76), (rnd.choice((0.05, 0.2)), rnd.choice((0.05, 0.25)), 0.04), a, "Glow", False)
    for sx, nx in ((-1, "L"), (1, "R")):
        part = "Arm" + nx
        B((sx * 1.35, 2.8, 0), (0.42, 0.42, 0.45), c2, part)
        B((sx * 1.45, 1.9, -0.05), (0.36, 0.55, 0.38), c, part)
        B((sx * 1.5, 1.05, -0.1), (0.45, 0.35, 0.45), dark(c, 0.2), part)


def estrela_more():
    pass


Z = WHITE
MORE = [
    ("sapo", lambda: sapo((110, 210, 60), (235, 225, 110), (230, 240, 120))),
    ("coelho", lambda: quad((250, 250, 252), (255, 160, 190), Z, L=0.95, W=0.62, H=0.6, legH=0.55, hd=0.55, sn=0.3, ears="long", tail="puff")),
    ("raposa", lambda: quad((235, 115, 40), (60, 40, 30), (255, 245, 235), L=1.3, W=0.55, H=0.5, legH=0.9, legR=0.2, hd=0.48, sn=0.75, ears="point", tail="bushy", hoof=(60, 40, 30))),
    ("javali", lambda: quad((115, 82, 60), (245, 238, 220), (150, 115, 90), L=1.3, W=0.75, H=0.7, legH=0.75, hd=0.55, sn=0.55, ears="point", horn="tusk", mane=(70, 50, 38), tail="short")),
    ("lobo", lambda: quad((125, 125, 138), (80, 80, 95), (220, 220, 228), L=1.45, W=0.6, H=0.55, legH=1.15, legR=0.22, hd=0.5, sn=0.8, ears="point", tail="bushy", mane=(105, 105, 118), fangs=True)),
    ("cervo_encantado", lambda: quad((215, 135, 60), (240, 190, 120), (250, 235, 210), L=1.35, W=0.6, H=0.6, legH=1.6, legR=0.2, hd=0.48, sn=0.6, neck=0.7, ears="round", horn="antler", tail="short", spots=(250, 240, 220), stars=(150, 255, 120))),
    ("grifo", lambda: grifo()),
    ("pinguim", lambda: bird((35, 40, 55), (255, 160, 40), Z, penguin=True)),
    ("foca", lambda: foca((235, 240, 248), (60, 60, 72), Z)),
    ("raposa_artica", lambda: quad((245, 248, 255), (150, 200, 255), Z, L=1.3, W=0.55, H=0.5, legH=0.9, legR=0.2, hd=0.48, sn=0.7, ears="point", tail="bushy", earC=(225, 235, 250))),
    ("coruja_neve", lambda: bird((240, 245, 255), (255, 185, 50), (215, 230, 250), tufts=True, disc=True)),
    ("lobo_glacial", lambda: quad((225, 240, 255), (110, 190, 255), Z, L=1.45, W=0.6, H=0.55, legH=1.15, legR=0.22, hd=0.5, sn=0.8, ears="point", tail="bushy", spikes=4, fangs=True)),
    ("urso_polar", lambda: quad((245, 248, 255), (140, 220, 255), (225, 230, 240), L=1.4, W=0.95, H=0.85, legH=0.95, legR=0.35, hd=0.6, sn=0.45, ears="round", tail="puff")),
    ("mamute", lambda: quad((130, 90, 70), (170, 230, 255), (100, 70, 55), L=1.5, W=1.0, H=0.95, legH=1.3, legR=0.4, hd=0.75, sn=0.2, ears="big", horn="tusk", trunk=True, mane=(95, 62, 48), tail="short")),
    ("salamandra", lambda: quad((45, 35, 40), (255, 120, 30), (70, 55, 60), L=1.6, W=0.6, H=0.4, legH=0.4, legR=0.17, hd=0.45, sn=0.4, ears=None, tail="croc", spots=(255, 120, 30))),
    ("lesma_magma", lambda: lesma((255, 175, 40), (255, 90, 20), (255, 215, 90))),
    ("cao_infernal", lambda: quad((38, 30, 34), (255, 100, 20), (90, 60, 60), L=1.35, W=0.6, H=0.55, legH=1.05, legR=0.23, hd=0.5, sn=0.7, ears="point", horn="horns", tail="flame", lava=(255, 120, 30), fangs=True)),
    ("golem_magma", lambda: golem((70, 60, 60), (255, 110, 20), (95, 82, 80))),
    ("crocodilo_lava", lambda: quad((200, 70, 30), (255, 170, 40), (255, 150, 70), L=1.7, W=0.75, H=0.42, legH=0.45, legR=0.2, hd=0.45, sn=1.3, ears=None, tail="croc", spikes=6, fangs=True, lava=(255, 190, 60))),
    ("fenix", lambda: bird((255, 90, 30), (255, 215, 60), (255, 170, 60), crest=3, fan=(255, 200, 60), flames=(255, 220, 80), spread=(255, 120, 40))),
    ("serpente_magma", lambda: serpent((52, 36, 36), (255, 100, 20), (120, 70, 50), frill=(255, 100, 20), bands=(255, 110, 30))),
    ("slime_estelar", lambda: slime((90, 140, 255), (255, 225, 60), (150, 190, 255))),
    ("coelho_lunar", lambda: quad((235, 225, 255), (255, 170, 220), Z, L=0.95, W=0.62, H=0.6, legH=0.55, hd=0.55, sn=0.3, ears="long", tail="puff", stars=(255, 240, 150))),
    ("coruja_astral", lambda: bird((200, 180, 255), (90, 220, 255), Z, tufts=True, disc=True, stars=(255, 240, 150))),
    ("gato_cosmico", lambda: quad((25, 30, 80), (80, 220, 255), (120, 90, 200), L=1.1, W=0.55, H=0.5, legH=0.85, legR=0.2, hd=0.55, sn=0.25, ears="point", tail="long", stars=(120, 240, 255), earC=(45, 50, 110))),
    ("unicornio", lambda: quad(Z, (255, 130, 230), (230, 235, 255), L=1.35, W=0.62, H=0.62, legH=1.5, legR=0.23, hd=0.5, sn=0.65, neck=0.7, ears="point", horn="uni", mane=(255, 150, 230), tail="mane", hoof=(255, 210, 120))),
    ("serpente_nebulosa", lambda: serpent((90, 70, 200), (90, 240, 255), (240, 140, 220), frill=(240, 140, 220), bands=(90, 240, 255))),
    ("pegaso_galactico", lambda: quad(Z, (170, 110, 255), (225, 220, 255), L=1.4, W=0.62, H=0.62, legH=1.5, legR=0.23, hd=0.5, sn=0.65, neck=0.7, ears="point", mane=(170, 110, 255), tail="mane", wings=(230, 225, 255), stars=(190, 150, 255), hoof=(170, 110, 255))),
]


def grifo():
    quad((150, 100, 55), (255, 200, 50), (235, 220, 190), L=1.35, W=0.68, H=0.62, legH=1.1, legR=0.25, hd=0.5, sn=0.0, neck=0.5,
         ears="point", earC=Z, tail="tuft", wings=(240, 235, 220), hoof=(255, 200, 50))
    # cabeça de águia por cima
    hz, hy = -1.35 - 0.1 - 0.25, 1.1 + 0.62 * 0.55 + 0.5 + 0.62 * 0.55
    B((0, hy, hz), (0.55, 0.5, 0.55), Z)
    C((0, hy, hz - 0.5), (0, hy - 0.4, hz - 1.0), 0.25, 0.04, (255, 200, 50))
    eyes(0.55, hy + 0.12, hz - 0.2, 1.0, side=True)

CREATURES = MORE + CREATURES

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
BBOX = {}
for idx, (key, fn) in enumerate(CREATURES):
    if ONLY and key not in ONLY:
        continue
    # cada criatura fica com ~VOXH cubinhos de altura (estilo pixel)
    V = V0
    SHAPES.clear()
    fn()
    H = max(sh.hi.y for sh in SHAPES) - min(0.0, min(sh.lo.y for sh in SHAPES))
    V = H / VOXH
    SHAPES.clear()
    fn()
    grid = {}  # cell -> (part, colorindex)
    for s in SHAPES:
        i0, j0, k0 = (math.floor(v / V) for v in s.lo)
        i1, j1, k1 = (math.ceil(v / V) for v in s.hi)
        hits = [(i, j, k) for i in range(i0, i1 + 1) for j in range(j0, j1 + 1) for k in range(k0, k1 + 1)
                if s.inside(Vector(((i + 0.5) * V, (j + 0.5) * V, (k + 0.5) * V)))]
        if not hits:
            # peça fina demais para o cubinho: vale qualquer pedaço dentro da célula
            SUB = [(x, y, z) for x in (0.15, 0.5, 0.85) for y in (0.15, 0.5, 0.85) for z in (0.15, 0.5, 0.85)]
            hits = [(i, j, k) for i in range(i0, i1 + 1) for j in range(j0, j1 + 1) for k in range(k0, k1 + 1)
                    if any(s.inside(Vector(((i + x) * V, (j + y) * V, (k + z) * V))) for x, y, z in SUB)]
        for (i, j, k) in hits:
            if True:
                if True:
                        cc = s.color
                        if s.noise:
                            r = h3(i, j, k)
                            f = 0.86 if r < 0.25 else 1.12 if r > 0.75 else 1.0
                            cc = tuple(v * f for v in cc)
                        # tons: lado (normal), topo (+claro), baixo (+escuro)
                        grid[(i, j, k)] = (s.part, (col_index(cc), col_index(tuple(v * 1.1 for v in cc)), col_index(tuple(v * 0.85 for v in cc))))
    # limpeza da escadinha: tira cubos soltos (só encostam pela quina) e tapa buracos de 1 cubo
    N6 = ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))
    for cell in [c for c in grid if not any((c[0] + d[0], c[1] + d[1], c[2] + d[2]) in grid for d in N6)]:
        del grid[cell]
    holes = {}
    for c in grid:
        for d in N6:
            n = (c[0] + d[0], c[1] + d[1], c[2] + d[2])
            if n not in grid:
                holes[n] = holes.get(n, 0) + 1
    for n, cnt in holes.items():
        if cnt >= 5:
            for d in N6:
                m = (n[0] + d[0], n[1] + d[1], n[2] + d[2])
                if m in grid:
                    grid[n] = grid[m]
                    break
    ks = list(grid)
    BBOX[key] = (min(c[1] for c in ks) * V, max(c[1] for c in ks) * V)
    parts = {}
    for cell, (part, ci) in grid.items():
        parts.setdefault(part, {})[cell] = ci
    for part, cells in parts.items():
        meshes.append((f"{key}__{part}", idx * 14.0, cells, V))
    print(key, {p: len(c) for p, c in parts.items()})

# ---------------- textura e malhas ----------------
PW = len(COLORS)
# cada cor vira um quadradinho 8x8 com uma borda mais escura (para ver cada cubo)
TS, COLS = 8, 32
ROWS = (PW + COLS - 1) // COLS
TW, TH = COLS * TS, ROWS * TS
img = bpy.data.images.new("voxel_palette", width=TW, height=TH)
px = [0.0] * (TW * TH * 4)
for ci, c in enumerate(COLORS):
    cx, cy = (ci % COLS) * TS, (ci // COLS) * TS
    for y in range(TS):
        for x in range(TS):
            edge = x == 0 or y == 0 or x == TS - 1 or y == TS - 1
            f = (0.78 if edge else 1.0) / 255
            o = ((cy + y) * TW + cx + x) * 4
            px[o:o + 4] = [c[0] * f, c[1] * f, c[2] * f, 1.0]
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
for name, ox, cells, VM in meshes:
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    vcache = {}

    def vert(i, j, k):
        key = (i, j, k)
        v = vcache.get(key)
        if v is None:
            # rig -> Blender, virado 180° (o importador do Studio vira de volta)
            v = bm.verts.new((ox - i * VM, k * VM, j * VM))
            vcache[key] = v
        return v

    for (i, j, k), tones in cells.items():
        for (dx, dy, dz), corners in DIRS:
            if (i + dx, j + dy, k + dz) in cells:
                continue
            ci = tones[1] if dy > 0 else tones[2] if dy < 0 else tones[0]
            u0, v0 = (ci % COLS) * TS / TW, (ci // COLS) * TS / TH
            u1, v1 = u0 + TS / TW, v0 + TS / TH
            f = bm.faces.new([vert(i + a, j + b, k + c) for a, b, c in corners])
            for lp, (uu, vv) in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                lp[uv].uv = (uu, vv)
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
bpy.ops.mesh.primitive_plane_add(size=1400, location=(250, 0, 0))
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
    y0, y1 = BBOX[key]
    h = max(1.5, y1 - y0)
    target = Vector((idx * 14.0, 0, (y0 + y1) / 2))
    cam.location = target + cam_off * (h / 5.0)
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, f"{key}.png")
    bpy.ops.render.render(write_still=True)
print("DONE")
