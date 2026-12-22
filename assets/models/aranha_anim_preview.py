# prévia do andar da aranha (mesma lógica de spiderPose no BossService)
import bpy, sys, os, math
from mathutils import Vector, Matrix, Quaternion
GLB, OUT = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=GLB)
sc = bpy.context.scene
objs = [o for o in sc.objects if o.type == "MESH"]
for o in objs:
    o.parent = None
rest = {o.name: o.matrix_world.copy() for o in objs}
LEGS = {"legL1": ((-1.0, 5.5, -2.9), (-12.7, 0, -11.2)), "legL2": ((-1.0, 5.3, -2.0), (-15.0, 0, -4.6)),
        "legL3": ((-1.0, 5.5, -1.1), (-14.9, 0, 1.7)), "legL4": ((-1.0, 5.5, -0.6), (-12.9, 0, 7.4)),
        "legR1": ((1.0, 5.5, -2.9), (12.7, 0, -11.0)), "legR2": ((1.0, 5.3, -2.0), (15.0, 0, -4.7)),
        "legR3": ((1.0, 5.5, -1.1), (14.9, 0, 1.6)), "legR4": ((1.0, 5.5, -0.6), (12.9, 0, 7.4))}
PH = {"legL1": 0, "legL2": math.pi, "legL3": 0, "legL4": math.pi, "legR1": math.pi, "legR2": 0, "legR3": math.pi, "legR4": 0}
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # rig -> blender
Ci = C.inverted()
UP = Vector((0, 1, 0))
def rot(axis, ang):
    return Matrix.Rotation(-ang, 4, Vector(axis))  # Roblox gira no sentido oposto (mão esquerda)
def T(v):
    return Matrix.Translation(Vector(v))
def group(name):
    for g in LEGS:
        if g in name:
            return g
    return "body"
mat_body = None
def pose(t, ph, dirv, w, turn, pos, yaw):
    amount = max(w, abs(turn))
    bob = abs(math.sin(ph)) * 0.35 * amount
    tilt = rot((1, 0, 0), -dirv.z * 0.06 * w) @ rot((0, 0, 1), -dirv.x * 0.08 * w)
    hinge = T((0, 5.5, 2.5))
    root = T(pos) @ rot(UP, yaw)
    sb = root @ T((0, bob, 0)) @ hinge @ tilt @ hinge.inverted()
    piv = {"body": sb}
    for n, (j, tip) in LEGS.items():
        j, tip = Vector(j), Vector(tip)
        r = Vector((tip.x - j.x, 0, tip.z - j.z)); L = r.length; rh = r / L
        tan = UP.cross(rh)
        # o eixo vertical do Roblox gira ao contrário do mathutils: usamos o mesmo sinal da conta em Luau
        tan = -tan
        num = int(n[4]); p = ph + PH[n] + num * 0.35
        c = math.sin(p); lift = max(0, math.cos(p)) * 0.38 * amount
        D = (dirv * w * 2.2 + tan * turn * 2.0) * c
        yw = D.dot(tan) / L; reach = D.dot(rh) / L
        axis = -rh.cross(UP)
        R = rot(UP, yw) @ rot(axis, lift - reach * 0.9)
        piv[n] = sb @ T(j) @ R @ T(-j)
    for o in objs:
        M = piv[group(o.name)]
        o.matrix_world = C @ M @ Ci @ rest[o.name]
# cena
bpy.ops.mesh.primitive_plane_add(size=400)
g = bpy.context.active_object; gm = bpy.data.materials.new("g"); g.data.materials.append(gm)
gm.diffuse_color = (0.25, 0.22, 0.3, 1)
for o in objs:
    if o.name.startswith(("Glow", "Lava")):
        for s in o.material_slots:
            pass
sc.render.engine = "CYCLES"; sc.cycles.samples = 6; sc.cycles.use_denoising = True
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.32, 0.42, 1)
bpy.ops.object.light_add(type="SUN"); bpy.context.active_object.rotation_euler = (0.7, 0.2, 0.8); bpy.context.active_object.data.energy = 3
for o in objs:
    if o.name.startswith(("Glow", "Lava")):
        m = bpy.data.materials.new("e"); m.use_nodes = True; bs = m.node_tree.nodes["Principled BSDF"]
        bs.inputs["Emission Color"].default_value = (0.8, 0.3, 1, 1); bs.inputs["Emission Strength"].default_value = 3
        o.data.materials.clear(); o.data.materials.append(m)
sc.render.resolution_x, sc.render.resolution_y = 400, 300
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 30
cam.location = Vector((38, -38, 30)); cam.rotation_euler = (Vector((0, 0, 4)) - cam.location).to_track_quat("-Z", "Y").to_euler()
clips = [("frente", Vector((0, 0, -1)), 0), ("direita", Vector((1, 0, 0)), 0), ("tras", Vector((0, 0, 1)), 0),
         ("esquerda", Vector((-1, 0, 0)), 0), ("vira", Vector((0, 0, 0)), 1)]
N = int(os.environ.get("N", "14")); k = 0
for name, dirv, turn in clips:
    pos = Vector((0, 0, 0)); yaw = 0.0; ph = 0.0
    for f in range(N):
        t = f / 12
        ph += 0.55
        if turn:
            yaw += 0.12
        else:
            pos += dirv * 0.55
        pose(t, ph, dirv, 0 if turn else 1, turn, pos, yaw)
        sc.render.filepath = os.path.join(OUT, f"f_{k:03d}_{name}.png"); k += 1
        bpy.ops.render.render(write_still=True)
print("DONE", k)
