"""Short 02 — Scene 4 (Frames 432 - 756 | 5.4s @ 60fps): Custom Border & Background, Auto Colors, Festive Stamp.

Spoken line: "Custom border and background. Auto colors. Festive stamp."
Visual (calm, smooth reveals + LOCKED-STILL camera once framed on each feature!):
  - Beat 4A (432 - 564 | 2.2s): "Custom border and background." (No Border -> Polaroid -> Thin)
  - Beat 4B (564 - 660 | 1.6s): "Auto colors." (App-extracted 5-color palette from IMG_1606.JPG)
  - Beat 4C (660 - 756 | 1.6s): "Festive stamp." (new_year_1.png & new_year_2.png smooth fade-in)
"""

from __future__ import annotations

import math
import os
import bmesh
import bpy

import config
import builders


def _create_swatch_dot(name: str, radius: float, color_hex: str, collection, location):
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, radius=radius, segments=28)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    if hasattr(obj, "visible_shadow"):
        obj.visible_shadow = False
    builders.link_obj(obj, collection)

    mat, fac = builders.make_fade_emissive_mat(f"{name}_Mat", color_hex, 1.35)
    obj.data.materials.append(mat)
    return obj, fac


def _create_swatch_ring(
    name: str,
    radius: float,
    thickness: float,
    collection,
    location,
    color_hex: str = "#E09A45",
    emission_strength: float = 1.45,
):
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm = bmesh.new()
    segs = 32
    inner_r = radius
    outer_r = radius + thickness
    inner_v = []
    outer_v = []
    for i in range(segs):
        a = (2.0 * math.pi * i) / segs
        inner_v.append(bm.verts.new((inner_r * math.cos(a), inner_r * math.sin(a), 0.0)))
        outer_v.append(bm.verts.new((outer_r * math.cos(a), outer_r * math.sin(a), 0.0)))
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((inner_v[i], outer_v[i], outer_v[j], inner_v[j]))
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    if hasattr(obj, "visible_shadow"):
        obj.visible_shadow = False
    builders.link_obj(obj, collection)

    mat, fac = builders.make_fade_emissive_mat(f"{name}_Mat", color_hex, emission_strength)
    obj.data.materials.append(mat)
    return obj, fac


def build_scene_04(ctx: dict, s3: dict) -> dict:
    cam = ctx["camera"]
    share_cards = s3["share_cards"]
    border_col = s3["border_color_input"]
    thin_alpha = s3["thin_alpha"]
    pol_alpha = s3["pol_alpha"]

    fx_col = builders.get_or_create_collection("Scene04_Features")
    text_col = builders.get_or_create_collection("TextOverlays")

    # -----------------------------------------------------------------------
    # 1. Beat 4A: "Custom border and background." (432 -> 564 | 2.2s)
    #    Clean Polaroid -> Thin reveal with generous hold (no background swap)
    # -----------------------------------------------------------------------
    for f, val in [(432, 0.0), (438, 0.0), (454, 1.0), (498, 1.0), (512, 0.0), (756, 0.0)]:
        pol_alpha.default_value = val
        pol_alpha.keyframe_insert("default_value", frame=f)

    for f, val in [(432, 0.0), (500, 0.0), (516, 1.0), (756, 1.0)]:
        thin_alpha.default_value = val
        thin_alpha.keyframe_insert("default_value", frame=f)

    # -----------------------------------------------------------------------
    # 2. Beat 4B: "Auto colors." (564 -> 660 | 1.6s)
    #    Exact 5 colors returned by lib/share/custom_share_palette.dart
    #    extractBackgroundThemeColors(IMG_1606.JPG, count: 5):
    #      [0] #141111 (Obsidian Night)
    #      [1] #3B3331 (Smoky Espresso)
    #      [2] #695551 (Warm Umber Bronze)
    #      [3] #F5E6E4 (Sparkler Cream White)
    #      [4] #B4897A (Rose-Gold Ember)
    # -----------------------------------------------------------------------
    app_theme_colors = [
        "#141111",
        "#3B3331",
        "#695551",
        "#F5E6E4",
        "#B4897A",
    ]
    color_steps = [
        (4, 566, 586),  # #B4897A Rose-Gold Ember
        (2, 590, 608),  # #695551 Warm Umber Bronze
        (0, 612, 630),  # #141111 Deep Obsidian Night
        (3, 634, 756),  # #F5E6E4 Sparkler Cream White (matches share_preview.JPG!)
    ]
    border_col.default_value = builders.hex_to_linear_rgba("#F7F5F0")
    border_col.keyframe_insert("default_value", frame=432)
    border_col.keyframe_insert("default_value", frame=562)
    for swatch_idx, f0, f1 in color_steps:
        rgba = builders.hex_to_linear_rgba(app_theme_colors[swatch_idx])
        border_col.default_value = rgba
        border_col.keyframe_insert("default_value", frame=f0 + 6)
        border_col.keyframe_insert("default_value", frame=f1)

    swatch_xs = [-0.156, -0.078, 0.0, 0.078, 0.156]
    swatch_y = -0.44
    swatch_z = -3.5
    for idx, hex_c in enumerate(app_theme_colors):
        rim, rim_fac = _create_swatch_ring(
            f"AutoSwatchRim_{idx}",
            0.0245,
            0.0032,
            fx_col,
            (swatch_xs[idx], swatch_y, swatch_z + 0.002),
            color_hex="#6A6159",
            emission_strength=1.10,
        )
        rim.parent = cam
        dot, dfac = _create_swatch_dot(
            f"AutoSwatch_{idx}", 0.022, hex_c, fx_col, (swatch_xs[idx], swatch_y, swatch_z)
        )
        dot.parent = cam
        for f, val in [(0, 0.0), (562, 0.0), (574, 1.0), (648, 1.0), (660, 0.0)]:
            dfac.default_value = val
            dfac.keyframe_insert("default_value", frame=f)
            rim_fac.default_value = val
            rim_fac.keyframe_insert("default_value", frame=f)
        builders.keyframe_hide(dot, hide_before=561, hide_at=662)
        builders.keyframe_hide(rim, hide_before=561, hide_at=662)

    ring, rfac = _create_swatch_ring(
        "AutoSwatch_ActiveRing",
        0.0275,
        0.0065,
        fx_col,
        (swatch_xs[color_steps[0][0]], swatch_y, swatch_z + 0.008),
        color_hex=config.COLORS["amber_hex"],
        emission_strength=1.55,
    )
    ring.parent = cam
    for f, val in [(0, 0.0), (562, 0.0), (574, 1.0), (648, 1.0), (660, 0.0)]:
        rfac.default_value = val
        rfac.keyframe_insert("default_value", frame=f)
    builders.keyframe_hide(ring, hide_before=561, hide_at=662)

    for swatch_idx, f0, f1 in color_steps:
        ring.location = (swatch_xs[swatch_idx], swatch_y, swatch_z + 0.008)
        ring.keyframe_insert("location", frame=f0 + 6)
        ring.keyframe_insert("location", frame=min(f1, 656))
    builders.apply_ios_curve(ring, "location", p1=(0.25, 0.10), p2=(0.60, 1.0), frame_range=(566, 656))

    # -----------------------------------------------------------------------
    # 3. Beat 4C: "Festive stamp." (660 -> 756 | 1.6s)
    # -----------------------------------------------------------------------
    left_card = share_cards["left"]
    center_card = share_cards["center"]

    s1_path = os.path.join(config.HOLIDAYS_DIR, "new_year_1.png")
    s2_path = os.path.join(config.HOLIDAYS_DIR, "new_year_2.png")

    stickers = []
    st1, _, _, st1_alpha = builders.create_ui_plane(
        "Stamp_NewYearFirework", s1_path, 0.25, 0.21, fx_col, location=(0.0, 0.0, 0.0),
        emissive=True, emission_strength=1.05,
    )
    st1.parent = left_card["root"]
    st1.location = (-left_card["outer_w"] * 0.45, -left_card["outer_h"] * 0.47, 0.030)
    st1.rotation_euler = (0.0, 0.0, math.radians(-8.0))
    st1.scale = (0.92, 0.92, 1.0)
    st1.keyframe_insert("scale", frame=676)
    st1.scale = (1.0, 1.0, 1.0)
    st1.keyframe_insert("scale", frame=694)
    builders.apply_ios_curve(st1, "scale", p1=(0.25, 0.10), p2=(0.65, 1.0), frame_range=(676, 694))
    for f, val in [(0, 0.0), (676, 0.0), (692, 1.0), (756, 1.0)]:
        st1_alpha.inputs[1].default_value = val
        st1_alpha.inputs[1].keyframe_insert("default_value", frame=f)
    builders.keyframe_hide(st1, hide_before=675)
    stickers.append((st1, st1_alpha))

    st2, _, _, st2_alpha = builders.create_ui_plane(
        "Stamp_NewYearClock", s2_path, 0.22, 0.21, fx_col, location=(0.0, 0.0, 0.0),
        emissive=True, emission_strength=1.05,
    )
    st2.parent = center_card["root"]
    st2.location = (-center_card["outer_w"] * 0.28, -center_card["outer_h"] * 0.49, 0.035)
    st2.rotation_euler = (0.0, 0.0, math.radians(6.0))
    st2.scale = (0.92, 0.92, 1.0)
    st2.keyframe_insert("scale", frame=700)
    st2.scale = (1.0, 1.0, 1.0)
    st2.keyframe_insert("scale", frame=718)
    builders.apply_ios_curve(st2, "scale", p1=(0.25, 0.10), p2=(0.65, 1.0), frame_range=(700, 718))
    for f, val in [(0, 0.0), (700, 0.0), (716, 1.0), (756, 1.0)]:
        st2_alpha.inputs[1].default_value = val
        st2_alpha.inputs[1].keyframe_insert("default_value", frame=f)
    builders.keyframe_hide(st2, hide_before=699)
    stickers.append((st2, st2_alpha))

    # -----------------------------------------------------------------------
    # 4. Move-Then-Lock Camera Framing (ZERO drift once framed on each feature!)
    # -----------------------------------------------------------------------
    # Beat 4A: Glide 432 -> 458 to centered border + background framing, HOLD STILL 458 -> 564
    cam_4a = (0.0, -0.02, 12.2)
    cam.location = cam_4a
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.data.lens = 85.0
    cam.keyframe_insert("location", frame=458)
    cam.keyframe_insert("rotation_euler", frame=458)
    cam.data.keyframe_insert("lens", frame=458)
    builders.apply_ios_curve(cam, "location", p1=(0.20, 0.90), p2=(0.35, 1.0), frame_range=(432, 458))

    cam.location = cam_4a
    cam.keyframe_insert("location", frame=564)
    cam.keyframe_insert("rotation_euler", frame=564)
    builders.set_keyframe_interpolation(cam, "location", frame=458, interpolation="LINEAR")

    # Beat 4B: Glide 564 -> 586 closer onto the thin borders, HOLD STILL 586 -> 660
    cam_4b = (0.0, 0.0, 11.4)
    cam.location = cam_4b
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.keyframe_insert("location", frame=586)
    cam.keyframe_insert("rotation_euler", frame=586)
    builders.apply_ios_curve(cam, "location", p1=(0.20, 0.90), p2=(0.35, 1.0), frame_range=(564, 586))

    cam.location = cam_4b
    cam.keyframe_insert("location", frame=660)
    cam.keyframe_insert("rotation_euler", frame=660)
    builders.set_keyframe_interpolation(cam, "location", frame=586, interpolation="LINEAR")

    # Beat 4C: Glide 660 -> 686 onto the bottom-left stamp corners, HOLD STILL 686 -> 756
    cam_4c = (-0.70, -0.32, 11.8)
    cam.location = cam_4c
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.keyframe_insert("location", frame=686)
    cam.keyframe_insert("rotation_euler", frame=686)
    builders.apply_ios_curve(cam, "location", p1=(0.20, 0.90), p2=(0.35, 1.0), frame_range=(660, 686))

    cam.location = cam_4c
    cam.keyframe_insert("location", frame=756)
    cam.keyframe_insert("rotation_euler", frame=756)
    cam.data.keyframe_insert("lens", frame=756)
    builders.set_keyframe_interpolation(cam, "location", frame=686, interpolation="LINEAR")

    # -----------------------------------------------------------------------
    # 5. Calm Feature HUD Captions
    # -----------------------------------------------------------------------
    feature_caps = [
        ("Custom border\nand background", 434, 562, 0.062, 0.53),
        ("Auto colors",                   566, 658, 0.072, 0.50),
        ("Festive stamp",                 662, 754, 0.072, 0.50),
    ]
    for idx, (label, f_on, f_off, fsize, fy) in enumerate(feature_caps):
        c_obj, c_fac = builders.create_3d_text(
            name=f"Scene04_Feature_{idx}",
            text=label,
            collection=text_col,
            size=fsize,
            weight="bold",
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.48,
            location=(0.0, fy, -3.5),
            align_x="CENTER",
            align_y="CENTER",
            space_line=1.12,
            extrude=0.0,
        )
        c_obj.parent = cam
        for f, val in [(0, 0.0), (f_on - 2, 0.0), (f_on + 12, 1.0), (f_off - 12, 1.0), (f_off, 0.0)]:
            c_fac.default_value = val
            c_fac.keyframe_insert("default_value", frame=f)

    for idx, (sub_txt, f_on, f_off) in enumerate([("Polaroid", 438, 502), ("Thin", 504, 562)]):
        sb_obj, sb_fac = builders.create_3d_text(
            name=f"Scene04_BorderSub_{idx}",
            text=sub_txt,
            collection=text_col,
            size=0.044,
            weight="regular",
            color_hex=config.COLORS["paper_hex"],
            emission_strength=1.32,
            location=(0.0, 0.38, -3.5),
            align_x="CENTER",
            align_y="CENTER",
            extrude=0.0,
        )
        sb_obj.parent = cam
        for f, val in [(0, 0.0), (f_on - 1, 0.0), (f_on + 10, 1.0), (f_off - 10, 1.0), (f_off, 0.0)]:
            sb_fac.default_value = val
            sb_fac.keyframe_insert("default_value", frame=f)

    return {"stickers": stickers}
