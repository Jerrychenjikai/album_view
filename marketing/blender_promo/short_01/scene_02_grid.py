"""Short 01 — Scene 2 (Frames 180 - 390 | 3.5s @ 60fps): Large iPhone + Apple Photos Pinch-Out Shrink.

Spoken line: "200? ... 1000? ... 5000?"
Visual:
  - Large iPhone Photos interface occupying most of the 9:16 portrait screen (no Mac Finder).
  - Authentic Apple Photos continuous grid shrink: a single high-res 16x26 photo wall zooms
    out smoothly via UV Mapping scale (0.22 -> 0.50 -> 1.00) so existing photos shrink toward
    the center while more rows/columns continuously glide in from all edges — ZERO photos
    disappear or crossfade!
  - Bold centered numbers ("200?" -> "1000?" -> "5000?") pop over the screen in sync.
"""

from __future__ import annotations

import math
import os
import bmesh
import bpy

import config
import builders


def _create_zoomable_photo_wall(
    name: str,
    img_path: str,
    width: float,
    height: float,
    corner_radius: float,
    collection,
    location=(0.0, 0.0, 0.0),
):
    """Create a rounded-rectangle plane matching the full inner iPhone screen whose
    UV Mapping node smoothly zooms out around (0.5, 0.5)."""
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm = bmesh.new()
    hw, hh = width * 0.5, height * 0.5
    r = min(corner_radius, hw * 0.45, hh * 0.45)
    segs = 8
    # Build counter-clockwise rounded rectangle perimeter
    corners = [
        (hw - r, -hh + r, -math.pi * 0.5, 0.0),
        (hw - r,  hh - r,  0.0,           math.pi * 0.5),
        (-hw + r, hh - r,  math.pi * 0.5, math.pi),
        (-hw + r,-hh + r,  math.pi,       math.pi * 1.5),
    ]
    verts = []
    for cx, cy, a0, a1 in corners:
        for s in range(segs + 1):
            ang = a0 + (a1 - a0) * (s / float(segs))
            vx = cx + r * math.cos(ang)
            vy = cy + r * math.sin(ang)
            verts.append(bm.verts.new((vx, vy, 0.0)))
    face = bm.faces.new(verts)
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for loop in face.loops:
        co = loop.vert.co
        loop[uv_layer].uv = (co.x / width + 0.5, co.y / height + 0.5)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    if hasattr(obj, "visible_shadow"):
        obj.visible_shadow = False
    builders.link_obj(obj, collection)

    mat = bpy.data.materials.new(f"{name}_Mat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.85
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.05

    uv_node = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.vector_type = "POINT"

    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = builders.load_image_cached(img_path)
    tex.extension = "EXTEND"

    hsv = nt.nodes.new("ShaderNodeHueSaturation")
    hsv.name = "HSV"
    hsv.inputs["Saturation"].default_value = 1.0
    hsv.inputs["Value"].default_value = 0.95

    alpha_val = nt.nodes.new("ShaderNodeValue")
    alpha_val.name = "AlphaFade"
    alpha_val.outputs[0].default_value = 1.0

    nt.links.new(uv_node.outputs["UV"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
    nt.links.new(tex.outputs["Color"], hsv.inputs["Color"])
    nt.links.new(hsv.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(alpha_val.outputs[0], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"

    obj.data.materials.append(mat)
    return obj, mat, mapping, hsv, alpha_val.outputs[0]


def build_scene_02(ctx: dict) -> dict:
    cam = ctx["camera"]
    photos = config.list_photos()
    if not photos:
        raise RuntimeError(f"No photos found in {config.PHOTOS_DIR}")

    ui_col = builders.get_or_create_collection("Scene02_UI")
    cards_col = builders.get_or_create_collection("PhotoCards")
    text_col = builders.get_or_create_collection("TextOverlays")

    # -----------------------------------------------------------------------
    # 1. World & Lighting Cut-In at Frame 180
    # -----------------------------------------------------------------------
    world_bg = ctx["world_bg"]
    if world_bg:
        world_bg.inputs["Color"].default_value = builders.hex_to_linear_rgba(config.COLORS["cold_bg_hex"])
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=180)
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=415)
        builders.set_keyframe_interpolation(ctx["scene"].world.node_tree, frame=179, interpolation="CONSTANT")

    flat_l = ctx["flat_light"].data
    flat_l.energy = 0.0
    flat_l.keyframe_insert("energy", frame=0)
    flat_l.keyframe_insert("energy", frame=179)
    flat_l.energy = 1350.0
    flat_l.keyframe_insert("energy", frame=180)
    flat_l.keyframe_insert("energy", frame=415)
    builders.set_keyframe_interpolation(flat_l, "energy", frame=179, interpolation="CONSTANT")

    # -----------------------------------------------------------------------
    # 2. Camera Framing — Large Hero iPhone Occupying Most of the 9:16 Screen
    #    At Z = 20.0, lens = 85mm: visible X in [-2.38, +2.38], Y in [-4.24, +4.24]
    # -----------------------------------------------------------------------
    cam.location = (0.0, 0.0, 19.6)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.data.lens = 85.0
    cam.keyframe_insert("location", frame=180)
    cam.keyframe_insert("rotation_euler", frame=180)
    cam.data.keyframe_insert("lens", frame=180)
    builders.set_keyframe_interpolation(cam, "location", frame=179, interpolation="CONSTANT")

    cam.location = (0.0, 0.0, 20.4)
    cam.keyframe_insert("location", frame=390)
    cam.keyframe_insert("location", frame=415)
    cam.keyframe_insert("rotation_euler", frame=415)
    cam.data.keyframe_insert("lens", frame=415)

    # -----------------------------------------------------------------------
    # 3. Large iPhone: Full-Screen Photo Wall (Z=0.0) + Floating iOS 18 Overlay (Z=0.004)
    # -----------------------------------------------------------------------
    iphone_overlay_path = os.path.join(config.GENERATED_DIR, "iphone_overlay_en.png")
    wall_path = os.path.join(config.GENERATED_DIR, "grid_iphone_wall.png")

    phone_h = 7.45
    phone_w = phone_h * (680.0 / 1360.0)  # 3.725 (fills ~78% width, ~88% height!)
    phone_x, phone_y = 0.0, 0.0

    # Full inner screen dimensions (matching pad=22, inner_r=62 in 680x1360)
    p_cw = phone_w * (638.0 / 680.0)
    p_ch = phone_h * (1318.0 / 1360.0)
    p_left = phone_x - p_cw * 0.5
    p_top = phone_y + p_ch * 0.5
    p_corner_r = phone_w * (62.0 / 680.0)

    wall_obj, wall_mat, wall_map, wall_hsv, wall_alpha = _create_zoomable_photo_wall(
        "iPhone_PhotoWall", wall_path, p_cw, p_ch, p_corner_r, ui_col, location=(phone_x, phone_y, 0.0)
    )
    builders.keyframe_hide(wall_obj, hide_before=180, hide_at=465)

    # Floating iOS 18 bezel + Library header + bottom pill navigation bar ON TOP of the photo wall!
    phone_obj, _, phone_hsv, phone_alpha = builders.create_ui_plane(
        "iPhone_Overlay", iphone_overlay_path, phone_w, phone_h, ui_col, location=(phone_x, phone_y, 0.004)
    )
    builders.keyframe_hide(phone_obj, hide_before=180, hide_at=465)

    # Authentic Apple Photos continuous pinch-out zoom via UV Mapping around (0.5, 0.5):
    #   UV' = UV * s + (0.5 - 0.5 * s)
    #   s = 0.22 ("200?"):  ~3.5 x 5.7 large crisp photos
    #   s = 0.50 ("1000?"): ~8.0 x 13.0 dense photos (smooth shrink, zero photos vanish!)
    #   s = 1.00 ("5000?"): 16 x 26 zero-gap micro-grid!
    def key_uv_zoom(frame: int, s: float) -> None:
        loc = 0.5 * (1.0 - s)
        wall_map.inputs["Scale"].default_value = (s, s, 1.0)
        wall_map.inputs["Location"].default_value = (loc, loc, 0.0)
        wall_map.inputs["Scale"].keyframe_insert("default_value", frame=frame)
        wall_map.inputs["Location"].keyframe_insert("default_value", frame=frame)

    key_uv_zoom(180, 0.22)
    key_uv_zoom(234, 0.22)
    key_uv_zoom(258, 0.50)
    key_uv_zoom(298, 0.50)
    key_uv_zoom(324, 1.00)
    key_uv_zoom(416, 1.00)

    builders.apply_ios_curve(wall_mat.node_tree, "Scale", p1=(0.18, 0.94), p2=(0.30, 1.0), frame_range=(234, 258))
    builders.apply_ios_curve(wall_mat.node_tree, "Location", p1=(0.18, 0.94), p2=(0.30, 1.0), frame_range=(234, 258))
    builders.apply_ios_curve(wall_mat.node_tree, "Scale", p1=(0.18, 0.94), p2=(0.30, 1.0), frame_range=(298, 324))
    builders.apply_ios_curve(wall_mat.node_tree, "Location", p1=(0.18, 0.94), p2=(0.30, 1.0), frame_range=(298, 324))

    # Subtle cold desaturation as the photo count climbs
    for hsv in (phone_hsv, wall_hsv):
        for f, sat, val in [
            (180, 0.98, 0.94),
            (237, 0.78, 0.84),
            (300, 0.48, 0.70),
            (350, 0.25, 0.60),
            (416, 0.25, 0.60),
        ]:
            hsv.inputs["Saturation"].default_value = sat
            hsv.inputs["Saturation"].keyframe_insert("default_value", frame=f)
            hsv.inputs["Value"].default_value = val
            hsv.inputs["Value"].keyframe_insert("default_value", frame=f)

    # Fade iPhone & wall out smoothly once Scene 3 launch starts (418 -> 452)
    for f, val in [(180, 1.0), (418, 1.0), (452, 0.0)]:
        phone_alpha.inputs[1].default_value = val
        phone_alpha.inputs[1].keyframe_insert("default_value", frame=f)
        wall_alpha.default_value = val
        wall_alpha.keyframe_insert("default_value", frame=f)

    # -----------------------------------------------------------------------
    # 4. 48 Real 3D Photo Cards Parked at Dense iPhone Tile Coordinates
    #    Hidden during Scene 2's smooth UV zoom, then burst straight out at f=416!
    # -----------------------------------------------------------------------
    base_photo_size = 0.56
    cols, rows = 16, 33
    dx = p_cw / cols
    dy = p_ch / rows
    tile_size = min(dx, dy)
    grid_scale = tile_size / base_photo_size

    cards = []
    # Distribute 48 cards evenly across the full-screen 16x33 dense iPhone grid (6 cols x 8 rows)
    for i in range(48):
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

        # Hidden until launch frame 416 so Scene 2 shows 100% pure Apple Photos UV zoom!
        for part in (card["photo"], card["frame"]):
            builders.keyframe_hide(part, hide_before=416)

        frame_obj.scale = (0.001, 0.001, 0.001)
        frame_obj.keyframe_insert("scale", frame=416)

        r_i, c_i = divmod(i, 6)
        col = int(round(1 + c_i * 2.7))
        row = int(round(3 + r_i * 3.7))
        sx = p_left + (col + 0.5) * dx
        sy = p_top - (row + 0.5) * dy

        root.location = (sx, sy, 0.007)
        root.scale = (grid_scale, grid_scale, 1.0)
        root.rotation_euler = (0.0, 0.0, 0.0)
        root.keyframe_insert("location", frame=416)
        root.keyframe_insert("scale", frame=416)
        root.keyframe_insert("rotation_euler", frame=416)

        hsv.inputs["Saturation"].default_value = 0.25
        hsv.inputs["Saturation"].keyframe_insert("default_value", frame=416)
        hsv.inputs["Value"].default_value = 0.65
        hsv.inputs["Value"].keyframe_insert("default_value", frame=416)

        card["grid_loc"] = (sx, sy, 0.005)
        card["grid_scale"] = grid_scale
        cards.append(card)

    # -----------------------------------------------------------------------
    # 5. Subtle Dark Scrim + Bold Centered Numbers ("200?" -> "1000?" -> "5000?")
    # -----------------------------------------------------------------------
    scrim_mesh = bpy.data.meshes.new("Scene02_ScrimMesh")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
    for v in bm.verts:
        v.co.x *= 6.0
        v.co.y *= 10.5
    bm.to_mesh(scrim_mesh)
    bm.free()
    scrim = bpy.data.objects.new("Scene02_Scrim", scrim_mesh)
    scrim.location = (0.0, 0.0, 0.35)
    if hasattr(scrim, "visible_shadow"):
        scrim.visible_shadow = False
    builders.link_obj(scrim, text_col)

    scrim_mat = bpy.data.materials.new("Scene02_ScrimMat")
    scrim_mat.use_nodes = True
    s_nt = scrim_mat.node_tree
    s_nt.nodes.clear()
    s_out = s_nt.nodes.new("ShaderNodeOutputMaterial")
    s_mix = s_nt.nodes.new("ShaderNodeMixShader")
    s_tr = s_nt.nodes.new("ShaderNodeBsdfTransparent")
    s_em = s_nt.nodes.new("ShaderNodeEmission")
    s_em.inputs["Color"].default_value = (0.012, 0.014, 0.018, 1.0)
    s_em.inputs["Strength"].default_value = 1.0
    s_nt.links.new(s_tr.outputs["BSDF"], s_mix.inputs[1])
    s_nt.links.new(s_em.outputs["Emission"], s_mix.inputs[2])
    s_nt.links.new(s_mix.outputs["Shader"], s_out.inputs["Surface"])
    if hasattr(scrim_mat, "blend_method"):
        scrim_mat.blend_method = "BLEND"
    scrim.data.materials.append(scrim_mat)

    scrim_fac = s_mix.inputs["Fac"]
    for f, val in [(0, 0.0), (180, 0.32), (388, 0.40), (416, 0.40), (432, 0.0)]:
        scrim_fac.default_value = val
        scrim_fac.keyframe_insert("default_value", frame=f)
    builders.keyframe_hide(scrim, hide_before=180, hide_at=440)

    number_beats = [
        ("200?",  182, 236, 1.24),
        ("1000?", 237, 299, 1.30),
        ("5000?", 300, 389, 1.38),
    ]
    for label, f_in, f_out, sz in number_beats:
        t_obj, t_fac = builders.create_3d_text(
            name=f"Count_{label.rstrip('?')}",
            text=label,
            collection=text_col,
            size=sz,
            weight="bold",
            color_hex="#FFFFFF",
            emission_strength=1.55,
            location=(0.0, 0.0, 0.65),
            align_x="CENTER",
            align_y="CENTER",
            space_character=0.92,
            extrude=0.0,
        )
        t_fac.default_value = 0.0
        t_fac.keyframe_insert("default_value", frame=0)
        t_fac.keyframe_insert("default_value", frame=f_in - 1)
        t_fac.default_value = 1.0
        t_fac.keyframe_insert("default_value", frame=f_in + 3)
        t_fac.keyframe_insert("default_value", frame=f_out - 2)
        t_fac.default_value = 0.0
        t_fac.keyframe_insert("default_value", frame=f_out)

        t_obj.scale = (0.80, 0.80, 1.0)
        t_obj.keyframe_insert("scale", frame=f_in - 1)
        t_obj.scale = (1.0, 1.0, 1.0)
        t_obj.keyframe_insert("scale", frame=f_in + 10)
        builders.apply_ios_curve(t_obj, "scale", p1=(0.14, 1.0), p2=(0.24, 1.0), frame_range=(f_in - 1, f_in + 10))
        builders.keyframe_hide(t_obj, hide_before=f_in - 1, hide_at=f_out + 1)

    return {
        "cards": cards,
        "phone_obj": phone_obj,
    }
