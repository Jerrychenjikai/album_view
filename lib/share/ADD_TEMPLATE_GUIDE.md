# 新增分享模板开发指南（数据驱动架构）

所有分享模板均抽象为声明式数据结构 `ShareTemplateSpec`（定义在 `lib/share/share_template_spec.dart`，注册在 `lib/share/share_templates.dart`）。
静态图片合成（`composeShareCard*`）、实况分层渲染（`composeShareCardLayers`）、Flutter 实况预览（`ShareLivePreviewOverlay`）以及 iOS / Android 原生实况视频合成（`AppDelegate.swift` / `LivePhotoComposer.kt`）均由同一套数据和统一的**四角四边形拉伸算法（Quad Warp）**驱动。

---

## 1. 准备背景图（可选）

- **有背景图的模板**：将高分辨率背景图放入 `assets/share_<id>.jpg`（长边 3456 px，如 `3456×2304`、`2304×3456`、`2592×3456`，可用 `~/Desktop/tools/resize_images.py -c <W>x<H>` 调整），并在 `pubspec.yaml` 的 `flutter.assets` 中注册。
- **无背景图的模板**（如 `film`、`collage`）：`backgroundAsset` 设为 `null`，通过 `backgroundPainter` 函数绘制背景；由于 Dart 端负责生成包含背景的 `basePng` 传给原生端，**iOS/Android 原生端无需重复编写背景绘制代码**。

---

## 2. 在 `lib/share/share_templates.dart` 新增一条 `ShareTemplateSpec`

只需构造一个 `ShareTemplateSpec` 并加入 `shareTemplateSpecs` 列表即可自动获得 3 级分辨率、静态导出、实况预览与原生实况导出能力：

1. `category`：模板分类（`ShareTemplateCategory`，决定在模板预览界面所属的行）。
2. `backgroundAsset` / `backgroundPainter`：背景图路径或背景绘制函数。
2. `layouts`：1 张、2 张、3 张照片时按 `zOrder`（从底到顶）排列的 `ShareTemplateSlot` 列表，每个槽位给出归一化后的**四个角坐标 `quad = [tl, tr, br, bl]`**（可使用 `_rectQuad`、`_rotatedRectQuad`、`_outsetQuad`、`_buildCollageLayouts`、`_buildPrintLayouts` 辅助生成）。
3. `hasPolaroidBorder`（**必填，同时决定贴纸逻辑**）：
   - `true`：自动绘制拍立得边框/留白/日期城市文案，并按每张照片走拍立得边框贴纸（`_drawHolidaySticker`）。
   - `false`：无拍立得边框，自动走无边框四角贴纸（`_paintNonPolaroidCornerStickers`：从命中节日的照片中随机挑 1 张图，随机挑 2 个不重复的角贴纸，防止重叠）。
   > **强约束**：往后新增的**所有**分享模板都必须支持节日贴纸（由引擎根据 `hasPolaroidBorder` 自动生效，无需手动关闭）。
4. 按需配置：`saturate`、`warm`、`grain`、`grayscale`、`photoMultiplyTint`、`polaroidStyle`、`slotFramePainter`、`foregroundPainter`。

---

## 3. 补充多语言名称

1. 在 `lib/l10n/app_zh.arb` 与 `lib/l10n/app_en.arb` 新增 `shareStyle<Id>`。
2. 在 `lib/share/share_card.dart` 的 `ShareStyle.localizedLabel` 补充映射。
3. 运行 `flutter gen-l10n`。

---

## 4. 测试与验证

1. 若新模板使用了新的宽高比（非 3:2 / 2:3 / 3:4），同步更新 `test/share_swipe_test.dart` 的分辨率断言。
2. 运行测试：
   ```bash
   flutter test test/share_swipe_test.dart test/share_live_photo_test.dart test/polaroid_caption_test.dart test/holiday_test.dart test/file_length_test.dart
   ```
