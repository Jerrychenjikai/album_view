"""Shared configuration for LightTable short-form vertical English promo videos."""

from __future__ import annotations

import os

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
MARKETING_DIR = os.path.dirname(SCRIPT_DIR)
PROJECT_DIR = os.path.dirname(MARKETING_DIR)

PHOTOS_DIR = os.path.join(MARKETING_DIR, "photos")
ASSETS_DIR = os.path.join(PROJECT_DIR, "assets")
HOLIDAYS_DIR = os.path.join(ASSETS_DIR, "holidays")
APP_ICON_PATH = os.path.join(ASSETS_DIR, "icon", "app_icon.png")
APP_STORE_BADGE_PATH = os.path.join(MARKETING_DIR, "download on the app store.png")

GENERATED_DIR = os.path.join(SCRIPT_DIR, "generated")
OUTPUT_DIR = os.path.join(SCRIPT_DIR, "output")

# ---------------------------------------------------------------------------
# Portrait English Render Specs (9:16 Vertical for Reels / TikTok / Shorts)
# ---------------------------------------------------------------------------
FPS = 60  # Internal animation timeline rate
RES_FULL = (1080, 1920)
RES_PREVIEW = (720, 1280)


def get_resolution(mode: str) -> tuple[int, int]:
    return RES_FULL if mode == "full" else RES_PREVIEW


# ---------------------------------------------------------------------------
# Fonts (macOS system paths — .ttf preferred for guaranteed weight in Blender)
# ---------------------------------------------------------------------------
FONT_REGULAR = "/System/Library/Fonts/SFNS.ttf"
FONT_BOLD = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
FONT_BLACK = "/System/Library/Fonts/Supplemental/Arial Black.ttf"
FONT_FALLBACK = "/System/Library/Fonts/Avenir Next.ttc"


def get_font_path(weight: str = "regular") -> str:
    if weight == "black" and os.path.exists(FONT_BLACK):
        return FONT_BLACK
    if weight == "bold" and os.path.exists(FONT_BOLD):
        return FONT_BOLD
    if os.path.exists(FONT_REGULAR):
        return FONT_REGULAR
    return FONT_FALLBACK


# ---------------------------------------------------------------------------
# LightTable Color Palette (matching lib/theme/app_theme.dart DeskColors)
# ---------------------------------------------------------------------------
COLORS = {
    "black_hex": "#000000",
    "bg_hex": "#1A1612",
    "raised_hex": "#241F1A",
    "line_hex": "#3A332C",
    "paper_hex": "#F3EFE4",
    "ink_hex": "#1C1814",
    "muted_hex": "#A3988C",
    "amber_hex": "#E09A45",
    "amber_deep_hex": "#B8742A",
    "cold_bg_hex": "#181A1E",
}


def list_photos() -> list[str]:
    """Auto-discover supported image files in marketing/photos/."""
    exts = {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".tif", ".tiff"}
    if not os.path.isdir(PHOTOS_DIR):
        return []
    return [
        os.path.join(PHOTOS_DIR, f)
        for f in sorted(os.listdir(PHOTOS_DIR))
        if os.path.splitext(f)[1].lower() in exts and not f.startswith(".")
    ]
