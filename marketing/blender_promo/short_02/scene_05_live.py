"""Short 02 — Scene 5 (Frames 756 - 954 | 3.3s @ 60fps): Export as Live Photo!

Spoken line: "Even better — export it as a Live Photo."
"""

from __future__ import annotations

import os
import bpy

import config
import builders


def build_scene_05(ctx: dict, s3: dict) -> dict:
    cam = ctx["camera"]
    share_cards = s3["share_cards"]
    center_card = share_cards["center"]

    fx_col = builders.get_or_create_collection("Scene05_LivePhoto")
    text_col = builders.get_or_create_collection("TextOverlays")

    # Glide cleanly to full collage framing (756 -> 786), then HOLD ROCK-STILL (786 -> 954)
    cam_5 = (0.0, 0.0, 14.4)
    cam.location = cam_5
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.data.lens = 85.0
    cam.keyframe_insert("location", frame=786)
    cam.keyframe_insert("rotation_euler", frame=786)
    cam.data.keyframe_insert("lens", frame=786)
    builders.apply_ios_curve(cam, "location", p1=(0.20, 0.90), p2=(0.35, 1.0), frame_range=(756, 786))

    cam.location = cam_5
    cam.keyframe_insert("location", frame=954)
    cam.keyframe_insert("rotation_euler", frame=954)
    cam.data.keyframe_insert("lens", frame=954)
    builders.set_keyframe_interpolation(cam, "location", frame=786, interpolation="LINEAR")

    live_fac = center_card["live_mix_fac"]
    if live_fac is not None:
        for f, val in [(0, 0.0), (774, 0.0), (790, 1.0), (954, 1.0), (968, 0.0)]:
            live_fac.default_value = val
            live_fac.keyframe_insert("default_value", frame=f)

    badge_path = os.path.join(config.GENERATED_DIR, "short02", "live_badge_clean.png")
    badge_h = 0.105
    badge_w = badge_h * (340.0 / 108.0)
    badge_obj, _, _, badge_alpha = builders.create_ui_plane(
        "Scene05_LiveBadge",
        badge_path,
        badge_w,
        badge_h,
        fx_col,
        location=(0.0, 0.0, 0.0),
        emissive=True,
        emission_strength=1.08,
    )
    badge_obj.parent = center_card["root"]
    badge_obj.location = (
        -center_card["inner_w"] * 0.5 + badge_w * 0.5 + 0.055,
        center_card["inner_h"] * 0.5 - badge_h * 0.5 - 0.055,
        0.040,
    )
    badge_obj.scale = (0.92, 0.92, 1.0)
    badge_obj.keyframe_insert("scale", frame=772)
    badge_obj.scale = (1.0, 1.0, 1.0)
    badge_obj.keyframe_insert("scale", frame=788)
    builders.apply_ios_curve(badge_obj, "scale", p1=(0.25, 0.10), p2=(0.65, 1.0), frame_range=(772, 788))
    for f, val in [(0, 0.0), (772, 0.0), (786, 1.0), (954, 1.0)]:
        badge_alpha.inputs[1].default_value = val
        badge_alpha.inputs[1].keyframe_insert("default_value", frame=f)
    builders.keyframe_hide(badge_obj, hide_before=771)

    cap_obj, cap_fac = builders.create_3d_text(
        name="Scene05_Caption",
        text="Export as Live Photo",
        collection=text_col,
        size=0.066,
        weight="bold",
        color_hex=config.COLORS["paper_hex"],
        emission_strength=1.42,
        location=(0.0, 0.50, -3.5),
        align_x="CENTER",
        align_y="CENTER",
        extrude=0.0,
    )
    cap_obj.parent = cam
    for f, val in [(0, 0.0), (760, 0.0), (776, 1.0), (940, 1.0), (954, 0.0)]:
        cap_fac.default_value = val
        cap_fac.keyframe_insert("default_value", frame=f)

    return {"live_badge": badge_obj, "live_badge_alpha": badge_alpha}
