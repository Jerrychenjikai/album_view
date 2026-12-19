"""Shot 04 (Frames 1440 - 2040 | 10.0s = 20 beats @ 120 BPM): Shuffle -> Curved Fan -> 180° EXIF Flip.

- 1440 - 1485: Breathing glide in to Hero Batch 5.
- 1485 - 1665 (3.0s dwell!): 3 tactile iOS cover shuffles + warm-haloed "轻滑，翻阅每一叠时光".
- 1665 - 1845 (3.0s visual breath): 7 upright Polaroids fan into a concave gallery arc with
  30° oblique shallow-DOF (f/1.8) orbit.
- 1845 - 2040 (3.25s dwell!): Hero card drifts forward & flips 180° around world Z revealing
  the crisp LightTable EXIF back, accompanied by warm-haloed "翻开背面 / 铭记每一次快门与坐标".
"""

from __future__ import annotations

import math
import os
import bpy

import config
import builders


def build_shot_04(ctx: dict, shot02_state: dict, shot03_state: dict, lang: str) -> dict:
    cam = ctx["camera"]
    copy = config.get_copy(lang)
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
        (1440, 4.0),
        (1665, 3.2),
        (1720, 1.8),
        (2040, 1.8),
    ]:
        cam.data.dof.aperture_fstop = fstop
        cam.data.dof.keyframe_insert("aperture_fstop", frame=f)

    # 3. Beat 4A (1440 - 1665): Tactile iOS Cover Shuffle (3 Cycles, Beat-Aligned)
    order = list(range(len(cards)))
    for c in cards:
        r = c["root"]
        r.keyframe_insert("location", frame=1440)
        r.keyframe_insert("rotation_euler", frame=1440)
        r.keyframe_insert("scale", frame=1440)

    shuffle_starts = [1485, 1540, 1595]  # 3 crisp shuffles with breathing room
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
        fr.keyframe_insert("location", frame=s_start + 16)
        fr.keyframe_insert("rotation_euler", frame=s_start + 16)

        back_slot = len(cards) - 1
        fr.location = (bx + 0.02, by + back_slot * 0.028, base_z)
        fr.rotation_euler = (math.radians(90.0), frot0[1], toe_in)
        fr.keyframe_insert("location", frame=s_start + 38)
        fr.keyframe_insert("rotation_euler", frame=s_start + 38)
        builders.apply_ios_curve(fr, "location", p1=(0.18, 0.92), p2=(0.28, 1.0), frame_range=(s_start + 16, s_start + 38))

        for new_slot, c_idx in enumerate(order[:-1]):
            cr = cards[c_idx]["root"]
            cr.keyframe_insert("location", frame=s_start + 4)
            cr.location = (bx + (new_slot - 3) * 0.012, by + new_slot * 0.028, base_z)
            cr.keyframe_insert("location", frame=s_start + 28)
            builders.apply_ios_curve(cr, "location", p1=(0.18, 0.94), p2=(0.28, 1.0), frame_range=(s_start + 4, s_start + 28))

    # 4. Beat 4B (1665 - 1845): Curved Gallery Fan Expansion + Shallow DOF Orbit
    t_fan_start = 1665
    t_fan_end = 1728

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
            tx = bx + slot * 0.96
            ty = by + 0.25 + abs(slot) * 0.22
            tz = base_z + 0.26 + (0.06 if abs(slot) % 2 == 1 else -0.04)
            rot = (math.radians(90.0), math.radians(-slot * 2.5), -angle * 0.85)

        cr.location = (tx, ty, tz)
        cr.rotation_euler = rot
        cr.scale = (card_scale, card_scale, 1.0)
        cr.keyframe_insert("location", frame=t_fan_end)
        cr.keyframe_insert("rotation_euler", frame=t_fan_end)
        builders.apply_ios_curve(cr, "location", p1=(0.18, 0.94), p2=(0.28, 1.0), frame_range=(t_fan_start, t_fan_end))
        builders.apply_ios_curve(cr, "rotation_euler", p1=(0.18, 0.94), p2=(0.28, 1.0), frame_range=(t_fan_start, t_fan_end))

        cr.keyframe_insert("location", frame=1845)
        cr.keyframe_insert("rotation_euler", frame=1845)
        fan_positions[c_idx] = (tx, ty, tz, rot)

    # 5. Beat 4C (1845 - 2040): Hero Card Drifts Closer & Flips 180° to EXIF Back!
    hr = hero_card["root"]
    hx, hy, hz, _ = fan_positions[hero_card_idx]

    for c_idx in order:
        if c_idx == hero_card_idx:
            continue
        cr = cards[c_idx]["root"]
        fx, fy, fz, _ = fan_positions[c_idx]
        cr.location = (fx + (0.35 if fx >= bx else -0.45), fy + 1.4, fz - 0.05)
        cr.keyframe_insert("location", frame=1910)
        builders.apply_ios_curve(cr, "location", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1845, 1910))
        cr.keyframe_insert("location", frame=2040)

    flip_loc = (bx + 0.56, by - 1.05, base_z + 0.44)
    hr.location = flip_loc
    hr.rotation_euler = (math.radians(90.0), 0.0, math.radians(180.0))
    hr.keyframe_insert("location", frame=1910)
    hr.keyframe_insert("rotation_euler", frame=1910)
    builders.apply_ios_curve(hr, "location", p1=(0.20, 0.92), p2=(0.30, 1.0), frame_range=(1845, 1910))
    builders.apply_ios_curve(hr, "rotation_euler", p1=(0.22, 0.96), p2=(0.32, 1.0), frame_range=(1845, 1910))

    hr.location = (flip_loc[0], flip_loc[1] - 0.04, flip_loc[2] + 0.02)
    hr.rotation_euler = (math.radians(90.0), math.radians(-1.2), math.radians(177.0))
    hr.keyframe_insert("location", frame=2040)
    hr.keyframe_insert("rotation_euler", frame=2040)

    focus_empty.location = (bx, by, base_z)
    focus_empty.keyframe_insert("location", frame=1440)
    focus_empty.keyframe_insert("location", frame=t_fan_start)
    focus_empty.location = (hx, hy, hz)
    focus_empty.keyframe_insert("location", frame=t_fan_end)
    focus_empty.keyframe_insert("location", frame=1845)
    focus_empty.location = flip_loc
    focus_empty.keyframe_insert("location", frame=1910)
    focus_empty.keyframe_insert("location", frame=2040)

    # 6. Camera Choreography (1440 -> 2040)
    cam.location = (bx + 0.72, by - 4.35, base_z + 0.45)
    cam.rotation_euler = (math.radians(87.0), 0.0, math.radians(4.0))
    cam.data.lens = 42.0
    cam.keyframe_insert("location", frame=1495)
    cam.keyframe_insert("rotation_euler", frame=1495)
    cam.data.keyframe_insert("lens", frame=1495)
    builders.apply_ios_curve(cam, "location", p1=(0.24, 0.88), p2=(0.34, 1.0), frame_range=(1440, 1495))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.24, 0.88), p2=(0.34, 1.0), frame_range=(1440, 1495))
    builders.apply_ios_curve(cam.data, "lens", p1=(0.24, 0.88), p2=(0.34, 1.0), frame_range=(1440, 1495))

    cam.location = (bx + 0.62, by - 4.15, base_z + 0.42)
    cam.rotation_euler = (math.radians(87.5), 0.0, math.radians(3.0))
    cam.keyframe_insert("location", frame=1665)
    cam.keyframe_insert("rotation_euler", frame=1665)
    cam.data.keyframe_insert("lens", frame=1665)

    cam.location = (bx - 1.85, by - 4.15, base_z + 0.56)
    cam.rotation_euler = (math.radians(86.0), 0.0, math.radians(-26.0))
    cam.data.lens = 46.0
    cam.keyframe_insert("location", frame=1750)
    cam.keyframe_insert("rotation_euler", frame=1750)
    cam.data.keyframe_insert("lens", frame=1750)
    builders.apply_ios_curve(cam, "location", p1=(0.22, 0.86), p2=(0.35, 1.0), frame_range=(1665, 1750))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.22, 0.86), p2=(0.35, 1.0), frame_range=(1665, 1750))

    cam.location = (bx - 1.45, by - 4.20, base_z + 0.52)
    cam.rotation_euler = (math.radians(86.5), 0.0, math.radians(-20.0))
    cam.keyframe_insert("location", frame=1845)
    cam.keyframe_insert("rotation_euler", frame=1845)
    cam.data.keyframe_insert("lens", frame=1845)

    cam.location = (bx - 0.15, by - 5.10, base_z + 0.44)
    cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    cam.data.lens = 45.0
    cam.keyframe_insert("location", frame=1915)
    cam.keyframe_insert("rotation_euler", frame=1915)
    cam.data.keyframe_insert("lens", frame=1915)
    builders.apply_ios_curve(cam, "location", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1845, 1915))
    builders.apply_ios_curve(cam, "rotation_euler", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1845, 1915))
    builders.apply_ios_curve(cam.data, "lens", p1=(0.22, 0.90), p2=(0.32, 1.0), frame_range=(1845, 1915))

    cam.location = (bx - 0.15, by - 4.85, base_z + 0.44)
    cam.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    cam.keyframe_insert("location", frame=2040)
    cam.keyframe_insert("rotation_euler", frame=2040)

    key_obj = ctx["key_light"]
    key_l = key_obj.data
    key_l.energy = 620.0
    key_l.keyframe_insert("energy", frame=1440)
    key_l.energy = 320.0
    key_l.keyframe_insert("energy", frame=1665)
    key_l.energy = 260.0
    key_l.keyframe_insert("energy", frame=1915)
    key_l.keyframe_insert("energy", frame=2040)

    key_obj.location = (bx - 0.8, by - 4.0, 3.8)
    key_obj.keyframe_insert("location", frame=1665)
    key_obj.location = (bx + 0.5, by - 4.6, 3.2)
    key_obj.keyframe_insert("location", frame=1915)
    key_obj.keyframe_insert("location", frame=2040)

    # 7. Shot 04 Upright 3D Copy (Generous Dwell + Warm Blooming Halos!)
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
        swipe_obj, text_col, width=2.2, height=0.85, start_f=1480, end_f=1660,
        warm=True, peak=0.58, hold=0.28, local_offset=(0.72, 0.0, -0.06),
    )
    for f, val in [(0, 0.0), (1480, 0.0), (1502, 1.0), (1638, 1.0), (1660, 0.0)]:
        swipe_fac.default_value = val
        swipe_fac.keyframe_insert("default_value", frame=f)

    # Beat 4C: 2.5s crisp reading dwell (1880 -> 2032) + warm radial halo behind title!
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
        flip_t_obj, text_col, width=2.4, height=1.2, start_f=1875, end_f=2035,
        warm=True, peak=0.58, hold=0.28, local_offset=(-0.62, -0.14, -0.08),
    )

    for fac, start_f in ((flip_t_fac, 1875), (flip_s_fac, 1890)):
        for f, val in [(0, 0.0), (start_f, 0.0), (start_f + 22, 1.0), (2012, 1.0), (2035, 0.0)]:
            fac.default_value = val
            fac.keyframe_insert("default_value", frame=f)

    return {
        "hero_card": hero_card,
        "hero_card_idx": hero_card_idx,
        "focus_empty": focus_empty,
        "order": order,
    }
