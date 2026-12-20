"""Shot 03 (Frames 960 - 1440 | 8.0s = 16 beats @ 120 BPM): Longitudinal Zoom + Holiday Stickers.

- 960 - 990: Clean 1-beat breathing glide before title blooms.
- 990 - 1305 (5.25s dwell!): Warm halo blooms behind "无级缩放时间轴 / 从这一刻，一滑穿梭数年".
- 1020 - 1170: Longitudinal zoom-out (Days -> Weeks -> Months -> Years) with magnetic batch merge.
- 1170 - 1200: Crisp 1-beat hold at Years scale.
- 1200 - 1305: Smooth expand back to Day scale.
- 1305 - 1440 (2.25s dedicated beat!): Main title fades out cleanly so the eye focuses 100% on
  the bouncy Holiday Sticker + warm-haloed "自动点亮节日与节气" callout!
"""

from __future__ import annotations

import math
import os
import bpy

import config
import builders


def build_shot_03(ctx: dict, shot02_state: dict, lang: str) -> dict:
    cam = ctx["camera"]
    copy = config.get_copy(lang)
    table = shot02_state["table"]
    batches = shot02_state["batches"]
    hero_idx = shot02_state["hero_batch_idx"]
    ruler_root = table["ruler_root"]

    text_col = builders.get_or_create_collection("TextOverlays")
    fx_col = builders.get_or_create_collection("Shot03_FX")

    # -----------------------------------------------------------------------
    # 1. Camera Glide Along +Y Corridor with Gentle Crane Wave (960 -> 1440)
    # -----------------------------------------------------------------------
    cam.location = (0.0, 15.8, 2.75)
    cam.rotation_euler = (math.radians(78.0), 0.0, 0.0)
    cam.keyframe_insert("location", frame=1170)
    cam.keyframe_insert("rotation_euler", frame=1170)
    builders.apply_ios_curve(cam, "location", p1=(0.28, 0.16), p2=(0.72, 0.86), frame_range=(960, 1170))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.28, 0.16), p2=(0.72, 0.86), frame_range=(960, 1170))

    cam.location = (-0.25, 17.8, 1.88)
    cam.rotation_euler = (math.radians(80.5), 0.0, math.radians(3.5))
    cam.keyframe_insert("location", frame=1440)
    cam.keyframe_insert("rotation_euler", frame=1440)
    builders.apply_ios_curve(cam, "location", p1=(0.26, 0.14), p2=(0.74, 0.88), frame_range=(1170, 1440))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.26, 0.14), p2=(0.74, 0.88), frame_range=(1170, 1440))

    cam.data.lens = 35.0
    cam.data.keyframe_insert("lens", frame=960)
    cam.data.keyframe_insert("lens", frame=1440)

    key_obj = ctx["key_light"]
    key_obj.location = (0.0, 22.5, 5.5)
    key_obj.keyframe_insert("location", frame=1440)

    rim_obj = ctx["rim_light"]
    rim_obj.location = (0.0, 36.0, 6.8)
    rim_obj.keyframe_insert("location", frame=1440)

    # -----------------------------------------------------------------------
    # 2. Longitudinal Fluid Zoom (1020 -> 1170 compress, 1200 -> 1305 expand)
    # -----------------------------------------------------------------------
    y_anchor = 23.0
    zoom_min = 0.36
    y0_base = ruler_root.location.y
    y0_compressed = y_anchor - (y_anchor - y0_base) * zoom_min

    ruler_root.location.y = y0_base
    ruler_root.scale = (1.0, 1.0, 1.0)
    ruler_root.keyframe_insert("location", frame=1020)
    ruler_root.keyframe_insert("scale", frame=1020)

    ruler_root.location.y = y0_compressed
    ruler_root.scale = (1.0, zoom_min, 1.0)
    ruler_root.keyframe_insert("location", frame=1170)
    ruler_root.keyframe_insert("scale", frame=1170)
    builders.apply_ios_curve(ruler_root, "location", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(1020, 1170))
    builders.apply_ios_curve(ruler_root, "scale", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(1020, 1170))

    ruler_root.keyframe_insert("location", frame=1200)
    ruler_root.keyframe_insert("scale", frame=1200)

    ruler_root.location.y = y0_base
    ruler_root.scale = (1.0, 1.0, 1.0)
    ruler_root.keyframe_insert("location", frame=1305)
    ruler_root.keyframe_insert("scale", frame=1305)
    builders.apply_ios_curve(ruler_root, "location", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(1200, 1305))
    builders.apply_ios_curve(ruler_root, "scale", p1=(0.20, 0.90), p2=(0.30, 1.0), frame_range=(1200, 1305))
    ruler_root.keyframe_insert("location", frame=1440)
    ruler_root.keyframe_insert("scale", frame=1440)

    merge_map = {3: 5, 7: 5, 4: 6}

    for b in batches:
        b_id = b["id"]
        target_b = batches[merge_map[b_id]] if b_id in merge_map else b
        target_by_comp = y_anchor + (target_b["by"] - y_anchor) * zoom_min
        is_merged = b_id in merge_map

        for card in b["cards"]:
            root = card["root"]
            lx, ly, lz = card["land_loc"]
            s_idx = card["stack_idx"]

            root.location = (lx, ly, lz)
            root.keyframe_insert("location", frame=1020)

            if is_merged:
                cx = target_b["bx"] + (lx - b["bx"]) * 0.6
                cy = target_by_comp + (len(target_b["cards"]) + s_idx) * 0.026
            else:
                cx = lx
                cy = y_anchor + (ly - y_anchor) * zoom_min

            root.location = (cx, cy, lz)
            root.keyframe_insert("location", frame=1170)
            builders.apply_ios_curve(root, "location", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(1020, 1170))

            root.keyframe_insert("location", frame=1200)

            root.location = (lx, ly, lz)
            root.keyframe_insert("location", frame=1305)
            builders.apply_ios_curve(root, "location", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(1200, 1305))
            root.keyframe_insert("location", frame=1440)

    # -----------------------------------------------------------------------
    # 3. Right-Side Upright Scale Indicator (Beat-Locked Every 30-60 Frames)
    # -----------------------------------------------------------------------
    scales = copy["shot03_scales"]
    scale_prefix = "按" if lang == "zh" else "By "
    scale_schedule = [
        (1, 990, 1050),
        (2, 1050, 1090),
        (3, 1090, 1130),
        (4, 1130, 1210),
        (3, 1210, 1245),
        (2, 1245, 1280),
        (1, 1280, 1365),
    ]

    scale_objs = {}
    for idx in (1, 2, 3, 4):
        lbl = f"{scale_prefix}{scales[idx]}"
        s_obj, s_fac = builders.create_3d_text(
            name=f"Shot03_Scale_{idx}",
            text=lbl,
            collection=text_col,
            lang=lang,
            size=0.26,
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.35,
            location=(2.15, 19.5, 2.05),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="LEFT",
        )
        s_obj.location = (2.15, 19.5, 2.05)
        s_obj.keyframe_insert("location", frame=960)
        s_obj.location = (2.25, 24.0, 2.35)
        s_obj.keyframe_insert("location", frame=1170)
        s_obj.location = (2.05, 28.0, 2.05)
        s_obj.keyframe_insert("location", frame=1440)
        builders.apply_ios_curve(s_obj, "location", p1=(0.28, 0.16), p2=(0.72, 0.86), frame_range=(960, 1170))
        builders.apply_ios_curve(s_obj, "location", p1=(0.26, 0.14), p2=(0.74, 0.88), frame_range=(1170, 1440))

        s_fac.default_value = 0.0
        s_fac.keyframe_insert("default_value", frame=0)
        scale_objs[idx] = (s_obj, s_fac)

    for idx, f_on, f_off in scale_schedule:
        _, s_fac = scale_objs[idx]
        s_fac.default_value = 0.0
        s_fac.keyframe_insert("default_value", frame=f_on - 1)
        s_fac.default_value = 1.0
        s_fac.keyframe_insert("default_value", frame=f_on)
        s_fac.default_value = 1.0
        s_fac.keyframe_insert("default_value", frame=f_off - 1)
        s_fac.default_value = 0.0
        s_fac.keyframe_insert("default_value", frame=f_off)

    # -----------------------------------------------------------------------
    # 4. Dedicated Holiday Sticker Beat (1305 -> 1440 = 2.25s Clear Focus!)
    # -----------------------------------------------------------------------
    hero_batch = batches[hero_idx]
    front_card = hero_batch["cards"][0]
    # ZH: iconic red Chinese lantern (2月17日 2026年春节); EN: Christmas tree (Dec 25)
    sticker_file = "spring_festival_1.png" if lang == "zh" else "christmas_1.png"
    sticker_path = os.path.join(config.HOLIDAYS_DIR, sticker_file)

    sticker_obj = None
    if os.path.exists(sticker_path):
        sticker_size = 0.30 if lang == "zh" else 0.27
        sticker_obj = builders.create_sticker_plane(
            "Shot03_HolidaySticker", sticker_path, size=sticker_size, collection=fx_col
        )
        sticker_obj.parent = front_card["frame"]
        sticker_obj.location = (
            front_card["frame_w"] * 0.44,
            front_card["frame_h"] * 0.42 + front_card["y_offset"],
            0.008,
        )
        sticker_obj.rotation_euler = (0.0, 0.0, math.radians(-12.0))

        sticker_obj.scale = (0.001, 0.001, 0.001)
        sticker_obj.keyframe_insert("scale", frame=0)
        sticker_obj.keyframe_insert("scale", frame=1305)
        sticker_obj.scale = (1.0, 1.0, 1.0)
        sticker_obj.keyframe_insert("scale", frame=1338)
        builders.set_keyframe_interpolation(
            sticker_obj, data_path_substr="scale", frame=1305, interpolation="BACK", easing="EASE_OUT"
        )
        sticker_obj.keyframe_insert("scale", frame=1432)
        sticker_obj.scale = (0.001, 0.001, 0.001)
        sticker_obj.keyframe_insert("scale", frame=1455)

    hb_x, hb_y = hero_batch["bx"], hero_batch["by"]
    st_obj, st_fac = builders.create_3d_text(
        name="Shot03_StickerCaption",
        text=copy["shot03_sticker"],
        collection=text_col,
        lang=lang,
        size=0.21,
        color_hex=config.COLORS["amber_hex"],
        emission_strength=1.30,
        location=(hb_x, hb_y - 0.10, 1.72),
        rotation=(math.radians(90.0), 0.0, 0.0),
        align_x="CENTER",
    )
    builders.attach_text_reveal_aura(
        st_obj, text_col, width=3.4, height=1.25, start_f=1312, end_f=1438,
        warm=True, peak=0.60, hold=0.30, local_offset=(0.0, 0.0, -0.08),
    )
    for f, val in [(0, 0.0), (1312, 0.0), (1332, 1.0), (1418, 1.0), (1438, 0.0)]:
        st_fac.default_value = val
        st_fac.keyframe_insert("default_value", frame=f)

    # -----------------------------------------------------------------------
    # 5. Shot 03 Upright Main 3D Copy (990 -> 1305 = 5.25s dwell + warm blooming halo!)
    # -----------------------------------------------------------------------
    t1_obj, t1_fac = builders.create_3d_text(
        name="Shot03_Title",
        text=copy["shot03_title"],
        collection=text_col,
        lang=lang,
        size=0.52,
        color_hex=config.COLORS["paper_hex"],
        emission_strength=1.28,
        location=(0.0, 22.0, 2.55),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    t2_obj, t2_fac = builders.create_3d_text(
        name="Shot03_Subtitle",
        text=copy["shot03_sub"],
        collection=text_col,
        lang=lang,
        size=0.27,
        color_hex=config.COLORS["muted_hex"],
        emission_strength=1.20,
        location=(0.0, 22.0, 2.02),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )

    builders.attach_text_reveal_aura(
        t1_obj, text_col, width=7.2, height=2.7, start_f=990, end_f=1305,
        warm=True, peak=0.56, hold=0.26, local_offset=(0.0, -0.25, -0.10),
    )

    for obj, z960, z1170, z1440 in ((t1_obj, 2.55, 2.52, 2.45), (t2_obj, 2.02, 1.98, 1.92)):
        obj.location = (0.0, 22.0, z960)
        obj.keyframe_insert("location", frame=960)
        obj.location = (0.0, 26.3, z1170)
        obj.keyframe_insert("location", frame=1170)
        obj.location = (-0.25, 30.7, z1440)
        obj.keyframe_insert("location", frame=1440)
        builders.apply_ios_curve(obj, "location", p1=(0.28, 0.16), p2=(0.72, 0.86), frame_range=(960, 1170))
        builders.apply_ios_curve(obj, "location", p1=(0.26, 0.14), p2=(0.74, 0.88), frame_range=(1170, 1440))

    for fac, start_f in ((t1_fac, 990), (t2_fac, 1006)):
        for f, val in [(0, 0.0), (start_f, 0.0), (start_f + 22, 1.0), (1280, 1.0), (1305, 0.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    return {"hero_batch": hero_batch, "sticker": sticker_obj}
