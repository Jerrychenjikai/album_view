"""Entry point for LightTable Short Video 2 (19.9s Vertical English Fireworks Share Short).

Uses native frame stepping (step=2 for 30fps preview, step=1 for 60fps master) so all
60fps IMAGE_SEQUENCE video textures stay 100% frame-accurate with zero time-remapping drift!

Examples:
  # Render keyframes across all 6 scenes:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python main.py -- --mode keyframes --samples 8

  # Render 720p 30fps 8-sample preview video:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python main.py -- --mode preview --fps 30 --samples 8

  # Render full 1080p 60fps 16-sample master:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python main.py -- --mode full --fps 60 --samples 16
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PARENT_DIR = os.path.dirname(SCRIPT_DIR)
for p in (SCRIPT_DIR, PARENT_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)

import config
import builders
import scene_01_hook
import scene_02_raw
import scene_03_style
import scene_04_features
import scene_05_live
import scene_06_cta

TOTAL_FRAMES = 1194  # 19.9s @ 60fps internal timeline

KEYFRAMES = [
    120,  # Scene 1: Fireworks video + 3-line poster hook
    170,  # Scene 1->2: Mid rapid shrink directly into single-photo Instagram post
    244,  # Scene 2: Desaturated single raw photo inside Instagram post + "raw photos" + crimson X
    284,  # Scene 3: Mid book-flip transition of single raw photo
    400,  # Scene 3: Layered share_preview (bare photos before borders)
    476,  # Scene 4A: Custom border and background -> Polaroid border (locked camera)
    534,  # Scene 4A: Custom border and background -> Thin border (locked camera)
    580,  # Scene 4B: Auto colors (app-extracted #B4897A rose-gold + 5 real swatches)
    624,  # Scene 4B: Auto colors (app-extracted #141111 obsidian night)
    726,  # Scene 4C: Festive stamp close-up (locked camera)
    862,  # Scene 5: Center golden firework Live Photo moving + LIVE badge
    1018, # Scene 6: 2 Polaroids locked 1:1 to app icon geometry right before icon fade-in
    1030, # Scene 6: Mid cross-dissolve between 3D Polaroids & official app icon
    1136, # Scene 6: Final official icon + LightTable + App Store + Comment CTA
]


def parse_args() -> argparse.Namespace:
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="LightTable Short Video 2 Renderer")
    parser.add_argument("--mode", choices=("keyframes", "preview", "full", "blend_only"), default="preview")
    parser.add_argument("--samples", type=int, default=8)
    parser.add_argument("--fps", type=int, default=30)
    return parser.parse_args(argv)


def encode_mp4(frames_dir: str, out_mp4: str, fps: int) -> None:
    ffmpeg = "/opt/homebrew/bin/ffmpeg"
    if not os.path.exists(ffmpeg):
        ffmpeg = "ffmpeg"
    cmd = [
        ffmpeg,
        "-y",
        "-framerate", str(fps),
        "-pattern_type", "glob",
        "-i", os.path.join(frames_dir, "frame_*.png"),
        "-c:v", "libx264",
        "-pix_fmt", "yuv420p",
        "-crf", "20",
        "-movflags", "+faststart",
        out_mp4,
    ]
    subprocess.run(cmd, check=True)
    print(f"Encoded MP4 -> {out_mp4}")


def main() -> None:
    args = parse_args()
    os.makedirs(config.OUTPUT_DIR, exist_ok=True)

    s2_dir = os.path.join(config.GENERATED_DIR, "short02")
    for rel in (
        os.path.join("intro_seq", "frame_0001.png"),
        os.path.join("live_gold_seq", "frame_0001.png"),
        "raw_photo_1.png",
        "raw_photo_2.png",
        "raw_photo_3.png",
        "ig_social_phone.png",
        "watermark_pill_en.png",
        "live_badge_clean.png",
    ):
        p = os.path.join(s2_dir, rel)
        if not os.path.exists(p):
            raise FileNotFoundError(f"Missing Short 02 asset: {p}. Run short_02/prepare_assets.py first.")

    w, h = config.get_resolution(args.mode)

    builders.clear_scene()
    ctx = builders.setup_scene_and_eevee(
        width=w,
        height=h,
        fps=config.FPS,
        frame_start=0,
        frame_end=TOTAL_FRAMES,
        samples=args.samples,
    )

    scene_01_hook.build_scene_01(ctx)
    s2 = scene_02_raw.build_scene_02(ctx)
    s3 = scene_03_style.build_scene_03(ctx, s2)
    s4 = scene_04_features.build_scene_04(ctx, s3)
    s5 = scene_05_live.build_scene_05(ctx, s3)
    scene_06_cta.build_scene_06(ctx, s3, s4, s5)

    blend_path = os.path.join(config.OUTPUT_DIR, "short02_fireworks_en.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Saved Blender scene: {blend_path}")

    scene = ctx["scene"]
    scene.frame_start = 0
    scene.frame_end = TOTAL_FRAMES
    scene.render.image_settings.file_format = "PNG"

    if args.mode == "blend_only":
        return

    if args.mode == "keyframes":
        kf_dir = os.path.join(config.OUTPUT_DIR, "short02_keyframes")
        os.makedirs(kf_dir, exist_ok=True)
        for f in KEYFRAMES:
            scene.frame_set(f)
            scene.render.filepath = os.path.join(kf_dir, f"frame_{f:04d}.png")
            bpy.ops.render.render(write_still=True)
            print(f"Rendered keyframe {f} -> {scene.render.filepath}")
        return

    if args.mode in ("preview", "full"):
        step = max(1, int(round(config.FPS / float(args.fps))))
        actual_fps = int(round(config.FPS / float(step)))
        tag = f"short02_{args.mode}_{h}p{actual_fps}"
        frames_dir = os.path.join(config.OUTPUT_DIR, f"{tag}_frames")
        if os.path.isdir(frames_dir):
            shutil.rmtree(frames_dir)
        os.makedirs(frames_dir, exist_ok=True)
        scene.render.fps = actual_fps
        scene.frame_step = step
        scene.render.filepath = os.path.join(frames_dir, "frame_")
        bpy.ops.render.render(animation=True)
        out_mp4 = os.path.join(config.OUTPUT_DIR, f"{tag}.mp4")
        encode_mp4(frames_dir, out_mp4, actual_fps)


if __name__ == "__main__":
    main()
