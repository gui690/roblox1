# Otimiza um .glb do jogo (pets/ovos de voxel: MODE=planar; bosses/celestiais esculpidos: MODE=collapse RATIO=0.5).
#   python otimizar_glb.py -- entrada.glb saida.glb 0 [chaves para prévia]
import bpy, bmesh, sys, os, math, collections
from mathutils import Vector, Euler
a = sys.argv[sys.argv.index("--") + 1:]
SRC, DST, CAP = a[0], a[1], int(a[2])
MODE = os.environ.get("MODE", "planar")
RATIO = float(os.environ.get("RATIO", "0.5"))
PREV = a[3:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
tri = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
tot = collections.Counter()
for o in meshes:
    tot[o.name.partition("__")[0]] += tri(o)
before, after = sum(tot.values()), 0


def palette_w(o):
    for m in o.data.materials:
        if m and m.use_nodes:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image:
                    return n.image.size[0]
    return None


for o in meshes:
    k = o.name.partition("__")[0]
    ratio = min(1.0, CAP / max(1, tot[k]))
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.to_mesh(o.data)
    bm.free()
    me = o.data
    W = palette_w(o)
    H = W
    if W and me.uv_layers:
        for m in me.materials:
            for n in (m.node_tree.nodes if m and m.use_nodes else []):
                if n.type == "TEX_IMAGE" and n.image:
                    H = n.image.size[1]
        uvd = me.uv_layers.active.data
        # tamanho do bloco de cor (px): o maior lado da UV de uma face
        f0 = me.polygons[0]
        us = [uvd[i].uv.x for i in f0.loop_indices]
        vs = [uvd[i].uv.y for i in f0.loop_indices]
        CW = max(1, round((max(us) - min(us)) * W)) if max(us) > min(us) else 1
        CH = max(1, round((max(vs) - min(vs)) * H)) if max(vs) > min(vs) else 1
        for f in me.polygons:
            li = list(f.loop_indices)
            u = sum(uvd[i].uv.x for i in li) / len(li)
            v = sum(uvd[i].uv.y for i in li) / len(li)
            u = (math.floor(u * W / CW) * CW + CW / 2) / W
            v = (math.floor(v * H / CH) * CH + CH / 2) / H
            for i in li:
                uvd[i].uv = (u, v)
    if MODE == "planar":
        # junta faces coplanares da mesma cor (UV/material): forma e cores idênticas
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.5), use_dissolve_boundaries=False,
                                 verts=bm.verts, edges=bm.edges, delimit={"UV", "MATERIAL", "NORMAL"})
        bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="BEAUTY", ngon_method="BEAUTY")
        bm.to_mesh(me)
        bm.free()
    if MODE == "collapse" and tri(o) > 60:
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        d = o.modifiers.new("d", "DECIMATE")
        d.ratio = RATIO
        d.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=d.name)
        me = o.data
        if W and me.uv_layers:
            # cor de cada face = a cor mais comum nos cantos (sem misturar cores da paleta)
            uvd = me.uv_layers.active.data
            for f in me.polygons:
                cnt = collections.Counter((math.floor(uvd[i].uv.x * W), math.floor(uvd[i].uv.y * H)) for i in f.loop_indices)
                (tx, ty), _ = cnt.most_common(1)[0]
                for i in f.loop_indices:
                    uvd[i].uv = ((tx + 0.5) / W, (ty + 0.5) / H)
    for p in me.polygons:
        p.use_smooth = False
    after += tri(o)
print(f"TRIS {os.path.basename(SRC)}: {before} -> {after} ({100 * after / max(1, before):.0f}%)")
bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=DST, export_format="GLB", use_selection=True, export_apply=True)
if PREV:
    # prévia lado a lado: original (importado de novo, à esquerda) x reduzido
    bpy.ops.import_scene.gltf(filepath=SRC)
    orig = [o for o in bpy.data.objects if o.type == "MESH" and o not in meshes]
    scene = bpy.context.scene
    world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.6, 0.75, 1, 1)
    bpy.ops.object.light_add(type="SUN"); bpy.context.active_object.data.energy = 3.5
    bpy.context.active_object.rotation_euler = Euler((math.radians(50), 0, math.radians(35)))
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "CYCLES"
    scene.cycles.samples = 12
    scene.render.resolution_x, scene.render.resolution_y = 700, 350
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); scene.collection.objects.link(cam); scene.camera = cam
    for k in PREV:
        group = lambda objs: [o for o in objs if o.name.partition("__")[0] == k]
        for o in bpy.data.objects:
            if o.type == "MESH":
                o.hide_render = True
        A, B = group(orig), group(meshes)
        mn = Vector((1e9,) * 3); mx = -mn
        for o in B:
            for c in o.bound_box:
                w = o.matrix_world @ Vector(c); mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
        size = max(mx - mn)
        cen = (mn + mx) / 2
        for o in A + B:
            o.hide_render = False
        for o in A:
            o.location.x -= size * 1.2
        print("CMP", k, "orig(esq)", sum(tri(o) for o in A), "novo(dir)", sum(tri(o) for o in B))
        cam.data.type = "ORTHO"; cam.data.ortho_scale = size * 2.6
        cam.location = cen + Vector((-size * 0.6, size * 3, size * 0.6))
        cam.rotation_euler = (cen + Vector((-size * 0.6, 0, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(os.path.dirname(DST), f"cmp_{k}.png")
        bpy.ops.render.render(write_still=True)
        for o in A:
            o.location.x += size * 1.2
