"""Shot 06 (Frames 2520 - 2880 | 6.0s = 12 beats @ 120 BPM): Pixel-Accurate App Icon Morph + Brand Finale.

- 2520 - 2620: Share canvas & corridor fade cleanly into brand deep espresso (#1A1612).
  The top 2 upright Polaroids glide into the EXACT measured counter-clockwise angles &
  offsets of assets/icon/app_icon.png:
    * Front Polaroid: rot_y = -4.3° (4.3° CCW on screen), shifted slightly right-up
    * Back Polaroid:  rot_y = -10.1° (10.1° CCW on screen), peeking left & slightly down
- 2595 - 2665: Inner photo imagery dissolves smoothly to dark espresso while the official
  assets/icon/app_icon.png asset (rounded-square icon tile) seamlessly cross-dissolves in
  at pixel-exact alignment for 100% brand accuracy!
- 2655 - 2880 (3.75s serene dwell!): Warm radial halo blooms behind "光桌 LightTable /
  流光于桌，岁影成帧 / iPhone & macOS" + official clean App Store badge.
"""

from __future__ import annotations

import math
import os
import bpy

import config
import builders


def build_shot_06(
    ctx: dict,
    shot01_state: dict,
    shot02_state: dict,
    shot05_state: dict,
    lang: str,
) -> dict:
    cam = ctx["camera"]
    orientation = ctx.get("orientation", "landscape")
    is_portrait = ctx.get("is_portrait", False)
    copy = config.get_copy(lang, orientation)
    table = shot02_state["table"]
    all_cards = shot01_state["cards"]
    collage_cards = shot05_state["collage_cards"]  # [left, center_hero, right]
    share_x, share_y, _ = shot05_state["share_center"]

    icon_front = collage_cards[1]
    icon_back = collage_cards[0]
    third_card = collage_cards[2]
    collage_ids = {c["root"].name for c in collage_cards}

    text_col = builders.get_or_create_collection("TextOverlays")
    end_col = builders.get_or_create_collection("Shot06_Ending")

    def _hide_card_instantly(card: dict, frame_hide: int) -> None:
        """Hide a card cleanly on a single frame without any distracting slide-out."""
        for obj in (card["photo"], card["frame"], card.get("back")):
            if obj is None:
                continue
            obj.hide_render = False
            obj.hide_viewport = False
            obj.keyframe_insert("hide_render", frame=frame_hide - 1)
            obj.keyframe_insert("hide_viewport", frame=frame_hide - 1)
            obj.hide_render = True
            obj.hide_viewport = True
            obj.keyframe_insert("hide_render", frame=frame_hide)
            obj.keyframe_insert("hide_viewport", frame=frame_hide)
            builders.set_keyframe_interpolation(obj, "hide_render", interpolation="CONSTANT")
            builders.set_keyframe_interpolation(obj, "hide_viewport", interpolation="CONSTANT")

    # -----------------------------------------------------------------------
    # 1. Silently Vanish Desk, Timeline & All Background Cards Behind the Opaque
    #    Shot 05 Backdrop Scrim (2310..2320, while scrim opacity is 100%!)
    #    Zero distracting background motion when Shot 05 transitions to Shot 06.
    # -----------------------------------------------------------------------
    last_fac = shot05_state["last_style_fac"]
    last_fac.default_value = 1.0
    last_fac.keyframe_insert("default_value", frame=2520)
    last_fac.default_value = 0.0
    last_fac.keyframe_insert("default_value", frame=2552)

    if table["desk_val_input"] is not None:
        dv = table["desk_val_input"]
        dv.default_value = 1.0
        dv.keyframe_insert("default_value", frame=2245)
        dv.default_value = 0.0
        dv.keyframe_insert("default_value", frame=2275)

    desk_obj = table.get("desk")
    if desk_obj is not None:
        desk_obj.hide_render = False
        desk_obj.hide_viewport = False
        desk_obj.keyframe_insert("hide_render", frame=2277)
        desk_obj.keyframe_insert("hide_viewport", frame=2277)
        desk_obj.hide_render = True
        desk_obj.hide_viewport = True
        desk_obj.keyframe_insert("hide_render", frame=2278)
        desk_obj.keyframe_insert("hide_viewport", frame=2278)
        builders.set_keyframe_interpolation(desk_obj, "hide_render", interpolation="CONSTANT")
        builders.set_keyframe_interpolation(desk_obj, "hide_viewport", interpolation="CONSTANT")

    for fac in [
        table["amber_fac"],
        table["line_fac"],
        table["band_light_fac"],
        table["band_div_fac"],
        *table["date_facs"],
    ]:
        fac.default_value = 1.0
        fac.keyframe_insert("default_value", frame=2245)
        fac.default_value = 0.0
        fac.keyframe_insert("default_value", frame=2275)

    for card in all_cards:
        if card["root"].name in collage_ids or card.get("hidden_at") is not None:
            continue
        _hide_card_instantly(card, frame_hide=2278)

    # -----------------------------------------------------------------------
    # 2. Align Top 2 Polaroids Pixel-Accurately to assets/icon/app_icon.png
    #    Measured directly from app_icon.png:
    #    - Looking toward +Y, counter-clockwise on screen = NEGATIVE rot_y!
    #    - Front card: 4.3° CCW (rot_y = -4.3°), slightly right (+0.03)
    #    - Back card: 10.1° CCW (rot_y = -10.1°), peeking left (-0.075) & down (-0.02)
    # -----------------------------------------------------------------------
    icon_y = share_y - 0.25
    icon_z = 2.18 if is_portrait else 2.03
    icon_plane_size = 0.94 if is_portrait else 0.86  # Refined App Icon hero size with generous gap above title
    # Frame center sits 0.0518 * scale below card root; scale matches app_icon.png inner Polaroid size
    ratio = icon_plane_size / 1.20
    icon_card_scale = 0.86 * ratio

    fr = icon_front["root"]
    fr.keyframe_insert("location", frame=2520)
    fr.keyframe_insert("rotation_euler", frame=2520)
    fr.keyframe_insert("scale", frame=2520)

    fr.location = (0.018 * ratio, icon_y - 0.015, icon_z + 0.042 * ratio)
    fr.rotation_euler = (math.radians(90.0), math.radians(-4.3), 0.0)
    fr.scale = (icon_card_scale, icon_card_scale, 1.0)
    fr.keyframe_insert("location", frame=2620)
    fr.keyframe_insert("rotation_euler", frame=2620)
    fr.keyframe_insert("scale", frame=2620)
    builders.apply_ios_curve(fr, "location", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(2520, 2620))
    builders.apply_ios_curve(fr, "rotation_euler", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(2520, 2620))
    builders.apply_ios_curve(fr, "scale", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(2520, 2620))

    br = icon_back["root"]
    br.keyframe_insert("location", frame=2520)
    br.keyframe_insert("rotation_euler", frame=2520)
    br.keyframe_insert("scale", frame=2520)

    br.location = (-0.048 * ratio, icon_y + 0.016, icon_z + 0.008 * ratio)
    br.rotation_euler = (math.radians(90.0), math.radians(-10.1), 0.0)
    br.scale = (icon_card_scale * 0.98, icon_card_scale * 0.98, 1.0)
    br.keyframe_insert("location", frame=2620)
    br.keyframe_insert("rotation_euler", frame=2620)
    br.keyframe_insert("scale", frame=2620)
    builders.apply_ios_curve(br, "location", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(2520, 2620))
    builders.apply_ios_curve(br, "rotation_euler", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(2520, 2620))
    builders.apply_ios_curve(br, "scale", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(2520, 2620))

    # 3rd foreground collage card glides behind icon_front & icon_back until 100% occluded, then vanishes!
    tr = third_card["root"]
    tr.keyframe_insert("location", frame=2520)
    tr.keyframe_insert("rotation_euler", frame=2520)
    tr.keyframe_insert("scale", frame=2520)

    tr.location = (0.006 * ratio, icon_y + 0.060, icon_z + 0.038 * ratio)
    tr.rotation_euler = (math.radians(90.0), math.radians(-4.5), 0.0)
    tr.scale = (icon_card_scale * 0.84, icon_card_scale * 0.84, 1.0)
    tr.keyframe_insert("location", frame=2592)
    tr.keyframe_insert("rotation_euler", frame=2592)
    tr.keyframe_insert("scale", frame=2592)
    builders.apply_ios_curve(tr, "location", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(2520, 2592))
    builders.apply_ios_curve(tr, "rotation_euler", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(2520, 2592))
    builders.apply_ios_curve(tr, "scale", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(2520, 2592))
    _hide_card_instantly(third_card, frame_hide=2593)

    # Dissolve inner photo cores smoothly into deep espresso matte (2585 -> 2635)
    for card in (icon_front, icon_back):
        hsv = card["hsv"]
        hsv.inputs["Saturation"].default_value = 1.0
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=2585)
        hsv.inputs["Saturation"].default_value = 0.0
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=2635)

        hsv.inputs["Value"].default_value = 1.0
        hsv.inputs["Value"].keyframe_insert("default_value", frame=2585)
        hsv.inputs["Value"].default_value = 0.004
        hsv.inputs["Value"].keyframe_insert("default_value", frame=2635)

        bsdf = next((n for n in card["photo_mat"].node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf and "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = 0.03
            bsdf.inputs["Emission Strength"].keyframe_insert("default_value", frame=2585)
            bsdf.inputs["Emission Strength"].default_value = 0.0
            bsdf.inputs["Emission Strength"].keyframe_insert("default_value", frame=2635)

    # -----------------------------------------------------------------------
    # 3. Seamless Cross-Dissolve Into Official assets/icon/app_icon.png!
    #    Official icon plane sits dead-aligned at (0.0, icon_y - 0.032, icon_z), fades in
    #    2620 -> 2665 while the two 3D proxy cards cleanly hand off right behind it!
    # -----------------------------------------------------------------------
    clean_icon_path = os.path.join(config.GENERATED_DIR, "app_icon_clean.png")
    icon_asset_path = clean_icon_path if os.path.exists(clean_icon_path) else config.APP_ICON_PATH
    official_icon = None
    if os.path.exists(icon_asset_path):
        official_icon, icon_mat, _, icon_alpha = builders.create_ui_plane(
            "Shot06_OfficialAppIcon",
            icon_asset_path,
            icon_plane_size,
            icon_plane_size,
            end_col,
            location=(0.0, icon_y - 0.034, icon_z),
        )
        official_icon.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        if hasattr(official_icon, "visible_shadow"):
            official_icon.visible_shadow = False

        # Give the official icon crisp neutral-warm illumination matching the 3D Polaroid brightness
        nt = icon_mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        hsv = nt.nodes.get("HSV")
        if hsv:
            hsv.inputs["Value"].default_value = 1.0
        if bsdf and hsv and "Emission Color" in bsdf.inputs and "Emission Strength" in bsdf.inputs:
            nt.links.new(hsv.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = 0.68

        for f, val in [(0, 0.0), (2618, 0.0), (2662, 1.0), (2880, 1.0)]:
            icon_alpha.inputs[1].default_value = val
            icon_alpha.inputs[1].keyframe_insert("default_value", frame=f)

        # Cleanly retire the two 3D proxy cards once the official icon reaches 100% opacity (2665)
        for r in (fr, br):
            r.keyframe_insert("scale", frame=2664)
            r.scale = (0.001, 0.001, 0.001)
            r.keyframe_insert("scale", frame=2666)

    # -----------------------------------------------------------------------
    # 4. Camera Gentle Ease-Out Settle Straight-On (2520 -> 2880)
    # -----------------------------------------------------------------------
    cam_z6 = 1.30 if is_portrait else 1.44
    cam_dy6_a = 5.15 if is_portrait else 5.25
    cam_dy6_b = 5.38 if is_portrait else 5.48

    cam.location = (0.0, icon_y - cam_dy6_a, cam_z6)
    cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    cam.data.lens = 42.0
    cam.keyframe_insert("location", frame=2635)
    cam.keyframe_insert("rotation_euler", frame=2635)
    cam.data.keyframe_insert("lens", frame=2635)
    builders.apply_ios_curve(cam, "location", p1=(0.22, 0.86), p2=(0.35, 1.0), frame_range=(2520, 2635))

    cam.location = (0.0, icon_y - cam_dy6_b, cam_z6)
    cam.keyframe_insert("location", frame=2880)
    builders.apply_ios_curve(cam, "location", p1=(0.28, 0.25), p2=(0.68, 1.0), frame_range=(2635, 2880))

    key_obj = ctx["key_light"]
    key_obj.location = (0.4, icon_y - 4.2, 3.6)
    key_obj.keyframe_insert("location", frame=2620)
    key_obj.keyframe_insert("location", frame=2880)
    key_l = key_obj.data
    key_l.energy = 320.0
    key_l.keyframe_insert("energy", frame=2620)
    key_l.keyframe_insert("energy", frame=2880)

    # -----------------------------------------------------------------------
    # 5. Final Brand Lockup (3.7s serene dwell + warm blooming halo + clean App Store badge!)
    # -----------------------------------------------------------------------
    t6_obj, t6_fac = builders.create_3d_text(
        name="Shot06_Title",
        text=copy["shot06_title"],
        collection=text_col,
        lang=lang,
        size=0.27 if is_portrait else 0.25,
        color_hex=config.COLORS["paper_hex"],
        emission_strength=1.30,
        location=(0.0, icon_y, 1.30 if is_portrait else 1.21),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    s6_obj, s6_fac = builders.create_3d_text(
        name="Shot06_Subtitle",
        text=copy["shot06_sub"],
        collection=text_col,
        lang=lang,
        size=0.14,
        color_hex=config.COLORS["amber_hex"],
        emission_strength=1.24,
        location=(0.0, icon_y, 0.94 if is_portrait else 0.93),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    p6_obj, p6_fac = builders.create_3d_text(
        name="Shot06_Platforms",
        text=copy["shot06_platforms"],
        collection=text_col,
        lang="en",
        size=0.11,
        color_hex=config.COLORS["muted_hex"],
        emission_strength=1.18,
        location=(0.0, icon_y, 0.62 if is_portrait else 0.69),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )

    builders.attach_text_reveal_aura(
        t6_obj,
        text_col,
        width=3.0 if is_portrait else 3.8,
        height=1.70 if is_portrait else 1.55,
        start_f=2655,
        end_f=2960,
        warm=True,
        peak=0.46,
        hold=0.22,
        local_offset=(0.0, -0.20, -0.08) if is_portrait else (0.0, -0.14, -0.08),
    )

    for fac, start_f in ((t6_fac, 2655), (s6_fac, 2675), (p6_fac, 2695)):
        for f, val in [(0, 0.0), (start_f, 0.0), (start_f + 26, 1.0), (2880, 1.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    badge_obj = None
    clean_badge_path = os.path.join(config.GENERATED_DIR, "app_store_badge_clean.png")
    badge_path = clean_badge_path if os.path.exists(clean_badge_path) else config.APP_STORE_BADGE_PATH
    if os.path.exists(badge_path):
        img = builders.load_image_cached(badge_path)
        bw, bh = img.size[0], img.size[1]
        aspect = (bw / bh) if (bw > 0 and bh > 0) else 3.0
        badge_h = 0.28 if is_portrait else 0.27
        badge_w = badge_h * aspect

        badge_obj, badge_mat, _, badge_alpha = builders.create_ui_plane(
            "Shot06_AppStoreBadge",
            badge_path,
            badge_w,
            badge_h,
            end_col,
            location=(0.0, icon_y, 0.30 if is_portrait else 0.40),
        )
        badge_obj.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        if hasattr(badge_obj, "visible_shadow"):
            badge_obj.visible_shadow = False

        nt = badge_mat.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        hsv = nt.nodes.get("HSV")
        if bsdf and hsv and "Emission Color" in bsdf.inputs and "Emission Strength" in bsdf.inputs:
            nt.links.new(hsv.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = 0.85

        for f, val in [(0, 0.0), (2710, 0.0), (2740, 1.0), (2880, 1.0)]:
            badge_alpha.inputs[1].default_value = val
            badge_alpha.inputs[1].keyframe_insert("default_value", frame=f)

    return {"icon_front": icon_front, "icon_back": icon_back, "official_icon": official_icon, "badge": badge_obj}
