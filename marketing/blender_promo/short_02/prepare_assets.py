#!/opt/homebrew/bin/python3.15
"""Prepare all visual & video-sequence assets for Short Video 2 (Fireworks Share Short).

Produces in marketing/blender_promo/generated/short02/:
  - intro_seq/frame_%04d.png  : 60fps full-screen frames from 0.0s..2.6s of 28330.mp4 (Scene 1)
                                (pauses on frame 152 so Scene 1 -> Scene 2 shrink is 100% seamless!)
  - raw_photo_1.png           : Exact paused frame from Scene 1 (intro_seq/frame_0152.png, t=2.53s)
  - raw_photo_2.png           : Raw still from 28330.mp4 @ t=6.5s (within first 13s, Scene 2)
  - raw_photo_3.png           : Raw still from 28330.mp4 @ t=12.9s (within first 13s, Scene 2)
  - ig_social_phone.png       : Instagram-style dark-mode mobile post UI (680x1360) inspired by
                                archive/prepare_assets.py draw_social_phone, framing Scene 2's raw photos!
  - live_gold_seq/frame_%04d.png : 60fps sky-cropped golden firework burst (12.4s..15.6s of 28330.mp4)
  - watermark_pill_en.png     : Crisp "LightTable" bottom pill matching custom_share_template.dart
  - live_badge_clean.png      : Crisp translucent iOS-style "LIVE" badge for Scene 5
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
from PIL import Image, ImageDraw, ImageFont

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PARENT_DIR = os.path.dirname(SCRIPT_DIR)
if PARENT_DIR not in sys.path:
    sys.path.insert(0, PARENT_DIR)

import config

FFMPEG = "/opt/homebrew/bin/ffmpeg" if os.path.exists("/opt/homebrew/bin/ffmpeg") else "ffmpeg"
VIDEO_PATH = os.path.join(config.PHOTOS_DIR, "28330.mp4")
OUT_DIR = os.path.join(config.GENERATED_DIR, "short02")

# Exact frame where Scene 1 video pauses before rapidly shrinking into Scene 2's Instagram post
PAUSE_FRAME = 152  # ~2.53s of 28330.mp4


def run_ffmpeg(args: list[str]) -> None:
    cmd = [FFMPEG, "-y", "-hide_banner", "-loglevel", "error", *args]
    subprocess.run(cmd, check=True)


def load_font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont:
    candidates = [
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold else "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/SFNS.ttf",
        "/System/Library/Fonts/Avenir Next.ttc",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size=size)
            except Exception:
                continue
    return ImageFont.load_default()


def build_instagram_phone(out_path: str) -> None:
    """Build a crisp dark-mode Instagram-style phone post frame (680x1360 RGBA),
    inspired by archive/prepare_assets.py draw_social_phone, with an open photo
    viewport (y=268..918) so our 3D raw photos sit cleanly inside the post!"""
    w, h = 680, 1360
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Outer sleek phone bezel
    draw.rounded_rectangle([0, 0, w - 1, h - 1], radius=82, fill=(30, 32, 36, 255))
    draw.rounded_rectangle([4, 4, w - 5, h - 5], radius=78, outline=(88, 92, 100, 255), width=3)

    # Dark-mode Instagram app screen background (#0F1013)
    pad = 20
    draw.rounded_rectangle([pad, pad, w - pad, h - pad], radius=64, fill=(15, 16, 19, 255))

    # Dynamic Island + Status Bar
    draw.rounded_rectangle([w // 2 - 72, 42, w // 2 + 72, 80], radius=19, fill=(4, 5, 7, 255))
    f_time = load_font(22, bold=True)
    draw.text((58, 48), "9:41", fill=(242, 244, 248, 245), font=f_time)
    draw.rounded_rectangle([w - 112, 52, w - 66, 72], radius=5, outline=(242, 244, 248, 225), width=2)
    draw.rounded_rectangle([w - 108, 56, w - 74, 68], radius=3, fill=(242, 244, 248, 225))

    # Top Instagram-style feed header bar (y=102..156)
    f_brand = load_font(34, bold=True)
    draw.text((48, 104), "Feed", fill=(245, 246, 250, 245), font=f_brand)
    # Top-right heart & DM icons
    hx, hy = w - 122, 122
    draw.ellipse([hx - 12, hy - 10, hx + 1, hy + 3], outline=(235, 237, 242, 220), width=3)
    draw.ellipse([hx - 1, hy - 10, hx + 12, hy + 3], outline=(235, 237, 242, 220), width=3)
    draw.polygon([(hx - 11, hy), (hx + 11, hy), (hx, hy + 13)], outline=(235, 237, 242, 220))
    # DM paper plane icon
    px, py = w - 66, 122
    draw.polygon([(px - 14, py - 8), (px + 14, py - 10), (px + 2, py + 12), (px - 2, py + 1)],
                 outline=(235, 237, 242, 220), width=3)
    draw.line([(pad, 162), (w - pad, 162)], fill=(36, 38, 44, 255), width=2)

    # Post Author Row (y=176..252)
    ax, ay, ar = 74, 214, 27
    # Gradient-ish Instagram story ring around avatar
    draw.ellipse([ax - ar - 5, ay - ar - 5, ax + ar + 5, ay + ar + 5], outline=(236, 124, 72, 245), width=4)
    draw.ellipse([ax - ar, ay - ar, ax + ar, ay + ar], fill=(74, 82, 98, 255))
    # Simple person silhouette inside avatar
    draw.ellipse([ax - 9, ay - 13, ax + 9, ay + 5], fill=(210, 216, 228, 230))
    draw.pieslice([ax - 17, ay + 4, ax + 17, ay + 34], 180, 360, fill=(210, 216, 228, 230))

    f_user = load_font(25, bold=True)
    f_loc = load_font(19, bold=False)
    draw.text((118, 188), "alex.chen", fill=(246, 247, 250, 250), font=f_user)
    draw.text((118, 220), "New Year's Eve · Waterfront", fill=(154, 158, 168, 240), font=f_loc)

    # Three-dot menu icon on right
    for dx in (-14, 0, 14):
        draw.ellipse([w - 68 + dx - 3, ay - 3, w - 68 + dx + 3, ay + 3], fill=(210, 214, 224, 230))

    # Photo Viewport Area (y=260..960, 640x700 portrait single-photo post!)
    vp_y1, vp_y2 = 260, 960
    draw.rectangle([pad, vp_y1, w - pad, vp_y2], fill=(10, 11, 14, 255))

    # Action Icons Row below photo (y=976..1016) — single photo post (no carousel dots!)
    iy = 996
    # Heart icon (subtle coral fill like archived social_phone)
    draw.polygon([(56, iy - 4), (66, iy - 16), (76, iy - 6), (86, iy - 16), (96, iy - 4), (76, iy + 18)],
                 fill=(235, 92, 84, 245))
    # Comment bubble
    draw.rounded_rectangle([120, iy - 14, 152, iy + 14], radius=12, outline=(232, 234, 240, 235), width=3)
    # Share paper-plane
    draw.polygon([(178, iy - 11), (212, iy - 11), (192, iy + 14), (189, iy + 1)],
                 outline=(232, 234, 240, 235), width=3)

    # Bookmark icon on far right
    bx = w - 76
    draw.polygon([(bx, iy - 14), (bx + 24, iy - 14), (bx + 24, iy + 16), (bx + 12, iy + 6), (bx, iy + 16)],
                 outline=(232, 234, 240, 235), width=3)

    # Likes & Post Caption (y=1032..1160)
    f_bold22 = load_font(22, bold=True)
    f_reg22 = load_font(22, bold=False)
    f_muted19 = load_font(19, bold=False)
    draw.text((52, 1034), "24 likes", fill=(244, 246, 250, 245), font=f_bold22)
    draw.text((52, 1068), "alex.chen", fill=(244, 246, 250, 245), font=f_bold22)
    draw.text((168, 1068), "Happy 2026!! #newyear #fireworks", fill=(214, 218, 226, 235), font=f_reg22)
    draw.text((52, 1104), "View all 3 comments", fill=(138, 142, 154, 220), font=f_muted19)
    draw.text((52, 1136), "2 minutes ago", fill=(116, 120, 132, 210), font=f_muted19)

    # Bottom Instagram Navigation Bar (y=1210..1295)
    nav_y = 1246
    draw.line([(pad, 1204), (w - pad, 1204)], fill=(36, 38, 44, 255), width=2)
    nav_xs = [88, 214, 340, 466, 592]
    # 1. Home icon
    nx = nav_xs[0]
    draw.polygon([(nx - 16, nav_y - 2), (nx, nav_y - 16), (nx + 16, nav_y - 2),
                  (nx + 13, nav_y + 15), (nx - 13, nav_y + 15)], fill=(240, 242, 246, 235))
    # 2. Search glass
    nx = nav_xs[1]
    draw.ellipse([nx - 13, nav_y - 13, nx + 9, nav_y + 9], outline=(168, 172, 184, 220), width=3)
    draw.line([(nx + 6, nav_y + 6), (nx + 15, nav_y + 15)], fill=(168, 172, 184, 220), width=3)
    # 3. Create (+) square
    nx = nav_xs[2]
    draw.rounded_rectangle([nx - 14, nav_y - 14, nx + 14, nav_y + 14], radius=7, outline=(168, 172, 184, 220), width=3)
    draw.line([(nx - 7, nav_y), (nx + 7, nav_y)], fill=(168, 172, 184, 220), width=3)
    draw.line([(nx, nav_y - 7), (nx, nav_y + 7)], fill=(168, 172, 184, 220), width=3)
    # 4. Reels clapperboard
    nx = nav_xs[3]
    draw.rounded_rectangle([nx - 14, nav_y - 14, nx + 14, nav_y + 14], radius=6, outline=(168, 172, 184, 220), width=3)
    draw.polygon([(nx - 4, nav_y - 6), (nx + 8, nav_y), (nx - 4, nav_y + 6)], fill=(168, 172, 184, 220))
    # 5. Profile avatar dot
    nx = nav_xs[4]
    draw.ellipse([nx - 14, nav_y - 14, nx + 14, nav_y + 14], outline=(168, 172, 184, 220), width=3)

    # Home indicator
    draw.rounded_rectangle([w // 2 - 96, h - 42, w // 2 + 96, h - 34], radius=4, fill=(230, 232, 238, 210))

    img.save(out_path, "PNG")
    print(f"Generated {out_path} ({w}x{h} Instagram-style phone post frame)")


def build_watermark_pill(out_path: str) -> None:
    w, h = 520, 112
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    pad = 10
    draw.rounded_rectangle(
        [pad, pad, w - pad, h - pad],
        radius=(h - pad * 2) // 2,
        fill=(26, 22, 18, 195),
        outline=(243, 239, 228, 130),
        width=3,
    )
    font = load_font(44, bold=True)
    text = "LightTable"
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    draw.text(((w - tw) / 2, (h - th) / 2 - 4), text, fill=(243, 239, 228, 245), font=font)
    img.save(out_path, "PNG")
    print(f"Generated {out_path}")


def build_live_badge(out_path: str) -> None:
    w, h = 340, 108
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    pad = 8
    draw.rounded_rectangle(
        [pad, pad, w - pad, h - pad],
        radius=(h - pad * 2) // 2,
        fill=(24, 20, 16, 210),
        outline=(224, 154, 69, 215),
        width=4,
    )
    cx, cy = 62, h // 2
    amber = (240, 178, 86, 255)
    draw.ellipse([cx - 24, cy - 24, cx + 24, cy + 24], outline=amber, width=4)
    draw.ellipse([cx - 14, cy - 14, cx + 14, cy + 14], outline=amber, width=3)
    draw.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=amber)

    font = load_font(44, bold=True)
    text = "LIVE"
    bbox = draw.textbbox((0, 0), text, font=font)
    th = bbox[3] - bbox[1]
    draw.text((108, (h - th) / 2 - 5), text, fill=(255, 250, 240, 255), font=font)
    img.save(out_path, "PNG")
    print(f"Generated {out_path}")


def main() -> None:
    if not os.path.exists(VIDEO_PATH):
        raise FileNotFoundError(f"Fireworks video not found: {VIDEO_PATH}")

    os.makedirs(OUT_DIR, exist_ok=True)

    # 1. Scene 1 intro sequence (0.0s .. 2.7s @ 60fps; pauses cleanly on PAUSE_FRAME=152)
    intro_dir = os.path.join(OUT_DIR, "intro_seq")
    if os.path.isdir(intro_dir):
        shutil.rmtree(intro_dir)
    os.makedirs(intro_dir, exist_ok=True)
    run_ffmpeg([
        "-i", VIDEO_PATH,
        "-t", "2.7",
        "-vf", "fps=60",
        os.path.join(intro_dir, "frame_%04d.png"),
    ])
    # Duplicate frame_0001 -> frame_0000 so frame 0 is never missing
    shutil.copyfile(os.path.join(intro_dir, "frame_0001.png"), os.path.join(intro_dir, "frame_0000.png"))
    print(f"Extracted {len(os.listdir(intro_dir))} frames to {intro_dir}")

    # 2. Scene 2 raw photos strictly from the first 13 seconds of 28330.mp4
    #    raw_photo_1 is the EXACT paused frame of Scene 1 (PAUSE_FRAME=152, t~2.53s) so the
    #    pause -> fast shrink transition into the Instagram post is 100% seamless!
    paused_src = os.path.join(intro_dir, f"frame_{PAUSE_FRAME:04d}.png")
    shutil.copyfile(paused_src, os.path.join(OUT_DIR, "raw_photo_1.png"))
    print(f"Synced raw_photo_1.png -> {paused_src} (seamless Scene 1->2 handoff)")

    for fname, ts in [("raw_photo_2.png", "6.5"), ("raw_photo_3.png", "12.9")]:
        out_p = os.path.join(OUT_DIR, fname)
        run_ffmpeg(["-ss", ts, "-i", VIDEO_PATH, "-vframes", "1", out_p])
        print(f"Extracted {out_p} @ t={ts}s")

    # 3. Instagram-style phone UI frame
    build_instagram_phone(os.path.join(OUT_DIR, "ig_social_phone.png"))

    # 4. Scene 5 center golden firework Live Photo sequence (12.4s .. 15.6s @ 60fps)
    live_dir = os.path.join(OUT_DIR, "live_gold_seq")
    if os.path.isdir(live_dir):
        shutil.rmtree(live_dir)
    os.makedirs(live_dir, exist_ok=True)
    run_ffmpeg([
        "-ss", "12.4",
        "-i", VIDEO_PATH,
        "-t", "3.2",
        "-vf", "fps=60,crop=440:520:130:55,scale=660:780:flags=lanczos,eq=brightness=0.03:contrast=1.16:saturation=1.22,colorbalance=rs=0.06:gs=0.03:bs=-0.06",
        os.path.join(live_dir, "frame_%04d.png"),
    ])
    print(f"Extracted {len(os.listdir(live_dir))} frames to {live_dir}")

    # 5. Watermark & LIVE badge
    build_watermark_pill(os.path.join(OUT_DIR, "watermark_pill_en.png"))
    build_live_badge(os.path.join(OUT_DIR, "live_badge_clean.png"))


if __name__ == "__main__":
    main()
