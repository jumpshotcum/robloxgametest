"""
THE SALVAGE - third-party CC0 asset library for build_world.py.

Loads vendored CC0 models from assets/thirdparty/ once, normalizes each into a single mesh with its
origin at bottom-center, keeps them in a hidden library collection, and "stamps" placed copies into
merged chunk meshes (<= max_tris each) so the exported world stays light for Roblox import.
Licenses and sources: assets/thirdparty/README.md.
"""
import bpy, os, math
from mathutils import Vector, Matrix, Euler

PACKS = {
    "P": ("kenney_pirate_kit", "glb", ".glb", "Kenney Pirate Kit 2.1 (CC0)"),
    "W": ("kenney_watercraft_kit", "glb", ".glb", "Kenney Watercraft Pack 2.0 (CC0)"),
    "N": ("kenney_nature_kit", "glb", ".glb", "Kenney Nature Kit 2.1 (CC0)"),
    "Q": ("quaternius_stylized_nature_megakit", "gltf", ".gltf", "Quaternius Stylized Nature MegaKit Standard (CC0)"),
    "F": ("quaternius_animated_fish", "fbx", ".fbx", "Quaternius Animated Fish Pack (CC0)"),
    "T": ("kenney_fantasy_town_kit", "glb", ".glb", "Kenney Fantasy Town Kit 2.0 (CC0)"),
}
RAW_PACKS = {"T"}  # modular kits: keep the kit's own grid origin (no bottom-center normalization)

ROOT = None
LIB = {}
INFO = {}
USAGE = {}
_COL = None


def init(root):
    """Call once after read_factory_settings."""
    global ROOT, _COL
    ROOT = os.path.join(root, "assets", "thirdparty")
    LIB.clear(), INFO.clear(), USAGE.clear()
    _COL = bpy.data.collections.new("97_ThirdParty_Library_NoExport")
    bpy.context.scene.collection.children.link(_COL)


def _layer_coll(name, lc=None):
    lc = lc or bpy.context.view_layer.layer_collection
    if lc.collection.name == name:
        return lc
    for ch in lc.children:
        r = _layer_coll(name, ch)
        if r:
            return r
    return None


def lib(key):
    """key = 'P:ship-wreck' etc. Returns the normalized library object."""
    if key in LIB:
        return LIB[key]
    pk, name = key.split(":", 1)
    folder, sub, ext, _ = PACKS[pk]
    path = os.path.join(ROOT, folder, sub, name + ext)
    prev_active = bpy.context.view_layer.active_layer_collection
    bpy.context.view_layer.active_layer_collection = _layer_coll(_COL.name)
    before = set(bpy.data.objects)
    img_before, mat_before = set(bpy.data.images), set(bpy.data.materials)
    # several Kenney packs ship a different texture with the same name ("colormap"): make every
    # previously imported image/material name unique first so the importer cannot reuse the wrong one
    for im in img_before:
        if not im.name.startswith("pk_"):
            im.name = "pk_" + im.name
    for m in mat_before:
        if m.users and not m.name.startswith("pk_") and m.node_tree and any(n.type == "TEX_IMAGE" for n in m.node_tree.nodes):
            m.name = "pk_" + m.name
    if ext == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
    bpy.context.view_layer.active_layer_collection = prev_active
    for im in set(bpy.data.images) - img_before:
        im.name = "pk_%s_%s" % (folder, im.name)
    for m in set(bpy.data.materials) - mat_before:
        m.name = "pk_%s_%s" % (folder, m.name)
    new = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new if o.type == "MESH"]
    dg = bpy.context.evaluated_depsgraph_get()
    for o in meshes:
        mw = o.matrix_world.copy()
        for m in list(o.modifiers):  # drop armature deform: static rest pose for placement
            o.modifiers.remove(m)
        o.parent = None
        if o.data.users > 1:
            o.data = o.data.copy()
        o.data.transform(mw)
        o.matrix_world = Matrix.Identity(4)
    for o in new:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    base = meshes[0]
    if len(meshes) > 1:
        with bpy.context.temp_override(active_object=base, object=base, selected_objects=meshes, selected_editable_objects=meshes):
            bpy.ops.object.join()
    me = base.data
    xs = [v.co.x for v in me.vertices]
    ys = [v.co.y for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    if pk not in RAW_PACKS:
        me.transform(Matrix.Translation((-(min(xs) + max(xs)) / 2, -(min(ys) + max(ys)) / 2, -min(zs))))
    me.calc_loop_triangles()
    base.name = "LIB_" + key.replace(":", "_")
    base.hide_render = True
    base.hide_set(True)
    INFO[key] = {"size": Vector((max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs))), "tris": len(me.loop_triangles), "pack": PACKS[pk][3]}
    LIB[key] = base
    return base


def size(key):
    lib(key)
    return INFO[key]["size"]


def xform(loc, yaw=0.0, s=1.0, tilt=(0.0, 0.0)):
    sv = s if isinstance(s, (tuple, list)) else (s, s, s)
    return Matrix.Translation(loc) @ Euler((tilt[0], tilt[1], yaw), "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((sv[0], sv[1], sv[2], 1.0))


def grounded(key, x, y, hfun, s=1.0, yaw=0.0, sink=0.1, tilt=(0.0, 0.0), use="min"):
    """Matrix that sets the model on a height field: samples the rotated footprint."""
    d = size(key) * s
    pts = []
    for fx in (-0.5, 0.0, 0.5):
        for fy in (-0.5, 0.0, 0.5):
            v = Vector((fx * d.x, fy * d.y))
            v.rotate(Matrix.Rotation(yaw, 2))
            pts.append(hfun(x + v.x, y + v.y))
    z = min(pts) if use == "min" else sum(pts) / len(pts)
    return xform((x, y, z - sink * d.z), yaw, s, tilt)


_TINTED = {}


def _tinted(m, tint):
    """Copy of material m with base color multiplied by tint (glTF exports it as baseColorFactor)."""
    k = (m.name, tint)
    if k in _TINTED:
        return _TINTED[k]
    t = m.copy()
    t.name = "%s_t%02x%02x%02x" % (m.name, int(tint[0] * 255), int(tint[1] * 255), int(tint[2] * 255))
    nt = t.node_tree
    bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None) if nt else None
    if bsdf is not None:
        inp = bsdf.inputs["Base Color"]
        if inp.is_linked:
            src = inp.links[0].from_socket
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            nt.links.new(src, mix.inputs["A"])
            mix.inputs["B"].default_value = (tint[0], tint[1], tint[2], 1.0)
            nt.links.new(mix.outputs["Result"], inp)
        else:
            c = inp.default_value
            inp.default_value = (c[0] * tint[0], c[1] * tint[1], c[2] * tint[2], c[3])
    t.diffuse_color = tuple(a * b for a, b in zip(t.diffuse_color[:3], tint)) + (t.diffuse_color[3],)
    _TINTED[k] = t
    return t


def stamp(name, col, items, max_tris=8000, props=None, tint=None):
    """items: list of (key, Matrix). Merges copies into chunk objects <= max_tris.
    tint: optional (r, g, b) multiplier applied to the chunk's materials (zone mood)."""
    groups, cur, t = [], [], 0
    for key, mw in items:
        lib(key)
        n = INFO[key]["tris"]
        if cur and t + n > max_tris:
            groups.append(cur)
            cur, t = [], 0
        cur.append((key, mw))
        t += n
        USAGE.setdefault(key, {"pack": INFO[key]["pack"], "count": 0, "objects": set()})["count"] += 1
    if cur:
        groups.append(cur)
    out = []
    for gi, g in enumerate(groups):
        objs = []
        for key, mw in g:
            o = bpy.data.objects.new("tmp", LIB[key].data)
            col.objects.link(o)
            o.matrix_world = mw
            objs.append(o)
        objs[0].data = objs[0].data.copy()
        if len(objs) > 1:
            with bpy.context.temp_override(active_object=objs[0], object=objs[0], selected_objects=objs, selected_editable_objects=objs):
                bpy.ops.object.join()
        ob = objs[0]
        # bake transform so the origin is at world origin like the procedural chunks
        ob.data.transform(ob.matrix_world)
        ob.matrix_world = Matrix.Identity(4)
        ob.name = name if len(groups) == 1 else "%s_%02d" % (name, gi + 1)
        if tint:
            tint = tuple(round(c, 3) for c in tint)
            for i, m in enumerate(ob.data.materials):
                if m:
                    ob.data.materials[i] = _tinted(m, tint)
        ob["salvage_source"] = ", ".join(sorted({INFO[k]["pack"] for k, _ in g}))
        for k, v in (props or {}).items():
            ob[k] = v
        for key, _ in g:
            USAGE[key]["objects"].add(ob.name)
        out.append(ob)
    return out


def usage_report():
    return {k: {"pack": v["pack"], "count": v["count"], "objects": sorted(v["objects"])} for k, v in sorted(USAGE.items())}


def library_objects():
    return dict(LIB)
