# The icons of the screens (docs/SHOP_AND_UI_PLAN.md), from the game's models plus simple shapes. Also draws the two surface patterns.
# Writes PNGs to assets/blender/export/ui/. Run: blender -b --factory-startup --python icons.py
import sys, os, math
sys.path.insert(0, "C:/dev/MovingEmpire/assets/blender/lib")
import me_kit as K
import bpy, bmesh
import numpy as np
from mathutils import Vector
OUT = "C:/dev/MovingEmpire/assets/blender/export/ui"
EXP = "C:/dev/MovingEmpire/assets/blender/export/m7/"
os.makedirs(OUT, exist_ok=True)
SIZE = 512
C = dict(orange=(255,138,20), orange_d=(214,92,10), blue=(38,112,240), navy=(28,44,110), white=(250,250,250), grey=(170,182,200),
  dark=(52,58,78), gold=(255,196,30), gold_d=(230,146,10), green=(52,200,70), green_d=(24,150,50), red=(236,54,50), card=(214,156,92),
  card_d=(176,118,62), tape=(250,222,150), skin=(250,205,160), purple=(150,80,240), cyan=(70,205,255), wood=(190,120,60))

def mat(c):
    m = bpy.data.materials.get(c) or bpy.data.materials.new(c)
    m.diffuse_color = tuple(K.srgb_to_linear(v / 255) for v in C[c]) + (1,)
    return m
def done(o, c, bevel=0.0, rot=(0,0,0), loc=(0,0,0)):
    o.data.materials.clear(); o.data.materials.append(mat(c))
    o.rotation_euler = [math.radians(r) for r in rot]; o.location = loc
    if bevel:
        b = o.modifiers.new("b", "BEVEL"); b.width = bevel; b.segments = 3; b.limit_method = "ANGLE"
    for p in o.data.polygons: p.use_smooth = True
    n = o.modifiers.new("w", "WEIGHTED_NORMAL")
    return o
def box(loc, size, c, bevel=0.08, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; o.scale = size
    bpy.ops.object.transform_apply(scale=True, location=False, rotation=False)
    return done(o, c, bevel, rot, loc)
def cyl(loc, r, d, c, rot=(90,0,0), bevel=0.06, n=40, r2=None):
    bpy.ops.mesh.primitive_cone_add(vertices=n, radius1=r, radius2=r if r2 is None else r2, depth=d)
    return done(bpy.context.object, c, bevel, rot, loc)
def ball(loc, s, c):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=20, radius=1); o = bpy.context.object; o.scale = s
    bpy.ops.object.transform_apply(scale=True, location=False, rotation=False)
    return done(o, c, 0, (0,0,0), loc)
def ring(loc, r, t, c, rot=(90,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=t, major_segments=48, minor_segments=16)
    return done(bpy.context.object, c, 0, rot, loc)
def slab(pts, d, c, y=0.0, bevel=0.08):
    """(x, z) outline, d thick, front at +Y."""
    me = bpy.data.meshes.new("s"); bm = bmesh.new()
    f = bm.faces.new([bm.verts.new((-x, y - d / 2, z)) for x, z in pts])
    e = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=(0, d, 0), verts=[v for v in e["geom"] if isinstance(v, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("s", me); bpy.context.scene.collection.objects.link(o)
    return done(o, c, bevel)
def glb(file, names):
    bpy.ops.import_scene.gltf(filepath=EXP + file)
    for o in list(bpy.context.selected_objects):
        if o.name.split(".")[0] not in names: bpy.data.objects.remove(o)
def star(n, r1, r2, a0=90):
    return [((r1 if i % 2 == 0 else r2) * math.cos(math.radians(a0 + i * 180 / n)), (r1 if i % 2 == 0 else r2) * math.sin(math.radians(a0 + i * 180 / n))) for i in range(2 * n)]

FRONT, SIDE = (-0.35, 1.0, 0.28), (-0.9, 1.0, 0.62)
def truck(): glb("vehicles/Fleet.glb", ["ME_MediumTruck"])
def van(): glb("vehicles/Fleet.glb", ["ME_CargoVan"])
def office(): glb("base/Lot1.glb", ["ME_Lot1_Office4_Exterior", "ME_Lot1_Office4_Exterior_Glass", "ME_Lot1_Office4_Exterior_Paint", "ME_Lot1_Office4_Roof", "ME_Lot1_Office4_Roof_Paint", "ME_Lot1_Office4_Roof_Tiles"])
def dolly():
    glb("furniture/Equipment.glb", ["ME_HandTruck"])
def openbox(y=0):
    box((0,0,1.0),(2.6,2.0,2.0),"card"); box((0,0,1.98),(2.3,1.7,0.1),"dark",0)
    box((-1.62,0,2.12),(0.85,1.95,0.1),"card_d",0.03,(0,22,0)); box((1.62,0,2.12),(0.85,1.95,0.1),"card_d",0.03,(0,-22,0))
    box((0,1.02,0.95),(0.5,0.04,1.9),"tape",0)
def shop():
    openbox()
    for x, z, s, c in ((-0.55,2.75,0.62,"cyan"),(0.65,2.55,0.55,"red")): ball((x,-0.2,z),(s,s,s),c)
    o = slab(star(5,0.95,0.45),0.35,"gold",0.25); o.location = (0.05,0.1,3.05)
def money():
    for i in range(3):
        z = i * 0.62
        box((0.06*(i%2),0,z),(3.4,1.9,0.52),"green",0.08); box((0.06*(i%2),0,z),(0.8,1.98,0.58),"white",0.05)
    cyl((0,0,1.6),0.55,0.1,"green_d",(0,0,0)); cyl((1.5,1.25,0.0),0.75,0.28,"gold",(78,0,12)); cyl((1.52,1.42,0.03),0.5,0.1,"gold_d",(78,0,12),0.02)
def crown():
    slab([(-1.7,0),(1.7,0),(2.0,2.1),(1.0,1.2),(0,2.6),(-1.0,1.2),(-2.0,2.1)],0.8,"gold",0,0.12)
    box((0,0,0.05),(3.7,1.0,0.55),"gold_d",0.12)
    for x, z in ((-2.0,2.2),(0,2.75),(2.0,2.2)): ball((x,0,z),(0.3,0.3,0.3),"red")
    ball((0,0.5,0.95),(0.42,0.2,0.42),"blue"); [ball((x,0.52,0.05),(0.2,0.12,0.2),"white") for x in (-1.1,0,1.1)]
def roller():
    cyl((0,0,3),0.75,3.0,"cyan",(0,90,0),0.12); cyl((0,0,3),0.3,3.3,"grey",(0,90,0),0.02)
    box((-1.8,0,2.6),(0.2,0.2,1.0),"grey",0.05); box((-0.9,0,2.05),(2.0,0.2,0.2),"grey",0.05); box((0,0,1.6),(0.22,0.22,1.0),"grey",0.05)
    box((0,0,0.3),(0.7,0.7,1.9),"orange",0.2)
    slab([(-1.2,2.5),(1.2,2.5),(1.2,1.5),(0.9,1.2),(0.65,1.75),(0.2,1.9),(-0.2,1.55),(-0.6,1.8),(-1.2,1.6)],0.1,"cyan",0.75,0.04)
def garage():
    box((0,0,1.3),(4.2,2.0,2.8),"white",0.1); slab([(-2.6,2.6),(2.6,2.6),(0,4.2)],2.4,"blue",0,0.12)
    box((0,1.0,1.1),(3.1,0.2,2.3),"dark",0.05)
    for i in range(4): box((0,1.14,0.32+i*0.54),(2.8,0.12,0.46),"orange",0.05)
    slab(star(5,0.42,0.2),0.15,"gold",1.3,0.02).location = (0,0,3.15)
def cap():
    ball((0,0,0),(1.7,1.8,1.45),"blue"); box((0,0,-0.95),(5,5,1.7),"blue",0); bpy.context.object.name="cut"
    cut = bpy.context.object; b = bpy.data.objects[[o.name for o in bpy.data.objects if o.name.startswith("Sphere")][0]]
    m = b.modifiers.new("c","BOOLEAN"); m.object = cut; m.operation = "DIFFERENCE"; cut.hide_render = True
    o = ball((0,1.6,-0.08),(1.5,1.35,0.16),"orange"); ball((0,0,1.45),(0.22,0.22,0.16),"orange")
    box((0,1.6,0.62),(1.25,0.35,0.85),"white",0.12,(24,0,0)); box((0,1.8,0.64),(0.6,0.2,0.42),"card",0.04,(24,0,0))
def clipboard():
    box((0,0,2),(3.0,0.35,4.0),"card_d",0.15); box((0,0.2,1.85),(2.5,0.12,3.3),"white",0.04); box((0,0.28,3.85),(1.4,0.4,0.6),"grey",0.12); ball((0,0.3,4.2),(0.32,0.2,0.32),"grey")
    for i, c in enumerate(("green","green","orange")):
        z = 2.85 - i * 0.95; box((0.8,0.3,z),(0.55,0.12,0.55),c,0.08); box((-0.35,0.3,z),(1.3,0.08,0.22),"dark",0.03)
def gear():
    for i in range(8): 
        a = math.radians(i*45); box((1.65*math.cos(a),0,1.65*math.sin(a)),(0.8,0.7,0.75),"grey",0.12,(0,-i*45,0))
    ring((0,0,0),1.15,0.52,"grey"); cyl((0,0,0),0.55,0.5,"orange")
def vest():
    slab([(-1.5,0),(1.5,0),(1.6,1.9),(1.15,2.4),(1.3,3.9),(0.75,4.1),(0.5,2.9),(-0.5,2.9),(-0.75,4.1),(-1.3,3.9),(-1.15,2.4),(-1.6,1.9)],0.7,"blue",0,0.12)
    box((0,0.4,2.05),(1.7,0.16,1.1),"blue",0.08); box((0,0.5,1.2),(1.5,0.1,0.75),"navy",0.06); box((0,0.42,0.25),(3.1,0.12,0.3),"orange",0.05)
    for x in (-0.95,0.95): cyl((x,0.45,2.75),0.26,0.2,"gold")
    slab(star(5,0.4,0.19),0.12,"orange",0.52,0.02).location = (0,0,2.1)
def sign():
    box((-1.3,0,0),(0.28,0.28,3.2),"wood",0.05); box((1.3,0,0),(0.28,0.28,3.2),"wood",0.05)
    box((0,0.1,1.9),(4.0,0.45,2.3),"white",0.18); box((0,0.2,1.9),(3.6,0.4,1.9),"purple",0.14)
    slab(star(5,0.85,0.4),0.25,"gold",0.5,0.05).location = (0,0,1.85)
def hook():
    box((0,0,3.4),(1.3,0.8,1.0),"orange",0.2); cyl((0,0,4.4),0.12,1.4,"dark",(0,0,0),0); cyl((0,0,2.7),0.28,0.9,"grey",(0,0,0),0.04)
    bpy.ops.curve.primitive_bezier_curve_add(); c = bpy.context.object; c.data.bevel_depth = 0.36; c.data.bevel_resolution = 6; c.data.use_fill_caps = True
    s = c.data.splines[0]; s.bezier_points.add(2)
    for p, q in zip(s.bezier_points, ((0,0,2.3),(-1.05,0,1.2),(0,0,0.2),(1.0,0,1.1))): p.co = q; p.handle_left_type = p.handle_right_type = "AUTO"
    c.data.materials.append(mat("grey")); c.location = (0,0,0)
def bolt():
    slab([(-0.3,-2.2),(1.5,0.5),(0.35,0.5),(0.9,2.4),(-1.4,-0.35),(-0.15,-0.35)],0.7,"gold",0.5,0.1)
    slab(star(10,2.7,2.1),0.4,"purple",-0.3,0.08)
def trophy():
    cyl((0,0,2.7),0.75,2.0,"gold",(0,0,0),0.1,40,1.35); ring((-1.35,0,2.9),0.6,0.17,"gold_d"); ring((1.35,0,2.9),0.6,0.17,"gold_d")
    cyl((0,0,1.4),0.28,0.9,"gold_d",(0,0,0),0.03); box((0,0,0.6),(2.0,1.6,0.8),"wood",0.12); slab(star(5,0.55,0.26),0.2,"white",1.2,0.03).location = (0,0,2.85)
def boxes():
    box((0,0,0.9),(2.7,2.2,1.8),"card"); box((0,0,0.95),(0.5,2.24,1.8),"tape",0.02); box((0.25,-0.1,2.45),(1.8,1.6,1.3),"card_d"); box((0.25,-0.1,2.5),(0.35,1.64,1.3),"tape",0.02)
    box((-0.8,1.1,0.55),(0.7,0.06,0.5),"red",0.02)
def flatDolly():
    box((0,0,0.62),(3.2,2.3,0.34),"wood",0.1)
    for x in (-1.05, 1.05): box((x,0,0.82),(0.62,2.34,0.12),"blue",0.05)
    for x in (-1.15, 1.15):
        for y in (-0.8, 0.8): cyl((x,y,0.05),0.4,0.3,"dark",(90,0,0)); cyl((x,y,0.05),0.17,0.34,"grey",(90,0,0),0.02)
def blankets():
    for i, c in enumerate(("blue","orange","blue","cyan")):
        z = i * 0.52
        box((0,0,z),(3.0,2.1,0.44),c,0.2); box((0,1.03,z),(2.7,0.06,0.06),"white",0.02)
    for x in (-0.75, 0.0, 0.75): box((x,0,1.8),(0.07,1.7,0.05),"white",0.02)
def straps():
    ring((0,0,1.2),0.95,0.36,"orange"); ring((0,0.12,1.2),0.95,0.3,"gold"); cyl((0,0,1.2),0.5,0.5,"grey"); cyl((0,0.1,1.2),0.2,0.56,"dark")
    box((1.35,0,0.05),(2.0,0.5,0.24),"orange",0.05); box((2.3,0,0.1),(0.6,0.8,0.6),"grey",0.1)
def route():
    box((0,0,1.4),(2.5,0.4,3.0),"dark",0.22); box((0,0.2,1.45),(2.1,0.1,2.4),"green",0.06)
    box((-0.45,0.27,1.0),(0.32,0.06,1.4),"white",0.03); box((0.1,0.27,1.65),(1.4,0.06,0.32),"white",0.03); box((0.65,0.27,2.1),(0.32,0.06,0.9),"white",0.03)
    ball((0.65,0.42,2.65),(0.36,0.2,0.36),"red"); slab([(0.38,2.5),(0.92,2.5),(0.65,1.95)],0.2,"red",0.42,0.03); ball((0.65,0.62,2.67),(0.13,0.06,0.13),"white")
def engine():
    box((0,0,1.0),(2.5,1.7,1.5),"grey",0.15); box((0,0,1.95),(2.1,1.3,0.5),"red",0.14)
    for x in (-0.7, 0.0, 0.7): cyl((x,0,2.35),0.22,0.4,"dark",(0,0,0)); box((x,0.88,0.95),(0.3,0.14,1.0),"dark",0.04)
    cyl((-1.45,0.2,0.85),0.62,0.3,"dark",(0,90,0)); cyl((-1.62,0.2,0.85),0.3,0.2,"gold",(0,90,0)); cyl((1.5,0.2,0.75),0.26,0.9,"dark",(0,90,0))
def shelf():
    for x in (-1.4, 1.4): box((x,0,1.7),(0.24,1.5,3.6),"blue",0.05)
    for z in (0.25, 1.75, 3.25): box((0,0,z),(2.9,1.5,0.2),"orange",0.05)
    box((-0.65,0.1,0.85),(1.1,1.1,1.0),"card"); box((-0.65,0.1,0.86),(0.25,1.14,1.02),"tape",0.02); box((0.6,0.1,0.7),(0.9,1.1,0.7),"card_d")
    box((0.45,0.1,2.35),(1.2,1.1,1.0),"card"); box((0.45,0.1,2.36),(0.25,1.14,1.02),"tape",0.02); box((-0.75,0.1,2.15),(0.7,1.1,0.6),"red")
def padding():
    cyl((0,0,1.2),1.25,2.4,"cyan",(0,90,0),0.12); cyl((0,0,1.2),0.95,2.5,"white",(0,90,0),0.05); cyl((0,0,1.2),0.42,2.6,"card_d",(0,90,0),0.03)
    box((0,1.2,0.02),(2.4,2.2,0.2),"cyan",0.08)
    for x in (-0.8, 0.0, 0.8):
        for y in (0.8, 1.4, 2.0): ball((x,y,0.14),(0.25,0.25,0.12),"white")
def headset():
    me = [(1.5*math.cos(math.radians(a)), 1.7*math.sin(math.radians(a))) for a in range(0,181,12)]
    slab(me + [(x*0.8, z*0.82) for x, z in reversed(me)],0.42,"dark",0,0.1)
    for x in (-1.38, 1.38): cyl((x,0,-0.35),0.72,0.62,"orange",(0,90,0),0.14); cyl((x*0.82,0,-0.35),0.6,0.3,"dark",(0,90,0),0.1)

    for i in range(15): t = i / 14; ball((-1.38 + 0.95*t, 0.4 + 0.5*t, -0.75 - 0.85*math.sin(t*1.57)),(0.12,0.12,0.12),"grey")
    ball((-0.35,0.95,-1.6),(0.34,0.28,0.25),"red")
ICONS = dict(flatDolly=(flatDolly,(-0.5,1,0.62)), blankets=(blankets,(-0.5,1,0.5)), straps=(straps,(-0.35,1,0.3)), route=(route,FRONT), engine=(engine,(-0.5,1,0.5)), shelf=(shelf,(-0.45,1,0.25)), padding=(padding,(-0.75,1,0.55)), headset=(headset,(-0.4,1,0.12)),
  truck=(truck,SIDE), van=(van,SIDE), office=(office,SIDE), dolly=(dolly,SIDE), shop=(shop,(-0.3,1,0.35)), money=(money,(-0.45,1,0.6)), crown=(crown,FRONT), roller=(roller,FRONT),
  garage=(garage,(-0.5,1,0.35)), cap=(cap,(-0.7,1,0.45)), clipboard=(clipboard,FRONT), gear=(gear,FRONT), vest=(vest,FRONT), sign=(sign,FRONT), hook=(hook,FRONT), bolt=(bolt,(-0.3,1,0.15)), trophy=(trophy,FRONT), boxes=(boxes,(-0.6,1,0.5)))

def render(name, view):
    sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sh = sc.display.shading
    sh.light = "STUDIO"; sh.color_type = "TEXTURE"; sh.show_cavity = True; sh.show_specular_highlight = True; sc.render.film_transparent = True
    sc.display.render_aa = "16"; sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = sc.render.resolution_y = SIZE; sc.render.image_settings.color_mode = "RGBA"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); cam.data.type = "ORTHO"; sc.camera = cam
    q = (-Vector(view)).to_track_quat("-Z", "Y"); cam.rotation_euler = q.to_euler(); bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get(); inv = q.inverted(); P = []
    for o in sc.objects:
        if o.type in ("MESH", "CURVE") and not o.hide_render:
            e = o.evaluated_get(dg); me = e.to_mesh(); P += [inv @ (e.matrix_world @ v.co) for v in me.vertices]; e.to_mesh_clear()
    lo = [min(p[i] for p in P) for i in range(3)]; hi = [max(p[i] for p in P) for i in range(3)]
    cam.location = q @ Vector(((lo[0]+hi[0])/2, (lo[1]+hi[1])/2, hi[2]+20)); cam.data.clip_end = 500
    cam.data.ortho_scale = max(hi[0]-lo[0], hi[1]-lo[1]) * 1.14
    sc.render.filepath = f"{OUT}/{name}.png"; bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(sc.render.filepath); a = np.array(im.pixels[:], dtype=np.float32).reshape(SIZE, SIZE, 4)
    rgb, al = a[..., :3], a[..., 3]
    rgb = np.clip(rgb, 0, 1) ** 0.58; g = rgb.mean(-1, keepdims=True); rgb = np.clip(g + (rgb - g) * 1.32 + 0.03, 0, 1)
    def grow(m, r):
        out = m.copy()
        for dx in range(-r, r + 1):
            for dy in range(-r, r + 1):
                if dx*dx + dy*dy <= r*r: out = np.maximum(out, np.roll(np.roll(m, dy, 0), dx, 1))
        return out
    edge = grow(al, 13); line = np.array([0.07, 0.08, 0.17])
    a[..., :3] = rgb * al[..., None] + line * (1 - al[..., None]); a[..., 3] = edge
    im.pixels[:] = a.ravel(); im.file_format = "PNG"; im.save()

want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if __name__ == "__main__":  # products.py uses the functions above
    for n, (f, v) in ICONS.items():
        if want and n not in want: continue
        K.reset_scene(); f(); render(n, v); print("DONE", n)

# White and black lines on a clear picture that repeats: the stitched blanket, and the slanted stripes of a title bar.
def save_pattern(name, white, dark):
    n = white.shape[0]; a = np.zeros((n, n, 4), dtype=np.float32)
    a[..., :3] = (white > 0.02)[..., None]; a[..., 3] = np.where(white > 0.02, white * 0.3, dark * 0.2)
    im = bpy.data.images.new(name, n, n, alpha=True); im.pixels[:] = a.ravel(); im.file_format = "PNG"; im.filepath_raw = f"{OUT}/{name}.png"; im.save(); print("DONE", name)
def quilt(n=64):
    y, x = np.mgrid[0:n, 0:n] + 0.5; white = np.zeros((n, n)); dark = np.zeros((n, n))
    for u, v in ((x + y, x - y), (x - y, x + y)):
        d = (u + n / 2) % n - n / 2; cover = lambda o, h: np.clip(h + 0.5 - np.abs(d - o) / 1.414, 0, 1)
        white = np.maximum(white, cover(0, 1.6) * (v % (n / 4) < n / 4 * 0.64)); dark = np.maximum(dark, cover(4.5, 2.2))
    save_pattern("quilt", white, dark)
def stripes(n=128):
    y, x = np.mgrid[0:n, 0:n] + 0.5; d = ((x + y) % n) / 1.414; h = n / 2 / 1.414
    save_pattern("stripes", np.clip(np.minimum(d, h - d) + 0.5, 0, 1) * 0.57, np.zeros((n, n)))
if __name__ == "__main__" and (not want or "patterns" in want):
    quilt(); stripes()
