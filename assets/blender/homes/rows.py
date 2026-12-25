"""Thick overlapping rows of tiles for the home roofs, cut from the exported packs so they fit the uploaded models.

Every slope of a ME_<Home>_Roof_Tiles mesh becomes level rows that stand off the roof at their lower edge.
Run after a roof changes: ME_STYLE=m7 blender -b --factory-startup --python rows.py [-- --export]
"""

import glob
import math
import os
import re
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "lib")]
import me_kit as K  # noqa: E402

ROW = 2.1  # studs down the slope from one row to the next
LOW, HIGH = 0.62, 0.2  # how far a row stands off the roof at its lower and upper edge


def part(points, way, lo, hi):
    """The piece of a convex or simple outline between two levels along `way`."""
    for sign, at in ((1, lo), (-1, -hi)):
        out = []
        for p, q in zip(points, points[1:] + points[:1]):
            s, t = sign * p.dot(way) - at, sign * q.dot(way) - at
            if s >= 0:
                out.append(p)
            if (s > 0 and t < 0) or (s < 0 and t > 0):
                out.append(p.lerp(q, s / (s - t)))
        points = out
        if len(points) < 3:
            return []
    return points


def rows(obj):
    bm, out = bmesh.new(), bmesh.new()
    bm.from_mesh(obj.data)
    bm.transform(obj.matrix_world)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-3)
    bm.normal_update()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not 0.1 < f.normal.z < 0.985], context="FACES")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1.5), verts=bm.verts, edges=bm.edges)
    bm.normal_update()
    for f in bm.faces:
        n = f.normal.copy()
        up = (Vector((0, 0, 1)) - n * n.z).normalized()
        points = [v.co.copy() for v in f.verts]
        lo, hi = min(p.dot(up) for p in points), max(p.dot(up) for p in points)
        if hi - lo < 1.2 or f.calc_area() < 5:
            continue  # ribs and rounded rims
        count = max(1, round((hi - lo) / ROW))
        step = (hi - lo) / count
        for k in range(count):
            a, c = lo + k * step, lo + (k + 1) * step
            ring = part(points, up, a, c)
            ring = [p for p, q in zip(ring, ring[1:] + ring[:1]) if (p - q).length > 1e-3]
            if len(ring) < 3:
                continue
            base = [out.verts.new(p) for p in ring]
            top = [out.verts.new(p + n * (LOW + (HIGH - LOW) * (p.dot(up) - a) / step)) for p in ring]
            out.faces.new(top)
            for i in range(len(ring)):
                j = (i + 1) % len(ring)
                if ring[i].dot(up) > c - 1e-3 and ring[j].dot(up) > c - 1e-3 and k < count - 1:
                    continue  # under the next row
                out.faces.new((base[i], base[j], top[j], top[i]))
    bm.free()
    out.normal_update()
    name = obj.name.replace("_Tiles", "_Rows")
    mesh = bpy.data.meshes.new(name)
    out.to_mesh(mesh)
    out.free()
    mesh.uv_layers.new(name="UVMap")
    mesh.materials.append(K.palette_material())
    made = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(made)
    return made


def main():
    K.reset_scene()
    made = []
    packs = sorted(glob.glob(os.path.join(K.EXPORT_ROOT, "homes", "*.glb"))) + [os.path.join(K.EXPORT_ROOT, "looktest", f"{n}.glb") for n in ("House", "Cottage")]
    for pack in packs:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=pack)
        bpy.context.view_layer.update()
        new = [o for o in bpy.data.objects if o not in before]
        for o in new:
            if re.fullmatch(r"ME_\w+_Roof_Tiles", o.name):
                made.append(rows(o))
                if not made[-1].data.polygons:
                    made.pop()  # a flat roof
                    continue
                print("STAT", made[-1].name, K.stats(made[-1])["triangles"])
        for o in new:
            bpy.data.objects.remove(o)
    print("TOTAL", len(made), sum(K.stats(o)["triangles"] for o in made))
    if "--export" in sys.argv:
        K.export_glb(made, os.path.join(K.EXPORT_ROOT, "homes", "Rows.glb"))


if __name__ == "__main__":
    main()
