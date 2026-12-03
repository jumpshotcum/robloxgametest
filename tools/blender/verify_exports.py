"""Re-imports every exported FBX/GLB into an empty Blender scene and checks triangle counts,
the R6 scale reference height (5 studs) and per-mesh triangle limits. Evidence for the
export step only; it does NOT prove how Roblox Studio's importer will interpret the files.
Usage: python tools/blender/verify_exports.py --root .
"""
import bpy, os, sys, json

root = os.path.abspath(sys.argv[sys.argv.index("--root") + 1] if "--root" in sys.argv else os.getcwd())
exp = os.path.join(root, "assets", "exports", "world")
MAX_TRIS = 10000
report, fails = [], 0
for fn in sorted(os.listdir(exp)):
    path = os.path.join(exp, fn)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if fn.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path)
    elif fn.endswith(".glb"):
        bpy.ops.import_scene.gltf(filepath=path)
    else:
        continue
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    tris = [sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes]
    zs = [ (o.matrix_world @ v.co).z for o in meshes for v in o.data.vertices ]
    height = (max(zs) - min(zs)) if zs else 0
    row = {"file": fn, "meshes": len(meshes), "tris": sum(tris), "max_mesh_tris": max(tris) if tris else 0, "height_studs": round(height, 3)}
    ok = row["max_mesh_tris"] <= MAX_TRIS and len(meshes) > 0
    if fn.startswith("REF_R6"):
        ok = ok and abs(height - 5.2) < 0.05  # 4 (legs+torso) + head 1.2
    row["ok"] = ok
    fails += 0 if ok else 1
    report.append(row)
    print(("PASS " if ok else "FAIL ") + json.dumps(row))
with open(os.path.join(root, "assets", "manifest", "export_verification.json"), "w") as f:
    json.dump(report, f, indent=1)
print("files", len(report), "failures", fails)
sys.exit(1 if fails else 0)
