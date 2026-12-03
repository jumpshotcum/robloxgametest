"""
THE SALVAGE - modular building assembler using Kenney Fantasy Town Kit 2.0 (CC0) pieces.

Kit conventions (measured from the GLB files):
- 1 x 1 x 1 cell, cell centered on X/Y, floor at Z = 0.
- Wall pieces sit on the cell's +X face (x 0.4..0.5); their decorated/exterior side faces -X.
  => a boundary wall with outward normal n is placed at the *outside* neighbour cell, rotated so its
     local +X points back at the building (-n). The exterior then faces +n.
- "roof"/"roof-high" slope pieces: ridge on +X (x = +0.5), eave on -X.

Buildings are described in local cells: width nx (X, roof span, 1 or 2), length ny (Y), floors.
The FRONT is the -Y side; the door goes in the front middle cell. All returned matrices are world space.
"""
import math
from collections import Counter

import bpy, bmesh
from mathutils import Matrix, Vector

import thirdparty as TP

GABLE_H = 1.14  # height of the "roof-high" ridge above the top floor (cells)


def _gable_key():
    """Original gable-end triangle (2 cells wide, thin), textured with the kit's wood colour via its colormap."""
    key = "T:_gable_tri"
    if key in TP.LIB:
        return key
    src = TP.lib("T:wall-wood").data
    uvl = src.uv_layers.active.data
    uv = Counter((round(l.uv[0], 3), round(l.uv[1], 3)) for l in uvl).most_common(1)[0][0]
    bm = bmesh.new()
    t = 0.1
    prof = [(-1.0, 0.0), (1.0, 0.0), (0.0, GABLE_H - 0.04)]
    a = [bm.verts.new((x, 0.0, z)) for x, z in prof]
    b = [bm.verts.new((x, t, z)) for x, z in prof]
    bm.faces.new(a[::-1])
    bm.faces.new(b)
    for k in range(3):
        bm.faces.new((a[k], a[(k + 1) % 3], b[(k + 1) % 3], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("LIB_T__gable_tri")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(src.materials[0])
    lay = me.uv_layers.new(name="UVMap")
    for l in lay.data:
        l.uv = uv
    ob = bpy.data.objects.new("LIB_T__gable_tri", me)
    TP._COL.objects.link(ob)
    ob.hide_render = True
    ob.hide_set(True)
    me.calc_loop_triangles()
    TP.LIB[key] = ob
    TP.INFO[key] = {"size": Vector((2.0, t, GABLE_H)), "tris": len(me.loop_triangles), "pack": "Original gable fill (Kenney Fantasy Town colormap, CC0)"}
    return key


def _m(world, cx, cy, cz, yaw):
    return world @ Matrix.Translation((cx, cy, cz)) @ Matrix.Rotation(yaw, 4, "Z")


def _yaw_for(n):
    """Yaw so that local +X points along -n (n = outward normal, unit axis vector)."""
    return math.atan2(-n[1], -n[0])


def house(world, nx, ny, floors=2, ground="wall", upper="wall-wood", roof="roof-high", door_side=-1,
          window_cycle=("wall-window-shutters", "wall", "wall-window-small"),
          upper_window_cycle=("wall-wood-window-shutters", "wall-wood", "wall-wood-window-round"),
          chimney=True, banner=None, overhang=True):
    """Returns list of (key, Matrix). world: Matrix placing the footprint centre at floor level, scale = studs/cell."""
    items = []
    ox, oy = -(nx - 1) / 2.0, -(ny - 1) / 2.0  # cell (0,0) centre in local cell units
    door_j = None
    edges = []
    for i in range(nx):
        edges.append((i, 0, (0, -1)))
        edges.append((i, ny - 1, (0, 1)))
    for j in range(ny):
        edges.append((0, j, (-1, 0)))
        edges.append((nx - 1, j, (1, 0)))
    front_mid = (nx - 1) // 2 if nx > 1 else 0
    for f in range(floors):
        k = 0
        for (i, j, n) in edges:
            cx, cy = ox + i + n[0], oy + j + n[1]
            if f == 0:
                if n == (0, door_side) and i == front_mid:
                    piece = "wall-door" if ground == "wall" else "wall-wood-door"
                else:
                    piece = window_cycle[k % len(window_cycle)]
            else:
                piece = upper_window_cycle[k % len(upper_window_cycle)]
            k += 1
            items.append(("T:" + piece, _m(world, cx, cy, f, _yaw_for(n))))
            if f == 1 and overhang and n[1] != 0:
                items.append(("T:overhang", _m(world, cx, cy, f - 1, _yaw_for(n))))
    top = floors
    # roof: span along X (nx = 2 -> two slopes meeting at the ridge; nx = 1 -> gable piece)
    for j in range(ny):
        cy = oy + j
        if nx == 2:
            items.append(("T:" + roof, _m(world, ox + 0, cy, top, 0.0)))
            items.append(("T:" + roof, _m(world, ox + 1, cy, top, math.pi)))
        else:
            g = "roof-high-gable" if roof == "roof-high" else "roof-gable"
            items.append(("T:" + g, _m(world, ox, cy, top, math.pi / 2)))
    # gable end triangles at both Y ends for 2-wide roofs (front one faces -Y)
    if nx == 2:
        g = _gable_key()
        items.append((g, _m(world, 0.0, oy - 0.5 - 0.1, top, 0.0)))
        items.append((g, _m(world, 0.0, oy + ny - 1 + 0.5, top, 0.0)))
    if chimney:
        items.append(("T:chimney", _m(world, ox + nx - 1, oy + ny - 1, top - 0.2, 0.0)))
        items.append(("T:chimney-top", _m(world, ox + nx - 1, oy + ny - 1, top + 0.8, 0.0)))
    if banner:
        n = (0, door_side)
        items.append(("T:" + banner, _m(world, ox + front_mid + 0.0 + n[0], oy + (0 if door_side < 0 else ny - 1) + n[1], 1.0, _yaw_for(n))))
    return items
