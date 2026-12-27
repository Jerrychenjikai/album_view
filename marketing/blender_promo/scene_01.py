"""Shot 01 (Frames 0 - 420 | 7.0s = 14 beats @ 120 BPM): 2D Pain Point — Cold Endless Grid.

- 0 - 75: Vibrant hero landscape photo fills the 16:9 frame edge-to-edge (calm breath).
- 75 - 180: Smooth iOS shrink into side-by-side iPhone Photos & macOS Finder grids.
- 150 - 240: Desaturate into cold grey (1.0 -> 0.15).
- 195 - 375 (3.0s reading dwell!): Cool radial spotlight halo blooms behind white title
  ("几万张照片 / 不该被困在冰冷的网格里") so the eye locks onto it immediately.
- 375 - 420: Clean 1.5-beat breathing pause before the Shot 02 circular arc launch!
"""

from __future__ import annotations

import math
import os
import bmesh
import bpy

import config
import builders


def build_shot_01(ctx: dict, lang: str) -> dict:
    cam = ctx["camera"]
    orientation = ctx.get("orientation", "landscape")
    is_portrait = ctx.get("is_portrait", False)
    copy = config.get_copy(lang, orientation)
    photos = config.list_photos()
    if not photos:
        raise RuntimeError(f"No photos found in {config.PHOTOS_DIR}")

    ui_col = builders.get_or_create_collection("Shot01_UI")
    cards_col = builders.get_or_create_collection("PhotoCards")
    text_col = builders.get_or_create_collection("TextOverlays")

    # -----------------------------------------------------------------------
    # 1. iPhone Photos & macOS Finder Backdrops at Z = 0
    #    Landscape: side-by-side; Portrait (3:2 vertical): stacked vertically!
    # -----------------------------------------------------------------------
    iphone_path = os.path.join(config.GENERATED_DIR, f"iphone_{lang}.png")
    finder_path = os.path.join(config.GENERATED_DIR, f"finder_{lang}.png")

    if is_portrait:
        finder_h = 2.75
        finder_w = finder_h * (1600.0 / 1040.0)
        finder_x, finder_y = 0.0, 1.55

        phone_h = 3.10
        phone_w = phone_h * (680.0 / 1360.0)
        phone_x, phone_y = 0.0, -1.75
    else:
        phone_h = 3.4
        phone_w = phone_h * (680.0 / 1360.0)
        phone_x, phone_y = -2.45, 0.0

        finder_h = 3.4
        finder_w = finder_h * (1600.0 / 1040.0)
        finder_x, finder_y = 1.32, 0.0

    phone_obj, _, phone_hsv, phone_alpha = builders.create_ui_plane(
        "iPhone_Backdrop", iphone_path, phone_w, phone_h, ui_col, location=(phone_x, phone_y, 0.0)
    )
    finder_obj, _, finder_hsv, finder_alpha = builders.create_ui_plane(
        "Finder_Backdrop", finder_path, finder_w, finder_h, ui_col, location=(finder_x, finder_y, 0.0)
    )

    for hsv in (phone_hsv, finder_hsv):
        hsv.inputs["Saturation"].default_value = 1.0
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=150)
        hsv.inputs["Saturation"].default_value = 0.15
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=240)

        hsv.inputs["Value"].default_value = 0.92
        hsv.inputs["Value"].keyframe_insert("default_value", frame=150)
        hsv.inputs["Value"].default_value = 0.44
        hsv.inputs["Value"].keyframe_insert("default_value", frame=240)

    for alpha_node in (phone_alpha, finder_alpha):
        alpha_node.inputs[1].default_value = 1.0

    # -----------------------------------------------------------------------
    # 2. Place Independent Photo Cards (auto-scales if >42 photos are added!)
    # -----------------------------------------------------------------------
    total_cards = max(42, len(photos))
    if total_cards <= 42:
        finder_cols, finder_rows = 6, 4
        n_finder = 24
        p_cols, p_rows = 3, 6
        n_phone = 18
    else:
        n_finder = math.ceil(total_cards * (24.0 / 42.0))
        n_phone = total_cards - n_finder
        finder_cols = max(6, math.ceil(math.sqrt(n_finder * 1.45)))
        finder_rows = math.ceil(n_finder / finder_cols)
        p_cols = max(3, math.ceil(math.sqrt(n_phone * 0.52)))
        p_rows = math.ceil(n_phone / p_cols)

    grid_slots: list[tuple[float, float, float]] = []

    f_left = finder_x - finder_w * 0.5 + finder_w * (342.0 / 1600.0)
    f_right = finder_x - finder_w * 0.5 + finder_w * (1568.0 / 1600.0)
    f_top = finder_y + finder_h * 0.5 - finder_h * (126.0 / 1040.0)
    f_bot = finder_y + finder_h * 0.5 - finder_h * (966.0 / 1040.0)
    f_dx = (f_right - f_left) / finder_cols
    f_dy = (f_top - f_bot) / finder_rows
    f_tile = min(f_dx, f_dy) * 0.88

    finder_slots = []
    for r in range(finder_rows):
        for c in range(finder_cols):
            if len(finder_slots) < n_finder:
                finder_slots.append((f_left + (c + 0.5) * f_dx, f_top - (r + 0.5) * f_dy, f_tile))

    hero_idx = min(1 * finder_cols + 2, len(finder_slots) - 1)
    hero_slot = finder_slots.pop(hero_idx)
    grid_slots.append(hero_slot)
    grid_slots.extend(finder_slots)

    p_left = phone_x - phone_w * 0.5 + phone_w * (36.0 / 680.0)
    p_right = phone_x - phone_w * 0.5 + phone_w * (644.0 / 680.0)
    p_top = phone_y + phone_h * 0.5 - phone_h * (218.0 / 1360.0)
    p_bot = phone_y + phone_h * 0.5 - phone_h * (1190.0 / 1360.0)
    p_dx = (p_right - p_left) / p_cols
    p_dy = (p_top - p_bot) / p_rows
    p_tile = min(p_dx, p_dy) * 0.90

    phone_added = 0
    for r in range(p_rows):
        for c in range(p_cols):
            if phone_added < n_phone:
                grid_slots.append((p_left + (c + 0.5) * p_dx, p_top - (r + 0.5) * p_dy, p_tile))
                phone_added += 1

    base_photo_size = 0.56
    cards = []
    for i, (sx, sy, tile_size) in enumerate(grid_slots):
        img_path = photos[i % len(photos)]
        card = builders.create_polaroid_card(
            name=f"Card_{i:02d}",
            img_path=img_path,
            collection=cards_col,
            photo_size=base_photo_size,
        )
        root = card["root"]
        frame_obj = card["frame"]
        hsv = card["hsv"]

        grid_scale = tile_size / base_photo_size

        frame_obj.scale = (0.001, 0.001, 0.001)
        frame_obj.keyframe_insert("scale", frame=0)

        if i == 0:
            root.location = (0.0, 0.0, 0.12) if is_portrait else (0.28, 0.0, 0.12)
            root.scale = (3.4, 3.4, 1.0) if is_portrait else (3.2, 3.2, 1.0)
            root.rotation_euler = (0.0, 0.0, 0.0)
            root.keyframe_insert("location", frame=0)
            root.keyframe_insert("scale", frame=0)
            root.keyframe_insert("rotation_euler", frame=0)

            root.keyframe_insert("location", frame=75)
            root.keyframe_insert("scale", frame=75)

            root.location = (sx, sy, 0.004)
            root.scale = (grid_scale, grid_scale, 1.0)
            root.keyframe_insert("location", frame=175)
            root.keyframe_insert("scale", frame=175)

            builders.apply_ios_curve(root, "location", p1=(0.24, 0.90), p2=(0.35, 1.0), frame_range=(75, 175))
            builders.apply_ios_curve(root, "scale", p1=(0.24, 0.90), p2=(0.35, 1.0), frame_range=(75, 175))
        else:
            root.location = (sx, sy, 0.004)
            root.scale = (grid_scale, grid_scale, 1.0)
            root.rotation_euler = (0.0, 0.0, 0.0)
            root.keyframe_insert("location", frame=0)
            root.keyframe_insert("scale", frame=0)
            root.keyframe_insert("rotation_euler", frame=0)

        hsv.inputs["Saturation"].default_value = 1.0
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=150)
        hsv.inputs["Saturation"].default_value = 0.15
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=240)
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=420)

        hsv.inputs["Value"].default_value = 1.0
        hsv.inputs["Value"].keyframe_insert("default_value", frame=150)
        hsv.inputs["Value"].default_value = 0.56
        hsv.inputs["Value"].keyframe_insert("default_value", frame=240)
        hsv.inputs["Value"].keyframe_insert("default_value", frame=420)

        card["grid_loc"] = (sx, sy, 0.004)
        card["grid_scale"] = grid_scale
        cards.append(card)

    # -----------------------------------------------------------------------
    # 3. Shot 01 Camera: Calm Pull-Back (75 -> 205), Slow Creep -> 420
    # -----------------------------------------------------------------------
    cam.data.lens = 85.0
    cam.data.keyframe_insert("lens", frame=0)
    cam.data.keyframe_insert("lens", frame=420)

    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.keyframe_insert("rotation_euler", frame=0)
    cam.keyframe_insert("rotation_euler", frame=420)

    if is_portrait:
        cam.location = (0.0, 0.0, 3.55)
        cam.keyframe_insert("location", frame=0)
        cam.location = (0.0, 0.0, 3.70)
        cam.keyframe_insert("location", frame=75)

        cam.location = (0.0, -0.18, 17.8)
        cam.keyframe_insert("location", frame=205)
        builders.apply_ios_curve(cam, "location", p1=(0.24, 0.90), p2=(0.35, 1.0), frame_range=(75, 205))

        cam.location = (0.0, -0.18, 18.8)
        cam.keyframe_insert("location", frame=420)
    else:
        cam.location = (0.28, 0.0, 3.35)
        cam.keyframe_insert("location", frame=0)
        cam.location = (0.28, 0.0, 3.50)
        cam.keyframe_insert("location", frame=75)

        cam.location = (0.28, 0.0, 20.6)
        cam.keyframe_insert("location", frame=205)
        builders.apply_ios_curve(cam, "location", p1=(0.24, 0.90), p2=(0.35, 1.0), frame_range=(75, 205))

        cam.location = (0.28, 0.0, 21.8)
        cam.keyframe_insert("location", frame=420)

    # -----------------------------------------------------------------------
    # 4. Shot 01 3D Text Overlay (3.0s dwell: 195 -> 385, with soft cool halo!)
    # -----------------------------------------------------------------------
    scrim_mesh = bpy.data.meshes.new("Shot01_ScrimMesh")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
    scrim_w, scrim_h = (7.2, 10.0) if is_portrait else (12.0, 7.0)
    for v in bm.verts:
        v.co.x *= scrim_w
        v.co.y *= scrim_h
    bm.to_mesh(scrim_mesh)
    bm.free()
    scrim = bpy.data.objects.new("Shot01_Scrim", scrim_mesh)
    scrim.location = (0.0, -0.18, 0.35) if is_portrait else (0.28, 0.0, 0.35)
    if hasattr(scrim, "visible_shadow"):
        scrim.visible_shadow = False
    builders.link_obj(scrim, text_col)

    scrim_mat = bpy.data.materials.new("Shot01_ScrimMat")
    scrim_mat.use_nodes = True
    s_nt = scrim_mat.node_tree
    s_nt.nodes.clear()
    s_out = s_nt.nodes.new("ShaderNodeOutputMaterial")
    s_mix = s_nt.nodes.new("ShaderNodeMixShader")
    s_tr = s_nt.nodes.new("ShaderNodeBsdfTransparent")
    s_em = s_nt.nodes.new("ShaderNodeEmission")
    s_em.inputs["Color"].default_value = (0.015, 0.017, 0.022, 1.0)
    s_em.inputs["Strength"].default_value = 1.0
    s_mix.inputs["Fac"].default_value = 0.0
    s_nt.links.new(s_tr.outputs["BSDF"], s_mix.inputs[1])
    s_nt.links.new(s_em.outputs["Emission"], s_mix.inputs[2])
    s_nt.links.new(s_mix.outputs["Shader"], s_out.inputs["Surface"])
    if hasattr(scrim_mat, "blend_method"):
        scrim_mat.blend_method = "BLEND"
    scrim.data.materials.append(scrim_mat)

    scrim_fac = s_mix.inputs["Fac"]
    for f, val in [(0, 0.0), (185, 0.0), (215, 0.46), (365, 0.46), (395, 0.0)]:
        scrim_fac.default_value = val
        scrim_fac.keyframe_insert("default_value", frame=f)

    t1_size = 0.42 if is_portrait else 0.58
    t2_size = 0.25 if is_portrait else 0.34
    t1_loc = (0.0, 0.42, 0.55) if is_portrait else (0.28, 0.34, 0.55)
    t2_loc = (0.0, -0.52, 0.55) if is_portrait else (0.28, -0.32, 0.55)

    t1_obj, t1_fac = builders.create_3d_text(
        name="Shot01_Title",
        text=copy["shot01_title"],
        collection=text_col,
        lang=lang,
        size=t1_size,
        color_hex="#FFFFFF",
        emission_strength=1.35,
        location=t1_loc,
    )
    t2_obj, t2_fac = builders.create_3d_text(
        name="Shot01_Subtitle",
        text=copy["shot01_sub"],
        collection=text_col,
        lang=lang,
        size=t2_size,
        color_hex="#D8DCE4",
        emission_strength=1.18,
        location=t2_loc,
    )

    # Attention-guiding radial cool spotlight behind Shot 01 title block
    builders.attach_text_reveal_aura(
        t1_obj,
        text_col,
        width=4.6 if is_portrait else 7.2,
        height=3.4 if is_portrait else 3.2,
        start_f=195,
        end_f=390,
        warm=False,
        peak=0.44,
        hold=0.22,
        local_offset=(0.0, -0.45, -0.06) if is_portrait else (0.0, -0.30, -0.06),
    )

    for fac, start_f in ((t1_fac, 195), (t2_fac, 210)):
        for f, val in [(0, 0.0), (start_f, 0.0), (start_f + 22, 1.0), (365, 1.0), (390, 0.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    return {
        "cards": cards,
        "phone_obj": phone_obj,
        "finder_obj": finder_obj,
    }
