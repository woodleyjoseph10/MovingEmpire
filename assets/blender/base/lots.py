"""The company lots: four office steps and a truck garage per lot (docs/COMPANY_BASE.md, piece 4). Every lot is its own
design (lot1.py to lot6.py, shared parts in basekit.py); the steps of one lot grow out of each other.

Run: ME_STYLE=m7 blender -b --factory-startup --python lots.py -- [--lot=N] [--no-render]   checks the plans
     ... --python lots.py -- --lot=N --export   checks lot N and writes export/m7/base/LotN.glb and its plans for BuildHome
     ... --python lots.py -- --unique   compares the looks of the lots, step by step
     ... --python lots.py -- --lot=N --shots=<folder> [steps lot1 .. lot4 inside]   pictures with trucks and furniture
Offices are made with the kit of the homes (../homes/homekit.py). Their plot is 40 x 50 with the street at y = 25 and
the truck yard towards +x. The garage is measured from the middle of the lot, y towards the street.
"""

import importlib
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import basekit  # noqa: E402, F401  (puts the homes kit on the path)
import homes  # noqa: E402
from basekit import BACK, F1, F2, GARAGES, HOMES, K, LEFT, PAINT, PLOT, RIGHT, TILE, Matrix, Vector, bmesh, bounds, bpy  # noqa: E402

for n in range(1, 7):
    if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), f"lot{n}.py")):
        importlib.import_module(f"lot{n}")


def export(lot):
    """One pack per lot: the four offices and the garage, each at its own origin."""
    K.reset_scene()
    objs = []
    for name in (n for n in HOMES if int(n[3]) == lot):
        h = HOMES[name]()
        objs += h.finish()
        homes.save_plan(h.data())
    objs += GARAGES[lot]().finish_parts({"Paint": [PAINT], "Tiles": [TILE]})
    path = os.path.join(K.EXPORT_ROOT, "base", f"Lot{lot}")
    K.export_glb(objs, f"{path}.glb")
    K.write_manifest(objs, f"{path}.json")
    print("EXPORTED", lot, len(objs), "meshes, largest", max(K.stats(o)["triangles"] for o in objs))


# -- Checks -----------------------------------------------------------------------------------------------------------
def leaks(h):
    """Storeys whose walls have a gap: above the doors and windows nobody may get from the desk out of the building."""
    found = []
    for storey in range(1, h.storeys + 1):
        walls = h.solids(storey, 9.7, 9.8)
        x, y = next((i[1], i[2]) for i in h.items if i[0] == "Desk" and i[3] == storey)
        start = (round(x * 4), round(y * 4))
        seen, queue = {start}, [start]
        while queue:
            i, j = queue.pop()
            if abs(i) > PLOT[0] * 2 or abs(j) > PLOT[1] * 2:
                found.append(storey)
                break
            for n in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
                if n not in seen and not any(b[0] <= n[0] / 4 <= b[1] and b[2] <= n[1] / 4 <= b[3] for b in walls):
                    seen.add(n)
                    queue.append(n)
    return found


def in_the_way(b):
    """Lowest point of the garage over the bays, where trucks up to 14 high stand and drive."""
    return min(v.co.z for v in b.bm.verts if LEFT + 1 < v.co.x < RIGHT - 1 and v.co.y > BACK + 1.1)


# -- Pictures ---------------------------------------------------------------------------------------------------------
def plain(name, rgb):
    mat = bpy.data.materials.get(name)
    if not mat:
        mat = K.palette_material().copy()
        mat.name = name
        img = bpy.data.images.new(name, 4, 4)
        img.pixels[:] = [v for _ in range(16) for v in (*[c / 255 for c in rgb], 1.0)]
        next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE").image = img
    return mat


class Stage:
    """The whole lot as the game shows it; the plain parts are the ones BuildCityRoads makes."""

    def __init__(self):
        K.reset_scene()
        self.library = {}
        for pack in ("vehicles/Fleet", "city/Yards", "city/Nature", "furniture/Furniture", "furniture/Equipment", "props/BuildingParts"):
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=os.path.join(K.EXPORT_ROOT, pack + ".glb"))
            for o in set(bpy.data.objects) - before:
                if o.type == "MESH":
                    self.library[o.name.split(".")[0][3:]] = o
                o.hide_render = True
        self.offices = {}

    def prop(self, name, x, y, z=0.0, yaw=0.0, scale=1.0, tint=None):
        for full, color in ((name, None), (name + "_Paint", tint or (207, 113, 45))):
            source = self.library.get(full)
            if not source:
                continue
            both = [self.library[n] for n in (name, name + "_Paint") if n in self.library]
            pts = [s.matrix_world @ Vector(c) for s in both for c in s.bound_box]
            mid = Vector([(min(p[i] for p in pts) + max(p[i] for p in pts)) / 2 for i in range(3)])
            mid.z = min(p.z for p in pts)
            o = source.copy()
            o.data = source.data.copy()
            o.data.materials.clear()
            o.data.materials.append(plain("P%s" % (color,), color) if color else K.palette_material())
            o.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Scale(scale, 4) @ Matrix.Translation(-mid) @ source.matrix_world
            o.hide_render = False
            bpy.context.scene.collection.objects.link(o)

    def office(self, name, ox, oy, floor=None):
        """floor: show only that storey from above, without its ceiling."""
        h = HOMES[name]()
        self.colors = h.paint, h.tiles
        h.check()
        for o in h.finish():
            o.location = (ox, oy, 0)
            tint = h.paint if o.name.endswith("_Paint") else h.tiles if o.name.endswith("_Tiles") else None
            if tint:
                o.data.materials[0] = plain("P%s" % (tint,), tint)
            if floor and not o.name.endswith("Ground" if floor == 1 else "Upper"):
                o.hide_render = True
            elif floor:
                cut = o.copy()
                cut.data = o.data.copy()
                bpy.context.scene.collection.objects.link(cut)
                bm = bmesh.new()
                bm.from_mesh(cut.data)
                bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], plane_co=(0, 0, (F1 if floor == 1 else F2) + 4.6), plane_no=(0, 0, 1), clear_outer=True)
                bm.to_mesh(cut.data)
                bm.free()
                o.hide_render = True
        for name, x, y, storey, yaw, z, scale in h.items:
            if floor in (None, storey):
                self.prop(name, ox + x, oy + y, (F1 if storey == 1 else F2) + z, yaw, scale)

    def ground(self, ox=0.0, lot=True):
        g = K.Builder("Ground")
        bounds(g, ox - 75, ox + 75, -60, 36, -0.4, -0.02, "grass")
        if lot:
            bounds(g, ox - 53, ox + 53, -36, 36, -0.02, 0.02, "gray_light")
            bounds(g, ox - 51, ox - 11, -15, 35, 0.0, 0.05, "sidewalk")
        bounds(g, ox - 75, ox + 75, 36, 46, -0.02, 0.4, "sidewalk")
        bounds(g, ox - 75, ox + 75, 46, 90, -0.4, 0.0, "asphalt")
        for k in range(9):
            bounds(g, ox - 72 + k * 17, ox - 63 + k * 17, 65.7, 66.3, 0, 0.03, "paint_white")
        g.finish()

    def yard(self, bays, trucks, garage=False):
        g = K.Builder("YardParts")
        for k in range(bays + 1):
            x = -3.5 + k * 10.7
            bounds(g, x - 0.2, x + 0.2, -33, 4, 0.02, 0.06, "paint_white")
        if bays < 5:
            bounds(g, -3 + bays * 10.7, 49.5, -33, 4, 0.02, 0.06, "bark")
        for x in (21.8 - 31.5, 21.8 + 31.5):
            bounds(g, x - 0.4, x + 0.4, 34.6, 35.4, 0, 22, "gray_dark")
        bounds(g, 21.8 - 31.5, 21.8 + 31.5, 34.7, 35.3, 21.2, 21.8, "gray_dark")
        bounds(g, 1.8, 41.8, 34.6, 35.4, 17, 22, "brand_blue")
        bounds(g, -10.8, -6.4, 5.8, 6.2, 2.9, 5.5, "brand_blue")
        bounds(g, -8.8, -8.4, 5.8, 6.2, 0, 3, "gray_dark")
        g.finish()
        for text, x, y, z, size in (("PLAYER1'S MOVING CO.", 21.8, 35.45, 18.3, 3.1), ("UPGRADES", -8.6, 6.25, 3.8, 0.75)):
            data = bpy.data.curves.new(text, "FONT")
            data.body, data.size, data.align_x = text, size, "CENTER"
            o = bpy.data.objects.new(text, data)
            o.location, o.rotation_euler = (x, y, z), (math.radians(90), 0, math.radians(180))
            data.materials.append(plain("P(255, 255, 255)", (255, 255, 255)))
            bpy.context.scene.collection.objects.link(o)
        for k in range(13):
            self.prop("SteelFence", -52 + 4 + k * 8.1, -34)
        for s in (-1, 1):
            for k in range(8):
                self.prop("SteelFence", s * 54.5, -30 + k * 8.1, yaw=90)
        fit = {"StarterTruck": 1, "CargoVan": 1.1, "MediumTruck": 0.9, "LargeTruck": 0.986}
        for k, name in enumerate(trucks):
            self.prop(name, -3.5 + (k + 0.5) * 10.7, -14.5, 0, 0, fit.get(name, 1))
        if garage:
            for o in GARAGES[garage]().finish_parts({"Paint": [PAINT], "Tiles": [TILE]}):
                if o.name.endswith(("_Paint", "_Tiles")):
                    tint = self.colors[o.name.endswith("_Tiles")]
                    o.data.materials[0] = plain("P%s" % (tint,), tint)

    def store(self, step):
        """The corner behind the office fills up with the yard's steps (props that are already in the game)."""
        rows = [("Pallets", -18, -29, 0), ("WheelieBins", -46, -29, 0), ("Container", -31, -29.5, 90), ("PipeStack", -40, -22, 90), ("FuelTank", -15, -20, 90), ("FloodLight", -9, -31, 180), ("Forklift", -22, -21, 60)]
        for name, x, y, yaw in rows[: 2 + step]:
            self.prop(name, x, y, 0, yaw, tint=(48, 72, 184))

    def shoot(self, path, eye, at, lens=35, size=(1600, 900), back=True):
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_WORKBENCH"
        s = scene.display.shading
        s.light, s.color_type, s.show_shadows, s.show_cavity = "STUDIO", "TEXTURE", True, True
        s.shadow_intensity = 0.35
        s.show_backface_culling = back
        scene.world = scene.world or bpy.data.worlds.new("World")
        scene.world.color = (0.16, 0.36, 0.5)
        scene.display.light_direction = (-0.45, 0.4, 0.8)
        scene.display.render_aa = "16"
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.exposure = 1.0
        cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
        scene.collection.objects.link(cam)
        cam.location = eye
        cam.rotation_euler = (Vector(at) - cam.location).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens, cam.data.clip_end = lens, 1500
        scene.camera = cam
        scene.render.resolution_x, scene.render.resolution_y = size
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)


FLEET = ["StarterTruck", "CargoVan", "MediumTruck", "LargeTruck", "LargeTruck"]


def shots(folder, lot, only):
    def wanted(name):
        return not only or name in only

    def path(name):
        return os.path.join(folder, f"{lot}_{name}.png")

    for step, bays, trucks in ((1, 2, 1), (2, 3, 2), (3, 5, 4), (4, 5, 5)):
        if wanted(f"lot{step}"):
            s = Stage()
            s.ground()
            s.office(f"Lot{lot}_Office{step}", -31, 10)
            s.yard(bays, FLEET[:trucks], step == 4 and lot)
            s.store({1: 0, 2: 1, 3: 3, 4: 5}[step])
            s.shoot(path(f"lot{step}"), (66, 128, 72), (-3, 0, 19 if step == 4 else 11), 31 if step == 4 else 34)
            s.shoot(path(f"front{step}"), (-4, 74, 11), (-29, 14, 12 if step < 3 else 25), 25 if step < 3 else 20 if step < 4 else 18)
            if step == 4:
                s.shoot(path("back4"), (75, -95, 50), (-5, -5, 12), 36)
                s.shoot(path("garage4"), (24, 48, 9), (24, -20, 8), 24)
    if wanted("steps"):
        s = Stage()
        s.ground(0, False)
        for step in range(1, 5):
            s.office(f"Lot{lot}_Office{step}", 69 - 46 * (step - 1), 8)
        s.shoot(path("steps"), (6, 205, 46), (-3, 0, 27), 32, (2000, 860))
    if wanted("inside"):
        for step in range(1, 5):
            for floor in range(1, 2 + (HOMES[f"Lot{lot}_Office{step}"]().storeys > 1)):
                s = Stage()
                s.office(f"Lot{lot}_Office{step}", 0, 0, floor)
                z = 0 if floor == 1 else 12
                s.shoot(path(f"inside{step}{floor}"), (2, 34, z + 52), (0, -3, z), 42, (1000, 800), False)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    folder = next((a[8:] for a in args if a.startswith("--shots=")), None)
    lots = [int(a[6:]) for a in args if a.startswith("--lot=")] or sorted(GARAGES)
    names = [a for a in args if not a.startswith("--")]
    if "--unique" in args:
        for step in "1234":
            made = [f() for name, f in HOMES.items() if name.endswith(step)]
            homes.check_unique({h.name: (h.look, h.paint) for h in made})
            print("UNIQUE step", step, len(made))
    elif folder:
        for lot in lots:
            shots(folder, lot, names)
        print("DONE")
    else:
        mine = [n for n in HOMES if int(n[3]) in lots]
        assert homes.run([*mine, *(["--no-render"] if {"--no-render", "--export"} & set(args) else [])]), "a plan has a problem"
        K.reset_scene()
        for name in mine:
            assert not leaks(HOMES[name]()), f"{name} has a gap in its walls"
        for lot in lots:
            garage = GARAGES[lot]()
            assert in_the_way(garage) > 15, f"garage {lot} hangs into the trucks"
            clear = round(in_the_way(garage), 2)
            parts = [K.stats(o)["triangles"] for o in garage.finish_parts({"Paint": [PAINT], "Tiles": [TILE]})]
            print("GARAGE", lot, sum(parts), "triangles, clear below", clear)
        print("WALLS CLOSED")
        if "--export" in args:
            for lot in lots:
                export(lot)
