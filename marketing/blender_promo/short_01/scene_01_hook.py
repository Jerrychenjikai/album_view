"""Short 01 — Scene 1 (Frames 0 - 180 | 3.0s @ 60fps): Hard-Cut Swiss Poster Typography Hook.

Spoken line: "How many photos have you taken in 2026?"
Visual:
  - Pure black background, zero pop/scale animation (instant hard-cut appearance).
  - Same-line words share identical font size and appear together:
      1. "How many"          — smaller, white
      2. "Photos"            — large, vibrant orange
      3. "have you\ntaken in"— two lines appearing together, smaller, white
      4. "2026?"             — largest, white
"""

from __future__ import annotations

import bpy

import config
import builders


def build_scene_01(ctx: dict) -> dict:
    cam = ctx["camera"]
    hook_col = builders.get_or_create_collection("Scene01_Hook")

    world_bg = ctx["world_bg"]
    if world_bg:
        world_bg.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=0)
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=179)

    # At Z = 10.0, lens = 85mm, 9:16 portrait: visible X in [-1.19, +1.19], Y in [-2.12, +2.12]
    cam.data.lens = 85.0
    cam.data.keyframe_insert("lens", frame=0)
    cam.data.keyframe_insert("lens", frame=179)

    cam.location = (0.0, 0.0, 10.0)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.keyframe_insert("location", frame=0)
    cam.keyframe_insert("rotation_euler", frame=0)
    cam.keyframe_insert("location", frame=179)
    cam.keyframe_insert("rotation_euler", frame=179)

    # (name, text, y, size, color_hex, appear_frame, tracking, line_spacing)
    blocks_spec = [
        ("HowMany",   "How many",            1.18, 0.36, "#FFFFFF", 6,   0.92, 1.00),
        ("Photos",    "Photos",              0.62, 0.78, "#F28C28", 28,  0.86, 1.00),
        ("HaveTaken", "have you\ntaken in", -0.10, 0.36, "#FFFFFF", 58,  0.92, 1.02),
        ("Year2026",  "2026?",              -0.96, 1.00, "#FFFFFF", 98,  0.85, 1.00),
    ]

    word_objs = []
    for name, text, wy, wsize, col_hex, f_on, tracking, lspace in blocks_spec:
        obj, fac = builders.create_3d_text(
            name=f"Hook_{name}",
            text=text,
            collection=hook_col,
            size=wsize,
            weight="bold",
            color_hex=col_hex,
            emission_strength=1.45,
            location=(0.0, wy, 0.0),
            rotation=(0.0, 0.0, 0.0),
            align_x="CENTER",
            align_y="CENTER",
            space_character=tracking,
            space_line=lspace,
            extrude=0.0,
        )

        # Hard-cut instant appearance (zero fade, zero scale animation!)
        fac.default_value = 1.0
        fac.keyframe_insert("default_value", frame=0)
        builders.keyframe_hide(obj, hide_before=f_on, hide_at=180)
        word_objs.append(obj)

    return {"words": word_objs}
