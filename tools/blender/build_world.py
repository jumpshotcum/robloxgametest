"""
THE SALVAGE - full world blockout generator for Blender (headless or UI).

Deterministic (fixed SEED): rebuilds the same world every run.
Units: 1 Blender unit = 1 Roblox stud. Blender is Z-up; Roblox is Y-up.
Mapping used everywhere (FBX export axis_forward='-Z', axis_up='Y'):
    Roblox (X, Y, Z) = (bx, bz, -by)

World layout (Blender XY = map, +Y = "north" = deeper zones):
    Main Island  around (0, 0)          surface hub, safe
    Zone 1       y  150 ..  700         Sunlight Coast, seabed -20..-45
    Zone 2       y  720 .. 1320         Coral Garden,   seabed -50..-120
    Zone 3       y 1340 .. 1960         Shipwreck Graveyard, seabed -140..-240, Dreadjaw arena
Depth values are fictional game scale (Bible section 3), not real diving guidance.

Run (headless, with the `bpy` module):
    python tools/blender/build_world.py --root .            # build + export + renders
    python tools/blender/build_world.py --root . --no-render
Or inside Blender: Scripting tab -> open this file -> Run Script (exports next to repo root
if ROOT is set below).
"""
import bpy, bmesh, math, random, json, os, sys, time
from mathutils import Vector, Matrix, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import thirdparty as TP  # CC0 asset library (assets/thirdparty/, see README there)

SEED = 20261203
WATER_Z = 0.0
ROOT = None  # set when running inside Blender UI, e.g. r"C:\dev\robloxgametest"

# ----------------------------------------------------------------------------- utils
R = random.Random(SEED)


def lerp(a, b, t):
    return a + (b - a) * t


def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def piecewise(x, pts):
    if x <= pts[0][0]:
        return pts[0][1]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x <= x1:
            return lerp(y0, y1, smoothstep(x0, x1, x))
    return pts[-1][1]


def n2(x, y, f, off=0.0):
    return noise.noise(Vector((x * f + off, y * f + off * 0.37, SEED % 97 + off)))


def to_roblox(v):
    return [round(v[0], 2), round(v[2], 2), round(-v[1], 2)]


# ----------------------------------------------------------------------------- materials
_MATS = {}


def mat(name, rgb, emission=0.0, alpha=1.0, rough=0.8, metal=0.0):
    if name in _MATS:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, alpha)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    bsdf = None
    if nt:
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf is None:
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
            out = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"), None) or nt.nodes.new("ShaderNodeOutputMaterial")
            nt.links.new(bsdf.outputs[0], out.inputs[0])
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*rgb, 1)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        if emission > 0:
            bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
            bsdf.inputs["Emission Strength"].default_value = emission
        if alpha < 1:
            bsdf.inputs["Alpha"].default_value = alpha
            try:
                m.surface_render_method = "BLENDED"
            except Exception:
                pass
    _MATS[name] = m
    return m


def palette():
    return {
        "sand_z1": mat("sand_sunlight", (0.80, 0.67, 0.43)),
        "sand_z2": mat("sand_coral", (0.55, 0.60, 0.50)),
        "sand_z3": mat("silt_graveyard", (0.10, 0.13, 0.21)),
        "rock": mat("rock_grey", (0.40, 0.40, 0.38)),
        "rock_dark": mat("rock_dark", (0.09, 0.10, 0.14)),
        "grass": mat("island_grass", (0.33, 0.58, 0.25)),
        "beach": mat("island_beach", (0.93, 0.84, 0.60)),
        "wood": mat("wood_plank", (0.45, 0.30, 0.17)),
        "wood_old": mat("wood_wreck", (0.22, 0.16, 0.11)),
        "wall": mat("wall_plaster", (0.92, 0.88, 0.78)),
        "wall_blue": mat("wall_teal", (0.30, 0.62, 0.70)),
        "roof_red": mat("roof_terracotta", (0.72, 0.30, 0.20)),
        "roof_blue": mat("roof_blue", (0.20, 0.38, 0.62)),
        "stone": mat("stone_hub", (0.70, 0.68, 0.62)),
        "ruin": mat("stone_ruin", (0.55, 0.62, 0.58)),
        "ruin_dark": mat("stone_ancient", (0.28, 0.32, 0.36)),
        "metal": mat("metal_rust", (0.45, 0.28, 0.18), metal=0.6, rough=0.6),
        "steel": mat("metal_steel", (0.55, 0.58, 0.62), metal=0.8, rough=0.4),
        "palm_leaf": mat("palm_leaf", (0.20, 0.50, 0.18)),
        "palm_trunk": mat("palm_trunk", (0.55, 0.42, 0.26)),
        "seagrass": mat("seagrass", (0.35, 0.60, 0.30)),
        "kelp": mat("kelp", (0.35, 0.42, 0.15)),
        "coral_pink": mat("coral_pink", (0.92, 0.48, 0.55)),
        "coral_orange": mat("coral_orange", (0.95, 0.58, 0.25)),
        "coral_teal": mat("coral_teal", (0.25, 0.75, 0.70)),
        "coral_purple": mat("coral_purple", (0.55, 0.38, 0.75)),
        "coral_yellow": mat("coral_yellow", (0.95, 0.85, 0.35)),
        "bone": mat("bone", (0.85, 0.82, 0.72)),
        "glow_teal": mat("glow_teal", (0.30, 0.95, 0.90), emission=4.0),
        "glow_gold": mat("glow_gold", (1.0, 0.75, 0.25), emission=4.0),
        "flag": mat("flag_orange", (0.95, 0.45, 0.10)),
        "buoy_red": mat("buoy_red", (0.85, 0.15, 0.12)),
        "buoy_white": mat("buoy_white", (0.95, 0.95, 0.95)),
        "tank_yellow": mat("tank_yellow", (0.95, 0.78, 0.15), metal=0.3, rough=0.5),
        "water": mat("water_surface", (0.10, 0.45, 0.60), alpha=0.35, rough=0.05),
        "r6": mat("r6_reference", (0.95, 0.80, 0.20)),
    }


# ----------------------------------------------------------------------------- collections
def coll(name, parent=None):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    p = parent or bpy.context.scene.collection
    if c.name not in [x.name for x in p.children]:
        p.children.link(c)
    return c


# ----------------------------------------------------------------------------- mesh builder
def M(loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    return (
        Matrix.Translation(Vector(loc))
        @ Matrix.Rotation(rot[2], 4, "Z")
        @ Matrix.Rotation(rot[1], 4, "Y")
        @ Matrix.Rotation(rot[0], 4, "X")
        @ Matrix.Diagonal((*scale, 1))
    )


class MB:
    """Accumulates primitives (with per-face material) into one mesh object."""

    def __init__(self):
        self.bm = bmesh.new()
        self.mats = []

    def _mi(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def _merge(self, t, m, matrix, jitter=0.0, rng=None, flat_bottom=None):
        if jitter > 0:
            for v in t.verts:
                v.co += Vector((rng.uniform(-jitter, jitter), rng.uniform(-jitter, jitter), rng.uniform(-jitter, jitter)))
        if flat_bottom is not None:
            for v in t.verts:
                v.co.z = max(v.co.z, flat_bottom)
        bmesh.ops.transform(t, matrix=matrix, verts=t.verts)
        idx = self._mi(m)
        for f in t.faces:
            f.material_index = idx
        me = bpy.data.meshes.new("_tmp")
        t.to_mesh(me)
        t.free()
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)

    def cube(self, m, matrix, **kw):
        t = bmesh.new()
        bmesh.ops.create_cube(t, size=1.0)
        self._merge(t, m, matrix, **kw)

    def cyl(self, m, matrix, seg=8, r1=0.5, r2=0.5, depth=1.0, **kw):
        t = bmesh.new()
        bmesh.ops.create_cone(t, cap_ends=True, cap_tris=False, segments=seg, radius1=r1, radius2=r2, depth=depth)
        self._merge(t, m, matrix, **kw)

    def ico(self, m, matrix, sub=1, r=0.5, **kw):
        t = bmesh.new()
        bmesh.ops.create_icosphere(t, subdivisions=sub, radius=r)
        self._merge(t, m, matrix, **kw)

    def sphere(self, m, matrix, u=8, v=5, r=0.5, **kw):
        t = bmesh.new()
        bmesh.ops.create_uvsphere(t, u_segments=u, v_segments=v, radius=r)
        self._merge(t, m, matrix, **kw)

    def tri_count(self):
        return sum(len(f.verts) - 2 for f in self.bm.faces)

    def build(self, name, collection, location=(0, 0, 0), props=None):
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(name, me)
        ob.location = location
        collection.objects.link(ob)
        for k, v in (props or {}).items():
            ob[k] = v
        return ob


def tris_of(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# ----------------------------------------------------------------------------- terrain
Z3_TINT = (0.50, 0.58, 0.70)  # deep-water mood for CC0 kit models in Zone 3
ARENA_C = (0.0, 1730.0)
ARENA_R = 105.0


def seabed_h(x, y):
    base = piecewise(
        y,
        [(-420, -10), (-300, -22), (150, -22), (690, -45), (725, -52), (780, -62), (1290, -118), (1330, -138), (1370, -150), (1960, -235), (2010, -235)],
    )
    zone = 0 if y < 710 else (1 if y < 1330 else 2)
    amp = (2.5, 8.0, 13.0)[zone]
    h = base + n2(x, y, 0.010) * amp + n2(x, y, 0.045, 3.1) * amp * 0.3
    if zone == 0:
        h += 0.5 * math.sin(x * 0.22 + n2(x, y, 0.02, 7) * 4)  # sand ripples
        h += 5 * max(0.0, n2(x, y, 0.006, 17)) ** 1.5 * 3  # sandbars / dunes
    # reef ridge separating Zone 1 and 2 (with a swim-through gap at x in [-60, 60])
    gap = smoothstep(55, 90, abs(x))
    h += 16 * math.exp(-((y - 712) / 16) ** 2) * (0.7 + 0.3 * n2(x, y, 0.03, 11)) * gap
    # Zone 2 canyon meandering north-south
    if 760 < y < 1320:
        cx = 140 * math.sin(y * 0.009)
        h -= 18 * math.exp(-((x - cx) / 28) ** 2)
    # Zone 2 -> 3 drop-off cliff edge lip
    h += 10 * math.exp(-((y - 1322) / 10) ** 2) * gap
    # Dreadjaw arena basin + rim
    d = math.hypot(x - ARENA_C[0], y - ARENA_C[1])
    if d < ARENA_R + 40:
        floor = -245.0
        t = smoothstep(ARENA_R - 15, ARENA_R + 35, d)
        h = lerp(floor + n2(x, y, 0.05, 5) * 1.5, h, t)
        h += 22 * math.exp(-((d - ARENA_R) / 10) ** 2) * (0.6 + 0.4 * n2(x, y, 0.08, 9))
    # world boundary walls (sides, south, north)
    edge = 340 + 45 * n2(0, y, 0.006, 21)
    e = max(smoothstep(edge, edge + 110, abs(x)), smoothstep(-300, -420, y), smoothstep(1935, 2010, y))
    wall_top = -6 - 30 * max(0.0, n2(x, y, 0.02, 2)) - 8 * abs(n2(x, y, 0.07, 6))
    h = lerp(h, wall_top, e)
    return h


def zone_of(y):
    return 0 if y < 710 else (1 if y < 1330 else 2)


def build_seabed(C, P, cols):
    tile, res = 160, 8
    xs = range(-480, 480, tile)
    ys = range(-480, 2080, tile)
    objs = []
    zone_cols = [cols["Z1"], cols["Z2"], cols["Z3"]]
    for ty in ys:
        for tx in xs:
            bm = bmesh.new()
            n = tile // res
            vg = {}
            for j in range(n + 1):
                for i in range(n + 1):
                    x, y = tx + i * res, ty + j * res
                    vg[i, j] = bm.verts.new((x, y, seabed_h(x, y)))
            mats = [P["sand_z1"], P["sand_z2"], P["sand_z3"], P["rock"], P["rock_dark"]]
            for j in range(n):
                for i in range(n):
                    f = bm.faces.new((vg[i, j], vg[i + 1, j], vg[i + 1, j + 1], vg[i, j + 1]))
                    c = f.calc_center_median()
                    f.normal_update()
                    z = zone_of(c.y)
                    steep = f.normal.z < 0.72
                    f.material_index = (4 if z == 2 else 3) if steep else z
            name = "Seabed_%+05d_%+05d" % (tx, ty)
            me = bpy.data.meshes.new(name)
            bm.to_mesh(me)
            bm.free()
            for m in mats:
                me.materials.append(m)
            ob = bpy.data.objects.new(name, me)
            zone_cols[zone_of(ty + tile / 2)]["seabed"].objects.link(ob)
            objs.append(ob)
    return objs


def island_h(x, y):
    a = math.atan2(y, x)
    r = math.hypot(x, y)
    rim = 150 + 18 * noise.noise(Vector((math.cos(a) * 1.3, math.sin(a) * 1.3, 4.2))) + (12 if y > 0 else 0)
    t = r / rim
    if t < 0.62:
        h = 18 + 2.0 * n2(x, y, 0.03, 1)
        # lighthouse hill to the south-west
        h += 14 * math.exp(-(((x + 95) / 30) ** 2 + ((y + 70) / 30) ** 2))
    elif t < 0.86:
        h = lerp(18, 2.2, smoothstep(0.62, 0.86, t))
    else:
        h = lerp(2.2, -24, smoothstep(0.86, 1.12, t))
    return h


def build_island(cols, P):
    res, half = 8, 200
    bm = bmesh.new()
    vg = {}
    n = (2 * half) // res
    for j in range(n + 1):
        for i in range(n + 1):
            x, y = -half + i * res, -half + j * res
            vg[i, j] = bm.verts.new((x, y, island_h(x, y)))
    for j in range(n):
        for i in range(n):
            vs = (vg[i, j], vg[i + 1, j], vg[i + 1, j + 1], vg[i, j + 1])
            if max(v.co.z for v in vs) < -21:
                continue
            f = bm.faces.new(vs)
            z = f.calc_center_median().z
            f.material_index = 0 if z > 5 else 1
    me = bpy.data.meshes.new("MainIsland_Terrain")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(P["grass"])
    me.materials.append(P["beach"])
    ob = bpy.data.objects.new("MainIsland_Terrain", me)
    cols["Hub"]["terrain"].objects.link(ob)
    return ob


# ----------------------------------------------------------------------------- props
def rock(mb, P, loc, size, rng, dark=False, squash=0.7):
    mb.ico(P["rock_dark"] if dark else P["rock"], M(loc, (0, 0, rng.uniform(0, 6.28)), (size, size * rng.uniform(0.7, 1.2), size * squash)), sub=1, r=0.5, jitter=0.12, rng=rng)


def seagrass(mb, P, loc, rng, m=None):
    for k in range(5):
        a = rng.uniform(0, 6.28)
        h = rng.uniform(1.5, 3.5)
        mb.cyl(m or P["seagrass"], M((loc[0] + math.cos(a) * 0.6, loc[1] + math.sin(a) * 0.6, loc[2] + h / 2), (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), a), (1, 1, 1)), seg=3, r1=0.18, r2=0.0, depth=h)


def kelp(mb, P, loc, rng, height):
    seg = 6
    x, y, z = loc
    for s in range(seg):
        h = height / seg
        mb.cyl(P["kelp"], M((x, y, z + h / 2), (0.08 * math.sin(s), 0.08 * math.cos(s * 1.3), 0), (1, 0.35, 1)), seg=4, r1=0.45, r2=0.4, depth=h)
        x += 0.4 * math.sin(s * 1.1 + loc[0])
        y += 0.4 * math.cos(s * 0.9 + loc[1])
        z += h
        mb.cyl(P["kelp"], M((x + 0.6, y, z - h / 2), (0, 1.2, rng.uniform(0, 6.28)), (1, 0.2, 1)), seg=3, r1=0.5, r2=0.0, depth=1.6)


def coral(mb, P, loc, rng, kind=None):
    kind = kind or rng.choice(["branch", "brain", "fan", "tube", "table"])
    col = rng.choice([P["coral_pink"], P["coral_orange"], P["coral_teal"], P["coral_purple"], P["coral_yellow"]])
    x, y, z = loc
    if kind == "brain":
        s = rng.uniform(3, 9)
        mb.ico(col, M((x, y, z + s * 0.25), (0, 0, rng.uniform(0, 6)), (s, s, s * 0.6)), sub=2, r=0.5, jitter=0.05, rng=rng, flat_bottom=-0.1)
    elif kind == "fan":
        s = rng.uniform(4, 10)
        mb.ico(col, M((x, y, z + s * 0.5), (0, 0, rng.uniform(0, 6)), (s, 0.25, s)), sub=1, r=0.5, jitter=0.04, rng=rng)
        mb.cyl(col, M((x, y, z + 0.4)), seg=4, r1=0.25, r2=0.2, depth=0.8)
    elif kind == "tube":
        for k in range(rng.randint(4, 7)):
            h = rng.uniform(1.5, 4.5)
            mb.cyl(col, M((x + rng.uniform(-1, 1), y + rng.uniform(-1, 1), z + h / 2)), seg=5, r1=0.35, r2=0.45, depth=h)
    elif kind == "table":
        s = rng.uniform(3, 6)
        mb.cyl(col, M((x, y, z + 1.2)), seg=5, r1=0.4, r2=0.3, depth=2.4)
        mb.cyl(col, M((x, y, z + 2.5), (0, 0, rng.uniform(0, 6))), seg=7, r1=s / 2, r2=s / 2.3, depth=0.4)
    else:  # branch
        def branch(p, d, length, depth):
            end = p + d * length
            mb.cyl(col, Matrix.Translation((p + end) / 2) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4(), seg=4, r1=0.3 * (depth + 1) / 3, r2=0.18 * (depth + 1) / 3, depth=length)
            if depth > 0:
                for _ in range(2):
                    nd = (d + Vector((rng.uniform(-0.7, 0.7), rng.uniform(-0.7, 0.7), rng.uniform(0.1, 0.6)))).normalized()
                    branch(end, nd, length * 0.75, depth - 1)

        branch(Vector((x, y, z)), Vector((0, 0, 1)), rng.uniform(2.0, 4.0), 2)


def palm(mb, P, loc, rng):
    x, y, z = loc
    h = rng.uniform(10, 16)
    lean = Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), 1)).normalized()
    p = Vector((x, y, z))
    seg = 5
    for s in range(seg):
        q = p + lean * (h / seg) + Vector((0, 0, 0))
        mb.cyl(P["palm_trunk"], Matrix.Translation((p + q) / 2) @ lean.to_track_quat("Z", "Y").to_matrix().to_4x4(), seg=6, r1=0.7 - s * 0.08, r2=0.62 - s * 0.08, depth=h / seg)
        p = q
    for k in range(7):
        a = k / 7 * 6.28 + rng.uniform(-0.2, 0.2)
        mb.cube(P["palm_leaf"], M((p.x + math.cos(a) * 3.2, p.y + math.sin(a) * 3.2, p.z - 0.8), (0, 0.45, a), (7, 1.6, 0.15)))
    mb.ico(P["palm_trunk"], M((p.x, p.y, p.z)), sub=1, r=0.9)


# ----------------------------------------------------------------------------- hub buildings
def house(name, col, P, loc, w, d, h, wall, roof, facing=0.0, extras=None):
    mb = MB()
    x, y, z = loc
    mb.cube(P["stone"], M((0, 0, 0.5), (0, 0, 0), (w + 2, d + 2, 1)))  # foundation
    mb.cube(wall, M((0, 0, 1 + h / 2), (0, 0, 0), (w, d, h)))
    # gable roof: two slanted slabs
    pitch = 0.5
    rw = w / 2 / math.cos(pitch) + 1
    for s in (-1, 1):
        mb.cube(roof, M((s * w / 4, 0, 1 + h + math.tan(pitch) * w / 4), (0, s * pitch, 0), (rw, d + 2, 0.6)))
    mb.cube(wall, M((0, d / 2 - 0.3, 1 + h + w / 8), (0, 0, 0), (w * 0.5, 0.5, w * 0.25)))
    mb.cube(P["wood"], M((0, -d / 2 - 0.1, 1 + 3.6), (0, 0, 0), (4, 0.4, 7.2)))  # door (front = -Y local)
    for s in (-1, 1):
        mb.cube(P["wall_blue"], M((s * w / 3, -d / 2 - 0.1, 1 + h * 0.6), (0, 0, 0), (3, 0.3, 3)))  # windows
    mb.cube(P["wood"], M((0, -d / 2 - 0.6, 1 + h + 0.2), (0, 0, 0), (w * 0.6, 0.4, 2.2)))  # sign board
    if extras:
        extras(mb)
    ob = mb.build(name, col, (x, y, z), {"salvage_kind": "building"})
    ob.rotation_euler.z = facing
    return ob


def build_hub(cols, P, layout):
    C = cols["Hub"]["props"]
    hz = lambda x, y: island_h(x, y)
    rng = random.Random(SEED + 1)

    def place(name, x, y, w, d, h, wall, roof, facing, npc, extras=None):
        ob = house(name, C, P, (x, y, hz(x, y) - 0.5), w, d, h, wall, roof, facing, extras)
        front = Vector((0, -d / 2 - 5, 0))
        front.rotate(Matrix.Rotation(facing, 3, "Z"))
        if npc:
            layout["npcs"][npc] = to_roblox((x + front.x, y + front.y, hz(x, y) + 3))
        return ob

    # spawn plaza
    mb = MB()
    mb.cyl(P["stone"], M((0, 0, 0.4)), seg=16, r1=16, r2=16, depth=1.0)
    mb.cyl(P["wall_blue"], M((0, 0, 1.0)), seg=16, r1=5, r2=5, depth=0.3)
    mb.build("Hub_SpawnPlaza", C, (0, -25, hz(0, -25)))
    layout["spawn"] = to_roblox((0, -25, hz(0, -25) + 3))

    # NPC buildings (all original blockout shapes)
    def forge_extra(mb):
        mb.cube(P["stone"], M((6, 6, 12), (0, 0, 0), (3, 3, 22)))  # chimney
        mb.cube(P["steel"], M((0, -12, 2), (0, 0, 0), (3, 1.5, 2)))  # anvil

    def shop_extra(mb):
        mb.cube(P["roof_red"], M((0, -11, 9), (0.35, 0, 0), (16, 6, 0.4)))  # awning
        for k in range(4):
            mb.cyl(P["tank_yellow"], M((-6 + k * 4, -12, 2.5)), seg=8, r1=0.8, r2=0.8, depth=3.5)

    def museum_extra(mb):
        for k in range(6):
            mb.cyl(P["wall"], M((-15 + k * 6, -13, 8)), seg=8, r1=1.1, r2=1.1, depth=14)
        mb.cube(P["wall"], M((0, -13, 16), (0, 0, 0), (36, 4, 2)))
        mb.cube(P["stone"], M((0, -17, 0.8), (0, 0, 0), (34, 6, 1.6)))  # steps

    def office_extra(mb):
        mb.cyl(P["wood"], M((9, -9, 9)), seg=6, r1=0.3, r2=0.3, depth=18)  # flag pole
        mb.cube(P["flag"], M((10.8, -9, 16.5), (0, 0, 0), (3.6, 0.2, 2.2)))

    place("Hub_CaptainMorgan_HarborOffice", 0, 75, 22, 16, 12, P["wall"], P["roof_blue"], math.pi, "CaptainMorgan", office_extra)
    place("Hub_Bram_Forge", -48, -5, 20, 18, 11, P["stone"], P["roof_red"], -math.pi / 2, "Bram", forge_extra)
    place("Hub_Marina_EquipmentShop", 48, -5, 22, 16, 11, P["wall_blue"], P["roof_blue"], math.pi / 2, "Marina", shop_extra)
    place("Hub_Reed_Museum", 0, -82, 38, 22, 15, P["wall"], P["roof_red"], 0.0, "ProfessorReed", museum_extra)
    place("Hub_Silas_Shack", -58, 52, 14, 12, 9, P["wood"], P["roof_red"], math.pi * 0.75, "Silas")
    place("Hub_Storage", 55, -58, 16, 14, 9, P["wall"], P["roof_blue"], math.pi * 0.3, "Storage")

    # Finn's open salvage stall
    mb = MB()
    for sx in (-7, 7):
        for sy in (-5, 5):
            mb.cyl(P["wood"], M((sx, sy, 5)), seg=6, r1=0.4, r2=0.4, depth=10)
    mb.cube(P["roof_red"], M((0, 0, 10.4), (0.12, 0, 0), (17, 13, 0.5)))
    mb.cube(P["wood"], M((0, -4, 2), (0, 0, 0), (12, 2, 4)))  # counter
    for k in range(5):
        mb.cube(P["wood_old"], M((rng.uniform(-6, 6), rng.uniform(1, 5), 1.2), (0, 0, rng.uniform(0, 1)), (2.4, 2.4, 2.4)))
    x, y = 32, 42
    ob = mb.build("Hub_Finn_SalvageStall", C, (x, y, hz(x, y) - 0.3))
    ob.rotation_euler.z = math.pi * 1.15
    layout["npcs"]["Finn"] = to_roblox((x - 2, y - 8, hz(x, y) + 3))

    # Quest board
    mb = MB()
    for s in (-3, 3):
        mb.cyl(P["wood"], M((s, 0, 3)), seg=6, r1=0.3, r2=0.3, depth=6)
    mb.cube(P["wood"], M((0, 0, 4.5), (0, 0, 0), (8, 0.5, 4)))
    mb.cube(P["wall"], M((0, -0.3, 4.5), (0, 0, 0), (7, 0.2, 3.2)))
    mb.build("Hub_QuestBoard", C, (-18, -12, hz(-18, -12)))
    layout["interactables"]["QuestBoard"] = to_roblox((-18, -15, hz(-18, -12) + 3))

    # Lighthouse landmark on the hill
    mb = MB()
    lx, ly = -95, -70
    for k in range(4):
        mb.cyl(P["wall"] if k % 2 == 0 else P["buoy_red"], M((0, 0, 4 + k * 7)), seg=12, r1=5 - k * 0.5, r2=4.5 - k * 0.5, depth=7)
    mb.cyl(P["glow_gold"], M((0, 0, 32)), seg=12, r1=2.6, r2=2.6, depth=3)
    mb.cyl(P["roof_red"], M((0, 0, 35.5)), seg=12, r1=3.4, r2=0.2, depth=4)
    mb.build("Hub_Lighthouse", C, (lx, ly, island_h(lx, ly) - 0.5))

    # Main diving station: pier into Zone 1 + platform with O2 tanks
    mb = MB()
    pier_y0, pier_y1 = 118, 190
    for yy in range(pier_y0, pier_y1, 8):
        for sx in (-3, 3):
            mb.cyl(P["wood"], M((sx, yy, -10)), seg=6, r1=0.5, r2=0.5, depth=26)
    mb.cube(P["wood"], M((0, (pier_y0 + pier_y1) / 2, 2.2), (0, 0, 0), (8, pier_y1 - pier_y0, 0.8)))
    mb.cube(P["wood"], M((0, pier_y1 + 10, 2.2), (0, 0, 0), (30, 22, 0.8)))
    for k in range(6):
        mb.cyl(P["tank_yellow"], M((-12 + k * 4.5, pier_y1 + 19, 4.4)), seg=8, r1=0.9, r2=0.9, depth=3.6)
    mb.cube(P["roof_blue"], M((10, pier_y1 + 10, 8), (0, 0, 0), (10, 10, 0.5)))
    for sx in (5.5, 14.5):
        for sy in (pier_y1 + 5.5, pier_y1 + 14.5):
            mb.cyl(P["wood"], M((sx, sy, 5)), seg=6, r1=0.35, r2=0.35, depth=6)
    mb.cube(P["steel"], M((-15.5, pier_y1 + 10, -3), (0, 0, 0), (0.6, 2.4, 11)))  # ladder
    mb.build("Station_Main_Pier", C, (0, 0, 0))
    layout["stations"]["station_main"] = {"center": to_roblox((0, pier_y1 + 10, 3)), "size": [34, 30, 26], "surface": True}

    # Harbor docks (decor) and boats
    mb = MB()
    for k in range(3):
        bx = -40 + k * 40
        if bx == 0:
            continue
        mb.cube(P["wood"], M((bx, 140, 2.0), (0, 0, 0), (5, 30, 0.6)))
        for yy in range(128, 156, 7):
            mb.cyl(P["wood"], M((bx, yy, -8)), seg=6, r1=0.4, r2=0.4, depth=20)
    mb.build("Hub_Docks", C, (0, 0, 0))

    # palms around the beach ring (Kenney Pirate Kit, CC0)
    items = []
    while len(items) < 40:
        a = rng.uniform(0, 6.28)
        r = rng.uniform(92, 135)
        x, y = math.cos(a) * r, math.sin(a) * r
        if abs(x) < 14 and y > 90:
            continue
        z = island_h(x, y)
        if 2.5 < z < 17:
            key = rng.choice(["P:palm-detailed-bend", "P:palm-detailed-straight", "P:palm-bend", "P:palm-straight"])
            items.append((key, TP.grounded(key, x, y, island_h, s=rng.uniform(3.2, 4.2), yaw=rng.uniform(0, 6.28), sink=0.03)))
    TP.stamp("Hub_Palms", C, items)
    # shore rocks
    items = []
    for k in range(30):
        a = rng.uniform(0, 6.28)
        r = rng.uniform(140, 185)
        x, y = math.cos(a) * r, math.sin(a) * r
        key = rng.choice(["P:rocks-sand-a", "P:rocks-sand-b", "P:rocks-sand-c", "P:rocks-a", "P:rocks-b"])
        items.append((key, TP.grounded(key, x, y, island_h, s=rng.uniform(2.2, 3.6), yaw=rng.uniform(0, 6.28), sink=0.25)))
    TP.stamp("Hub_ShoreRocks", C, items)
    # island greenery (bushes/flowers on the grass ring, away from buildings)
    items = []
    while len(items) < 70:
        a = rng.uniform(0, 6.28)
        r = rng.uniform(60, 92)
        x, y = math.cos(a) * r, math.sin(a) * r
        if abs(x) < 14 and y > 50:
            continue
        key = rng.choice(["N:plant_bushLarge", "N:plant_bushDetailed", "N:plant_bush", "N:flower_redA", "N:flower_yellowA", "N:flower_purpleA", "N:grass_large", "P:grass-plant"])
        sc = 3.0 if key.startswith("P:") else rng.uniform(7, 11)
        items.append((key, TP.grounded(key, x, y, island_h, s=sc, yaw=rng.uniform(0, 6.28), sink=0.05)))
    TP.stamp("Hub_Greenery", C, items)
    # harbor life: moored boats, buoys, cargo on the docks
    items = []
    for bx, side in ((-40, -1), (40, 1)):
        for k, (key, s) in enumerate((("P:boat-row-small", 3.0), ("W:boat-fishing-small", 3.2), ("W:boat-sail-a", 3.0))):
            items.append((key, TP.xform((bx + side * 7.5, 128 + k * 11, -0.9), yaw=rng.uniform(-0.15, 0.15), s=s)))
        for k in range(5):
            key = rng.choice(["P:barrel", "P:crate", "P:crate-bottles", "P:barrel"])
            items.append((key, TP.xform((bx + rng.uniform(-1.6, 1.6), 126 + k * 6 + rng.uniform(-1, 1), 2.3), yaw=rng.uniform(0, 6.28), s=2.4)))
    for k in range(10):
        a = -0.9 + k * 0.2
        items.append(("W:buoy" if k % 3 else "W:buoy-flag", TP.xform((math.sin(a) * 120, 170 + math.cos(a) * 20, -0.8), s=2.6)))
    TP.stamp("Hub_HarborLife", C, items)


# ----------------------------------------------------------------------------- zones
def scatter_points(rng, count, y0, y1, x0=-330, x1=330, min_d=0.0, avoid=None):
    pts = []
    tries = 0
    while len(pts) < count and tries < count * 40:
        tries += 1
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        if avoid and any(math.hypot(x - ax, y - ay) < ar for ax, ay, ar in avoid):
            continue
        if min_d and any(math.hypot(x - px, y - py) < min_d for px, py in pts):
            continue
        pts.append((x, y))
    return pts


def chunked(name, col, items, builder, max_tris=8000):
    """Builds scatter props into as few mesh objects as possible, each <= max_tris."""
    out, part, mb = [], 1, MB()
    for it in items:
        builder(mb, it)
        if mb.tri_count() > max_tris:
            out.append(mb.build("%s_%02d" % (name, part), col))
            part += 1
            mb = MB()
    if mb.tri_count() > 0:
        out.append(mb.build("%s_%02d" % (name, part), col))
    else:
        mb.bm.free()
    return out


def surface_station(name, col, P, x, y, layout, key):
    mb = MB()
    mb.cube(P["wood"], M((0, 0, 1.2), (0, 0, 0), (24, 24, 1.0)))
    for sx in (-10, 10):
        for sy in (-10, 10):
            mb.cyl(P["buoy_white"], M((sx, sy, 0)), seg=10, r1=2.2, r2=2.2, depth=2.4)  # floats
            mb.cyl(P["steel"], M((sx, sy, 3.5)), seg=6, r1=0.25, r2=0.25, depth=4)
    for k in range(4):
        mb.cyl(P["tank_yellow"], M((-6 + k * 4, 8, 3.4)), seg=8, r1=0.9, r2=0.9, depth=3.6)
    mb.cyl(P["steel"], M((0, 0, 9)), seg=6, r1=0.3, r2=0.3, depth=16)
    mb.cube(P["flag"], M((2, 0, 15.5), (0, 0, 0), (4, 0.2, 2.4)))
    mb.cube(P["steel"], M((12.4, 0, -4), (0, 0, 0), (0.5, 2.4, 11)))  # ladder
    mb.build(name, col, (x, y, 0))
    layout["stations"][key] = {"center": to_roblox((x, y, 2)), "size": [28, 26, 28], "surface": True}


def zone_markers(layout, key, pts, zfun):
    layout["markers"][key] = [to_roblox((x, y, zfun(x, y))) for x, y in pts]


def build_zone1(cols, P, layout):
    C = cols["Z1"]["props"]
    rng = random.Random(SEED + 11)
    surface_station("Station_Z1_Buoy", C, P, 170, 430, layout, "station_z1")
    avoid = [(170, 430, 25), (0, 160, 40)]
    rocks = scatter_points(rng, 170, 200, 690, min_d=10, avoid=avoid)
    chunked("Z1_Rocks", C, rocks[:100], lambda mb, p: rock(mb, P, (p[0], p[1], seabed_h(*p) - 0.5), rng.uniform(3, 9), rng))
    items = []
    for x, y in rocks[100:]:
        key = rng.choice(["Q:Rock_Medium_1", "Q:Rock_Medium_2", "Q:Rock_Medium_3", "P:rocks-sand-a", "P:rocks-sand-b", "P:rocks-sand-c"])
        sc = rng.uniform(1.4, 3.2) if key.startswith("Q:") else rng.uniform(1.6, 2.8)
        items.append((key, TP.grounded(key, x, y, seabed_h, s=sc, yaw=rng.uniform(0, 6.28), sink=0.2)))
    TP.stamp("Z1_KitRocks", C, items, tint=(0.95, 0.95, 1.0))
    grass = scatter_points(rng, 480, 170, 700, avoid=avoid)
    chunked("Z1_Seagrass", C, grass[:360], lambda mb, p: seagrass(mb, P, (p[0], p[1], seabed_h(*p)), rng))
    items = []
    for x, y in grass[360:]:
        key = rng.choice(["Q:Plant_7_Big", "Q:Plant_7_Big", "Q:Plant_1_Big", "Q:Fern_1"])
        items.append((key, TP.grounded(key, x, y, seabed_h, s=rng.uniform(1.8, 3.2), yaw=rng.uniform(0, 6.28), sink=0.05)))
    TP.stamp("Z1_SeaPlants", C, items, tint=(0.75, 0.95, 0.85))
    # landmark rock formations (navigation)
    for i, (x, y) in enumerate([(-230, 300), (250, 600), (-90, 640), (90, 320), (-260, 560), (240, 250)]):
        mb = MB()
        z = seabed_h(x, y)
        for k in range(7):
            s = rng.uniform(6, 16)
            rock(mb, P, (x + rng.uniform(-10, 10), y + rng.uniform(-10, 10), z + s * 0.2 + k * 1.5), s, rng, squash=rng.uniform(0.8, 1.3))
        mb.build("Z1_RockFormation_%d" % (i + 1), C)
    # quest fragment sites (Legacy of Neptune step 2): small cairns
    frag = scatter_points(random.Random(SEED + 12), 5, 260, 650, x0=-280, x1=280, min_d=120, avoid=avoid)
    mb = MB()
    for x, y in frag:
        z = seabed_h(x, y)
        for k in range(3):
            mb.ico(P["ruin"], M((x, y, z + 0.6 + k * 1.1), (0, 0, k), (2.4 - k * 0.6, 2.0 - k * 0.5, 1.0)), sub=1, r=0.5, jitter=0.08, rng=rng)
        mb.cube(P["glow_teal"], M((x, y, z + 4.0), (0.4, 0.4, 0), (0.6, 0.6, 0.6)))
    mb.build("Z1_QuestFragmentCairns", C)
    zone_markers(layout, "quest_fragment_z1", frag, lambda x, y: seabed_h(x, y) + 2)
    # small boat wrecks (landmarks) with scattered cargo
    items = [
        ("P:boat-row-large", TP.grounded("P:boat-row-large", -150, 520, seabed_h, s=4.0, yaw=0.6, sink=0.25, tilt=(0.25, 0.4))),
        ("W:boat-fishing-small", TP.grounded("W:boat-fishing-small", 210, 330, seabed_h, s=3.6, yaw=2.2, sink=0.3, tilt=(0.1, -0.5))),
        ("P:boat-row-small", TP.grounded("P:boat-row-small", -40, 610, seabed_h, s=3.0, yaw=4.0, sink=0.2, tilt=(0.0, 2.9))),
    ]
    r13 = random.Random(SEED + 13)
    for cx, cy in ((-150, 520), (210, 330), (-40, 610)):
        for k in range(4):
            key = r13.choice(["P:barrel", "P:crate", "P:bottle-large", "P:crate-bottles"])
            x, y = cx + r13.uniform(-12, 12), cy + r13.uniform(-12, 12)
            items.append((key, TP.grounded(key, x, y, seabed_h, s=2.4, yaw=r13.uniform(0, 6.28), sink=0.25, tilt=(r13.uniform(-0.6, 0.6), r13.uniform(-0.6, 0.6)))))
    TP.stamp("Z1_SmallBoatWrecks", C, items, props={"salvage_kind": "wreck"})


def build_zone2(cols, P, layout):
    C = cols["Z2"]["props"]
    rng = random.Random(SEED + 21)
    surface_station("Station_Z2_Buoy", C, P, -170, 1000, layout, "station_z2")
    avoid = [(-170, 1000, 30)]
    corals = scatter_points(rng, 900, 740, 1310, min_d=4, avoid=avoid)
    chunked("Z2_Coral", C, corals, lambda mb, p: coral(mb, P, (p[0], p[1], seabed_h(*p) - 0.3), rng))
    kelps = scatter_points(rng, 70, 760, 1300, avoid=avoid)
    chunked("Z2_Kelp", C, kelps, lambda mb, p: kelp(mb, P, (p[0], p[1], seabed_h(*p)), rng, rng.uniform(14, 30)))
    rocks = scatter_points(rng, 50, 740, 1310, min_d=20, avoid=avoid)
    chunked("Z2_ReefRocks", C, rocks, lambda mb, p: rock(mb, P, (p[0], p[1], seabed_h(*p) - 1), rng.uniform(6, 16), rng, squash=0.9))
    items = []
    for x, y in scatter_points(rng, 45, 740, 1310, min_d=15, avoid=avoid):
        key = rng.choice(["Q:Rock_Medium_1", "Q:Rock_Medium_2", "Q:Rock_Medium_3"])
        items.append((key, TP.grounded(key, x, y, seabed_h, s=rng.uniform(2.5, 5.0), yaw=rng.uniform(0, 6.28), sink=0.2)))
    for x, y in scatter_points(rng, 150, 740, 1310, avoid=avoid):
        key = rng.choice(["Q:Plant_7_Big", "Q:Plant_7_Big", "Q:Plant_1_Big", "Q:Fern_1"])
        items.append((key, TP.grounded(key, x, y, seabed_h, s=rng.uniform(2.0, 4.0), yaw=rng.uniform(0, 6.28), sink=0.05)))
    TP.stamp("Z2_KitReef", C, items, tint=(0.70, 0.88, 0.92))
    # rock arches / cave swim-throughs
    for i, (x, y) in enumerate([(-220, 860), (120, 1060), (-60, 1220), (240, 1250)]):
        mb = MB()
        z = seabed_h(x, y)
        seg = 9
        for k in range(seg + 1):
            a = math.pi * k / seg
            mb.ico(P["rock"], M((math.cos(a) * 14, 0, z + math.sin(a) * 14), (0, 0, rng.uniform(0, 6)), (7, 8, 6)), sub=1, r=0.5, jitter=0.1, rng=rng)
        ob = mb.build("Z2_RockArch_%d" % (i + 1), C, (x, y, 0))
        ob.rotation_euler.z = rng.uniform(0, math.pi)
    # three ruin marker sites (Legacy of Neptune step 3)
    ruins = [(-120, 820), (200, 960), (-260, 1180)]
    for i, (x, y) in enumerate(ruins):
        ruin_site_kit("Z2_RuinSite_%d" % (i + 1), C, P, x, y, random.Random(SEED + 30 + i), scale=11, tint=(0.80, 0.92, 0.95))
    zone_markers(layout, "quest_ruin_z2", ruins, lambda x, y: seabed_h(x, y) + 3)


def ruin_site(name, col, P, loc, rng, stone):
    mb = MB()
    mb.cube(stone, M((0, 0, 0.5), (0, 0, 0), (22, 16, 1.6)))
    for k in range(6):
        h = rng.uniform(3, 12)
        x, y = -8 + (k % 3) * 8, -5 + (k // 3) * 10
        mb.cyl(stone, M((x, y, h / 2 + 1), (rng.uniform(-0.1, 0.1), rng.uniform(-0.1, 0.1), 0)), seg=8, r1=1.2, r2=1.1, depth=h)
        if h < 6:
            mb.cyl(stone, M((x + 3, y + 1, 1.8), (math.pi / 2, 0, rng.uniform(0, 6))), seg=8, r1=1.1, r2=1.1, depth=6)
    mb.cube(stone, M((0, 6, 12), (0, 0, 0.05), (18, 2.4, 2)))
    mb.cube(P["glow_teal"], M((0, 0, 2.2), (0, 0, 0.6), (1.2, 1.2, 1.2)))
    mb.build(name, col, loc)


def ruin_site_kit(name, col, P, x, y, rng, scale=11, big=False, tint=None):
    """Ruined temple ring from Kenney Nature Kit statues (CC0) + original glowing quest marker."""
    items = []
    n = 9 if big else 7
    rad = scale * (2.4 if big else 1.9)
    for k in range(n):
        a = k / n * 6.283 + rng.uniform(-0.1, 0.1)
        key = rng.choice(["N:statue_column", "N:statue_columnDamaged", "N:statue_columnDamaged", "N:statue_obelisk"])
        px, py = x + math.cos(a) * rad, y + math.sin(a) * rad
        tilt = (rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12))
        items.append((key, TP.grounded(key, px, py, seabed_h, s=scale * rng.uniform(0.9, 1.2), yaw=rng.uniform(0, 6.28), sink=0.04, tilt=tilt)))
    for k in range(3):  # fallen pieces
        px, py = x + rng.uniform(-rad, rad) * 0.6, y + rng.uniform(-rad, rad) * 0.6
        items.append(("N:statue_column", TP.grounded("N:statue_column", px, py, seabed_h, s=scale, yaw=rng.uniform(0, 6.28), sink=0.1, tilt=(1.45, 0.0))))
    items.append(("N:statue_head", TP.grounded("N:statue_head", x + rad * 0.3, y - rad * 0.2, seabed_h, s=scale * (1.3 if big else 0.9), yaw=rng.uniform(0, 6.28), sink=0.12, tilt=(0.25, 0.1))))
    items.append(("N:statue_ring", TP.grounded("N:statue_ring", x - rad * 0.35, y + rad * 0.25, seabed_h, s=scale * 0.8, yaw=rng.uniform(0, 6.28), sink=0.05)))
    items.append(("N:statue_block", TP.grounded("N:statue_block", x, y, seabed_h, s=scale * 0.9, yaw=rng.uniform(0, 6.28), sink=0.3)))
    obs = TP.stamp(name, col, items, props={"salvage_kind": "ruin"}, tint=tint)
    mb = MB()
    mb.cube(P["glow_teal"], M((0, 0, 0), (0.6, 0.6, 0.6), (1.4, 1.4, 1.4)))
    mb.build(name + "_Marker", col, (x, y, seabed_h(x, y) + scale * 0.9 + 1.5), {"salvage_kind": "quest_marker"})
    return obs


def shipwreck(name, col, P, loc, L, W, D, rng, masts=2, roll=None, pitch=None, broken=0.12, mat=None):
    """Lofted low-poly hull, open deck, missing planks, broken masts. Original design."""
    mb = MB()
    bm = mb.bm
    hull_m = mat or P["wood_old"]
    idx = mb._mi(hull_m)
    n = 10
    rings = []
    for s in range(n + 1):
        t = s / n
        y = (t - 0.5) * L
        w = W / 2 * (math.sin(math.pi * (0.06 + 0.94 * t)) ** 0.55 if t > 0.12 else 0.75 + t)
        if t > 0.85:
            w *= 1 - (t - 0.85) / 0.15 * 0.95
        d = D * (0.85 + 0.15 * math.sin(math.pi * t))
        prof = [(-w, D * 0.15), (-w * 0.95, -d * 0.45), (-w * 0.55, -d * 0.9), (0, -d), (w * 0.55, -d * 0.9), (w * 0.95, -d * 0.45), (w, D * 0.15)]
        rings.append([bm.verts.new((px, y, pz)) for px, pz in prof])
    for s in range(n):
        for k in range(len(rings[0]) - 1):
            if rng.random() < broken and 1 < k < 5:
                continue
            f = bm.faces.new((rings[s][k], rings[s + 1][k], rings[s + 1][k + 1], rings[s][k + 1]))
            f.material_index = idx
    # deck planks (partial)
    widx = mb._mi(P["wood"])
    for s in range(1, n - 1):
        if rng.random() < 0.35:
            continue
        a, b = rings[s], rings[s + 1]
        f = bm.faces.new((a[0], a[-1], b[-1], b[0]))
        f.material_index = widx
    # stern cabin
    mb.cube(P["wood"], M((0, -L * 0.36, D * 0.15 + D * 0.5), (0, 0, 0), (W * 0.7, L * 0.16, D)))
    for k in range(masts):
        h = L * rng.uniform(0.4, 0.75)
        tilt = rng.uniform(-0.35, 0.35)
        mb.cyl(P["wood"], M((0, -L * 0.15 + k * L * 0.35, h / 2), (tilt, 0, 0)), seg=6, r1=W * 0.06, r2=W * 0.05, depth=h)
        mb.cyl(P["wood"], M((0, -L * 0.15 + k * L * 0.35, h * 0.7), (0, math.pi / 2, 0)), seg=5, r1=W * 0.04, r2=W * 0.04, depth=W * 1.4)
    ob = mb.build(name, col, loc, {"salvage_kind": "wreck"})
    ob.rotation_euler = (pitch if pitch is not None else rng.uniform(-0.08, 0.08), roll if roll is not None else rng.uniform(-0.35, 0.35), rng.uniform(0, 6.28))
    # rest the keel on the highest seabed point under the hull so the hull stays visible
    yaw = ob.rotation_euler.z
    zs = []
    for t in (-0.45, -0.2, 0.0, 0.2, 0.45):
        px, py = loc[0] - math.sin(yaw) * t * L, loc[1] + math.cos(yaw) * t * L
        zs.append(seabed_h(px, py))
    ob.location.z = max(zs) + D * 0.55
    return ob


def build_zone3(cols, P, layout):
    C = cols["Z3"]["props"]
    rng = random.Random(SEED + 41)
    # deep station: anchored diving bell on a rock shelf (underwater safe station)
    sx, sy = 230, 1430
    sz = seabed_h(sx, sy)
    mb = MB()
    mb.cyl(P["rock_dark"], M((0, 0, 3)), seg=10, r1=20, r2=16, depth=6, jitter=0.6, rng=rng)
    mb.cyl(P["steel"], M((0, 0, 12)), seg=16, r1=8, r2=8, depth=12)
    mb.sphere(P["steel"], M((0, 0, 18)), u=16, v=8, r=8)
    mb.cyl(P["glow_teal"], M((0, -8.1, 12), (math.pi / 2, 0, 0)), seg=12, r1=2.5, r2=2.5, depth=0.4)
    for k in range(4):
        mb.cyl(P["tank_yellow"], M((-9 + k * 6, 10, 8)), seg=8, r1=1, r2=1, depth=4)
    mb.cyl(P["steel"], M((0, 0, -sz / 2 + 20)), seg=6, r1=0.4, r2=0.4, depth=-sz - 20)  # guide cable to surface
    mb.build("Station_Z3_DivingBell", C, (sx, sy, sz))
    layout["stations"]["station_z3"] = {"center": to_roblox((sx, sy, sz + 12)), "size": [40, 30, 40], "surface": False}
    avoid = [(sx, sy, 35), (ARENA_C[0], ARENA_C[1], ARENA_R + 30)]
    # wrecks
    wrecks = [(-200, 1450), (90, 1520), (-250, 1650), (220, 1680), (-120, 1880), (180, 1880)]
    kinds = ["P:ship-wreck", "P:ship-ghost", "P:ship-wreck", "P:ship-ghost", "P:ship-wreck", "P:ship-ghost"]
    for i, (x, y) in enumerate(wrecks):
        rw = random.Random(SEED + 50 + i)
        key = kinds[i]
        tilt = (rw.uniform(-0.12, 0.12), rw.choice([-1, 1]) * rw.uniform(0.25, 0.55))
        TP.stamp("Z3_Shipwreck_%d" % (i + 1), C, [(key, TP.grounded(key, x, y, seabed_h, s=rw.uniform(4.6, 6.2), yaw=rw.uniform(0, 6.28), sink=0.12, tilt=tilt, use="mean"))], props={"salvage_kind": "wreck"}, tint=Z3_TINT)
    # rock pillars
    pillars = scatter_points(rng, 45, 1360, 1940, min_d=25, avoid=avoid)
    chunked("Z3_RockPillars", C, pillars, lambda mb, p: mb.cyl(P["rock_dark"], M((p[0], p[1], seabed_h(*p) + 6), (rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15), rng.uniform(0, 6))), seg=6, r1=rng.uniform(3, 6), r2=rng.uniform(1, 3), depth=rng.uniform(14, 40), jitter=0.8, rng=rng))
    # debris: crates, barrels, anchors, cannons
    debris = scatter_points(rng, 90, 1360, 1940, min_d=6, avoid=avoid)

    def deb(mb, p):
        x, y = p
        z = seabed_h(x, y)
        k = rng.random()
        if k < 0.4:
            mb.cube(P["wood_old"], M((x, y, z + 1), (rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), rng.uniform(0, 6)), (2.4, 2.4, 2.4)))
        elif k < 0.7:
            mb.cyl(P["wood_old"], M((x, y, z + 1), (math.pi / 2 * rng.random(), 0, rng.uniform(0, 6))), seg=8, r1=1, r2=1, depth=2.6)
        elif k < 0.85:
            mb.cyl(P["metal"], M((x, y, z + 0.8), (math.pi / 2, 0, rng.uniform(0, 6))), seg=8, r1=0.7, r2=0.5, depth=5)
        else:
            a = rng.uniform(0, 6)
            mb.cyl(P["metal"], M((x, y, z + 3), (0.3, 0, a)), seg=6, r1=0.4, r2=0.4, depth=7)
            mb.cyl(P["metal"], M((x, y, z + 0.6), (0, math.pi / 2, a)), seg=6, r1=0.4, r2=0.4, depth=5)

    chunked("Z3_Debris", C, debris[:30], deb)
    items = []
    for x, y in debris[30:]:
        key = rng.choice(["P:barrel", "P:barrel", "P:crate", "P:crate-bottles", "P:cannon", "P:cannon-ball", "P:bottle-large", "P:chest", "P:mast"])
        sc = 2.2 if key != "P:mast" else 3.0
        tilt = (rng.uniform(-0.7, 0.7), rng.uniform(-0.7, 0.7)) if key != "P:mast" else (1.4, 0.0)
        items.append((key, TP.grounded(key, x, y, seabed_h, s=sc, yaw=rng.uniform(0, 6.28), sink=0.25, tilt=tilt)))
    TP.stamp("Z3_KitDebris", C, items, tint=Z3_TINT)
    # whale ribcage landmark
    mb = MB()
    wx, wy = -60, 1420
    wz = seabed_h(wx, wy)
    for k in range(10):
        mb.cyl(P["bone"], M((0, k * 4 - 18, 1.5), (math.pi / 2, 0, 0)), seg=6, r1=1.2, r2=1.0, depth=4)
        for s in (-1, 1):
            for j in range(4):
                a = j / 4 * math.pi * 0.55
                mb.cyl(P["bone"], M((s * (3 + math.sin(a) * 9), k * 4 - 18, 1 + math.sin(a * 1.6) * 9), (0, s * (a + 0.3), 0)), seg=5, r1=0.5, r2=0.4, depth=5)
    ob = mb.build("Z3_WhaleRibcage", C, (wx, wy, wz))
    ob.rotation_euler.z = 0.7
    # sunken kingdom marker sites + Neptune's Trial altars
    kingdom = [(-280, 1560), (300, 1560), (-300, 1800)]
    for i, (x, y) in enumerate(kingdom):
        ruin_site("Z3_SunkenKingdom_%d" % (i + 1), C, P, (x, y, seabed_h(x, y)), random.Random(SEED + 70 + i), P["ruin_dark"])
        ruin_site_kit("Z3_SunkenKingdomStatues_%d" % (i + 1), C, P, x + 4, y + 22, random.Random(SEED + 80 + i), scale=14, big=True, tint=Z3_TINT)
    zone_markers(layout, "quest_kingdom_z3", kingdom, lambda x, y: seabed_h(x, y) + 3)
    altars = [(-160, 1560), (150, 1610), (60, 1900)]
    mb = MB()
    for x, y in altars:
        z = seabed_h(x, y)
        for k in range(3):
            mb.cube(P["ruin_dark"], M((x, y, z + 0.6 + k * 1.2), (0, 0, 0.785 * k), (9 - k * 2.5, 9 - k * 2.5, 1.2)))
        mb.ico(P["glow_gold"], M((x, y, z + 5.5)), sub=1, r=1.2)
    mb.build("Z3_NeptuneAltars", C)
    zone_markers(layout, "quest_altar_z3", altars, lambda x, y: seabed_h(x, y) + 3)
    build_arena(cols, P, layout, rng)


def build_arena(cols, P, layout, rng):
    C = cols["Z3"]["arena"]
    cx, cy = ARENA_C
    mb = MB()
    for k in range(26):
        a = k / 26 * 6.283
        if 0.8 < (a % 6.283) < 1.25:  # entrance gap toward the south-east
            continue
        x, y = cx + math.cos(a) * (ARENA_R + 6), cy + math.sin(a) * (ARENA_R + 6)
        h = rng.uniform(25, 45)
        mb.cyl(P["rock_dark"], M((x, y, seabed_h(x, y) + h / 2 - 4), (rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(0, 6))), seg=5, r1=rng.uniform(5, 8), r2=rng.uniform(1, 3), depth=h, jitter=1.0, rng=rng)
    mb.build("Z3_DreadjawArena_RimSpires", C)
    # giant wreck inside the arena edge (landmark/cover), original design
    key = "P:ship-wreck"
    TP.stamp("Z3_DreadjawArena_GiantWreck", C, [(key, TP.grounded(key, cx - 58, cy + 48, seabed_h, s=9.5, yaw=2.3, sink=0.15, tilt=(0.05, 0.5), use="mean"))], props={"salvage_kind": "wreck"}, tint=Z3_TINT)
    layout["arena_dreadjaw"] = {"center": to_roblox((cx, cy, -245)), "radius": ARENA_R, "floor_y": -245, "entrance_dir_deg": 58}


def boundary_boulders(cols, P):
    rng = random.Random(SEED + 5)
    for key, y0, y1, dark in (("Z1", 160, 700, False), ("Z2", 720, 1320, False), ("Z3", 1340, 1950, True)):
        pts = []
        for k in range(40):
            side = -1 if k % 2 else 1
            y = rng.uniform(y0, y1)
            x = side * rng.uniform(330, 400)
            pts.append((x, y))
        chunked(key + "_BoundaryBoulders", cols[key]["props"], pts, lambda mb, p: rock(mb, P, (p[0], p[1], seabed_h(*p) - 3), rng.uniform(14, 30), rng, dark=dark, squash=1.1))


def zone_gates(cols, P, layout):
    C = cols["Hub"]["props"]
    mb = MB()
    for gy, colr in ((705, P["buoy_red"]), (1325, P["buoy_red"])):
        for x in range(-320, 330, 40):
            mb.cyl(colr, M((x, gy, 0.6)), seg=10, r1=1.8, r2=1.2, depth=3)
            mb.cyl(P["buoy_white"], M((x, gy, 2.4)), seg=10, r1=1.2, r2=0.4, depth=1.2)
    mb.build("ZoneGate_BuoyLines", C)
    layout["zone_gates"] = {
        "zone_1_to_2": {"plane_roblox_z": -705, "requires_dive_set": 2},
        "zone_2_to_3": {"plane_roblox_z": -1325, "requires_dive_set": 3},
    }


# ----------------------------------------------------------------------------- ambient fish (render only)
def fish_schools(col):
    """Quaternius Animated Fish (CC0) placed as static schools for renders only. In game, fish are
    spawned at runtime from the rigged FBX in assets/thirdparty/quaternius_animated_fish/."""
    rng = random.Random(SEED + 300)
    items = []
    for cx, cy, cz, n, kinds in (
        (-40, 470, -26, 26, [("F:Fish1", 0.32), ("F:Fish2", 0.28)]),
        (-150, 930, -62, 30, [("F:Fish3", 0.30), ("F:Fish2", 0.28)]),
        (-200, 1060, -70, 1, [("F:Manta_ray", 1.1)]),
        (-120, 1480, -150, 18, [("F:Fish1", 0.30)]),
        (60, 230, -6, 2, [("F:Dolphin", 0.9)]),
    ):
        yaw = rng.uniform(0, 6.28)
        for k in range(n):
            key, sc = rng.choice(kinds)
            off = Vector((rng.gauss(0, 7), rng.gauss(0, 7), rng.gauss(0, 3))) if n > 2 else Vector((k * 14, 0, 0))
            items.append((key, TP.xform((cx + off.x, cy + off.y, cz + off.z), yaw + rng.uniform(-0.2, 0.2), sc)))
    return TP.stamp("RENDER_FishSchools", col, items)


# ----------------------------------------------------------------------------- reference + water
def r6_reference(col, P):
    """R6 proportions in studs: legs 1x2x1 each, torso 2x2x1, arms 1x2x1, head ~1.2x1.2x1.2 => ~5 studs tall."""
    mb = MB()
    m = P["r6"]
    mb.cube(m, M((-0.5, 0, 1), (0, 0, 0), (1, 1, 2)))
    mb.cube(m, M((0.5, 0, 1), (0, 0, 0), (1, 1, 2)))
    mb.cube(m, M((0, 0, 3), (0, 0, 0), (2, 1, 2)))
    mb.cube(m, M((-1.5, 0, 3), (0, 0, 0), (1, 1, 2)))
    mb.cube(m, M((1.5, 0, 3), (0, 0, 0), (1, 1, 2)))
    mb.cube(m, M((0, 0, 4.6), (0, 0, 0), (1.2, 1.2, 1.2)))
    return mb.build("REF_R6_Mannequin_5studs", col, (6, -25, island_h(6, -25)))


def water_plane(col, P):
    mb = MB()
    mb.cube(P["water"], M((0, 790, -0.1), (0, 0, 0), (1000, 2600, 0.2)))
    return mb.build("RENDER_WaterSurface", col)


# ----------------------------------------------------------------------------- layout json
def layout_base():
    return {
        "schema": 1,
        "units": "studs",
        "coordinate_note": "Roblox coordinates. Roblox (X,Y,Z) = Blender (x, z, -y). Water surface Y=0.",
        "seed": SEED,
        "water_surface_y": 0,
        "spawn": None,
        "npcs": {},
        "interactables": {},
        "stations": {},
        "zones": {
            "main_island": {"min": [-200, -30, -200], "max": [200, 60, 200]},
            "zone_1": {"min": [-330, -60, -705], "max": [330, 5, -150], "depth_label": "0-15 m", "dive_set": 1},
            "zone_2": {"min": [-330, -140, -1325], "max": [330, 5, -705], "depth_label": "15-40 m", "dive_set": 2},
            "zone_3": {"min": [-330, -260, -1960], "max": [330, 5, -1325], "depth_label": "40-100 m", "dive_set": 3},
        },
        "dig_volumes_xz": {
            "zone_1": [[-300, -680, 300, -200]],
            "zone_2": [[-300, -1300, 300, -740]],
            "zone_3": [[-300, -1930, 300, -1360]],
        },
        "markers": {},
    }


# ----------------------------------------------------------------------------- export
def select_only(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    if objs:
        bpy.context.view_layer.objects.active = objs[0]


def export_group(objs, path_noext):
    select_only(objs)
    bpy.ops.export_scene.fbx(
        filepath=path_noext + ".fbx",
        use_selection=True,
        object_types={"MESH"},
        axis_forward="-Z",
        axis_up="Y",
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        mesh_smooth_type="FACE",
        use_mesh_modifiers=True,
        bake_space_transform=False,
        add_leaf_bones=False,
        path_mode="COPY",
        embed_textures=True,
    )
    bpy.ops.export_scene.gltf(filepath=path_noext + ".glb", export_format="GLB", use_selection=True, export_yup=True, export_apply=True)


def heightmap(path_png, meta_path):
    """16-bit grayscale heightmap of seabed+island for Roblox Terrain import, 4 studs/pixel."""
    step = 4
    x0, x1, y0, y1 = -480, 480, -480, 2080
    w, h = (x1 - x0) // step, (y1 - y0) // step
    hmin, hmax = -260.0, 40.0
    img = bpy.data.images.new("heightmap", width=w, height=h, alpha=False, float_buffer=True, is_data=True)
    px = [0.0] * (w * h * 4)
    for j in range(h):
        # image row 0 is bottom in Blender; we want north (deep) at top -> row index j = y ascending
        y = y0 + j * step
        for i in range(w):
            x = x0 + i * step
            z = seabed_h(x, y)
            if math.hypot(x, y) < 200:
                z = max(z, island_h(x, y))
            v = (z - hmin) / (hmax - hmin)
            k = (j * w + i) * 4
            px[k] = px[k + 1] = px[k + 2] = v
            px[k + 3] = 1.0
    img.pixels.foreach_set(px)
    img.file_format = "PNG"
    img.filepath_raw = path_png
    scn = bpy.context.scene
    s = scn.render.image_settings
    s.file_format = "PNG"
    s.color_mode = "BW"
    s.color_depth = "16"
    img.save_render(path_png, scene=scn)
    meta = {
        "image": os.path.basename(path_png),
        "pixel_size_studs": step,
        "width_px": w,
        "height_px": h,
        "roblox_region_min": [x0, hmin, -y1],
        "roblox_region_max": [x1, hmax, -y0],
        "height_black": hmin,
        "height_white": hmax,
        "orientation": "image top = deep north = Roblox -Z (most negative Z)",
    }
    with open(meta_path, "w") as f:
        json.dump(meta, f, indent=2)


# ----------------------------------------------------------------------------- renders
def setup_render(samples=24):
    import addon_utils

    addon_utils.enable("cycles", default_set=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = samples
    try:
        s.cycles.use_denoising = True
    except Exception:
        pass
    s.render.resolution_x, s.render.resolution_y = 1600, 900
    s.view_settings.view_transform = "AgX"
    w = bpy.data.worlds.new("World")
    s.world = w
    try:
        w.use_nodes = True
    except Exception:
        pass
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 2.4
    so = bpy.data.objects.new("RENDER_Sun", sun)
    so.rotation_euler = (math.radians(40), math.radians(15), math.radians(30))
    s.collection.objects.link(so)


def world_color(rgb, strength=1.0):
    w = bpy.context.scene.world
    bg = next((n for n in w.node_tree.nodes if n.type == "BACKGROUND"), None) if w.node_tree else None
    if bg:
        bg.inputs[0].default_value = (*rgb, 1)
        bg.inputs[1].default_value = strength
    w.color = rgb


def cam(name, loc, look_at, ortho=None, lens=28):
    c = bpy.data.cameras.new(name)
    if ortho:
        c.type = "ORTHO"
        c.ortho_scale = ortho
    else:
        c.lens = lens
    c.clip_end = 6000
    o = bpy.data.objects.new(name, c)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    d = Vector(look_at) - Vector(loc)
    o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return o


def labels(col, P):
    items = [("MAIN ISLAND", (0, -40)), ("ZONE 1  Sunlight Coast", (0, 430)), ("ZONE 2  Coral Garden", (0, 1020)), ("ZONE 3  Shipwreck Graveyard", (0, 1560)), ("DREADJAW ARENA", (0, 1730))]
    out = []
    for text, (x, y) in items:
        cu = bpy.data.curves.new("lbl", "FONT")
        cu.body = text
        cu.size = 34 if "ZONE" in text or "MAIN" in text else 22
        cu.align_x = "CENTER"
        cu.extrude = 0.5
        o = bpy.data.objects.new("RENDER_Label_" + text.split()[0], cu)
        o.location = (x - 60, y, 80)
        o.rotation_euler.z = math.pi / 2
        o.data.materials.append(mat("label", (1, 1, 1), emission=2.0))
        col.objects.link(o)
        out.append(o)
    return out


def render(path, camera, hide=()):
    s = bpy.context.scene
    s.camera = camera
    for o in hide:
        o.hide_render = True
    s.render.filepath = path
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGB"
    s.render.image_settings.color_depth = "8"
    t = time.time()
    bpy.ops.render.render(write_still=True)
    for o in hide:
        o.hide_render = False
    print("rendered", os.path.basename(path), round(time.time() - t, 1), "s")


# ----------------------------------------------------------------------------- main
def main():
    args = sys.argv[1:]
    root = ROOT
    if "--root" in args:
        root = args[args.index("--root") + 1]
    root = os.path.abspath(root or os.getcwd())
    do_render = "--no-render" not in args
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    TP.init(root)
    sc = bpy.context.scene
    sc.unit_settings.system = "NONE"  # 1 BU = 1 stud
    P = palette()
    top = coll("TheSalvage_World")
    cols = {}
    for key, label in (("Hub", "00_MainIsland_Hub"), ("Z1", "01_Zone1_SunlightCoast"), ("Z2", "02_Zone2_CoralGarden"), ("Z3", "03_Zone3_ShipwreckGraveyard")):
        c = coll(label, top)
        cols[key] = {"root": c, "terrain": coll(label + "_Terrain", c), "seabed": coll(label + "_Seabed", c), "props": coll(label + "_Props", c)}
    cols["Z3"]["arena"] = coll("03_Zone3_DreadjawArena", cols["Z3"]["root"])
    ref = coll("99_Reference_NoExport")
    rend = coll("98_RenderOnly_NoExport")
    layout = layout_base()

    build_island(cols, P)
    build_seabed(None, P, cols)
    build_hub(cols, P, layout)
    zone_gates(cols, P, layout)
    boundary_boulders(cols, P)
    build_zone1(cols, P, layout)
    build_zone2(cols, P, layout)
    build_zone3(cols, P, layout)
    mannequin = r6_reference(ref, P)
    fish_schools(rend)
    water = water_plane(rend, P)
    print("built in", round(time.time() - t0, 1), "s")

    out_blend = os.path.join(root, "assets", "blend")
    out_exp = os.path.join(root, "assets", "exports", "world")
    out_ter = os.path.join(root, "assets", "exports", "terrain")
    out_man = os.path.join(root, "assets", "manifest")
    out_ren = os.path.join(root, "docs", "renders")
    for d in (out_blend, out_exp, out_ter, out_man, out_ren):
        os.makedirs(d, exist_ok=True)

    # ---- exports
    groups = {
        "MainIsland_Terrain": list(cols["Hub"]["terrain"].objects),
        "MainIsland_Hub_Props": list(cols["Hub"]["props"].objects),
        "Zone1_Props": list(cols["Z1"]["props"].objects),
        "Zone2_Props": list(cols["Z2"]["props"].objects),
        "Zone3_Props": list(cols["Z3"]["props"].objects),
        "Zone3_DreadjawArena": list(cols["Z3"]["arena"].objects),
        "Seabed_Zone1_Tiles": list(cols["Z1"]["seabed"].objects),
        "Seabed_Zone2_Tiles": list(cols["Z2"]["seabed"].objects),
        "Seabed_Zone3_Tiles": list(cols["Z3"]["seabed"].objects),
    }
    manifest = []
    for gname, objs in groups.items():
        export_group(objs, os.path.join(out_exp, gname))
        for o in objs:
            dims = o.dimensions
            manifest.append({"group": gname, "object": o.name, "tris": tris_of(o), "size_studs_xyz_roblox": [round(dims.x, 1), round(dims.z, 1), round(dims.y, 1)], "materials": [m.name for m in o.data.materials]})
    export_group([mannequin], os.path.join(out_exp, "REF_R6_Mannequin_5studs"))
    heightmap(os.path.join(out_ter, "seabed_heightmap_16bit.png"), os.path.join(out_ter, "seabed_heightmap.json"))
    with open(os.path.join(out_man, "world_layout.json"), "w") as f:
        json.dump(layout, f, indent=2)
    with open(os.path.join(out_man, "world_objects.json"), "w") as f:
        json.dump({"seed": SEED, "blender": bpy.app.version_string, "objects": manifest}, f, indent=1)
    with open(os.path.join(out_man, "thirdparty_usage.json"), "w") as f:
        json.dump({"note": "CC0 third-party models placed in the world; see assets/thirdparty/README.md. RENDER_* objects are not exported.", "models": TP.usage_report()}, f, indent=1)
    total = sum(m["tris"] for m in manifest)
    biggest = max(manifest, key=lambda m: m["tris"])
    print("objects", len(manifest), "total tris", total, "max", biggest["object"], biggest["tris"])

    # ---- renders
    if do_render:
        setup_render()
        lbls = labels(rend, P)
        world_color((0.55, 0.75, 0.90), 1.0)
        map_cam = cam("CAM_Map", (0, 790, 2600), (0, 790, 0), ortho=2620)
        map_cam.rotation_euler = (0, 0, math.pi / 2)
        render(os.path.join(out_ren, "world_overview_map.png"), map_cam, hide=[water])
        for o in lbls:
            o.hide_render = True
        render(os.path.join(out_ren, "world_overview_3q.png"), cam("CAM_3Q", (-900, -700, 700), (0, 900, -120), lens=24), hide=[water])
        render(os.path.join(out_ren, "hub_main_island.png"), cam("CAM_Hub", (150, -230, 110), (0, 10, 5), lens=26))
        world_color((0.20, 0.55, 0.70), 0.8)
        render(os.path.join(out_ren, "zone1_sunlight_coast.png"), cam("CAM_Z1", (60, 260, -12), (-60, 520, -42), lens=22), hide=[water])
        world_color((0.08, 0.35, 0.45), 0.7)
        render(os.path.join(out_ren, "zone2_coral_garden.png"), cam("CAM_Z2", (-40, 800, -40), (-140, 980, -85), lens=22), hide=[water])
        world_color((0.04, 0.08, 0.14), 0.6)
        render(os.path.join(out_ren, "zone3_shipwreck_graveyard.png"), cam("CAM_Z3", (-60, 1360, -120), (-150, 1520, -175), lens=22), hide=[water])
        render(os.path.join(out_ren, "zone3_dreadjaw_arena.png"), cam("CAM_Arena", (120, 1580, -150), (-20, 1760, -235), lens=20), hide=[water])
        for o in lbls:
            o.hide_render = False

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_blend, "the_salvage_world.blend"), compress=True)
    print("done in", round(time.time() - t0, 1), "s")


if __name__ == "__main__":
    main()
