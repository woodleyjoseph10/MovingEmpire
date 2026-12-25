"""Roof covers for the shops, offices and work sites: thin sheets that lie just over the painted roofs.

Cut from the exported packs, like lit.py, so they fit the uploaded models. A sheet is named ME_<Building>_Roof_<Kind>;
DressCity.luau gives every kind its built-in material and colour. Each building has the roof its real counterpart is known
for: gravel or tar behind the parapet of a main-street shop, pale membrane on big stores and plants, seamed metal on sheds,
mills and arched halls, slate on mansards and gables, green copper on domes, planks on roof terraces, sedum on the tech
office. Run after a building changes:
ME_STYLE=m7 blender -b --factory-startup --python roofs.py [-- --export]
"""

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

OUT = os.path.join(K.EXPORT_ROOT, "city")
PACKS = ["city/CityA", "city/CityB", "city/Park", "looktest/Buildings"]
OUT_BY = 0.07
RIB = (0.24, 0.22)  # width and height of a seam
FLAT = 0.97

# Kinds with seams: studs between them, or "edges" for domes and cones (one along every meridian).
SEAMS = {"Membrane": 6.0, "Copper": "edges", "Steel": 2.6}
METAL = 2.6
# building: (kind, colours of the painted roof, lowest and highest point, studs left free along the edge of a flat roof).
# "paint" is the tinted wall colour. The grey roof of the shop kit already lies inside its parapet.
KIT = "gray"
ROOFS = {
    # Main street: built-up roofs.
    "Bakery": [("Gravel", KIT, 34, 37, 0)], "Walkup": [("Gravel", KIT, 43, 46, 0)], "Pizzeria": [("Gravel", KIT, 33, 36, 0)],
    "Hardware": [("Gravel", KIT, 23, 26, 0)], "LawOffices": [("Gravel", KIT, 49, 51, 0)],
    "Cinema": [("Tar", KIT, 37, 39, 0)], "Barber": [("Tar", KIT, 31, 34, 0)], "FireStation": [("Tar", KIT, 27, 29, 0)],
    "Hotel": [("Gravel", KIT, 63, 65, 0), ("Copper", "roof_red", 70, 90, 0)],
    "Bank": [("Gravel", KIT, 27, 29, 0), ("Copper", "roof_slate", 34, 45, 0)],
    # Roof terraces.
    "Deli": [("Deck", KIT, 22, 24, 0)], "Apartments": [("Deck", KIT, 52, 54, 0)], "Pharmacy": [("Deck", KIT, 22, 24, 0)],
    "TeaHouse": [("Deck", KIT, 33, 35, 0)],
    # Pale single-ply membrane.
    "Laundry": [("Membrane", KIT, 31, 34, 0)], "NewsStudio": [("Membrane", KIT, 49, 51, 0)], "Clinic": [("Membrane", KIT, 53, 55, 0)],
    "LogisticsCenter": [("Membrane", "white", 22, 24, 0.8), ("Membrane", "white", 25.5, 27, 0.8)],
    "ColdStorage": [("Membrane", "white", 26, 27, 0.8)], "GasStation": [("Membrane", "white", 13.5, 19, 0.8)],
    "SodaFactory": [("Membrane", "red", 18, 19.5, 0.8)],
    # Steep roofs.
    "Bookshop": [("Slate", "roof_slate", 30, 60, 0)], "MusicStore": [("Slate", "roof_slate", 30, 60, 0)],
    "Townhouse": [("Slate", "roof_slate", 40, 60, 0), ("Tar", "white", 50, 52, 0.6)],
    "Tailor": [("SlatePurple", "purple", 40, 60, 0)],
    "Florist": [("Clay", "roof_red", 30, 60, 0)], "PetShop": [("Clay", "terracotta", 30, 60, 0)],
    "IceCream": [("Shingle", "coral", 20, 31, 0), ("Tar", "white", 29, 30.6, 0.6)],
    "Library": [("Copper", "green_dark", 36, 46, 0), ("Gravel", "white", 44, 46, 0.6)],
    "Museum": [("Copper", "mint", 26, 60, 0), ("Gravel", "white", 20, 21.5, 0.8)],
    # Seamed metal: mills, sheds, halls and stores.
    "ToyShop": [("SeamRed", "coral", 34, 60, 0)], "Loft": [("Seam", "steel", 49, 70, 0)], "ToolWorks": [("Seam", "steel", 20, 29, 0)],
    "Arcade": [("SeamMagenta", "magenta", 20, 60, 0)], "Supermarket": [("SeamWhite", "offwhite", 15.5, 60, 0)],
    "Gym": [("SeamPurple", "purple", 25, 60, 0)], "BikeShop": [("SeamTeal", "fabric_teal", 22, 60, 0)],
    "Diner": [("Steel", "red", 12.5, 19, 0)], "HarborStore": [("SeamRed", "roof_red", 20, 60, 0)],
    "Market": [("SeamGreen", "green_dark", 15, 60, 0)], "NorthWarehouse": [("Seam", "roof_slate", 18, 60, 0)],
    "RailDepot": [("Seam", "roof_slate", 13, 60, 0), ("Slate", "roof_red", 34, 60, 0)],
    "LumberYard": [("SeamRed", "paint", 0, 30, 0), ("Seam", "roof_red", 11, 20, 0)],
    "FleetGarage": [("SeamNavy", "navy", 22, 60, 0), ("SeamOrange", "brand_orange", 22, 60, 0)],
    "PlazaTower": [("SeamPurple", "purple", 60, 100, 0), ("Gravel", "white", 12, 13, 1)],
    # Offices and plants with plain flat roofs.
    "CityTower": [("Gravel", "white", 58, 104, 1), ("Gravel", "mustard", 16, 17, 1)],
    "HarborOffices": [("Gravel", "white", 52.5, 54, 0.8)], "TechHub": [("Sedum", "white", 13, 38, 1)],
    "RoundTower": [("Gravel", "white", 69.5, 71, 0.8)], "FreightYard": [("Tar", "white", 11.5, 12.5, 0.8), ("Tar", "mustard", 19.5, 20.5, 0.8)],
    "GlassWorks": [("Gravel", "white", 15, 16, 0.8)], "PowerPlant": [("Tar", "yellow", 14, 15, 0.8)],
    "HQ": [("Gravel", "white", 24, 25.2, 1), ("Gravel", "white", 35, 36.5, 1)], "DepotGarage": [("Gravel", "navy", 14, 15, 0.8)],
}


def rib(out, a, b, normal):
    """A seam along the line from a to b, standing on a surface with this normal."""
    w, h = RIB
    side = (b - a).cross(normal).normalized() * w / 2
    low = [a - side, a + side, b + side, b - side]
    v = [out.verts.new(p - normal * 0.02) for p in low] + [out.verts.new(p + normal * h) for p in low]
    for f in ((4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        out.faces.new([v[i] for i in f])


def crossing(points, axis, at):
    """Where the line `axis` = `at` enters and leaves a convex outline."""
    hits = []
    for p, q in zip(points, points[1:] + points[:1]):
        s, t = p.dot(axis) - at, q.dot(axis) - at
        if (s < 0) != (t < 0):
            hits.append(p.lerp(q, s / (s - t)))
    return hits if len(hits) == 2 and (hits[0] - hits[1]).length > 0.4 else None


def seams(bm, spacing):
    out = bmesh.new()
    if spacing == "edges":
        for e in bm.edges:
            if len(e.link_faces) != 2:
                continue
            a, b = e.verts[0].co, e.verts[1].co
            normal = (e.link_faces[0].normal + e.link_faces[1].normal).normalized()
            if abs(b.z - a.z) > 0.03 * (b - a).length and e.calc_face_angle() > 0.03 and (b - a).length > 0.5:
                down = Vector((normal.x, normal.y, 0))
                if abs((b - a).normalized().dot(Vector((-down.y, down.x, 0)))) < 0.35:
                    rib(out, a, b, normal)
    # A dome has many meridians; a mansard or a pyramid only its corners, so its slopes get seams too.
    if spacing != "edges" or len(out.faces) < 60:
        step = METAL if spacing == "edges" else spacing
        for f in bm.faces:
            down = Vector((f.normal.x, f.normal.y, 0))
            # Seams run down the slope; on a flat roof from front to back.
            axis = Vector((-down.y, down.x, 0)).normalized() if down.length > 0.02 else Vector((1, 0, 0))
            axis = axis if (axis.x, axis.y) > (-axis.x, -axis.y) else -axis
            points = [v.co.copy() for v in f.verts]
            low, high = min(p.dot(axis) for p in points), max(p.dot(axis) for p in points)
            for k in range(math.ceil((low + 0.2) / step), math.floor((high - 0.2) / step) + 1):
                hits = crossing(points, axis, k * step + 1e-4)
                if hits:
                    rib(out, hits[0], hits[1], f.normal)
    return out


def cut(objs, name, layers):
    """One sheet of a kind, from all its `layers`."""
    whole = bmesh.new()
    kind = layers[0][0]
    for _, color, low, high, inset in layers:
        for o in objs:
            if (color == "paint") != o.name.endswith("_Paint"):
                continue
            bm = bmesh.new()
            bm.from_mesh(o.data)
            bm.transform(o.matrix_world)
            bm.normal_update()
            uv = bm.loops.layers.uv.active
            want = None if color == "paint" else K.swatch_uv(color)

            def roof(f):
                u = f.loops[0][uv].uv
                right = want is None or abs(u.x - want[0]) + abs(u.y - want[1]) < 2e-3
                z = f.calc_center_median().z
                # Level kinds take the level faces only, not the rounded rim.
                return right and low < z < high and f.normal.z > (FLAT if inset or color == KIT else 0.12)

            bmesh.ops.delete(bm, geom=[f for f in bm.faces if not roof(f)], context="FACES")
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-3)
            # Tools standing on the roof and narrow trims are no roof.
            groups, left = [], set(bm.faces)
            while left:
                group, queue = [], [left.pop()]
                while queue:
                    f = queue.pop()
                    group.append(f)
                    for n in {n for e in f.edges for n in e.link_faces} & left:
                        left.discard(n)
                        queue.append(n)
                groups.append(group)
            small = [f for g in groups if sum(f.calc_area() for f in g) < 25 for f in g]
            bmesh.ops.delete(bm, geom=small, context="FACES")
            bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1), verts=bm.verts, edges=bm.edges)
            if inset:
                rim = bmesh.ops.inset_region(bm, faces=bm.faces, thickness=inset, use_boundary=True)["faces"]
                bmesh.ops.delete(bm, geom=rim, context="FACES")
            bm.normal_update()
            for v in bm.verts:
                v.co += v.normal * OUT_BY * min(v.calc_shell_factor(), 2)
            spacing = METAL if kind.startswith("Seam") else SEAMS.get(kind)
            parts = [bm] + ([seams(bm, spacing)] if spacing and bm.faces else [])
            for part in parts:
                mesh = bpy.data.meshes.new("part")
                part.to_mesh(mesh)
                part.free()
                whole.from_mesh(mesh)
    assert whole.faces, f"{name}: nothing to cover"
    whole.normal_update()
    mesh = bpy.data.meshes.new(name)
    whole.to_mesh(mesh)
    whole.free()
    mesh.uv_layers.new(name="UVMap") if not mesh.uv_layers else None
    mesh.materials.append(K.palette_material())
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def main():
    K.reset_scene()
    made, seen = [], set()
    for pack in PACKS:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(K.EXPORT_ROOT, pack + ".glb"))
        bpy.context.view_layer.update()
        new = [o for o in bpy.data.objects if o not in before]
        groups = {}
        for o in new:
            m = re.fullmatch(r"ME_(\w+?)(_Paint)?", o.name)
            if o.type == "MESH" and m and m[1] in ROOFS:
                groups.setdefault(m[1], []).append(o)
        for name, objs in groups.items():
            seen.add(name)
            kinds = {}
            for layer in ROOFS[name]:
                kinds.setdefault(layer[0], []).append(layer)
            for kind, layers in kinds.items():
                made.append(cut(objs, f"ME_{name}_Roof_{kind}", layers))
                s = K.stats(made[-1])
                print("STAT", made[-1].name, s["triangles"], round(sum(p.area for p in made[-1].data.polygons)), s["size_studs_roblox"])
        for o in new:
            bpy.data.objects.remove(o)
    assert seen == set(ROOFS), set(ROOFS) - seen
    print("TOTAL", len(made), sum(K.stats(o)["triangles"] for o in made))
    assert all(K.stats(o)["triangles"] <= 15000 for o in made)
    if "--export" in sys.argv:
        K.export_glb(made, os.path.join(OUT, "Roofs.glb"))
        K.write_manifest(made, os.path.join(OUT, "Roofs.json"))


if __name__ == "__main__":
    main()
