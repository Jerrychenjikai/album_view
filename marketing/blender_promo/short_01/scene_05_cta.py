"""Short 01 — Scene 5 (Frames 840 - 1080 | 4.0s @ 60fps): Batch -> Logo Morph + CTA.

Spoken line: "LightTable, where your moments gather again. Comment for installation link."
Visual:
  - 840 - 905: Hero Batch's top 2 Polaroid cards lift directly off the timeline into center
    frame and align to the exact counter-clockwise angles of assets/icon/app_icon.png, while
    the desk, ruler, and all other batches smoothly fade away into deep warm espresso (#1A1612).
  - 895 - 932: Inner photo cores dissolve to espresso and cross-dissolve seamlessly into the
    official rounded-square LightTable App Icon.
  - 922 - 1080: Brand lockup reveals cleanly below the icon:
      * LightTable
      * Where your moments gather again.
      * Official App Store badge
      * Comment "link" for install link
"""

from __future__ import annotations

import math
import os
import bpy

import config
import builders


def build_scene_05(ctx: dict, s2: dict, s3: dict, s4: dict) -> dict:
    cam = ctx["camera"]
    table = s3["table"]
    all_cards = s2["cards"]
    hero_batch = s4["hero_batch"]

    icon_front = hero_batch["cards"][0]
    icon_back = hero_batch["cards"][1]
    hero_ids = {icon_front["root"].name, icon_back["root"].name}

    text_col = builders.get_or_create_collection("TextOverlays")
    end_col = builders.get_or_create_collection("Scene05_Ending")

    # -----------------------------------------------------------------------
    # 1. Fade Out Desk, Ruler, and Non-Hero Cards Cleanly (840 -> 885)
    # -----------------------------------------------------------------------
    if table["desk_val_input"] is not None:
        dv = table["desk_val_input"]
        dv.default_value = 1.0
        dv.keyframe_insert("default_value", frame=840)
        dv.default_value = 0.0
        dv.keyframe_insert("default_value", frame=878)

    desk_obj = table.get("desk")
    if desk_obj is not None:
        builders.keyframe_hide(desk_obj, hide_at=879)

    rim_l = ctx["rim_light"].data
    rim_l.energy = 560.0
    rim_l.keyframe_insert("energy", frame=840)
    rim_l.energy = 0.0
    rim_l.keyframe_insert("energy", frame=878)

    for fac in [table["rail_fac"], *table["tiers"]["day"]["facs"]]:
        fac.default_value = 1.0
        fac.keyframe_insert("default_value", frame=840)
        fac.default_value = 0.0
        fac.keyframe_insert("default_value", frame=875)

    # All non-hero timeline cards smoothly drop/fade down & vanish by frame 878
    for card in all_cards:
        if card["root"].name in hero_ids:
            continue
        root = card["root"]
        hsv = card["hsv"]
        lx, ly, lz = card["land_loc"]

        root.keyframe_insert("location", frame=840)
        root.keyframe_insert("scale", frame=840)
        root.location = (lx, ly, lz - 0.85)
        root.scale = (0.001, 0.001, 0.001)
        root.keyframe_insert("location", frame=876)
        root.keyframe_insert("scale", frame=876)
        builders.apply_ios_curve(root, "location", p1=(0.30, 0.0), p2=(0.75, 1.0), frame_range=(840, 876))
        builders.apply_ios_curve(root, "scale", p1=(0.30, 0.0), p2=(0.75, 1.0), frame_range=(840, 876))

        hsv.inputs["Value"].default_value = 1.0
        hsv.inputs["Value"].keyframe_insert("default_value", frame=840)
        hsv.inputs["Value"].default_value = 0.0
        hsv.inputs["Value"].keyframe_insert("default_value", frame=872)

        for part in (card["photo"], card["frame"]):
            builders.keyframe_hide(part, hide_at=878)

    # -----------------------------------------------------------------------
    # 2. Lift Hero Batch Top 2 Cards & Align to Exact App Icon Geometry
    # -----------------------------------------------------------------------
    icon_y = hero_batch["by"] + 1.2
    icon_z = 2.42
    icon_plane_size = 1.02
    ratio = icon_plane_size / 1.20
    icon_card_scale = 0.86 * ratio

    fr = icon_front["root"]
    fr.keyframe_insert("location", frame=840)
    fr.keyframe_insert("rotation_euler", frame=840)
    fr.keyframe_insert("scale", frame=840)

    fr.location = (0.018 * ratio, icon_y - 0.015, icon_z + 0.042 * ratio)
    fr.rotation_euler = (math.radians(90.0), math.radians(-4.3), 0.0)
    fr.scale = (icon_card_scale, icon_card_scale, 1.0)
    fr.keyframe_insert("location", frame=906)
    fr.keyframe_insert("rotation_euler", frame=906)
    fr.keyframe_insert("scale", frame=906)
    for prop in ("location", "rotation_euler", "scale"):
        builders.apply_ios_curve(fr, prop, p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(840, 906))

    br = icon_back["root"]
    br.keyframe_insert("location", frame=840)
    br.keyframe_insert("rotation_euler", frame=840)
    br.keyframe_insert("scale", frame=840)

    br.location = (-0.048 * ratio, icon_y + 0.016, icon_z + 0.008 * ratio)
    br.rotation_euler = (math.radians(90.0), math.radians(-10.1), 0.0)
    br.scale = (icon_card_scale * 0.98, icon_card_scale * 0.98, 1.0)
    br.keyframe_insert("location", frame=906)
    br.keyframe_insert("rotation_euler", frame=906)
    br.keyframe_insert("scale", frame=906)
    for prop in ("location", "rotation_euler", "scale"):
        builders.apply_ios_curve(br, prop, p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(840, 906))

    # Dissolve inner photo imagery into dark espresso matte (888 -> 922)
    for card in (icon_front, icon_back):
        hsv = card["hsv"]
        hsv.inputs["Saturation"].default_value = 1.0
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=888)
        hsv.inputs["Saturation"].default_value = 0.0
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=922)

        hsv.inputs["Value"].default_value = 1.0
        hsv.inputs["Value"].keyframe_insert("default_value", frame=888)
        hsv.inputs["Value"].default_value = 0.004
        hsv.inputs["Value"].keyframe_insert("default_value", frame=922)

        bsdf = next((n for n in card["photo_mat"].node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf and "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = 0.03
            bsdf.inputs["Emission Strength"].keyframe_insert("default_value", frame=888)
            bsdf.inputs["Emission Strength"].default_value = 0.0
            bsdf.inputs["Emission Strength"].keyframe_insert("default_value", frame=922)

    # -----------------------------------------------------------------------
    # 3. Seamless Cross-Dissolve Into Official LightTable App Icon
    # -----------------------------------------------------------------------
    clean_icon_path = os.path.join(config.GENERATED_DIR, "app_icon_clean.png")
    icon_asset_path = clean_icon_path if os.path.exists(clean_icon_path) else config.APP_ICON_PATH
    official_icon = None
    if os.path.exists(icon_asset_path):
        official_icon, icon_mat, _, icon_alpha = builders.create_ui_plane(
            "Ending_OfficialAppIcon",
            icon_asset_path,
            icon_plane_size,
            icon_plane_size,
            end_col,
            location=(0.0, icon_y - 0.034, icon_z),
            emissive=True,
            emission_strength=0.98,
        )
        official_icon.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        for f, val in [(0, 0.0), (902, 0.0), (932, 1.0), (1080, 1.0)]:
            icon_alpha.inputs[1].default_value = val
            icon_alpha.inputs[1].keyframe_insert("default_value", frame=f)

        # Retire the 2 proxy 3D cards once official icon hits 100%
        for r in (fr, br):
            r.keyframe_insert("scale", frame=933)
            r.scale = (0.001, 0.001, 0.001)
            r.keyframe_insert("scale", frame=935)

    # -----------------------------------------------------------------------
    # 4. Camera Settle Straight-On (840 -> 910 -> 1080)
    # -----------------------------------------------------------------------
    cam_z_end = 1.48
    cam.location = (0.0, icon_y - 5.25, cam_z_end)
    cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    cam.data.lens = 42.0
    cam.keyframe_insert("location", frame=910)
    cam.keyframe_insert("rotation_euler", frame=910)
    cam.data.keyframe_insert("lens", frame=910)
    for target, prop in ((cam, "location"), (cam, "rotation_euler"), (cam.data, "lens")):
        builders.apply_ios_curve(target, prop, p1=(0.22, 0.88), p2=(0.35, 1.0), frame_range=(840, 910))

    cam.location = (0.0, icon_y - 5.42, cam_z_end)
    cam.keyframe_insert("location", frame=1080)
    builders.apply_ios_curve(cam, "location", p1=(0.28, 0.25), p2=(0.68, 1.0), frame_range=(910, 1080))

    key_obj = ctx["key_light"]
    key_obj.location = (0.4, icon_y - 4.0, 3.6)
    key_obj.keyframe_insert("location", frame=906)
    key_obj.keyframe_insert("location", frame=1080)
    key_obj.data.energy = 300.0
    key_obj.data.keyframe_insert("energy", frame=906)
    key_obj.data.keyframe_insert("energy", frame=1080)

    # -----------------------------------------------------------------------
    # 5. Final Brand Lockup: App Name, Tagline, App Store Badge, Comment CTA
    # -----------------------------------------------------------------------
    t_obj, t_fac = builders.create_3d_text(
        name="Ending_AppName",
        text="LightTable",
        collection=text_col,
        size=0.31,
        weight="bold",
        color_hex=config.COLORS["paper_hex"],
        emission_strength=1.35,
        location=(0.0, icon_y, 1.56),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    s_obj, s_fac = builders.create_3d_text(
        name="Ending_Tagline",
        text="Where your moments\ngather again.",
        collection=text_col,
        size=0.145,
        weight="regular",
        color_hex=config.COLORS["amber_hex"],
        emission_strength=1.28,
        location=(0.0, icon_y, 1.15),
        rotation=(math.radians(90.0), 0.0, 0.0),
        space_line=1.18,
    )
    c_obj, c_fac = builders.create_3d_text(
        name="Ending_CommentCTA",
        text='Comment "link" for install link',
        collection=text_col,
        size=0.135,
        weight="bold",
        color_hex="#FFFFFF",
        emission_strength=1.38,
        location=(0.0, icon_y, 0.34),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )

    builders.attach_text_reveal_aura(
        t_obj,
        text_col,
        width=3.2,
        height=1.9,
        start_f=920,
        end_f=1120,
        warm=True,
        peak=0.45,
        hold=0.22,
        local_offset=(0.0, -0.22, -0.08),
    )

    for fac, start_f in ((t_fac, 920), (s_fac, 938), (c_fac, 978)):
        for f, val in [(0, 0.0), (start_f, 0.0), (start_f + 18, 1.0), (1080, 1.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    # Official App Store Badge
    badge_obj = None
    clean_badge_path = os.path.join(config.GENERATED_DIR, "app_store_badge_clean.png")
    badge_path = clean_badge_path if os.path.exists(clean_badge_path) else config.APP_STORE_BADGE_PATH
    if os.path.exists(badge_path):
        img = builders.load_image_cached(badge_path)
        bw, bh = img.size[0], img.size[1]
        aspect = (bw / bh) if (bw > 0 and bh > 0) else 3.0
        badge_h = 0.30
        badge_w = badge_h * aspect

        badge_obj, _, _, badge_alpha = builders.create_ui_plane(
            "Ending_AppStoreBadge",
            badge_path,
            badge_w,
            badge_h,
            end_col,
            location=(0.0, icon_y, 0.68),
            emissive=True,
            emission_strength=0.95,
        )
        badge_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        for f, val in [(0, 0.0), (956, 0.0), (976, 1.0), (1080, 1.0)]:
            badge_alpha.inputs[1].default_value = val
            badge_alpha.inputs[1].keyframe_insert("default_value", frame=f)

    return {"official_icon": official_icon, "badge": badge_obj}
