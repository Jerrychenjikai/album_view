"""Centralized configuration for LightTable Blender promotional video."""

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
DESK_TEXTURE_PATH = os.path.join(ASSETS_DIR, "share_desk.jpg")

GENERATED_DIR = os.path.join(SCRIPT_DIR, "generated")
OUTPUT_DIR = os.path.join(SCRIPT_DIR, "output")

# ---------------------------------------------------------------------------
# Language & Render Specs
# ---------------------------------------------------------------------------
LANG = os.environ.get("LT_LANG", "zh")  # "zh" | "en"

FPS = 60
TOTAL_FRAMES = 2880  # 48s @ 60fps = exact 24 bars / 96 beats at 120 BPM (30 frames/beat)
SHOT_01_RANGE = (0, 420)      # 7.0s (14 beats)
SHOT_02_RANGE = (420, 960)    # 9.0s (18 beats)
SHOT_03_RANGE = (960, 1440)   # 8.0s (16 beats)
SHOT_04_RANGE = (1440, 2040)  # 10.0s (20 beats)
SHOT_05_RANGE = (2040, 2520)  # 8.0s (16 beats)
SHOT_06_RANGE = (2520, 2880)  # 6.0s (12 beats)

# Curated 4 share styles showcased in Shot 05: Wood Desk (0), Pinboard (1), Album (3), Polaroid (6)
SHOT05_STYLE_INDICES = [0, 1, 3, 6]

RES_FULL = (1920, 1080)
RES_PREVIEW = (1280, 720)

# ---------------------------------------------------------------------------
# Fonts (macOS system paths)
# ---------------------------------------------------------------------------
FONT_PATHS = {
    "zh": "/System/Library/Fonts/Hiragino Sans GB.ttc",
    "en": "/System/Library/Fonts/SFNS.ttf",
    "en_fallback": "/System/Library/Fonts/Avenir Next.ttc",
}


def get_font_path(lang: str | None = None) -> str:
    lang = lang or LANG
    primary = FONT_PATHS.get(lang, FONT_PATHS["en"])
    if os.path.exists(primary):
        return primary
    fallback = FONT_PATHS["en_fallback"]
    if os.path.exists(fallback):
        return fallback
    return primary


# ---------------------------------------------------------------------------
# LightTable Color Palette (from lib/theme/app_theme.dart DeskColors)
# Linear-ish sRGB tuples converted via helper in builders.py
# ---------------------------------------------------------------------------
COLORS = {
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

# ---------------------------------------------------------------------------
# Bilingual Copy Dictionary
# ---------------------------------------------------------------------------
COPY = {
    "zh": {
        "shot01_title": "几万张照片",
        "shot01_sub": "不该被困在冰冷的网格里",
        "shot02_title": "把回忆，铺回桌面",
        "shot02_sub": "光桌 · LightTable",
        "shot03_title": "无级缩放时间轴",
        "shot03_sub": "从这一刻，一滑穿梭数年",
        "shot03_sticker": "自动点亮节日与节气",
        "shot03_scales": ["小时", "日", "周", "月", "年"],
        "shot04_swipe": "轻滑，翻阅每一叠时光",
        "shot04_title": "翻开背面",
        "shot04_sub": "铭记每一次快门与坐标",
        "shot05_pick": "精选三张，一键拼贴分享",
        "shot05_title": "多种质感画布，随心切换",
        "shot05_styles": ["木桌", "公告板", "相簿", "拍立得"],
        "shot06_title": "光桌 LightTable",
        "shot06_sub": "流光于桌，岁影成帧",
        "shot06_platforms": "iPhone & macOS",
        "ruler_dates": [
            "10月24日", "10月25日", "10月26日", "10月27日", "10月28日",
            "10月29日", "10月30日", "10月31日", "11月1日", "11月2日",
        ],
    },
    "en": {
        "shot01_title": "Tens of thousands of photos",
        "shot01_sub": "Don't belong trapped in a cold grid.",
        "shot02_title": "Spread your memories across the table",
        "shot02_sub": "LightTable",
        "shot03_title": "Fluid, zoomable timeline",
        "shot03_sub": "Glide from hours to years in a single gesture.",
        "shot03_sticker": "Holidays & seasons,\nautomatically marked",
        "shot03_scales": ["Hours", "Days", "Weeks", "Months", "Years"],
        "shot04_swipe": "Swipe gently\nthrough every stack",
        "shot04_title": "Flip it over",
        "shot04_sub": "Every shutter, lens,\nand place—preserved.",
        "shot05_pick": "Pick three. Collage and share in a tap.",
        "shot05_title": "Tactile styles, switched at will",
        "shot05_styles": ["Wood Desk", "Pinboard", "Album", "Polaroid"],
        "shot06_title": "LightTable",
        "shot06_sub": "Where your moments gather again.",
        "shot06_platforms": "iPhone & macOS",
        "ruler_dates": [
            "Oct 24", "Oct 25", "Oct 26", "Oct 27", "Oct 28",
            "Oct 29", "Oct 30", "Oct 31", "Nov 1", "Nov 2",
        ],
    },
}


def get_copy(lang: str | None = None) -> dict:
    return COPY[lang or LANG]


def list_photos() -> list[str]:
    """Return sorted list of photo file paths in marketing/photos/."""
    exts = {".png", ".jpg", ".jpeg", ".webp"}
    if not os.path.isdir(PHOTOS_DIR):
        return []
    files = [
        os.path.join(PHOTOS_DIR, f)
        for f in sorted(os.listdir(PHOTOS_DIR))
        if os.path.splitext(f)[1].lower() in exts and not f.startswith(".")
    ]
    # Put the sunlit train window photo (15.51.50) first as hero opening shot if present
    for idx, path in enumerate(files):
        if "15.51.50" in os.path.basename(path):
            files.insert(0, files.pop(idx))
            break
    return files
