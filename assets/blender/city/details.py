"""Small raised details for the walls, laid over the exported packs so they fit the models as they are.

Wooden walls get the edges of their boards, metal ones ribs (ME_<design>_Boards, a little darker than the wall); the others get a few
raised bricks or stone blocks (ME_<design>_Bricks). A piece is only put where a ray from outside meets
bare wall, so windows, signs and porches stay free. The kinds are the material names in KINDS below.
Run after a building or home changes: ME_STYLE=m7 blender -b --factory-startup --python details.py [-- --export]
With --base it does the company lots instead (export/m7/base) and writes LotDetails.glb there.
"""

import glob
import json
import os
import random
import re
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "..", "lib")]
import me_kit as K  # noqa: E402

KINDS = dict(p.split(":") for p in """Bakery:Plaster Walkup:Brick Bookshop:Plaster Deli:Plaster Cinema:Brick Hotel:Concrete Pizzeria:Plaster Florist:WoodPlanks
Bank:Concrete Townhouse:Brick ToyShop:Plaster Hardware:WoodPlanks Barber:Plaster Apartments:Brick Gym:Concrete IceCream:WoodPlanks
FireStation:Brick Diner:Plaster MusicStore:Brick Laundry:Plaster Loft:Brick Market:WoodPlanks CityTower:Concrete
HarborOffices:Plaster TechHub:Concrete RoundTower:Sandstone PlazaTower:Concrete Museum:Concrete NorthWarehouse:Metal
FreightYard:Concrete LogisticsCenter:Metal RailDepot:Brick ColdStorage:Metal LumberYard:WoodPlanks ToolWorks:Brick
GlassWorks:Concrete GasStation:Plaster PowerPlant:Concrete SodaFactory:Brick HQ:Plaster FleetGarage:Metal DepotGarage:Metal
HarborStore:WoodPlanks BikeShop:Brick LawOffices:Concrete NewsStudio:Concrete Pharmacy:Plaster Arcade:Brick PetShop:Plaster
Supermarket:Brick Library:Brick Clinic:Plaster Tailor:Brick TeaHouse:WoodPlanks BroadwayStore:Brick VioletHouse:Brick
BlueGable:Plaster ClayStack:Plaster StoopLofts:Brick SunstoneTower:Concrete BalconyFlats:Plaster MintHouse:Brick
MetroOffices:Concrete RubyHouse:Brick RadioHouse:Sandstone GoldenArcade:Brick EmpireOffices:Concrete CornerGlass:Metal
LanternHouse:Brick PetitHotel:Plaster ArtStudios:Brick FernCourt:Plaster FinTower:Metal Meridian:Concrete PalaceHall:Plaster
TwinGables:Brick BayFlats:Brick DailyPaper:Brick ParkHouse:Metal SkylineHotel:Plaster CopperSpire:Plaster PrintWorks:Metal
IvyHouse:Brick Bookbinders:Brick DrumHouse:Plaster SlateTower:Brick WaveTower:Concrete Academy:Brick WeaveHouse:Wood
PostOffice:Concrete RiversideClub:WoodPlanks MarketHall:Brick TurnHouse:Plaster""".split())
LOTS = {"Lot1": "WoodPlanks", "Lot2": "Brick"}  # the other lots have ribs, boards or tiles of their own
BOARD, RIB = 1.6, 3.2  # studs from one board or rib to the next
FAR = 200
SIDES = [(Vector((0, 1, 0)), Vector((-1, 0, 0))), (Vector((1, 0, 0)), Vector((0, 1, 0))), (Vector((-1, 0, 0)), Vector((0, -1, 0))), (Vector((0, -1, 0)), Vector((1, 0, 0)))]


def home_kind(name, paint):
    r, g, b = paint
    if r > 1.8 * max(g, b):
        return "Brick"
    return "Plaster" if name.startswith("Estate") or name[-1] in "2468" else "WoodPlanks"


class Wall:
    """One side of a building, seen from outside: where it is bare, and how far out it stands."""

    def __init__(self, tree, bare, out, right):
        self.tree, self.bare, self.out, self.right = tree, bare, out, right

    def depth(self, u, z):
        hit, normal, index, _ = self.tree.ray_cast(self.right * u + self.out * FAR + Vector((0, 0, z)), -self.out)
        if hit is None or not self.bare[index] or normal.dot(self.out) < 0.99:
            return None
        return hit.dot(self.out)

    def same(self, d, *spots):
        for u, z in spots:
            e = self.depth(u, z)
            if e is None or abs(e - d) > 0.03:
                return False
        return True

    def at(self, u, z, d):
        return self.right * u + self.out * d + Vector((0, 0, z))


def runs(lo, hi, step, depth):
    """Stretches of `depth(t)` that stay on one plane, with their ends found to a few hundredths."""
    out, start, t = [], None, lo
    while t <= hi:
        d = depth(t)
        if start and (d is None or abs(d - start[1]) > 0.03):
            out.append((start[0], t - step, start[1]))
            start = None
        if start is None and d is not None:
            start = (t, d)
        t += step
    if start:
        out.append((start[0], t - step, start[1]))

    def edge(a, b, d):  # a is on the wall, b is not
        for _ in range(5):
            m = (a + b) / 2
            e = depth(m)
            a, b = (m, b) if e is not None and abs(e - d) <= 0.03 else (a, m)
        return a

    return [(edge(a, a - step, d), edge(b, b + step, d), d) for a, b, d in out]


def quad(bm, *points):
    bm.faces.new([bm.verts.new(p) for p in points])


def boards(bm, w, box):
    u0, u1, z0, z1 = box
    z = z0 + 0.9
    while z + BOARD < z1:
        for a, b, d in runs(u0, u1, 0.6, lambda u: w.depth(u, z + 0.08) if w.same(w.depth(u, z + 0.08) or 1e9, (u, z + BOARD - 0.08)) else None):
            if b - a > 0.8:
                p, q = w.at(a, z, d + 0.12), w.at(b, z, d + 0.12)
                quad(bm, p, q, w.at(b, z + 0.2, d + 0.02), w.at(a, z + 0.2, d + 0.02))
                quad(bm, w.at(a, z, d), w.at(b, z, d), q, p)
        z += BOARD


def ribs(bm, w, box):
    u0, u1, z0, z1 = box
    u = u0 + RIB / 2
    while u < u1:
        for a, b, d in runs(z0 + 0.5, z1, 0.8, lambda z: w.depth(u, z) if w.same(w.depth(u, z) or 1e9, (u - 0.25, z), (u + 0.25, z)) else None):
            if b - a > 2:
                l0, l1, r0, r1 = w.at(u - 0.22, a, d), w.at(u - 0.22, b, d), w.at(u + 0.22, a, d), w.at(u + 0.22, b, d)
                o = w.out * 0.18
                m0, m1, n0, n1 = l0 + o + w.right * 0.1, l1 + o + w.right * 0.1, r0 + o - w.right * 0.1, r1 + o - w.right * 0.1
                quad(bm, l0, m0, m1, l1)
                quad(bm, m0, n0, n1, m1)
                quad(bm, n0, r0, r1, n1)
        u += RIB


def bricks(bm, w, box, rnd, size, share, most):
    """Little groups in a running bond, where the plaster seems to have come off."""
    u0, u1, z0, z1 = box
    long, high = size
    tries = min(int((u1 - u0) * (z1 - z0) / share), most)
    for _ in range(tries):
        u, z = rnd.uniform(u0, u1), z0 + round(rnd.uniform(0, z1 - z0) / high) * high
        d = w.depth(u, z)
        if d is None:
            continue
        for du, dz in rnd.sample([(0, 0), (long * 1.08, 0), (long * 0.54, high * 1.12), (-long * 0.54, high * 1.12), (long * 0.54, -high * 1.12)], rnd.choice((2, 3, 3, 4))):
            a, b, c, e = u + du - long / 2, u + du + long / 2, z + dz - high / 2, z + dz + high / 2
            m = 0.3
            if not w.same(d, (a - m, c - m), (b + m, c - m), (a - m, e + m), (b + m, e + m), (u + du, z + dz)):
                continue
            t, i = 0.14, 0.07
            back = [w.at(a, c, d), w.at(b, c, d), w.at(b, e, d), w.at(a, e, d)]
            face = [w.at(a + i, c + i, d + t), w.at(b - i, c + i, d + t), w.at(b - i, e - i, d + t), w.at(a + i, e - i, d + t)]
            quad(bm, *face)
            for k in range(4):
                n = (k + 1) % 4
                quad(bm, back[k], back[n], face[n], face[k])


def detail(design, kind, objs):
    verts, faces, bare = [], [], []
    for o in objs:
        base = len(verts)
        verts += [o.matrix_world @ v.co for v in o.data.vertices]
        for p in o.data.polygons:
            faces.append([base + i for i in p.vertices])
            bare.append(o.name.endswith("_Paint"))
    tree = BVHTree.FromPolygons(verts, faces)
    painted = [verts[i] for f, b in zip(faces, bare) if b for i in f]
    rnd, bm = random.Random(design), bmesh.new()
    for out, right in SIDES:
        us, zs = [p.dot(right) for p in painted], [p.z for p in painted]
        box, w = (min(us), max(us), max(min(zs), 0), max(zs)), Wall(tree, bare, out, right)
        if kind == "WoodPlanks":
            boards(bm, w, box)
        elif kind == "Metal":
            ribs(bm, w, box)
        elif kind == "Brick":
            bricks(bm, w, box, rnd, (2.0, 0.8), 55, 70)
        else:
            bricks(bm, w, box, rnd, (2.9, 1.3), 120, 40)
    if not bm.faces:
        return None
    bm.normal_update()
    name = f"ME_{design}_" + ("Boards" if kind in ("WoodPlanks", "Metal") else "Bricks")
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.uv_layers.new(name="UVMap")
    mesh.materials.append(K.palette_material())
    made = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(made)
    return made


def main():
    K.reset_scene()
    paints = {}
    for path in glob.glob(os.path.join(HERE, "..", "..", "..", "tools", "city", "homes", "*.json")):
        with open(path, encoding="utf-8") as file:
            home = json.load(file)
        paints[home.get("mesh") or home["name"]] = home["paint"]
    root, made = K.EXPORT_ROOT, []
    packs = [os.path.join(root, *p) for p in (("city", "CityA.glb"), ("city", "CityB.glb"), ("city", "Downtown.glb"), ("city", "DowntownSouth.glb"), ("looktest", "Buildings.glb"), ("looktest", "House.glb"), ("looktest", "Cottage.glb"))]
    packs += [p for p in sorted(glob.glob(os.path.join(root, "homes", "Homes*.glb")))]
    base = "--base" in sys.argv
    if base:
        packs = [os.path.join(root, "base", f"{lot}.glb") for lot in LOTS]
    for pack in packs:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=pack)
        bpy.context.view_layer.update()
        new, groups = [o for o in bpy.data.objects if o not in before and o.type == "MESH"], {}
        for o in new:
            m = re.fullmatch(r"ME_(\w+?)(_Exterior|_Exterior_Paint|_Exterior_Glass|_Roof|_Roof_Paint|_Roof_Tiles|_Paint)?", o.name)
            if m and not o.name.endswith(("_Ground", "_Upper")):
                groups.setdefault(m[1], []).append(o)
        for design, objs in groups.items():
            kind = LOTS[design[:4]] if base else KINDS.get(design) or (design in paints and home_kind(design, paints[design]))
            if not kind or not any(o.name.endswith("_Paint") for o in objs):
                print("NONE", design)
                continue
            d = detail(design, kind, objs)
            if d:
                made.append(d)
                print("STAT", d.name, kind, K.stats(d)["triangles"])
        for o in bpy.data.objects[:]:
            if o not in before and o not in made:
                bpy.data.objects.remove(o)
    print("TOTAL", len(made), sum(K.stats(o)["triangles"] for o in made))
    if "--export" in sys.argv:
        K.export_glb(made, os.path.join(root, *(("base", "LotDetails.glb") if base else ("city", "Details.glb"))))


if __name__ == "__main__":
    main()
