# 新增分享模板开发指南

本指南总结了在 LightTable (`album_viewer`) 中新增一个分享卡片模板（如 `newspaper`、`polaroid`、`frames` 等）所需修改的全部文件与注意事项。

---

## 1. 准备背景图资源

1. 将高分辨率背景图放入 `assets/share_<id>.jpg`（如 `assets/share_newspaper.jpg`）。
2. **统一 3 级分辨率基准**：
   - 导出原图（高分辨率）长边应为 **3456 px**：
     - 3:2 横版：`3456 × 2304`
     - 2:3 竖版：`2304 × 3456`
     - 3:4 竖版：`2592 × 3456`
   - 预览图（中分辨率）由 `composeShareCardPreview` 自动按 `sharePreviewMaxDimension = 1728` 等比缩放（即原图的 1/2）。
   - 缩略图（低分辨率）由 `composeShareCardThumbnail` 自动按 `shareThumbnailMaxDimension = 420` 等比缩放。
   - 可使用 `~/Desktop/tools/resize_images.py -c <W>x<H> assets/share_<id>.jpg` 调整背景图尺寸。
3. 在 `pubspec.yaml` 的 `flutter.assets` 下注册该资源路径：
   ```yaml
   - assets/share_<id>.jpg
   ```

---

## 2. 新增模板实现文件 (`lib/share/share_<id>.dart`)

以 `part of 'share_card.dart';` 的形式创建独立文件，包含：

- `_Style` 常量定义（如 `_newspaperStyle`）：配置 `asset`、`saturate`（设为 `0.0` 即黑白）、`frame`、`ink`、`pins` 以及对应模板开关标志。
- **单一几何数据源函数**（如 `_newspaperPhotoRects(cw, ch, count)`）：根据画布尺寸与照片数量（1–3 张）计算每个照片窗口的精确矩形/四边形。静态渲染、实况预览槽位、实况分层渲染三处都应复用此函数，保证像素级一致。
- 静态绘制入口（如 `_paintNewspaper(...)`）：绘制背景之上的照片、边框、装饰或水印。
- **必须支持节日贴纸（强约束）**：往后新增的**所有**分享模板都必须接入节日贴纸（受 `showHolidayStickers` 开关控制）：
  - 带拍立得边框的模板：在拍立得前景绘制中调用 `_drawHolidaySticker(...)`。
  - 无拍立得边框的模板：在静态绘制（`_composeShareCardImage`）以及实况分层最顶层前景（`composeShareCardLayers`）中调用 `_paintNonPolaroidCornerStickers(...)`——该逻辑会从符合节日的照片中**随机挑一张图片，并随机挑它的两个不重复的角**贴上同节日贴纸，避免重叠，且在播放实况时正确覆盖在视频上方。

---

## 3. 注册风格与静态合成 (`lib/share/share_card.dart`)

在 `lib/share/share_card.dart` 中完成以下 5 处改动：

1. 添加 `part 'share_<id>.dart';`。
2. 在 `ShareStyle` 中：
   - 更新 `isPortrait`（若为竖版模板）。
   - 更新 `aspectRatio`（若不是默认的 `3 / 2` 或 `2 / 3`，例如 `3 / 4`）。
   - 在 `localizedLabel(AppLocalizations l10n)` 中补充新 `id` 的多语言映射。
3. 在 `shareStyles` 列表中添加 `ShareStyle('<id>', '中文名')`（决定左右滑动切换的顺序）。
4. 在 `_Style` 中新增布尔开关字段（如 `final bool newspaper;`），并在 `_styles` Map 中注册 `'<id>': _<id>Style`。
5. 在 `_composeShareCardImage(...)` 的分发分支中调用新模板的绘制函数。

---

## 4. 接入实况照片（Live Photo）槽位与分层渲染

### 4.1 标准化窗口槽位 (`lib/share/share_layout_slots.dart`)
- 在 `sharePhotoSlots(...)` 中：
  - 根据新模板的实际基准画布尺寸计算 `cw` / `ch`（如 `2592 × 3456`）。
  - 分发到新模板的槽位计算函数（如 `_newspaperPhotoSlots(cw, ch, count)`）。
- 返回 `List<SharePhotoSlot>`，每个槽位使用 `0..1` 归一化坐标（`centerX`、`centerY`、`width`、`height`、`rotation`、`zOrder`、`cornerRadius`、`grayscale`、以及透视四边形模板所需的 `quad`）。

### 4.2 多层透明 PNG 合成 (`lib/share/share_live_layers.dart`)
- 在 `composeShareCardLayers(...)` 中添加新模板的分支：
  - Stage 0 (`basePng`)：绘制背景图 + 第一张实况照片之前的静态内容。
  - 按 `zOrder` 遍历每张照片，绘制静态回退图；若该照片属于 `livePhotoIndices`，调用 `advanceAfterLiveWindow()` 开启下一层透明前景 `overlayPng`（用于遮挡下层视频的边框、阴影、图钉、贴纸或上层照片）。

### 4.3 预览与原生实况动图合成
- **Flutter 端实况预览** (`lib/ui/preview/share_live_photo_session.dart`)
- **iOS 原生实况合成** (`ios/Runner/AppDelegate.swift` 中的 `LivePhotoComposer`)
- **Android 原生动态照片合成** (`android/app/src/main/kotlin/com/JikaiChen/album_viewer/LivePhotoComposer.kt`)

> 以上三处均由 `SharePhotoSlot` 数据驱动（支持矩形、旋转、圆角、黑白 `grayscale`、四点透视 `quad` 以及逐层 `overlayPng` 遮挡）。
> - 如果新模板只需用到现有 `SharePhotoSlot` 属性，**无需修改原生合成逻辑**，只需同步更新两端文件顶部注释中的模板列表即可。
> - 如果引入了新的视觉效果属性（如新的滤镜或自定义裁剪形状），则需在 `SharePhotoSlot.toMap()`、`share_live_photo_session.dart`、`AppDelegate.swift` 与 `LivePhotoComposer.kt` 中同步解析并应用该属性。

---

## 5. 多语言本地化 (`lib/l10n/`)

1. 在 `lib/l10n/app_zh.arb` 添加 `"shareStyle<Id>": "中文名"`。
2. 在 `lib/l10n/app_en.arb` 添加 `"shareStyle<Id>": "English Name"`。
3. 运行 `flutter gen-l10n` 重新生成 `app_localizations*.dart`。

---

## 6. 自动化测试与验证 (`test/`)

1. **`test/share_swipe_test.dart`**：若新模板的宽高比/导出分辨率不同，更新 `share card three-tier resolutions` 测试中的期望宽高断言。
2. **`test/share_live_photo_test.dart`**：在 `sharePhotoSlots` 测试中补充新模板的布局与属性断言（如 1/2/3 张排布、旋转角、黑白标志等）。
3. **`test/file_length_test.dart`**：确保新增与修改的 Dart 源文件均不超过 1000 行上限（建议保持在 700 行以内）。
4. 运行验证命令：
   ```bash
   flutter gen-l10n
   flutter analyze lib/share/
   flutter test test/share_swipe_test.dart test/share_live_photo_test.dart test/file_length_test.dart
   ```
