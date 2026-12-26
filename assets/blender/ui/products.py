# The cut-out parts of the shop pictures (tools/shop/pictures.js puts them together): trucks, people, hats and figures as they are in the game.
# Writes PNGs to assets/blender/export/ui/shop/parts/. Run: ME_STYLE=m7 blender -b --factory-startup --python products.py [-- names]
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "..", "looks")]
import bpy
import icons as I
import looks as L
import me_kit as K

os.makedirs(f"{I.OUT}/shop/parts", exist_ok=True)

def truck(paint):
    I.truck()
    o = bpy.context.scene.objects["ME_MediumTruck"]
    o.data.materials.clear(); o.data.materials.append(L.picture_material(paint))
def person(uniform, hat=None):
    L.person(uniform)
    if hat: hat()
def head(hat):
    skin = K.Builder("Skin"); skin.cylinder((0, 0, 0), 0.6, 1.2, "wood_light", segments=32)
    for x in (-0.18, 0.18): skin.box((x, 0.58, 0.02), (0.09, 0.1, 0.2), "charcoal", bevel=0.03)
    skin.finish(); hat()
def golden(file, name):
    I.glb(file, [name])
    o = bpy.context.scene.objects[name]
    o.data.materials.clear(); o.data.materials.append(I.mat("gold"))

BODY, HEAD = (-0.5, 1, 0.25), (-0.6, 1, 0.3)
PARTS = {p: (lambda p=p: truck(p), I.SIDE) for p in L.PAINTS}
PARTS |= {u: (lambda u=u: person(u), BODY) for u in L.UNIFORMS}
PARTS |= {n: (lambda h=h: head(h), HEAD) for n, h in dict(HardHat=L.hard_hat, Beanie=L.beanie, CowboyHat=L.cowboy_hat, BoxHat=L.box_hat).items()}
PARTS |= dict(
    VipPerson=(lambda: person("UniformVip", L.vip_crown), BODY),
    FigureBox=(lambda: I.glb("furniture/Equipment.glb", ["ME_BoxFragile"]), (-0.5, 1, 0.45)),
    FigureSofa=(lambda: I.glb("furniture/Furniture.glb", ["ME_Sofa"]), (-0.4, 1, 0.45)),
    FigureTruck=(lambda: golden("vehicles/Fleet.glb", "ME_StarterTruck"), I.SIDE),
    ToolsGold=(lambda: golden("furniture/Equipment.glb", "ME_HandTruck"), I.SIDE),
)

want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(PARTS)
for n in want:
    f, v = PARTS[n]
    K.reset_scene(); f(); I.render(f"shop/parts/{n}", v); print("DONE", n)
