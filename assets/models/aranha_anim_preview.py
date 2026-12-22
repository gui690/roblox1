# prévia da marcha do cliente (SpiderClient.luau): pés plantados, passos em arco, IK de 2 ossos
import bpy, sys, os, math
from mathutils import Vector, Matrix
GLB, OUT = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=GLB)
sc = bpy.context.scene
objs = [o for o in sc.objects if o.type == "MESH"]
for o in objs:
    o.parent = None
C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))); Ci = C.inverted()
rest = {o.name: Ci @ o.matrix_world for o in objs}  # em coordenadas do rig
V = Vector
LEGS = {"legL1": (V((-1.28, 5.01, -3.08)), V((-6.48, 7.64, -6.57)), V((-12.73, 0.01, -11.16))),
        "legL2": (V((-1.32, 5.07, -2.03)), V((-7.30, 7.59, -3.07)), V((-15.01, 0.05, -4.64))),
        "legL3": (V((-1.27, 5.22, -1.04)), V((-7.47, 7.44, 0.25)), V((-14.88, 0.05, 1.69))),
        "legL4": (V((-1.26, 5.26, 0.05)), V((-6.60, 7.47, 3.41)), V((-12.91, 0.05, 7.44))),
        "legR1": (V((1.31, 5.06, -2.95)), V((6.49, 7.63, -6.55)), V((12.75, 0.91, -10.96))),
        "legR2": (V((1.31, 5.09, -2.02)), V((7.30, 7.61, -3.05)), V((15.01, 0.15, -4.72))),
        "legR3": (V((1.23, 5.09, -1.06)), V((7.40, 7.43, 0.30)), V((14.91, 0.14, 1.61))),
        "legR4": (V((1.20, 5.26, -0.04)), V((6.60, 7.46, 3.40)), V((12.93, 0.09, 7.45)))}
GROUP = {"legL1": 0, "legR2": 0, "legL3": 0, "legR4": 0, "legR1": 1, "legL2": 1, "legR3": 1, "legL4": 1}
UP = V((0, 1, 0))
def lookAt(p, t, up):
    look = (t - p).normalized(); right = look.cross(up).normalized(); u = right.cross(look)
    M = Matrix.Identity(4)
    for i in range(3):
        M[i][0], M[i][1], M[i][2], M[i][3] = right[i], u[i], -look[i], p[i]
    return M
def T(v): return Matrix.Translation(v)
def rotY(a):  # Roblox CFrame.Angles(0,a,0)
    return Matrix.Rotation(a, 4, "Y")
def rotX(a): return Matrix.Rotation(a, 4, "X")
legs = {}
for n, (h, k, f) in LEGS.items():
    legs[n] = dict(h=h, f=f, l1=(k - h).length, l2=(f - k).length, fA=lookAt(h, k, UP), fB=lookAt(k, f, UP),
                   g=GROUP[n], num=int(n[4]), side=-1 if n[3] == "L" else 1, reach=V((f.x - h.x, 0, f.z - h.z)).length,
                   planted=V((f.x, 0, f.z)), stepping=False, t=0)
kinds = {}
for o in objs:
    nm = o.name.replace("Lava_", "")
    leg = nm[:5] if nm.startswith("leg") else None
    if leg:
        L = legs[leg]; seg = nm[6]
        kinds[o.name] = ("leg", L, seg, (L["fA"] if seg == "A" else L["fB"]).inverted() @ rest[o.name])
    elif "arm" in o.name:
        kinds[o.name] = ("fang", o.name, rest[o.name])
    else:
        kinds[o.name] = ("body", rest[o.name])
def solve(hip, foot, l1, l2, up):
    d = foot - hip; dist = d.length; dh = d / dist
    dist = max(abs(l1 - l2) + 0.05, min(dist, l1 + l2 - 0.05))
    p = up - dh * up.dot(dh); p.normalize()
    ca = max(-1, min(1, (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist))); sa = math.sqrt(1 - ca * ca)
    return hip + (dh * ca + p * sa) * l1, hip + dh * dist
def smooth(a): a = max(0, min(1, a)); return a * a * (3 - 2 * a)
st = dict(bob=0, t=0)
def frame(root, vel, dt, raise_=0.0, lean=0.0, grab=0.0, victim=None):
    st["t"] += dt
    st["bob"] += (0 - st["bob"]) * (1 - math.exp(-9 * dt))
    speed = vel.length
    lv = root.inverted().to_3x3() @ vel
    hinge = T(V((0, 5.5, 2.5)))
    tilt = rotX(max(-0.09, min(0.09, lv.z * 0.004))) @ Matrix.Rotation(max(-0.09, min(0.09, -lv.x * 0.004)), 4, "Z")
    body = root @ T(V((0, st["bob"], 0))) @ hinge @ rotX(lean) @ tilt @ hinge.inverted()
    up = (body.to_3x3() @ UP).normalized()
    stepTime = max(0.13, min(0.26, 0.26 - speed * 0.004))
    busy = {0: 0, 1: 0}
    for L in legs.values():
        if L["stepping"]: busy[L["g"]] += 1
    air = max(0, min(1, raise_ / 2.2)); feet = {}
    for n, L in legs.items():
        home = body @ L["f"]; home.y = 0
        sd = 0.3 * L["reach"]
        if not L["stepping"]:
            off = (L["planted"] - home).length
            if off > sd and (busy[1 - L["g"]] == 0 or off > sd * 2.2):
                lead = vel * (stepTime + 0.09)
                if lead.length > L["reach"] * 0.6: lead = lead.normalized() * L["reach"] * 0.6
                L["from"] = L["planted"].copy(); L["to"] = home + lead; L["to"].y = 0; L["t"] = 0; L["stepping"] = True; busy[L["g"]] += 1
        if L["stepping"]:
            L["t"] += dt / stepTime; k = min(L["t"], 1)
            foot = L["from"].lerp(L["to"], smooth(k)) + up * (0.25 * L["reach"] * 0.55) * math.sin(math.pi * k)
            if L["t"] >= 1: L["stepping"] = False; L["planted"] = L["to"]; st["bob"] -= 0.05; foot = L["planted"]
        else:
            foot = L["planted"]
        lift = air if L["num"] == 1 else (air * 0.35 if L["num"] == 2 else 0)
        if lift > 0.01:
            foot = foot.lerp(body @ V((L["f"].x * 0.55, 10.0, L["f"].z - 3)), lift)
        if L["num"] == 1 and grab > 0.01:
            hold = victim + (body.to_3x3() @ V((1, 0, 0))) * L["side"] * 1.6 if victim else body @ V((L["side"] * 2.5, 5.6, -6.8))
            foot = foot.lerp(hold, grab)
        feet[n] = foot
    sol = {}
    for o in objs:
        kd = kinds[o.name]
        if kd[0] == "leg":
            L, seg, rel = kd[1], kd[2], kd[3]
            n = [k for k, v in legs.items() if v is L][0]
            if n not in sol:
                hip = body @ L["h"]; knee, ft = solve(hip, feet[n], L["l1"], L["l2"], up); sol[n] = (hip, knee, ft)
            h, k, f = sol[n]
            M = (lookAt(h, k, up) if seg == "A" else lookAt(k, f, up)) @ rel
        elif kd[0] == "fang":
            M = body @ kd[2]
        else:
            M = body @ kd[1]
        o.matrix_world = C @ M
# cena
bpy.ops.mesh.primitive_plane_add(size=600)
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
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 26
dt = 1 / 15; k = 0; SPEED = 10
pos = V((0, 0, 0)); yaw = 0.0
clips = [("FRENTE", V((0, 0, -1)), 0, 22), ("DIREITA", V((1, 0, 0)), 0, 22), ("TRAS", V((0, 0, 1)), 0, 22),
         ("ESQUERDA", V((-1, 0, 0)), 0, 22), ("VIRANDO", V((0, 0, 0)), 1.6, 26), ("ATAQUE", V((0, 0, 0)), 0, 26)]
for name, d, turn, n in clips:
    for f in range(n):
        raise_ = lean = grab = 0.0
        vel = V((0, 0, 0))
        if name == "ATAQUE":
            a = f / n; raise_ = 3 * min(1, a * 2.5) if a < 0.6 else 1.2; lean = 0.35 * min(1, a * 2.5); grab = max(0, (a - 0.55) * 3)
        elif turn:
            yaw += turn * dt
        else:
            root0 = T(pos) @ rotY(yaw); vel = (root0.to_3x3() @ d) * SPEED; pos = pos + vel * dt
        root = T(pos) @ rotY(yaw)
        victim = (root @ V((0, 5.6, -9))) if name == "ATAQUE" else None
        frame(root, vel, dt, raise_, lean, grab, victim)
        c = C @ (root @ V((30, 26, -34))); tgt = C @ (root @ V((0, 4, 0)))
        cam.location = c; cam.rotation_euler = (tgt - c).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, f"f_{k:03d}_{name}.png"); k += 1
        bpy.ops.render.render(write_still=True)
print("DONE", k)
