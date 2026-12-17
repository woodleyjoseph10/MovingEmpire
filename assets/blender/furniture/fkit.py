"""Helpers shared by the furniture and equipment scripts (on top of lib/me_kit.py)."""

from __future__ import annotations

import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lib"))
import me_kit as K  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
EXPORT = os.path.normpath(os.path.join(HERE, "..", "export", "furniture"))


def rbox(b: K.Builder, center, size, color, bevel=0.08, rot=(0.0, 0.0, 0.0)):
    """Box with chamfered edges (one bevel segment), coloured with one swatch."""
    verts = b.box(center, size, color, rot=rot)
    off = min(bevel, min(size) * 0.3)
    if off <= 0.001:
        return verts
    vs = set(verts)
    edges = [e for e in b.bm.edges if e.verts[0] in vs and e.verts[1] in vs]
    bmesh.ops.bevel(
        b.bm,
        geom=list(verts) + edges,
        offset=off,
        offset_type="OFFSET",
        segments=1,
        profile=0.5,
        affect="EDGES",
        clamp_overlap=True,
    )
    return verts


def normalize(obj) -> None:
    """Moves mesh data so the footprint's bottom centre sits at the object origin."""
    me = obj.data
    xs = [v.co.x for v in me.vertices]
    ys = [v.co.y for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    shift = Vector(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, min(zs)))
    for v in me.vertices:
        v.co -= shift
    me.update()


def render_each(objs, prefix_dir: str) -> None:
    """One preview per model (others hidden), named <Name>.png without the ME_ prefix."""
    for o in objs:
        for other in objs:
            other.hide_render = other is not o
        name = o.name[3:] if o.name.startswith("ME_") else o.name
        sx, sz, sy = K.stats(o)["size_studs_roblox"]
        res = (700, 950) if sz > 1.2 * max(sx, sy) else (900, 650)
        K.render_preview([o], os.path.join(prefix_dir, f"{name}.png"), resolution=res)
    for o in objs:
        o.hide_render = False


def finish_set(objs, base: str) -> None:
    for o in objs:
        normalize(o)
    render_each(objs, EXPORT)
    K.layout_row(objs)
    K.export_glb(objs, os.path.join(EXPORT, f"{base}.glb"))
    K.write_manifest(objs, os.path.join(EXPORT, f"{base}.json"))
    K.render_preview(objs, os.path.join(EXPORT, f"{base}_All.png"), resolution=(1600, 700), view=(-0.3, 1.0, 0.55))
    for o in objs:
        print("STATS", K.stats(o))
