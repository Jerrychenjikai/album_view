"""Shot 04 (Frames 1440 - 2040 | 10.0s = 20 beats @ 120 BPM): Shuffle -> Curved Fan -> 180° EXIF Flip.

- 1440 - 1620 (3.0s = 6 beats): 3 tactile iOS cover shuffles + warm-haloed "轻滑，翻阅每一叠时光".
- 1620 - 1755 (2.25s visual breath): 7 upright Polaroids fan into a concave gallery arc with
  shallow-DOF (f/1.8) oblique orbit.
- 1755 - 2040 (4.75s generous dwell!): Hero card drifts forward & flips 180° around world Z revealing
  the crisp LightTable EXIF back, accompanied by extended warm-haloed "翻开背面 / Flip it over"
  (4.30s total span, +61% longer than before!).
"""

from __future__ import annotations

import math
import os
import bpy

import config
import builders


def build_shot_04(ctx: dict, shot02_state: dict, shot03_state: dict, lang: str) -> dict:
    cam = ctx["camera"]
    orientation = ctx.get("orientation", "landscape")
    is_portrait = ctx.get("is_portrait", False)
    copy = config.get_copy(lang, orientation)
    hero_batch = shot03_state["hero_batch"]
    cards = hero_batch["cards"]

    bx = hero_batch["bx"]
    by = hero_batch["by"]
    base_z = 0.71
    card_scale = cards[0]["land_scale"]

    cards_col = builders.get_or_create_collection("PhotoCards")
    text_col = builders.get_or_create_collection("TextOverlays")
    fx_col = builders.get_or_create_collection("Shot04_FX")

    # 1. Attach Authentic LightTable EXIF Back Texture to Hero Card
    back_path = os.path.join(config.GENERATED_DIR, f"polaroid_back_{lang}.png")
    hero_card_idx = 3 % len(cards)
    hero_card = cards[hero_card_idx]
    if os.path.exists(back_path):
        builders.attach_polaroid_back(hero_card, back_path, cards_col)

    # 1B. Silently Hide Behind-Camera Foreground Batches (Batches 0..3, y <= 19.76)
    #     Once the camera swoops up close to Hero Batch 5 (cam.y >= 20.41 at frame 1350),
    #     Batches 0..3 are strictly behind the lens and never needed again. Hiding them at
    #     frame 1360 prevents Batch 3 (left of timeline, y=19.76) from photobombing right
    #     in front of the lens when the camera orbits back-left during Beat 4B!
    for b in shot02_state["batches"]:
        if b["id"] in (0, 1, 2, 3):
            for c in b["cards"]:
                for obj in (c["photo"], c["frame"], c.get("back")):
                    if obj is None:
                        continue
                    obj.hide_render = False
                    obj.hide_viewport = False
                    obj.keyframe_insert("hide_render", frame=1359)
                    obj.keyframe_insert("hide_viewport", frame=1359)
                    obj.hide_render = True
                    obj.hide_viewport = True
                    obj.keyframe_insert("hide_render", frame=1360)
                    obj.keyframe_insert("hide_viewport", frame=1360)
                    builders.set_keyframe_interpolation(obj, "hide_render", interpolation="CONSTANT")
                    builders.set_keyframe_interpolation(obj, "hide_viewport", interpolation="CONSTANT")
                c["hidden_at"] = 1360

    # 2. DOF Focus Target Empty
    focus_empty = bpy.data.objects.new("Shot04_DOFFocus", None)
    focus_empty.location = (bx, by, base_z)
    builders.link_obj(focus_empty, fx_col)

    cam.data.dof.use_dof = True
    cam.data.dof.focus_object = focus_empty
    for f, fstop in [
        (0, 16.0),
        (960, 16.0),
        (1050, 5.6),
        (1275, 5.6),
        (1350, 4.0),
        (1440, 4.0),
        (1620, 3.2),
        (1675, 1.8),
        (2040, 1.8),
    ]:
        cam.data.dof.aperture_fstop = fstop
        cam.data.dof.keyframe_insert("aperture_fstop", frame=f)

    # 3. Beat 4A (1440 - 1620): Tactile iOS Cover Shuffle (3 Cycles, Beat-Aligned)
    order = list(range(len(cards)))
    for c in cards:
        r = c["root"]
        r.keyframe_insert("location", frame=1440)
        r.keyframe_insert("rotation_euler", frame=1440)
        r.keyframe_insert("scale", frame=1440)

    shuffle_starts = [1470, 1515, 1560]  # 3 crisp shuffles with clean breathing room
    toe_in = math.radians(6.0 if bx < 0 else -6.0)

    for s_start in shuffle_starts:
        front_i = order.pop(0)
        order.append(front_i)

        fc = cards[front_i]
        fr = fc["root"]
        frot0 = tuple(fr.rotation_euler)

        fr.keyframe_insert("location", frame=s_start)
        fr.keyframe_insert("rotation_euler", frame=s_start)

        fr.location = (bx - 0.88, by + 0.08, base_z + 0.22)
        fr.rotation_euler = (math.radians(90.0), math.radians(14.0), toe_in + math.radians(8.0))
        fr.keyframe_insert("location", frame=s_start + 14)
        fr.keyframe_insert("rotation_euler", frame=s_start + 14)

        back_slot = len(cards) - 1
        fr.location = (bx + 0.02, by + back_slot * 0.028, base_z)
        fr.rotation_euler = (math.radians(90.0), frot0[1], toe_in)
        fr.keyframe_insert("location", frame=s_start + 34)
        fr.keyframe_insert("rotation_euler", frame=s_start + 34)
        builders.apply_ios_curve(fr, "location", p1=(0.18, 0.92), p2=(0.28, 1.0), frame_range=(s_start + 14, s_start + 34))

        for new_slot, c_idx in enumerate(order[:-1]):
            cr = cards[c_idx]["root"]
            cr.keyframe_insert("location", frame=s_start + 4)
            cr.location = (bx + (new_slot - 3) * 0.012, by + new_slot * 0.028, base_z)
            cr.keyframe_insert("location", frame=s_start + 26)
            builders.apply_ios_curve(cr, "location", p1=(0.18, 0.94), p2=(0.28, 1.0), frame_range=(s_start + 4, s_start + 26))

    # 4. Beat 4B (1620 - 1755): Curved Gallery Fan Expansion + Shallow DOF Orbit
    t_fan_start = 1620
    t_fan_end = 1675

    slot_offsets = [0, -1, 1, -2, 2, -3, 3]
    fan_positions: dict[int, tuple[float, float, float, tuple[float, float, float]]] = {}

    for rank, c_idx in enumerate(order):
        slot = slot_offsets[rank]
        cr = cards[c_idx]["root"]
        cr.keyframe_insert("location", frame=t_fan_start)
        cr.keyframe_insert("rotation_euler", frame=t_fan_start)
        cr.keyframe_insert("scale", frame=t_fan_start)

        if slot == 0:
            tx, ty, tz = bx, by - 0.52, base_z + 0.34
            rot = (math.radians(90.0), 0.0, 0.0)
        else:
            angle = slot * math.radians(14.0)
            fan_dx = 0.68 if is_portrait else 0.96
            tx = bx + slot * fan_dx
            ty = by + 0.25 + abs(slot) * 0.22
            tz = base_z + 0.26 + (0.08 if abs(slot) % 2 == 1 else -0.05)
            rot = (math.radians(90.0), math.radians(-slot * 2.5), -angle * 0.85)

        cr.location = (tx, ty, tz)
        cr.rotation_euler = rot
        cr.scale = (card_scale, card_scale, 1.0)
        cr.keyframe_insert("location", frame=t_fan_end)
        cr.keyframe_insert("rotation_euler", frame=t_fan_end)
        builders.apply_ios_curve(cr, "location", p1=(0.18, 0.94), p2=(0.28, 1.0), frame_range=(t_fan_start, t_fan_end))
        builders.apply_ios_curve(cr, "rotation_euler", p1=(0.18, 0.94), p2=(0.28, 1.0), frame_range=(t_fan_start, t_fan_end))

        cr.keyframe_insert("location", frame=1755)
        cr.keyframe_insert("rotation_euler", frame=1755)
        fan_positions[c_idx] = (tx, ty, tz, rot)

    # 5. Beat 4C (1755 - 2040): Hero Card Drifts Closer & Flips 180° to EXIF Back!
    hr = hero_card["root"]
    hx, hy, hz, _ = fan_positions[hero_card_idx]

    for c_idx in order:
        if c_idx == hero_card_idx:
            continue
        cr = cards[c_idx]["root"]
        fx, fy, fz, _ = fan_positions[c_idx]
        cr.location = (fx + (0.35 if fx >= bx else -0.45), fy + 1.4, fz - 0.05)
        cr.keyframe_insert("location", frame=1815)
        builders.apply_ios_curve(cr, "location", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1755, 1815))
        cr.keyframe_insert("location", frame=2040)

    flip_loc = (bx, by - 1.15, base_z + 0.26) if is_portrait else (bx + 0.56, by - 1.05, base_z + 0.44)
    hr.location = flip_loc
    hr.rotation_euler = (math.radians(90.0), 0.0, math.radians(180.0))
    hr.keyframe_insert("location", frame=1815)
    hr.keyframe_insert("rotation_euler", frame=1815)
    builders.apply_ios_curve(hr, "location", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(1755, 1815))
    builders.apply_ios_curve(hr, "rotation_euler", p1=(0.22, 0.96), p2=(0.32, 1.0), frame_range=(1755, 1815))

    hr.location = (flip_loc[0], flip_loc[1] - 0.04, flip_loc[2] + 0.02)
    hr.rotation_euler = (math.radians(90.0), math.radians(-1.2), math.radians(177.0))
    hr.keyframe_insert("location", frame=2040)
    hr.keyframe_insert("rotation_euler", frame=2040)

    focus_empty.location = (bx, by, base_z)
    focus_empty.keyframe_insert("location", frame=1440)
    focus_empty.keyframe_insert("location", frame=t_fan_start)
    focus_empty.location = (hx, hy, hz)
    focus_empty.keyframe_insert("location", frame=t_fan_end)
    focus_empty.keyframe_insert("location", frame=1755)
    focus_empty.location = flip_loc
    focus_empty.keyframe_insert("location", frame=1815)
    focus_empty.keyframe_insert("location", frame=2040)

    # 6. Camera Choreography (1440 -> 2040)
    #    Camera ALREADY arrived in Hero Batch close-up at frame 1350 during Shot 03!
    #    So Beat 4A simply continues a smooth subtle drift straight into the 3 shuffles.
    if is_portrait:
        cam.location = (bx, by - 4.50, base_z + 0.50)
        cam.rotation_euler = (math.radians(87.5), 0.0, 0.0)
        cam.data.lens = 35.0
        cam.keyframe_insert("location", frame=1620)
        cam.keyframe_insert("rotation_euler", frame=1620)
        cam.data.keyframe_insert("lens", frame=1620)

        cam.location = (bx - 1.35, by - 5.55, base_z + 0.65)
        cam.rotation_euler = (math.radians(86.0), 0.0, math.radians(-18.0))
        cam.data.lens = 34.0
        cam.keyframe_insert("location", frame=1695)
        cam.keyframe_insert("rotation_euler", frame=1695)
        cam.data.keyframe_insert("lens", frame=1695)
        builders.apply_ios_curve(cam, "location", p1=(0.22, 0.86), p2=(0.35, 1.0), frame_range=(1620, 1695))
        builders.apply_ios_curve(cam, "rotation_euler", p1=(0.22, 0.86), p2=(0.35, 1.0), frame_range=(1620, 1695))

        cam.location = (bx - 1.05, by - 5.60, base_z + 0.62)
        cam.rotation_euler = (math.radians(86.5), 0.0, math.radians(-14.0))
        cam.keyframe_insert("location", frame=1755)
        cam.keyframe_insert("rotation_euler", frame=1755)
        cam.data.keyframe_insert("lens", frame=1755)

        cam.location = (bx, by - 5.20, base_z + 0.66)
        cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        cam.data.lens = 38.0
        cam.keyframe_insert("location", frame=1820)
        cam.keyframe_insert("rotation_euler", frame=1820)
        cam.data.keyframe_insert("lens", frame=1820)
        builders.apply_ios_curve(cam, "location", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1755, 1820))
        builders.apply_ios_curve(cam, "rotation_euler", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1755, 1820))
        builders.apply_ios_curve(cam.data, "lens", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1755, 1820))

        cam.location = (bx, by - 4.95, base_z + 0.66)
        cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        cam.keyframe_insert("location", frame=2040)
        cam.keyframe_insert("rotation_euler", frame=2040)
    else:
        cam.location = (bx + 0.60, by - 4.10, base_z + 0.42)
        cam.rotation_euler = (math.radians(87.5), 0.0, math.radians(3.0))
        cam.data.lens = 42.0
        cam.keyframe_insert("location", frame=1620)
        cam.keyframe_insert("rotation_euler", frame=1620)
        cam.data.keyframe_insert("lens", frame=1620)

        cam.location = (bx - 1.85, by - 4.15, base_z + 0.56)
        cam.rotation_euler = (math.radians(86.0), 0.0, math.radians(-26.0))
        cam.data.lens = 46.0
        cam.keyframe_insert("location", frame=1695)
        cam.keyframe_insert("rotation_euler", frame=1695)
        cam.data.keyframe_insert("lens", frame=1695)
        builders.apply_ios_curve(cam, "location", p1=(0.22, 0.86), p2=(0.35, 1.0), frame_range=(1620, 1695))
        builders.apply_ios_curve(cam, "rotation_euler", p1=(0.22, 0.86), p2=(0.35, 1.0), frame_range=(1620, 1695))

        cam.location = (bx - 1.45, by - 4.20, base_z + 0.52)
        cam.rotation_euler = (math.radians(86.5), 0.0, math.radians(-20.0))
        cam.keyframe_insert("location", frame=1755)
        cam.keyframe_insert("rotation_euler", frame=1755)
        cam.data.keyframe_insert("lens", frame=1755)

        cam.location = (bx - 0.15, by - 5.10, base_z + 0.44)
        cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        cam.data.lens = 45.0
        cam.keyframe_insert("location", frame=1820)
        cam.keyframe_insert("rotation_euler", frame=1820)
        cam.data.keyframe_insert("lens", frame=1820)
        builders.apply_ios_curve(cam, "location", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1755, 1820))
        builders.apply_ios_curve(cam, "rotation_euler", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1755, 1820))
        builders.apply_ios_curve(cam.data, "lens", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1755, 1820))

        cam.location = (bx - 0.15, by - 4.85, base_z + 0.44)
        cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
        cam.keyframe_insert("location", frame=2040)
        cam.keyframe_insert("rotation_euler", frame=2040)

    key_obj = ctx["key_light"]
    key_l = key_obj.data
    key_l.energy = 320.0
    key_l.keyframe_insert("energy", frame=1620)
    key_l.energy = 260.0
    key_l.keyframe_insert("energy", frame=1820)
    key_l.keyframe_insert("energy", frame=2040)

    key_obj.location = (bx - 0.8, by - 4.0, 3.8)
    key_obj.keyframe_insert("location", frame=1620)
    key_obj.location = (bx + 0.5, by - 4.6, 3.2)
    key_obj.keyframe_insert("location", frame=1820)
    key_obj.keyframe_insert("location", frame=2040)

    # 7. Shot 04 Upright 3D Copy (Generous Dwell + Extended Beat 4C + Warm Blooming Halos!)
    if is_portrait:
        swipe_obj, swipe_fac = builders.create_3d_text(
            name="Shot04_SwipeText",
            text=copy["shot04_swipe"],
            collection=text_col,
            lang=lang,
            size=0.18,
            color_hex=config.COLORS["paper_hex"],
            emission_strength=1.28,
            location=(bx, by - 0.10, base_z + 1.32),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="CENTER",
        )
        builders.attach_text_reveal_aura(
            swipe_obj, text_col, width=2.7, height=1.1, start_f=1465, end_f=1615,
            warm=True, peak=0.58, hold=0.28, local_offset=(0.0, 0.0, -0.06),
        )
    else:
        swipe_obj, swipe_fac = builders.create_3d_text(
            name="Shot04_SwipeText",
            text=copy["shot04_swipe"],
            collection=text_col,
            lang=lang,
            size=0.145,
            color_hex=config.COLORS["paper_hex"],
            emission_strength=1.28,
            location=(bx + 0.72, by - 0.10, base_z + 0.32),
            rotation=(math.radians(90.0), 0.0, math.radians(3.0)),
            align_x="LEFT",
        )
        builders.attach_text_reveal_aura(
            swipe_obj, text_col, width=2.2, height=0.85, start_f=1465, end_f=1615,
            warm=True, peak=0.58, hold=0.28, local_offset=(0.72, 0.0, -0.06),
        )
    for f, val in [(0, 0.0), (1465, 0.0), (1485, 1.0), (1595, 1.0), (1615, 0.0)]:
        swipe_fac.default_value = val
        swipe_fac.keyframe_insert("default_value", frame=f)

    # Beat 4C: Extended 4.30s dwell (1778 -> 2036, +61% total / +90% full-opacity!) + warm halo
    if is_portrait:
        flip_t_obj, flip_t_fac = builders.create_3d_text(
            name="Shot04_FlipTitle",
            text=copy["shot04_title"],
            collection=text_col,
            lang=lang,
            size=0.25,
            color_hex=config.COLORS["paper_hex"],
            emission_strength=1.30,
            location=(bx, by - 1.15, base_z + 1.54),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="CENTER",
        )
        flip_s_obj, flip_s_fac = builders.create_3d_text(
            name="Shot04_FlipSubtitle",
            text=copy["shot04_sub"],
            collection=text_col,
            lang=lang,
            size=0.108,
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.25,
            location=(bx, by - 1.15, base_z + 1.24),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="CENTER",
        )
        builders.attach_text_reveal_aura(
            flip_t_obj, text_col, width=2.7, height=1.25, start_f=1778, end_f=2036,
            warm=True, peak=0.58, hold=0.28, local_offset=(0.0, -0.15, -0.08),
        )
    else:
        flip_t_obj, flip_t_fac = builders.create_3d_text(
            name="Shot04_FlipTitle",
            text=copy["shot04_title"],
            collection=text_col,
            lang=lang,
            size=0.22,
            color_hex=config.COLORS["paper_hex"],
            emission_strength=1.30,
            location=(bx - 0.18, by - 1.05, base_z + 0.58),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="RIGHT",
        )
        flip_s_obj, flip_s_fac = builders.create_3d_text(
            name="Shot04_FlipSubtitle",
            text=copy["shot04_sub"],
            collection=text_col,
            lang=lang,
            size=0.105,
            color_hex=config.COLORS["amber_hex"],
            emission_strength=1.25,
            location=(bx - 0.18, by - 1.05, base_z + 0.32),
            rotation=(math.radians(90.0), 0.0, 0.0),
            align_x="RIGHT",
        )
        builders.attach_text_reveal_aura(
            flip_t_obj, text_col, width=2.4, height=1.2, start_f=1778, end_f=2036,
            warm=True, peak=0.58, hold=0.28, local_offset=(-0.62, -0.14, -0.08),
        )

    for fac, start_f in ((flip_t_fac, 1778), (flip_s_fac, 1790)):
        for f, val in [(0, 0.0), (start_f, 0.0), (start_f + 20, 1.0), (2016, 1.0), (2036, 0.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    return {
        "hero_card": hero_card,
        "hero_card_idx": hero_card_idx,
        "focus_empty": focus_empty,
        "order": order,
    }
