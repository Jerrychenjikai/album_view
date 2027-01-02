"""Short 02 — Scene 1 (Frames 0 - 160 | 2.67s @ 60fps): Full-Screen Fireworks + Poster Typography + Pause.

Spoken line: "Been to the New Year's fireworks?"
Visual:
  - Full-screen vertical playback of 28330.mp4 (frames 1..152, pausing cleanly on frame 152!).
  - Clean 3-line poster typography (hard-cut unified line reveals, zero bouncy pop):
      Line 1 (small, white):      "Been to the"
      Line 2 (large, white):      "New Year's"
      Line 3 (large, COLORFUL!):  "fireworks?" (glowing blue -> gold -> coral -> magenta gradient!)
  - At f=152 the video pauses cleanly; at f=160 Scene 2 takes over on the exact same frozen frame
    and rapidly shrinks it straight into the Instagram post!
"""

from __future__ import annotations

import os
import bmesh
import bpy

import config
import builders

PAUSE_FRAME = 152


def _create_sequence_plane(
    name: str,
    first_frame_path: str,
    frame_duration: int,
    frame_start: int,
    width: float,
    height: float,
    collection,
    location=(0.0, 0.0, 0.0),
    emission_strength: float = 0.94,
):
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm = bmesh.new()
    hw, hh = width * 0.5, height * 0.5
    v0 = bm.verts.new((-hw, -hh, 0.0))
    v1 = bm.verts.new((hw, -hh, 0.0))
    v2 = bm.verts.new((hw, hh, 0.0))
    v3 = bm.verts.new((-hw, hh, 0.0))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for loop, uv in zip(face.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
        loop[uv_layer].uv = uv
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
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = emission_strength

    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(first_frame_path, check_existing=False)
    img.source = "SEQUENCE"
    tex.image = img
    tex.image_user.frame_duration = frame_duration
    tex.image_user.frame_start = frame_start
    tex.image_user.frame_offset = 1
    tex.image_user.use_auto_refresh = True
    tex.image_user.use_cyclic = False

    nt.links.new(tex.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    obj.data.materials.append(mat)
    return obj, tex


def _apply_fireworks_gradient_material(obj, emission_strength: float = 1.60) -> None:
    """Apply a crisp, vibrant horizontal multi-color fireworks gradient
    (sky blue -> warm gold -> coral orange -> neon magenta) across the text object."""
    mat = bpy.data.materials.new(f"{obj.name}_ColorfulMat")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = emission_strength

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")

    # Configure 4 vivid firework stops across horizontal X (0.0 -> 1.0)
    cr = ramp.color_ramp
    cr.elements[0].position = 0.05
    cr.elements[0].color = builders.hex_to_linear_rgba("#52D1FF")  # Icy firework blue
    cr.elements[1].position = 0.95
    cr.elements[1].color = builders.hex_to_linear_rgba("#F266E6")  # Neon firework magenta
    e_gold = cr.elements.new(0.36)
    e_gold.color = builders.hex_to_linear_rgba("#FFD64D")          # Golden firework burst
    e_coral = cr.elements.new(0.68)
    e_coral.color = builders.hex_to_linear_rgba("#FF6E48")         # Warm festive coral-orange

    nt.links.new(tex_coord.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["X"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])

    obj.data.materials.clear()
    obj.data.materials.append(mat)


def build_scene_01(ctx: dict) -> dict:
    cam = ctx["camera"]
    hook_col = builders.get_or_create_collection("Scene01_Hook")

    world_bg = ctx["world_bg"]
    if world_bg:
        world_bg.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=0)
        world_bg.inputs["Color"].keyframe_insert("default_value", frame=159)

    # At Z = 10.0, lens = 85mm, 9:16 portrait: visible W = 2.382m, H = 4.235m
    cam.data.lens = 85.0
    cam.data.keyframe_insert("lens", frame=0)
    cam.data.keyframe_insert("lens", frame=160)

    cam.location = (0.0, 0.0, 10.0)
    cam.rotation_euler = (0.0, 0.0, 0.0)
    cam.keyframe_insert("location", frame=0)
    cam.keyframe_insert("rotation_euler", frame=0)
    cam.keyframe_insert("location", frame=160)
    cam.keyframe_insert("rotation_euler", frame=160)

    # 1. Full-screen 9:16 fireworks video (plays 0..151, holds frozen on frame 152 until handoff at 160!)
    first_frame = os.path.join(config.GENERATED_DIR, "short02", "intro_seq", "frame_0001.png")
    vid_obj, _ = _create_sequence_plane(
        name="Scene01_FireworksVideo",
        first_frame_path=first_frame,
        frame_duration=PAUSE_FRAME,
        frame_start=1,
        width=2.42,
        height=4.30,
        collection=hook_col,
        location=(0.0, 0.0, 0.0),
        emission_strength=0.96,
    )
    builders.keyframe_hide(vid_obj, hide_at=160)

    # 2. Subtle dark readability scrim (fades out right before the pause->shrink transition)
    scrim_mesh = bpy.data.meshes.new("Scene01_ScrimMesh")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=0.5)
    for v in bm.verts:
        v.co.x *= 2.6
        v.co.y *= 4.6
    bm.to_mesh(scrim_mesh)
    bm.free()
    scrim = bpy.data.objects.new("Scene01_Scrim", scrim_mesh)
    scrim.location = (0.0, 0.0, 0.05)
    if hasattr(scrim, "visible_shadow"):
        scrim.visible_shadow = False
    builders.link_obj(scrim, hook_col)

    scrim_mat = bpy.data.materials.new("Scene01_ScrimMat")
    scrim_mat.use_nodes = True
    s_nt = scrim_mat.node_tree
    s_nt.nodes.clear()
    s_out = s_nt.nodes.new("ShaderNodeOutputMaterial")
    s_mix = s_nt.nodes.new("ShaderNodeMixShader")
    s_tr = s_nt.nodes.new("ShaderNodeBsdfTransparent")
    s_em = s_nt.nodes.new("ShaderNodeEmission")
    s_em.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
    s_em.inputs["Strength"].default_value = 1.0
    s_nt.links.new(s_tr.outputs["BSDF"], s_mix.inputs[1])
    s_nt.links.new(s_em.outputs["Emission"], s_mix.inputs[2])
    s_nt.links.new(s_mix.outputs["Shader"], s_out.inputs["Surface"])
    if hasattr(scrim_mat, "blend_method"):
        scrim_mat.blend_method = "BLEND"
    scrim.data.materials.append(scrim_mat)

    scrim_fac = s_mix.inputs["Fac"]
    for f, val in [(0, 0.30), (144, 0.30), (156, 0.0)]:
        scrim_fac.default_value = val
        scrim_fac.keyframe_insert("default_value", frame=f)
    builders.keyframe_hide(scrim, hide_at=158)

    # 3. Clean 3-Line Typography (Line 1 small white, Line 2 big white, Line 3 big COLORFUL!)
    #    Instant hard-cut per line matching Short Video 1's clean poster rhythm.
    lines_spec = [
        ("Line1", "Been to the",  0.80, 0.34, False, 6,  0.90),
        ("Line2", "New Year's",   0.26, 0.60, False, 34, 0.87),
        ("Line3", "fireworks?",  -0.36, 0.62, True,  70, 0.86),
    ]

    word_objs = []
    for name, text, wy, wsize, colorful, f_pop, tracking in lines_spec:
        obj, fac = builders.create_3d_text(
            name=f"S2Hook_{name}",
            text=text,
            collection=hook_col,
            size=wsize,
            weight="bold",
            color_hex="#FFFFFF",
            emission_strength=1.55,
            location=(0.0, wy, 0.12),
            rotation=(0.0, 0.0, 0.0),
            align_x="CENTER",
            align_y="CENTER",
            space_character=tracking,
            extrude=0.0,
        )
        if colorful:
            _apply_fireworks_gradient_material(obj, emission_strength=1.65)
        else:
            fac.default_value = 1.0
            fac.keyframe_insert("default_value", frame=0)

        # Crisp hard-cut appear on beat, clean cut-out right as the video pauses at f=152!
        builders.keyframe_hide(obj, hide_before=f_pop, hide_at=152)
        word_objs.append(obj)

    return {"words": word_objs}
