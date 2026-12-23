# Converte 3 modelos baixados (Blend Swap) para o jogo, mantendo a forma original:
#   trex.glb  -> ReplicatedStorage/PetMeshes   (peças trex__Body, trex__LegL/R, trex__ArmL/R, trex__Tail)
#   natal.glb -> ReplicatedStorage/DecorMeshes (natal_arvore__Body/Glow_*, natal_boneco__Body)
# Cores: cada material vira um quadradinho de uma paleta (uma textura só por peça).
# Uso: blender -b -P natal_trex_blender.py -- <pasta_trex> <pasta_arvore> <pasta_boneco> <saida>
#   T-Rex   "Minecraft Tyrannosaurus Rig" de GreenPython (CC-BY 3.0, blendswap 76645)
#   Árvore  "Low Poly Xmas Tree" (CC0, blendswap 92341)
#   Boneco  "Lowpoly Snowman" (CC-BY 3.0, blendswap 93501)
import bpy, bmesh, sys, os, glob, math
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
TREX, ARV, BON, OUT = a[0], a[1], a[2], a[3]


def blend_in(folder):
    return glob.glob(os.path.join(folder, "*.blend"))[0]


def mat_color(m):
    if m is None:
        return (0.8, 0.8, 0.8)
    if m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                inp = n.inputs["Base Color"]
                if inp.is_linked:
                    src = inp.links[0].from_node
                    if src.type == "TEX_IMAGE" and src.image and src.image.size[0] > 0:
                        px = list(src.image.pixels[:])
                        n_ = len(px) // 4
                        step = max(1, n_ // 4000)
                        r = g = b = 0.0
                        k = 0
                        for i in range(0, n_, step):
                            r += px[i * 4]; g += px[i * 4 + 1]; b += px[i * 4 + 2]; k += 1
                        return (r / k, g / k, b / k)
                    if src.type == "RGB":
                        return tuple(src.outputs[0].default_value[:3])
                return tuple(inp.default_value[:3])
            if n.type in ("BSDF_DIFFUSE", "EMISSION"):
                return tuple(n.inputs[0].default_value[:3])
    return tuple(m.diffuse_color[:3])


def grab(objs, fix=None):
    """Junta os objetos (com modificadores e pose aplicados) em [(verts, faces, cores)]."""
    dg = bpy.context.evaluated_depsgraph_get()
    V, F, C = [], [], []
    for o in objs:
        eo = o.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(eo, depsgraph=dg)
        me.transform(o.matrix_world)
        mats = [s.material for s in o.material_slots]
        cols = [(fix(o, m) if fix else None) or mat_color(m) for m in mats] or [mat_color(None)]
        base = len(V)
        V += [v.co.copy() for v in me.vertices]
        for p in me.polygons:
            F.append([base + i for i in p.vertices])
            C.append(cols[min(p.material_index, len(cols) - 1)])
        bpy.data.meshes.remove(me)
    return V, F, C


def reset():
    bpy.ops.wm.read_homefile(use_empty=True)


# ---------------- leitura dos três modelos ----------------
groups = {}  # nome da peça -> (V, F, C)

# T-Rex: pernas (Armature.001/.002), braços, cauda (Bone.006/.007) e o resto é o corpo
bpy.ops.wm.open_mainfile(filepath=blend_in(TREX), load_ui=False, use_scripts=False)
sc = bpy.context.scene
rex = {"Body": [], "LegA": [], "LegB": [], "ArmA": [], "ArmB": [], "Tail": []}
for o in sc.objects:
    if o.type != "MESH" or o.hide_render or not o.parent or o.parent.type != "ARMATURE":
        continue
    arm, bone = o.parent.name, o.parent_bone
    if arm == "Armature.001":
        rex["LegA"].append(o)
    elif arm == "Armature.002":
        rex["LegB"].append(o)
    elif o.name == "Cube.091":
        rex["ArmA"].append(o)
    elif o.name == "Cube.025":
        rex["ArmB"].append(o)
    elif bone in ("Bone.006", "Bone.007"):
        rex["Tail"].append(o)
    else:
        rex["Body"].append(o)


def rex_fix(o, m):
    # olhos (plano com textura): preto com brilho branco ficaria borrado na média -> preto
    if m and m.name == "Material.004":
        return (0.02, 0.02, 0.02)
    return None


trex = {k: grab(v, rex_fix) for k, v in rex.items()}

# Árvore: pinheiro + canteiro + presentes no corpo; bolinhas e estrela viram neon por cor
bpy.ops.wm.open_mainfile(filepath=blend_in(ARV), load_ui=False, use_scripts=False)
sc = bpy.context.scene
arv = {"Body": [], "Glow_Red": [], "Glow_Yellow": [], "Glow_Blue": [], "Glow_Star": []}
for o in sc.objects:
    if o.type != "MESH" or o.hide_render:
        continue
    mn = o.material_slots[0].material.name if o.material_slots and o.material_slots[0].material else ""
    if o.name.startswith("Decor"):
        arv["Glow_" + {"RedMT": "Red", "YellowMT": "Yellow", "BlueMT": "Blue"}.get(mn, "Red")].append(o)
    elif o.name == "ChristmasStar":
        arv["Glow_Star"].append(o)
    else:
        arv["Body"].append(o)
arvore = {k: grab(v) for k, v in arv.items() if v}

# Boneco de neve: só o que está preso ao "Snowman" (+ a boca, que é uma curva solta)
bpy.ops.wm.open_mainfile(filepath=blend_in(BON), load_ui=False, use_scripts=False)
sc = bpy.context.scene
bon = [o for o in sc.objects if o.parent and o.parent.name == "Snowman" and o.type in ("MESH", "CURVE")]
bon += [o for o in sc.objects if o.type == "CURVE" and o not in bon]
boneco = {"Body": grab(bon)}

reset()

# ---------------- paleta e montagem ----------------
CELL = 8
colors = []


def cidx(c):
    key = tuple(round(x, 3) for x in c)
    if key not in colors:
        colors.append(key)
    return colors.index(key)


for g in (trex, arvore, boneco):
    for V, F, C in g.values():
        for c in C:
            cidx(c)
N = len(colors)
COLS = 8
ROWS = (N + COLS - 1) // COLS
TW, TH = COLS * CELL, max(1, ROWS) * CELL
img = bpy.data.images.new("paleta_natal_trex", width=TW, height=TH)
px = [0.0] * (TW * TH * 4)
for i, c in enumerate(colors):
    cx, cy = (i % COLS) * CELL, (i // COLS) * CELL
    for y in range(cy, cy + CELL):
        for x in range(cx, cx + CELL):
            j = (y * TW + x) * 4
            px[j:j + 4] = [c[0], c[1], c[2], 1.0]
img.pixels = px
img.filepath_raw = os.path.join(OUT, "paleta_natal_trex.png")
img.file_format = "PNG"
img.save()
img.pack()

MAT = bpy.data.materials.new("paleta")
MAT.use_nodes = True
bsdf = MAT.node_tree.nodes["Principled BSDF"]
tex = MAT.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = img
tex.interpolation = "Closest"
MAT.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.8


def bounds(g):
    mn = Vector((1e9,) * 3); mx = -mn
    for V, F, C in g.values():
        for v in V:
            mn = Vector(map(min, mn, v)); mx = Vector(map(max, mx, v))
    return mn, mx


def build(g, prefix, height, yaw):
    """Põe os pés em z = 0, centro em x/y = 0, frente para -y (frente dos pets e enfeites: -y) e altura pedida."""
    mn, mx = bounds(g)
    ctr = Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
    s = height / (mx.z - mn.z)
    M = Matrix.Scale(s, 4) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Translation(-ctr)
    objs = []
    for name, (V, F, C) in g.items():
        me = bpy.data.meshes.new(f"{prefix}__{name}")
        bm = bmesh.new()
        bv = [bm.verts.new(M @ v) for v in V]
        uv = bm.loops.layers.uv.new("UVMap")
        for f, c in zip(F, C):
            try:
                face = bm.faces.new([bv[i] for i in f])
            except ValueError:
                continue
            i = cidx(c)
            u = ((i % COLS) * CELL + CELL / 2) / TW
            w = ((i // COLS) * CELL + CELL / 2) / TH
            for l in face.loops:
                l[uv].uv = (u, w)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bm.normal_update()
        bm.to_mesh(me)
        bm.free()
        me.materials.append(MAT)
        o = bpy.data.objects.new(me.name, me)
        bpy.context.scene.collection.objects.link(o)
        objs.append(o)
        print("PART", me.name, len(me.polygons), "faces")
    return objs


def export(objs, fname):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, fname), export_format="GLB", use_selection=True, export_apply=True)


# T-Rex: a cabeça já olha para -y, a frente dos pets (creatures_voxel). Pernas/braços ganham L/R pelo lado.
rx = build(trex, "trex", 12.0, 0)
for o in rx:
    for k in ("LegA", "LegB", "ArmA", "ArmB"):
        if o.name.endswith("__" + k):
            xs = sum(v.co.x for v in o.data.vertices) / max(1, len(o.data.vertices))
            nm = o.name.replace("__" + k, "__" + k[:3] + ("L" if xs < 0 else "R"))
            o.name = o.data.name = nm
export(rx, "trex.glb")
for o in rx:
    bpy.data.objects.remove(o)

na = build(arvore, "natal_arvore", 30.0, 0)
nb = build(boneco, "natal_boneco", 7.0, 0)
for o in nb:
    o.location.x += 12  # só para não sobrepor na pré-visualização
export(na + nb, "natal.glb")
print("OK cores", N)
