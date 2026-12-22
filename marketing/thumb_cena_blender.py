import bpy, bmesh, sys, math, random
from mathutils import Vector, Euler
A = sys.argv[sys.argv.index("--")+1:]; MODE, OUT, W, H = A[0], A[1], int(A[2]), int(A[3])
D = "/tmp/claude-0/s/915709249814/scratchpad/rb/"
GLB = "/tmp/claude-0/s/915709249814/scratchpad/out_aranha2/aranha.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene; random.seed(4)
def mat(name, col, em=0, rough=0.45, emcol=None):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough
    if em: b.inputs["Emission Color"].default_value = (*(emcol or col), 1); b.inputs["Emission Strength"].default_value = em
    return m
def setp(o, parent):
    bpy.context.view_layer.update(); o.parent = parent; o.matrix_parent_inverse = parent.matrix_world.inverted()
def box(sz, loc, m, parent=None, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot); o = bpy.context.active_object
    o.scale = sz; bpy.ops.object.transform_apply(scale=True)
    bev = o.modifiers.new("b", "BEVEL"); bev.width = min(sz)*0.06; bev.segments = 2
    o.data.materials.append(m)
    if parent: setp(o, parent)
    return o
def empty(loc, parent=None):
    e = bpy.data.objects.new("e", None); sc.collection.objects.link(e); e.location = loc
    if parent: setp(e, parent)
    bpy.context.view_layer.update(); return e
SKIN = mat("skin", (1.0, 0.72, 0.5)); HAIR = mat("hair", (0.95, 0.35, 0.05))
SHIRT = mat("shirt", (0.85, 0.08, 0.08)); SHIRT2 = mat("shirt2", (0.12, 0.12, 0.14))
PANTS = mat("pants", (0.1, 0.22, 0.55)); SHOE = mat("shoe", (0.95, 0.95, 0.95))
def face_plane(head, img, size):
    bpy.ops.mesh.primitive_plane_add(size=size*0.98, location=(0,0,0)); p = bpy.context.active_object
    p.rotation_euler = (math.pi/2, 0, 0); p.location = head.location + Vector((0, -size/2 - 0.012, 0))
    m = bpy.data.materials.new("face"); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(D + img)
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"]); nt.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
    m.blend_method = "BLEND" if hasattr(m, "blend_method") else None
    p.data.materials.append(m); setp(p, head)
def avatar(loc, yaw, pose="swing", face="face.png", sc_=1.0):
    root = empty(Vector((0, 0, 0)))
    hipL = empty(Vector((-0.5, 0, 2)), root); hipR = empty(Vector((0.5, 0, 2)), root)
    box((0.95, 1, 2), (-0.5, 0, 1), PANTS, hipL); box((0.95, 1, 2), (0.5, 0, 1), PANTS, hipR)
    box((0.97, 1.15, 0.35), (-0.5, -0.08, 0.17), SHOE, hipL); box((0.97, 1.15, 0.35), (0.5, -0.08, 0.17), SHOE, hipR)
    torso = empty(Vector((0, 0, 2)), root)
    box((2, 1, 2), (0, 0, 3), SHIRT, torso); box((0.5, 1.02, 2), (0, 0, 3), SHIRT2, torso)
    head = box((1.25, 1.25, 1.25), (0, 0, 4.68), SKIN, torso)
    BLK = mat("blk", (0.02, 0.02, 0.03)); WHT = mat("wht", (1, 1, 1)); RED = mat("red", (0.8, 0.1, 0.15))
    fy = -0.66
    if face == "face.png":
        for x in (-0.27, 0.27):
            box((0.17, 0.06, 0.3), (x, fy, 4.8), BLK, head); box((0.07, 0.07, 0.08), (x - 0.03, fy - 0.01, 4.88), WHT, head)
            box((0.32, 0.06, 0.07), (x + (0.03 if x < 0 else -0.03), fy, 5.03), BLK, head, rot=(0, math.radians(-14 if x < 0 else 14), 0))
        box((0.56, 0.06, 0.1), (0.0, fy, 4.42), BLK, head); box((0.1, 0.06, 0.16), (-0.3, fy, 4.48), BLK, head); box((0.1, 0.06, 0.16), (0.3, fy, 4.48), BLK, head)
    else:
        for x in (-0.28, 0.28):
            box((0.3, 0.05, 0.38), (x, fy, 4.82), WHT, head); box((0.13, 0.06, 0.16), (x, fy - 0.01, 4.8), BLK, head)
            box((0.32, 0.06, 0.07), (x, fy, 5.08), BLK, head, rot=(0, math.radians(18 if x < 0 else -18), 0))
        box((0.3, 0.06, 0.34), (0, fy, 4.38), BLK, head); box((0.18, 0.07, 0.12), (0, fy - 0.005, 4.29), RED, head)
    for (x, y, z, sx, sy, sz) in [(0, 0.1, 5.38, 1.45, 1.45, 0.35), (0, 0.55, 4.85, 1.45, 0.4, 1.2), (-0.65, 0.1, 4.95, 0.3, 1.3, 0.9), (0.65, 0.1, 4.95, 0.3, 1.3, 0.9), (0.2, -0.45, 5.25, 1.1, 0.5, 0.3)]:
        box((sx, sy, sz), (x, y, z), HAIR, head)
    shL = empty(Vector((-1.5, 0, 3.9)), torso); shR = empty(Vector((1.5, 0, 3.9)), torso)
    box((0.95, 1, 2), (-1.5, 0, 2.95), SHIRT, shL); box((0.95, 1, 2), (1.5, 0, 2.95), SHIRT, shR)
    box((0.9, 0.95, 0.5), (-1.5, 0, 2.15), SKIN, shL); box((0.9, 0.95, 0.5), (1.5, 0, 2.15), SKIN, shR)
    if pose == "swing":
        wood = mat("cabo", (0.45, 0.22, 0.08)); steel = mat("lamina", (0.3, 0.75, 1.0), em=1.5)
        gold = mat("ouro", (1, 0.75, 0.1), em=0.8)
        box((0.35, 0.35, 4.2), (1.5, -0.2, 2.2), wood, shR)
        box((0.3, 1.9, 1.5), (1.5, -1.05, 0.55), steel, shR); box((0.32, 0.6, 0.6), (1.5, -0.35, 0.55), gold, shR)
        shR.rotation_euler = (math.radians(-25), math.radians(-135), 0); shL.rotation_euler = (math.radians(-45), math.radians(25), 0)
        torso.rotation_euler = (0, math.radians(-6), math.radians(10)); hipL.rotation_euler = (math.radians(20), 0, 0); hipR.rotation_euler = (math.radians(-15), 0, 0)
    elif pose == "run":
        shR.rotation_euler = (math.radians(-70), 0, 0); shL.rotation_euler = (math.radians(60), 0, 0)
        hipL.rotation_euler = (math.radians(-45), 0, 0); hipR.rotation_euler = (math.radians(40), 0, 0)
        torso.rotation_euler = (math.radians(-10), 0, 0); loc = loc + Vector((0, 0, 0.4))
    elif pose == "hold":
        shR.rotation_euler = (0, math.radians(-150), 0); shL.rotation_euler = (0, math.radians(150), 0)
    root.location = loc; root.rotation_euler = (0, 0, yaw); root.scale = (sc_,)*3; bpy.context.view_layer.update()
    return root
def voxels(cells, mats, name):
    me = bpy.data.meshes.new(name); o = bpy.data.objects.new(name, me); sc.collection.objects.link(o)
    bm = bmesh.new()
    for m in mats: o.data.materials.append(m)
    for (x, y, z, mi, s) in cells:
        r = bmesh.ops.create_cube(bm, size=s); 
        for v in r["verts"]: v.co += Vector((x, y, z))
        for f in {f for v in r["verts"] for f in v.link_faces}: f.material_index = mi
    bm.to_mesh(me); bm.free(); return o
def tree(loc, R=4.2, top=9, rainbow=False):
    trunk = mat("tronco", (0.55, 0.28, 0.1)); cells = []
    if rainbow:
        greens = [mat(f"r{i}", c, em=0.35) for i, c in enumerate([(1,0.1,0.1),(1,0.5,0),(1,0.9,0.05),(0.1,0.9,0.2),(0.1,0.5,1),(0.6,0.15,1)])]
    else:
        greens = [mat(f"g{i}", c) for i, c in enumerate([(0.15, 0.6, 0.05), (0.25, 0.75, 0.08), (0.4, 0.85, 0.15), (0.1, 0.45, 0.05)])]
    for z in range(0, top):
        for x in (-0.5, 0.5):
            for y in (-0.5, 0.5): cells.append((loc[0]+x, loc[1]+y, z+0.5, 0, 1))
    for (x, y) in [(-1.5, 0), (1.5, 0), (0, -1.5), (0, 1.5)]: cells.append((loc[0]+x, loc[1]+y, 0.5, 0, 1))
    tr = voxels(cells, [trunk], "tronco"); cells = []
    for x in range(-6, 7):
        for y in range(-6, 7):
            for z in range(-5, 6):
                if (x/R)**2 + (y/R)**2 + (z/(R*0.8))**2 < 1 + random.uniform(-0.15, 0.15):
                    mi = (z + 5) % 6 if rainbow else random.randrange(4)
                    cells.append((loc[0]+x, loc[1]+y, top+2+z, mi, 1))
    voxels(cells, greens, "copa")
def egg(loc, s=2.4, nest=True):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=s, location=loc); e = bpy.context.active_object
    e.scale = (1, 1, 1.3); bpy.ops.object.shade_smooth()
    m = bpy.data.materials.new("ovo"); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord"); sep = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(tc.outputs["Object"], sep.inputs[0])
    mth = nt.nodes.new("ShaderNodeMath"); mth.operation = "MULTIPLY"; mth.inputs[1].default_value = 0.22
    nt.links.new(sep.outputs["Z"], mth.inputs[0])
    ramp = nt.nodes.new("ShaderNodeValToRGB"); cr = ramp.color_ramp; cr.interpolation = "CONSTANT"
    cols = [(1,0.1,0.15),(1,0.5,0),(1,0.92,0.1),(0.1,0.9,0.3),(0.1,0.55,1),(0.65,0.2,1)]
    cr.elements[0].color = (*cols[0], 1); cr.elements[1].position = 1/6; cr.elements[1].color = (*cols[1], 1)
    for i in range(2, 6): el = cr.elements.new(i/6); el.color = (*cols[i], 1)
    add = nt.nodes.new("ShaderNodeMath"); add.operation = "ADD"; add.inputs[1].default_value = 0.5
    nt.links.new(mth.outputs[0], add.inputs[0]); nt.links.new(add.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], b.inputs["Base Color"]); nt.links.new(ramp.outputs[0], b.inputs["Emission Color"])
    b.inputs["Emission Strength"].default_value = 0.6; b.inputs["Roughness"].default_value = 0.15
    if "Coat Weight" in b.inputs: b.inputs["Coat Weight"].default_value = 1
    e.data.materials.append(m)
    # gemas roxas em volta (moldura)
    gem = mat("gema", (0.75, 0.3, 1), em=1.2); band = mat("banda", (0.55, 0.15, 0.85), rough=0.2)
    bpy.ops.mesh.primitive_torus_add(major_radius=s*1.02, minor_radius=0.16, location=loc, rotation=(0, math.pi/2, 0)); t = bpy.context.active_object
    t.scale = (1.3, 1, 1); t.data.materials.append(band)
    for i in range(10):
        a = i / 10 * 2 * math.pi
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.32, location=(loc[0], loc[1] + math.cos(a)*s*1.02, loc[2] + math.sin(a)*s*1.32))
        bpy.context.active_object.data.materials.append(gem)
    if nest:
        straw = mat("palha", (0.85, 0.55, 0.2))
        for i in range(70):
            a = random.uniform(0, 2*math.pi); r = s * random.uniform(0.95, 1.35)
            bpy.ops.mesh.primitive_cylinder_add(radius=0.11, depth=2.4, location=(loc[0]+math.cos(a)*r, loc[1]+math.sin(a)*r, loc[2]-s*1.05+random.uniform(-0.3, 0.4)),
                rotation=(random.uniform(1.2, 1.9), 0, a + math.pi/2 + random.uniform(-0.5, 0.5)))
            bpy.context.active_object.data.materials.append(straw)
def spider(loc, yaw, scale):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=GLB)
    new = [o for o in bpy.data.objects if o not in before]
    root = empty(loc); root.rotation_euler = (0, 0, yaw); root.scale = (scale,)*3
    for o in new:
        if o.parent is None: o.parent = root
        if o.type == "MESH" and o.name.startswith(("Glow", "Lava")):
            o.data.materials.clear(); o.data.materials.append(mat("ol", (0.9, 0.35, 1), em=14))
# ---------- cenas
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
def look(c, t, lens):
    cam.location = c; cam.rotation_euler = (Vector(t) - Vector(c)).to_track_quat("-Z", "Y").to_euler(); cam.data.lens = lens
if MODE == "main":     # machado -> árvore -> ovo
    avatar(Vector((-9, -7, 0)), math.radians(25), "swing", sc_=1.45); tree((-1, 4), R=4.6, top=8, rainbow=True)
    egg(Vector((9.5, 1, 3.6)), 3.1)
    look((0, -42, 8), (0, 0, 8.0), 40)
elif MODE == "boss":   # você foge da aranha
    avatar(Vector((-10, -10, 0)), math.radians(-25), "run", "face_medo.png", sc_=1.35)
    spider(Vector((4, 4, 0)), math.radians(150), 1.15)
    bpy.ops.object.light_add(type="AREA", location=(14, 10, 8)); m_ = bpy.context.active_object; m_.data.energy = 12000; m_.data.size = 10; m_.data.color = (1, 0.3, 0.9)
    m_.rotation_euler = (Vector((4, 3, 4)) - m_.location).to_track_quat("-Z", "Y").to_euler()
    bpy.ops.object.light_add(type="AREA", location=(-6, -20, 10)); f_ = bpy.context.active_object; f_.data.energy = 6000; f_.data.size = 14; f_.data.color = (0.75, 0.7, 1)
    f_.rotation_euler = (Vector((4, 3, 4)) - f_.location).to_track_quat("-Z", "Y").to_euler()
    look((0, -46, 13), (0, 0, 6.5), 36)
elif MODE == "pet":    # ovo chocando + jogador segurando
    avatar(Vector((-6, -2, 0)), math.radians(-25), "hold"); egg(Vector((4.5, 0, 3.4)), 3.0)
    look((0, -36, 8), (-0.5, 0, 5.2), 40)
elif MODE == "icon":
    avatar(Vector((-2.6, -1, 0)), math.radians(-30), "swing"); egg(Vector((3.2, 1.5, 3.2)), 2.6)
    look((0.5, -26, 7), (0.5, 0, 4.4), 40)
# chão sombra
bpy.ops.mesh.primitive_plane_add(size=5000); g = bpy.context.active_object; g.is_shadow_catcher = True
nf = bpy.data.collections.new("nofs"); sc.collection.children.link(nf); sc.collection.objects.unlink(g); nf.objects.link(g)
# luz de thumbnail: sol forte + céu
bpy.ops.object.light_add(type="SUN"); s = bpy.context.active_object; s.data.energy = 3.2; s.rotation_euler = (math.radians(50), 0, math.radians(-35)); s.data.angle = math.radians(8)
bpy.ops.object.light_add(type="AREA", location=(6, 12, 14)); r = bpy.context.active_object; r.data.energy = 9000; r.data.size = 12
r.rotation_euler = (Vector((0, 0, 4)) - r.location).to_track_quat("-Z", "Y").to_euler()
sc.world = bpy.data.worlds.new("w"); sc.world.use_nodes = True; bg = sc.world.node_tree.nodes["Background"]
bg.inputs[0].default_value = (0.55, 0.75, 1, 1); bg.inputs[1].default_value = 0.55
sc.render.engine = "CYCLES"; sc.cycles.samples = 64; sc.cycles.use_denoising = True
sc.render.film_transparent = True; sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "Medium High Contrast"
sc.render.use_freestyle = True; sc.render.line_thickness_mode = "ABSOLUTE"; sc.render.line_thickness = max(1.5, W / 640)
ls = sc.view_layers[0].freestyle_settings.linesets[0]; ls.select_by_visibility = True
ls.select_crease = False; ls.select_border = True; ls.select_silhouette = True; ls.select_external_contour = True
if ls.linestyle is None: ls.linestyle = bpy.data.linestyles.new("ln")
ls.linestyle.color = (0.05, 0.04, 0.08)
ls.select_by_collection = True; ls.collection = nf; ls.collection_negation = "EXCLUSIVE"
sc.render.resolution_x, sc.render.resolution_y = W, H
sc.render.filepath = OUT; bpy.ops.render.render(write_still=True)
