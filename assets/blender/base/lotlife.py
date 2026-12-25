"""Life on the company lots (docs/COMPANY_BASE.md, piece 5): the rack for the equipment, the equipment that had no model
yet, and the lit panes of the offices and garages (cut like city/lit.py, from the exported lots: rerun after one changes).

Run: ME_STYLE=m7 blender -b --factory-startup --python lotlife.py [-- --export] [--shots=<folder>]
Writes export/m7/base/LotLife.glb. The boards of the rack are at the heights LotLifeSystem uses (0.5, 2.7, 4.8).
"""

import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "lib"), os.path.join(HERE, "..", "furniture"), os.path.join(HERE, "..", "city")]
import bpy  # noqa: E402
import fkit as F  # noqa: E402
import lit  # noqa: E402
import lots  # noqa: E402

K = F.K
rbox = F.rbox
BASE = os.path.join(K.EXPORT_ROOT, "base")


def rack():
    """8.6 x 2.6 on the ground, 7.9 high: steel posts, wooden boards, a blue roof with a white edge."""
    b = K.Builder("EquipmentRack")
    for x in (-4.1, 4.1):
        for y, h in ((-1, 7.6), (1, 7.0)):
            rbox(b, (x, y, h / 2), (0.3, 0.3, h), "gray_dark", 0.05)
            rbox(b, (x, y, 0.08), (0.55, 0.55, 0.16), "gray", 0.05)
        b.box((x, 0, 3.6), (0.14, 2.6, 0.14), "gray_dark", rot=(0, 38, 0))
    for top in (0.5, 2.7, 4.8):
        for y in (-0.72, 0, 0.72):
            rbox(b, (0, y, top - 0.09), (8.1, 0.66, 0.18), "wood_light", 0.04)
        for y in (-1.1, 1.1):
            rbox(b, (0, y, top - 0.16), (8.3, 0.12, 0.26), "brand_orange", 0.04)
    rbox(b, (0, 0, 7.45), (9.4, 3.4, 0.24), "brand_blue", 0.08, rot=(0, -16, 0))
    rbox(b, (0, 1.62, 6.98), (9.5, 0.14, 0.36), "white", 0.05)
    return b.finish()


def tool_box():
    b = K.Builder("ToolBox")
    rbox(b, (0, 0, 0.45), (2.5, 1.3, 0.9), "red", 0.08)
    rbox(b, (0, 0, 1.03), (2.6, 1.4, 0.24), "red", 0.08)
    rbox(b, (0, 0, 0.9), (2.62, 1.42, 0.06), "charcoal", 0.02)
    for x in (-0.75, 0.75):
        rbox(b, (x, 0.69, 0.88), (0.3, 0.1, 0.34), "chrome", 0.03)
        rbox(b, (x * 0.8, 0, 1.3), (0.14, 0.2, 0.34), "charcoal", 0.03)
    b.cylinder((0, 0, 1.46), 0.12, 1.5, "charcoal", 12, "X")
    # A spanner lies against the front.
    rbox(b, (0, 0.72, 0.42), (1.1, 0.08, 0.16), "steel", 0.03)
    for x in (-0.6, 0.6):
        b.cylinder((x, 0.72, 0.42), 0.2, 0.09, "steel", 12, "Y")
    return b.finish()


def cargo_straps():
    """Two rolled-up straps with their ratchets."""
    b = K.Builder("CargoStraps")
    for x, y, color in ((-0.52, 0.1, "brand_orange"), (0.52, -0.12, "brand_blue")):
        for r, shade in ((0.5, color), (0.38, "charcoal"), (0.33, color), (0.16, "charcoal")):
            b.cylinder((x, y, 0.52), r, 0.5 + (0.5 - r) * 0.12, shade, 20, "Y")
        rbox(b, (x, y + 0.06, 1.06), (0.62, 0.56, 0.16), "steel", 0.04)
        rbox(b, (x + 0.2, y + 0.06, 1.2), (0.5, 0.4, 0.1), "gray_dark", 0.03, rot=(0, 0, 14))
        rbox(b, (x, y + 0.5, 0.09), (0.5, 0.7, 0.07), color, 0.02)
    return b.finish()


def route_planner():
    """A tablet on a stand: streets, a yellow route and a red pin."""
    b = K.Builder("RoutePlanner")
    rbox(b, (0, -0.1, 0.07), (1.1, 0.9, 0.14), "gray_dark", 0.05)
    rbox(b, (0, -0.22, 0.5), (0.24, 0.16, 0.8), "gray_dark", 0.04, rot=(0, 12, 0))
    tilt = (0, 12, 0)

    def on(x, z, w, h, color, lift):
        a = math.radians(12)
        y = 0.02 + lift
        b.box((x, y * math.cos(a) - z * math.sin(a), 0.9 + z * math.cos(a) + y * math.sin(a)), (w, 0.03, h), color, tilt, bevel=0)

    rbox(b, (0, -0.02, 0.9), (1.9, 0.14, 1.3), "charcoal", 0.06, rot=tilt)
    on(0, 0, 1.66, 1.06, "mint", 0.05)
    for z in (-0.28, 0.22):
        on(0, z, 1.66, 0.09, "white", 0.06)
    for x in (-0.42, 0.36):
        on(x, 0, 0.09, 1.06, "white", 0.06)
    on(-0.62, -0.28, 0.5, 0.12, "yellow", 0.075)
    on(-0.42, -0.03, 0.12, 0.6, "yellow", 0.075)
    on(-0.03, 0.22, 0.88, 0.12, "yellow", 0.075)
    on(0.36, 0.3, 0.26, 0.26, "red", 0.09)
    on(0.36, 0.3, 0.1, 0.1, "white", 0.1)
    return b.finish()


def cargo_organizer():
    """An open tray with six compartments for straps, tape and corner guards."""
    b = K.Builder("CargoOrganizer")
    w, d, h = 2.5, 1.7, 0.9
    rbox(b, (0, 0, 0.08), (w, d, 0.16), "brand_blue", 0.05)
    for y in (-d / 2 + 0.06, 0, d / 2 - 0.06):
        rbox(b, (0, y, h / 2), (w, 0.12, h), "brand_blue", 0.04)
    for x in (-w / 2 + 0.06, -0.42, 0.42, w / 2 - 0.06):
        rbox(b, (x, 0, h / 2), (0.12, d, h), "brand_blue", 0.04)
    rbox(b, (0, d / 2 + 0.01, 0.5), (0.9, 0.04, 0.34), "white", 0.01)
    for x, y, color in ((-0.82, 0.42, "tape"), (0, 0.42, "wood_light"), (0.82, -0.42, "tape")):
        b.cylinder((x, y, 0.72), 0.3, 0.7, color, 16)
        b.cylinder((x, y, 0.74), 0.15, 0.7, "charcoal", 12)
    rbox(b, (-0.82, -0.42, 0.72), (0.56, 0.5, 0.8), "cardboard", 0.04)
    rbox(b, (0, -0.42, 0.62), (0.5, 0.56, 0.7), "brand_orange", 0.05)
    rbox(b, (0.82, 0.42, 0.66), (0.5, 0.5, 0.7), "mint", 0.05)
    return b.finish()


def padding_rolls():
    """Three rolls of soft wrap, tied with orange bands."""
    b = K.Builder("PaddingRolls")
    for y, z, color in ((-0.47, 0.46, "pastel_blue"), (0.47, 0.46, "white"), (0, 1.27, "pastel_blue")):
        b.cylinder((0, y, z), 0.46, 2.9, color, 20, "X")
        b.cylinder((0, y, z), 0.3, 2.93, "white" if color != "white" else "pastel_blue", 20, "X")
        b.cylinder((0, y, z), 0.15, 2.96, "cardboard", 14, "X")
        for x in (-0.85, 0.85):
            b.cylinder((x, y, z), 0.48, 0.2, "brand_orange", 20, "X")
    return b.finish()


def panes():
    """ME_<office or garage>_Lit for every lot."""
    made = []
    for lot in range(1, 7):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(BASE, f"Lot{lot}.glb"))
        bpy.context.view_layer.update()
        new, groups = [o for o in bpy.data.objects if o not in before], {}
        for o in new:
            m = re.fullmatch(r"(ME_Lot\d_(?:Office\d|Garage))(_Exterior|_Roof)?", o.name)
            if o.type == "MESH" and m:
                groups.setdefault(m[1], []).append(o)
        for name, objs in groups.items():
            pane = lit.cut(objs, name + "_Lit")
            print("LIT", name, K.stats(pane)["triangles"] if pane else "none")
            if pane:
                made.append(pane)
        for o in new:
            bpy.data.objects.remove(o)
    return made


def shot(folder, things):
    """The full rack as the game puts it together, with what stood in the game already."""
    shelf, tool, straps, route, organizer, rolls = things
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(K.EXPORT_ROOT, "furniture", "Equipment.glb"))
    old = {o.name: o for o in set(bpy.data.objects) - before}
    keep = []
    for o, x, z in ((tool, 2, 0.5), (rolls, 2, 2.7), (straps, -2.7, 4.8), (route, 0, 4.8), (organizer, 2.5, 4.8), (old["ME_FurnitureDolly"], -2.1, 0.5), (old["ME_MovingBlanket"], -2.1, 2.7), (old["ME_HandTruck"], 5.4, 0)):
        o.location = (x, 0, z)
        keep.append(o)
    for o in old.values():
        if o not in keep and o.type == "MESH":
            bpy.data.objects.remove(o)
    bpy.context.view_layer.update()
    lots.Stage.shoot(None, os.path.join(folder, "rack.png"), (-5, 15, 7), (-0.6, 0, 3.7), 38, (1500, 1000))


def main():
    folder = next((a[8:] for a in sys.argv if a.startswith("--shots=")), None)
    K.reset_scene()
    things = [make() for make in (rack, tool_box, cargo_straps, route_planner, cargo_organizer, padding_rolls)]
    for o in things:
        print("STAT", o.name, K.stats(o))
    if folder:
        shot(folder, things)
        return
    made = things + panes()
    print("TOTAL", len(made), sum(K.stats(o)["triangles"] for o in made))
    if "--export" in sys.argv:
        K.export_glb(made, os.path.join(BASE, "LotLife.glb"))
        K.write_manifest(made, os.path.join(BASE, "LotLife.json"))


if __name__ == "__main__":
    main()
