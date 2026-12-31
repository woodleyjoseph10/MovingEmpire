# The pictures of Moving Empire's own look (docs/STYLE_GUIDE.md, "Big moments"): the crowned box, the back of the truck
# with its rolling door, the rank badges, the shipping tag, the stamp and the logo.
# Writes PNGs to assets/blender/export/ui/brand/. Run: blender -b --factory-startup --python brand.py -- [names]
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import icons as I
from icons import K, box, cyl, ball, ring, slab, star, done
import bpy
import numpy as np
from mathutils import Vector

OUT = "C:/dev/MovingEmpire/assets/blender/export/ui/brand"
FONTS = "C:/Users/woodl/AppData/Local/Roblox/Versions/version-0f7d2691d8c34f57/content/fonts/"  # open licences
os.makedirs(OUT, exist_ok=True)
INK = np.array([0.07, 0.086, 0.18])
I.C.update(paper=(255, 246, 224), rookie=(150, 176, 214), local=(60, 200, 90), pro=(50, 140, 255), elite=(170, 80, 255),
    legend=(255, 176, 16), empire=(255, 60, 110), rose=(255, 120, 130), mouth=(110, 26, 40), silver=(214, 222, 236), bronze=(214, 134, 72),
    body=(255, 150, 24), body_d=(226, 104, 12), door=(44, 92, 214), door_d=(30, 64, 168), lamp=(120, 92, 60), warm=(255, 214, 130))

def material(name):
    m = bpy.data.materials.get(name)
    if m and m.get("lit"): return m
    m = m or bpy.data.materials.new(name); m["lit"] = True; m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = tuple(K.srgb_to_linear(v / 255) for v in I.C[name]) + (1,)
    metal = name in ("gold", "gold_d", "silver", "bronze")
    b.inputs["Roughness"].default_value = 0.26 if metal else 0.48
    b.inputs["Metallic"].default_value = 0.35 if metal else 0
    if name in ("gold", "legend"):
        b.inputs["Emission Color"].default_value = (1, 0.45, 0.02, 1); b.inputs["Emission Strength"].default_value = 0.12
    return m
I.mat = material

def tube(points, r, c):
    cu = bpy.data.curves.new("t", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r; cu.bevel_resolution = 8; cu.use_fill_caps = True
    s = cu.splines.new("BEZIER"); s.bezier_points.add(len(points) - 1)
    for p, q in zip(s.bezier_points, points): p.co = q; p.handle_left_type = p.handle_right_type = "AUTO"
    o = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(o); cu.materials.append(material(c)); return o
def lamp(loc, target, size, power, color=(1, 1, 1)):
    d = bpy.data.lights.new("l", "AREA"); d.size = size; d.energy = power; d.color = color
    o = bpy.data.objects.new("l", d); bpy.context.scene.collection.objects.link(o); o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
def words(text, font, size, c, loc, depth=0.14, tilt=0.0, bevel=0.03):
    """Letters facing +Y, centred on loc."""
    cu = bpy.data.curves.new("w", "FONT"); cu.body = text; cu.font = bpy.data.fonts.load(FONTS + font, check_existing=True)
    cu.size = size; cu.extrude = depth; cu.bevel_depth = bevel; cu.bevel_resolution = 3; cu.align_x = "CENTER"; cu.align_y = "CENTER"
    o = bpy.data.objects.new("w", cu); bpy.context.scene.collection.objects.link(o); cu.materials.append(material(c))
    o.rotation_euler = (math.pi / 2, math.radians(tilt), math.pi); o.location = loc; return o

def shoot(name, size, view=None, frame=None, outline=0, halo=0, light=1.0, samples=48, world=0.55, eye=60):
    """view: direction from the subject to the camera, fitted around it; frame: (centre, width) seen from +Y instead."""
    sc = bpy.context.scene; W, H = size if isinstance(size, tuple) else (size, size)
    sc.render.engine = "CYCLES"; sc.cycles.samples = samples; sc.cycles.use_denoising = True; sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"; sc.render.resolution_x, sc.render.resolution_y = W, H
    sc.render.resolution_percentage = 100; sc.render.image_settings.color_mode = "RGBA"
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.8, 0.88, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_end = 500
    cam.data.type = "ORTHO"; bpy.context.view_layer.update()
    if frame:
        c, width = Vector(frame[0]), frame[1]; q = Vector((0, -1, 0)).to_track_quat("-Z", "Y")
        cam.data.type = "PERSP"; cam.data.angle = 2 * math.atan(width / 2 / eye); cam.location = c + Vector((0, eye, 0))
        middle, reach = c, width / 2
    else:
        q = (-Vector(view)).to_track_quat("-Z", "Y"); inv = q.inverted(); dg = bpy.context.evaluated_depsgraph_get(); P = []
        for o in sc.objects:
            if o.type in ("MESH", "CURVE", "FONT") and not o.hide_render:
                e = o.evaluated_get(dg); me = e.to_mesh(); P += [inv @ (e.matrix_world @ v.co) for v in me.vertices]; e.to_mesh_clear()
        lo = [min(p[i] for p in P) for i in range(3)]; hi = [max(p[i] for p in P) for i in range(3)]
        middle = q @ Vector([(a + b) / 2 for a, b in zip(lo, hi)]); room = 1 + 2.6 * (outline + halo + 4) / min(W, H)
        across = max(hi[0] - lo[0], (hi[1] - lo[1]) * W / H) * room; reach = across / 2
        cam.data.ortho_scale = across if W >= H else across * H / W; cam.location = q @ Vector(((lo[0]+hi[0])/2, (lo[1]+hi[1])/2, hi[2] + 30))
    cam.rotation_euler = q.to_euler()
    m, r = middle, reach
    if light:
        lamp(m + Vector((r * 1.6, r * 2.6, r * 2.2)), m, r * 2, 62 * r * r * light, (1, 0.95, 0.86))
        lamp(m + Vector((-r * 2.4, r * 1.8, r * 0.4)), m, r * 2.4, 22 * r * r * light, (0.7, 0.84, 1))
        lamp(m + Vector((0, -r * 2.2, r * 2)), m, r * 1.5, 60 * r * r * light)
    sc.render.filepath = f"{OUT}/{name}.png"; bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(sc.render.filepath, check_existing=False); a = np.array(im.pixels[:], dtype=np.float32).reshape(H, W, 4)
    rgb, al = a[..., :3], a[..., 3]; g = rgb.mean(-1, keepdims=True); rgb = np.clip((g + (rgb - g) * 1.14) * 1.1, 0, 1)
    if outline:
        edge = grow(al, outline); rgb = rgb * al[..., None] + INK * (1 - al[..., None]); al = edge
        if halo:
            wide = grow(edge, halo); rgb = rgb * edge[..., None] + (1 - edge[..., None]); al = wide
    save(name, rgb, al); print("DONE", name)
def grow(m, r):
    out = m.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if r * r - 2 * r <= dx * dx + dy * dy <= r * r: out = np.maximum(out, np.roll(np.roll(m, dy, 0), dx, 1))
    return out
def save(name, rgb, al):
    h, w = al.shape; a = np.zeros((h, w, 4), dtype=np.float32); a[..., :3] = rgb; a[..., 3] = al
    im = bpy.data.images.new(name + "_out", w, h, alpha=True); im.alpha_mode = "STRAIGHT"; im.pixels[:] = a.ravel()
    im.file_format = "PNG"; im.filepath_raw = f"{OUT}/{name}.png"; im.save()

def crown(at, s, tilt=0):
    """A crown standing on `at`; its band is 2 * s wide."""
    x, y, z = at; made = []; n = 5
    made.append(cyl((x, y, z + 0.18 * s), s, 0.36 * s, "gold_d", (0, 0, 0), 0.05 * s, 48))
    made.append(cyl((x, y, z + 0.36 * s), s * 0.93, 0.5 * s, "gold", (0, 0, 0), 0.03 * s, 48, s))
    for i in range(n):
        a = math.radians(90 + i * 360 / n); px, py = x + s * 0.95 * math.cos(a), y + s * 0.95 * math.sin(a)
        bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.5 * s, radius2=0.07 * s, depth=0.9 * s)
        o = done(bpy.context.object, "gold", 0.02 * s, (0, 0, 0), (px, py, z + 1.0 * s)); o.scale = (abs(math.sin(a)) * 0.75 + 0.25, abs(math.cos(a)) * 0.75 + 0.25, 1); made.append(o)
        made.append(ball((px, py, z + 1.52 * s), (0.17 * s,) * 3, "red" if i else "cyan"))
    made.append(ball((x, y + s, z + 0.2 * s), (0.2 * s, 0.1 * s, 0.15 * s), "red"))
    for t in (50, 130): made.append(ball((x + s * math.cos(math.radians(t)), y + s * math.sin(math.radians(t)), z + 0.2 * s), (0.11 * s,) * 3, "white"))
    return made
def head():
    """The face of the crowned box, 2.9 wide, facing +Y."""
    box((0, 0, 0), (2.9, 2.2, 2.5), "card", 0.16); box((0, 0.02, 0.98), (0.62, 2.26, 0.62), "tape", 0.05)
    box((0, 0, -0.98), (2.94, 2.24, 0.3), "orange", 0.08)
    for s in (-1, 1):
        ball((s * 0.62, 1.1, 0.3), (0.4, 0.14, 0.5), "white"); ball((s * 0.55, 1.2, 0.28), (0.22, 0.1, 0.32), "dark"); ball((s * 0.55 + 0.08, 1.29, 0.42), (0.09, 0.05, 0.11), "white")
        tube([(s * 0.95, 1.14, 0.98), (s * 0.62, 1.16, 1.06), (s * 0.32, 1.14, 0.95)], 0.055, "card_d")
        ball((s * 1.08, 1.08, -0.18), (0.2, 0.06, 0.13), "rose")
    slab([(0.62 * math.cos(t), -0.3 + 0.55 * math.sin(t)) for t in np.linspace(math.pi, 2 * math.pi, 24)], 0.1, "mouth", 1.09, 0.03)
    ball((0, 1.12, -0.7), (0.32, 0.06, 0.14), "rose"); box((0, 1.14, -0.36), (0.86, 0.06, 0.13), "white", 0.03)
def held(make, scale, loc):
    """Whatever `make` builds, smaller and somewhere else."""
    before = set(bpy.data.objects); make(); root = bpy.data.objects.new("r", None); bpy.context.scene.collection.objects.link(root)
    for o in set(bpy.data.objects) - before - {root}: o.parent = root
    root.scale = scale; root.location = loc
def boxy(pose="cheer"):
    head()
    for s in (-1, 1): box((s * 0.72, 0.15, -1.62), (0.78, 1.15, 0.5), "blue", 0.18); cyl((s * 0.72, 0, -1.32), 0.2, 0.5, "navy", (0, 0, 0), 0.03)
    def hand(p, thumb=None):
        ball(p, (0.42, 0.38, 0.42), "white")
        if thumb: tube([p, (p[0], p[1] + 0.1, p[2] + 0.75)], 0.17, "white"); [ball((p[0] - 0.34, p[1] + 0.12, p[2] - 0.2 + i * 0.2), (0.14, 0.22, 0.11), "white") for i in range(3)]
        else:
            for a in (-40, 0, 40): tube([p, (p[0] + 0.62 * math.sin(math.radians(a)), p[1], p[2] + 0.62 * math.cos(math.radians(a)))], 0.14, "white")
    if pose == "cheer":
        for s in (-1, 1): tube([(s * 1.4, 0, 0), (s * 2.0, 0.1, 0.5), (s * 2.15, 0.1, 1.5)], 0.2, "orange"); hand((s * 2.18, 0.12, 1.85))
    else:
        tube([(-1.4, 0, -0.1), (-2.0, 0.5, -0.3), (-2.1, 0.95, 0.3)], 0.2, "orange"); hand((-2.12, 1.0, 0.65), True)
        tube([(1.4, 0, 0), (2.15, 0.1, -0.35), (1.55, 0.35, -0.85)], 0.2, "orange"); ball((1.5, 0.4, -0.85), (0.36, 0.36, 0.36), "white")
    crown((0, 0, 1.2), 0.98)
def cheer(): boxy("cheer"); shoot("cheer", 640, (0.12, 1, 0.16), outline=9, halo=0)
def thumbs(): boxy("thumbs"); shoot("thumbs", 640, (0.22, 1, 0.16), outline=9)

# The back of the truck: 10 wide, the opening 8.2 x 7.4 around (0, 0, 0.35). Seen from +Y, 11.4 across.
OPEN = (8.2, 7.4, 0.35)
VIEW = ((0, 0, 0), 11.6)
def rear():
    w, h, z = OPEN; top, low = z + h / 2, z - h / 2
    for s in (-1, 1):
        box((s * (w / 2 + 0.45), -1, z - 0.1), (0.9, 2, h + 0.4), "body", 0.14); box((s * (w / 2 + 0.03), -0.2, z), (0.1, 0.6, h), "dark", 0.02)
        for i in range(6): box((s * (w / 2 + 0.47), 0.02, low + 1.0 + i * 1.0), (0.34, 0.08, 0.5), "red" if i % 2 else "white", 0.03)
        for k, c in enumerate(("red", "gold", "red")): box((s * (4.55 - k * 0.98), 0.25, low - 0.72), (0.86, 0.2, 0.46), c, 0.08)
    box((0, -1, top + 0.55), (w + 1.8, 2, 1.1), "body", 0.2); box((0, 0.02, top + 0.55), (w - 0.2, 0.1, 0.72), "body_d", 0.08)
    box((0, -0.2, top + 0.0), (w + 0.1, 0.6, 0.12), "dark", 0.02)
    for i in range(6): cyl(((i - 2.5) * 1.28, 0.12, top + 0.55), 0.27, 0.16, "silver", (90, 0, 0), 0.03); ball(((i - 2.5) * 1.28, 0.2, top + 0.55), (0.2, 0.12, 0.2), "lamp")
    box((0, -0.8, low - 0.12), (w + 1.8, 2, 0.26), "silver", 0.05)
    box((0, -0.8, low - 0.72), (w + 1.8, 1.9, 0.98), "dark", 0.1); box((0, 0.25, low - 0.72), (3.0, 0.14, 0.86), "gold", 0.08); box((0, 0.3, low - 0.72), (2.8, 0.1, 0.68), "paper", 0.06)
    shoot("rear", 1024, frame=VIEW, light=0.8)
def bay():
    w, h, z = OPEN; top, low, D = z + h / 2, z - h / 2, 11
    box((0, -D, z), (w + 1, 0.2, h + 1), "warm", 0); box((0, -D / 2, low - 0.1), (w + 1, D, 0.2), "wood", 0); box((0, -D / 2, top + 0.1), (w + 1, D, 0.2), "paper", 0)
    for s in (-1, 1):
        box((s * (w / 2 + 0.1), -D / 2, z), (0.2, D, h + 1), "paper", 0)
        for i in range(5): box((s * (w / 2 - 0.06), -1.2 - i * 2.1, z), (0.12, 0.3, h), "silver", 0.03)
        for y in (z - 0.9, z + 1.2): box((s * (w / 2 - 0.1), -D / 2, y), (0.14, D, 0.3), "wood", 0.03)
    for x, y, zz, s, c in ((3.0, -2.6, 0, 1.9, "card"), (2.9, -4.9, 0, 2.3, "card_d"), (3.2, -2.7, 1.9, 1.4, "card_d"), (3.1, -5, 2.3, 1.9, "card"), (3.2, -4.9, 4.2, 1.3, "card"),
        (-3.0, -2.7, 0, 2.0, "card_d"), (-3.0, -5.1, 0, 2.2, "card"), (-3.2, -2.6, 2.0, 1.3, "card"), (-3.0, -5.2, 2.2, 1.8, "card_d"), (-3.2, -7.4, 0, 2.2, "card"), (3.2, -7.6, 0, 2.2, "card"), (-3.1, -7.5, 2.2, 2, "card_d"), (3.1, -7.6, 2.2, 2, "card")):
        box((x, y, low + zz + s / 2), (s, s, s), c, 0.08); box((x, y, low + zz + s / 2), (s * 0.24, s + 0.04, s + 0.04), "tape", 0.01)
    lamp((0, -D / 2, top - 0.2), (0, -D / 2, low), 5, 420, (1, 0.8, 0.45)); lamp((0, -D + 1, z), (0, 0, z), 4, 700, (1, 0.74, 0.3)); lamp((0, 8, z), (0, -5, z), 6, 420, (1, 0.9, 0.7))
    shoot("bay", 1024, frame=VIEW, light=0, world=0.25); crop("bay")
def crop(name):
    """Keeps only the opening of the truck."""
    im = bpy.data.images.load(f"{OUT}/{name}.png", check_existing=False); a = np.array(im.pixels[:], dtype=np.float32).reshape(1024, 1024, 4)
    px = 1024 / VIEW[1]; x, y = OPEN[0] / 2 * px, OPEN[1] / 2 * px; mid = 512 + OPEN[2] * px
    a = a[round(mid - y):round(mid + y), round(512 - x):round(512 + x)]; save(name, a[..., :3], a[..., 3])
def door():
    w, h, z = OPEN; n = 9; step = h / n
    box((0, -0.3, z), (w + 0.2, 0.2, h + 0.2), "door_d", 0)
    for i in range(n): box((0, 0, z - h / 2 + (i + 0.5) * step), (w + 0.2, 0.3, step * 0.93), "door", 0.1)
    low = z - h / 2; box((0, 0.2, low + 0.4), (2.4, 0.24, 0.34), "silver", 0.08); box((0, 0.34, low + 0.4), (1.5, 0.2, 0.16), "dark", 0.05)
    for s in (-1, 1): box((s * 1.0, 0.24, low + 0.4), (0.24, 0.34, 0.5), "silver", 0.05)
    shoot("door", 1024, frame=VIEW, light=0.75); crop("door")

SHIELD = [(-1.9, 2.0), (-1.0, 2.05), (0, 2.45), (1.0, 2.05), (1.9, 2.0), (2.0, 0.6), (1.75, -0.7), (1.05, -1.7), (0, -2.45), (-1.05, -1.7), (-1.75, -0.7), (-2.0, 0.6)]
def scaled(p, k, dz=0): return [(x * k, z * k + dz) for x, z in p]
def badge(i):
    colour = ("rookie", "local", "pro", "elite", "legend", "empire")[i]; rim = ("card_d", "silver", "silver", "gold", "gold", "gold")[i]
    if i >= 3:  # wings
        for s in (-1, 1):
            for k in range(3 if i == 3 else 4):
                a = math.radians(62 - k * 21); L = 3.0 - k * 0.32
                o = slab([(0, -0.34), (L * 0.75, -0.36), (L, 0), (L * 0.7, 0.34), (0, 0.3)], 0.3, "white" if i == 3 else ("gold" if k % 2 else "gold_d") if i == 4 else ("white" if k % 2 else "gold"), -0.45 - k * 0.12, 0.09)
                o.rotation_euler = (0, a if s > 0 else math.pi - a, 0); o.location = (-s * (1.35 + 0.1 * k), 0, 0.75 - k * 0.5)
    if i == 5:
        o = slab(star(12, 3.0, 2.35), 0.25, "legend", -0.75, 0.08)
    slab(scaled(SHIELD, 1.16), 0.5, rim, -0.12, 0.14); slab(scaled(SHIELD, 0.96), 0.4, colour, 0.12, 0.1)
    slab(scaled(SHIELD, 0.8), 0.16, "navy" if i != 0 else "card", 0.32, 0.05); slab(scaled(SHIELD, 0.74), 0.16, colour, 0.36, 0.05)
    held(head, (0.72, 0.3, 0.72), (0, 0.75, 0.32))
    if i == 0: pass
    elif i < 3:
        for k in range(i): slab(star(5, 0.36, 0.17), 0.22, "gold", 0.75, 0.04).location = ((k - (i - 1) / 2) * -0.85, 0, 1.66)
    else: crown((0, 0.72, 1.18), 0.66 + 0.12 * (i - 3))
    # A plaque for the number of the level.
    slab([(-1.95, 0.42), (1.95, 0.42), (1.7, 0), (1.95, -0.42), (-1.95, -0.42), (-1.7, 0)], 0.3, "gold" if i >= 3 else "white", 0.75, 0.08).location = (0, 0, -1.08)
    slab([(-1.35, 0.42), (1.35, 0.42), (1.35, -0.42), (-1.35, -0.42)], 0.2, "navy", 0.95, 0.05).location = (0, 0, -1.08)
    shoot(f"rank{i + 1}", 512, (0, 1, 0.0), outline=9)
def tag():
    o = slab([(-2.6, 1.0), (-1.8, 1.8), (1.8, 1.8), (2.6, 1.0), (2.6, -3.6), (-2.6, -3.6)], 0.16, "tape", 0, 0.05)
    slab([(-2.3, 0.72), (2.3, 0.72), (2.3, -3.35), (-2.3, -3.35)], 0.1, "paper", 0.08, 0.03)
    ring((0, 0.12, 1.32), 0.24, 0.09, "red"); cyl((0, 0.1, 1.32), 0.17, 0.06, "dark")
    tube([(0.05, 0.14, 1.32), (0.3, 0.4, 2.0), (0.05, 0.1, 2.9)], 0.05, "wood"); tube([(-0.05, 0.14, 1.32), (-0.2, 0.3, 2.0), (0.05, 0.1, 2.9)], 0.05, "wood")
    shoot("tag", (400, 512), (0, 1, 0), outline=7)
def slip():
    """The clipboard with the pay slip, 8 x 6.4."""
    box((0, -0.2, 0), (8.0, 0.4, 6.4), "wood", 0.18); box((0, 0.04, -0.12), (7.5, 0.08, 5.8), "paper", 0.03)
    box((0, 0.09, 2.18), (7.5, 0.06, 1.2), "orange", 0.02); box((0, 0.1, 1.54), (7.5, 0.06, 0.1), "body_d", 0)
    for i in range(15): slab([(-0.25, 0.09), (0.12, 0.09), (0.25, -0.09), (-0.12, -0.09)], 0.06, "blue" if i % 2 else "red", 0.1, 0).location = ((i - 7) * 0.5, 0, -2.92)
    box((0, 0.12, 3.05), (2.7, 0.4, 0.56), "silver", 0.12); cyl((0, 0.2, 3.36), 0.42, 0.34, "silver", bevel=0.08); cyl((0, 0.36, 3.36), 0.18, 0.12, "dark")
    shoot("slip", (1000, 830), (0, 1, 0), outline=9)
def mini():
    I.glb("vehicles/Fleet.glb", ["ME_MediumTruck"]); shoot("mini", (320, 200), (1, 0.12, 0.12), outline=5, light=1.7)
def bits():
    """A sheet of 4 x 2 small things that fly around."""
    def note(): box((0, 0, 0), (3, 0.16, 1.6), "green", 0.05); box((0, 0.1, 0), (2.6, 0.06, 1.2), "local", 0.02); cyl((0, 0.14, 0), 0.42, 0.1, "white")
    def coin(): cyl((0, 0, 0), 1.2, 0.35, "gold", bevel=0.1); slab(star(5, 0.7, 0.32), 0.12, "gold_d", 0.24, 0.03)
    def key(): ring((0, 0, 1), 0.62, 0.22, "gold"); box((0, 0, -0.6), (0.4, 0.36, 2.2), "gold", 0.08); box((0.4, 0, -1.4), (0.6, 0.36, 0.34), "gold", 0.06); box((0.36, 0, -0.8), (0.5, 0.36, 0.3), "gold", 0.06)
    def roll(): ring((0, 0, 0), 0.95, 0.42, "tape"); ring((0, 0, 0), 0.62, 0.16, "card_d")
    def small(): box((0, 0, 0), (2, 1.7, 1.7), "card", 0.1); box((0, 0, 0), (0.5, 1.74, 1.74), "tape", 0.02)
    def st(): slab(star(5, 1.4, 0.66), 0.5, "gold", 0, 0.12)
    def conf(c): return lambda: box((0, 0, 0), (1.7, 0.2, 1.0), c, 0.06)
    cells = []
    for k, f in enumerate((small, note, coin, st, key, roll, conf("cyan"), conf("empire"))):
        K.reset_scene(); f(); shoot(f"bit{k}", 128, (-0.5, 1, 0.5), outline=4, samples=32)
        im = bpy.data.images.load(f"{OUT}/bit{k}.png"); cells.append(np.array(im.pixels[:], dtype=np.float32).reshape(128, 128, 4)); os.remove(f"{OUT}/bit{k}.png")
    s = np.concatenate([np.concatenate(cells[4:], 1), np.concatenate(cells[:4], 1)], 0); save("bits", s[..., :3], s[..., 3])
def logo():
    text = "MOVING"  # letter by letter: they stand on an arc
    widths = (1.28, 1.12, 1.06, 0.5, 1.08, 1.06); x = sum(widths) / 2 + 0.02
    for i, (ch, w) in enumerate(zip(text, widths)):
        cx = x - w / 2; x -= w; u = cx / 3
        words(ch, "LuckiestGuy-Regular.ttf", 1.75, "white", (cx, 0, 1.05 - 0.42 * u * u), 0.2, 9 * u, 0.04)
    widths = (1.2, 1.55, 1.25, 0.62, 1.28, 1.2); x = sum(widths) / 2
    for i, (ch, w) in enumerate(zip("EMPIRE", widths)):
        cx = x - w / 2; x -= w; u = cx / 3.5
        words(ch, "LuckiestGuy-Regular.ttf", 2.15, "gold", (cx, 0.3, -0.5 - 0.42 * u * u), 0.26, 9 * u, 0.05)
    held(lambda: boxy("cheer"), (0.92,) * 3, (0, -1.8, 2.95))
    shoot("logo", 1024, (0, 1, 0), outline=15, halo=8, samples=64)
def stamp():
    slab([(-3.3, 0.95), (3.3, 0.95), (3.3, -0.95), (-3.3, -0.95)], 0.1, "white", 0, 0.05)
    words("DELIVERED", "LuckiestGuy-Regular.ttf", 1.42, "dark", (0, 0.2, -0.14), 0.02, 0, 0).data.space_character = 1.12
    for dz in (-0.78, 0.78): box((0, 0.2, dz), (6.3, 0.1, 0.1), "dark", 0)
    for dx in (-3.1, 3.1): box((dx, 0.2, 0), (0.1, 0.1, 1.64), "dark", 0)
    shoot("stamp", (512, 160), (0, 1, 0))
    im = bpy.data.images.load(f"{OUT}/stamp.png", check_existing=False); a = np.array(im.pixels[:], dtype=np.float32).reshape(160, 512, 4)
    ink = np.clip((0.7 - a[..., :3].mean(-1)) * 3.5, 0, 1) * a[..., 3]
    r = np.random.default_rng(4); n = r.random((160, 512)); f = r.random((20, 64)).repeat(8, 0).repeat(8, 1)
    for _ in range(4): f = (f + np.roll(f, 3, 0) + np.roll(f, 3, 1) + np.roll(f, -3, 0)) / 4
    save("stamp", np.ones((160, 512, 3)), ink * np.where(f + n * 0.25 > 0.36, 1, 0.3))
def light():
    n = 512; y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1; r = np.hypot(x, y); a = np.arctan2(y, x)
    k = np.clip((np.cos(a * 12) + 0.25) * 1.6, 0, 1) * 0.75 + 0.35 * np.clip(np.cos(a * 7 + 1), 0, 1)
    save("rays", np.ones((n, n, 3)), np.clip(k * np.clip(1 - r, 0, 1) ** 0.9 * np.clip(r * 5, 0, 1), 0, 1))
    g = 256; y, x = (np.mgrid[0:g, 0:g] + 0.5) / g * 2 - 1; save("glow", np.ones((g, g, 3)), np.clip(1 - np.hypot(x, y), 0, 1) ** 2.2)
    print("DONE light")

ALL = dict(cheer=cheer, thumbs=thumbs, rear=rear, bay=bay, door=door, tag=tag, slip=slip, mini=mini, bits=bits, logo=logo, stamp=stamp, light=light, **{f"rank{i + 1}": (lambda i=i: badge(i)) for i in range(6)})
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(ALL)
for n in want: K.reset_scene(); ALL[n]()
