"""Glowing panes for dusk: a thin copy of the painted windows and porch lamps of every building and home.

Cut from the exported packs, so they always match the uploaded models. About a third of the windows stay dark.
DayController shows them at dusk. Run after a building or home changes:
ME_STYLE=m7 blender -b --factory-startup --python lit.py [-- --export]
"""

import os
import random
import re
import sys
import zlib

import bmesh
import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "lib")]
import me_kit as K  # noqa: E402

OUT = os.path.join(K.EXPORT_ROOT, "city")
PACKS = ["city/CityA", "city/CityB", "city/Downtown", "city/DowntownSouth", "city/Park", "looktest/Buildings", "looktest/House", "looktest/Cottage"] + [
    f"homes/Homes{n}" for n in ("Cedar", "Elm", "Park", "Estate", "Lake", "Shore", "Summit", "Hill")
]
WINDOWS, LAMPS = ("glass", "glass_dark"), ("lamp_glow",)
DARK = 0.35
# In a glass wall (more square studs than any window) each pane is lit or dark on its own.
WALL, WALL_DARK = 130, 0.6
# Just in front of the painted glass, behind the bars and streaks.
OUT_BY = 0.035


def islands(bm):
    left = set(bm.faces)
    while left:
        group, queue = [], [left.pop()]
        while queue:
            face = queue.pop()
            group.append(face)
            for e in face.edges:
                for n in e.link_faces:
                    if n in left:
                        left.discard(n)
                        queue.append(n)
        yield group


def panes(group):
    """The panes of a glass wall: two triangles that share their longest edge."""
    left = {f: None for f in sorted(group, key=lambda f: f.index)}
    while left:
        face = next(iter(left))
        longest = max(face.edges, key=lambda e: e.calc_length())
        pane = [f for f in longest.link_faces if f in left]
        for f in pane:
            del left[f]
        yield pane


def cut(objs, name):
    """The lit faces of `objs` (which share an origin) as one object."""
    pick = random.Random(zlib.crc32(name.encode()))
    whole = bmesh.new()
    colors = [(K.swatch_uv(c), c in LAMPS) for c in WINDOWS + LAMPS]
    for o in objs:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.transform(o.matrix_world)
        uv = bm.loops.layers.uv.active

        def lamp_of(face):
            u = face.loops[0][uv].uv
            return next((lamp for (x, y), lamp in colors if abs(u.x - x) + abs(u.y - y) < 2e-3), None)

        lamp = {f: lamp_of(f) for f in bm.faces}
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if lamp[f] is None], context="FACES")
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        drop = []
        for group in islands(bm):
            is_lamp = lamp_of(group[0])
            if not is_lamp and sum(f.calc_area() for f in group) > WALL:
                drop += [f for pane in panes(group) if pick.random() < WALL_DARK for f in pane]
            elif not is_lamp and pick.random() < DARK:
                drop += group
        bmesh.ops.delete(bm, geom=drop, context="FACES")
        bm.normal_update()
        for v in bm.verts:
            v.co += v.normal * OUT_BY * min(v.calc_shell_factor(), 2)
        # Only the broad faces show; the thin sides of a pane do not.
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not lamp_of(f) and f.calc_area() < 0.5], context="FACES")
        mesh = bpy.data.meshes.new("part")
        bm.to_mesh(mesh)
        bm.free()
        whole.from_mesh(mesh)
    if not whole.faces:
        return None
    mesh = bpy.data.meshes.new(name)
    whole.to_mesh(mesh)
    whole.free()
    mesh.materials.append(K.palette_material())
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def main():
    K.reset_scene()
    made, total = [], 0
    for pack in PACKS:
        path = os.path.join(K.EXPORT_ROOT, pack + ".glb")
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        bpy.context.view_layer.update()
        new = [o for o in bpy.data.objects if o not in before]
        groups = {}
        for o in new:
            m = re.fullmatch(r"(ME_\w+?)(_Exterior|_Roof)?", o.name)
            home = pack.startswith("homes/") or pack in ("looktest/House", "looktest/Cottage")
            # Of a home only the shell, of the park only the gas station; tinted parts have no windows.
            if o.type != "MESH" or not m or home != bool(m[2]) or o.name.endswith("_Paint") or (pack == "city/Park" and o.name != "ME_GasStation"):
                continue
            groups.setdefault(m[1], []).append(o)
        for name, objs in groups.items():
            lit = cut(objs, name + "_Lit")
            if lit:
                made.append(lit)
                n = K.stats(lit)["triangles"]
                total += n
                print("STAT", lit.name, n)
        for o in new:
            bpy.data.objects.remove(o)
    print("TOTAL", len(made), total)
    assert all(K.stats(o)["triangles"] <= 15000 for o in made)
    if "--export" in sys.argv:
        K.export_glb(made, os.path.join(OUT, "Lit.glb"))
        K.write_manifest(made, os.path.join(OUT, "Lit.json"))


if __name__ == "__main__":
    main()
