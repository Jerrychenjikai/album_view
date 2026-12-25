# 新增节日开发指南

本指南总结了在 LightTable (`album_viewer`) 中新增一个节日（用于时间轴堆叠装饰、预览拍立得 30% 随机贴纸以及分享模板 100% 节日贴纸）所需的完整流程。

---

## 1. 准备节日贴纸素材 (`assets/holidays/`)

1. 为新节日准备 **3 张** 贴纸图片（默认 `stickerCount = 3`），命名遵循统一规范：
   - `assets/holidays/<assetPrefix>_1.png`
   - `assets/holidays/<assetPrefix>_2.png`
   - `assets/holidays/<assetPrefix>_3.png`
2. **素材规范**：
   - 格式：**透明背景 RGBA PNG**，边缘紧裁切（无多余透明留白）。
   - 尺寸：最长边约 **240–260 px**（与现有 `assets/holidays/*.png` 保持一致）。
   - 风格：粗暖深棕描边（约 `#2C1A10`）、柔和扁平/轻渐变卡通插画风，无投影、无文字，确保在浅色和深色背景上都清晰醒目。
3. `pubspec.yaml` 已包含整个 `assets/holidays/` 目录，**无需**单独添加文件路径。

---

## 2. 选择节日类型并在 `HolidayRegistry` 注册 (`lib/models/holiday.dart`)

在 `lib/models/holiday.dart` 的 `HolidayRegistry.holidays` 列表中按公历大致先后顺序新增条目。根据节日日期规则选择合适的子类：

- **固定公历日期**：`FixedDateHoliday`（如元旦 1/1、万圣节 10/31、平安夜 12/24、圣诞节 12/25、跨年夜 12/31）
  ```dart
  const FixedDateHoliday(
    id: 'christmas_eve',
    name: '平安夜',
    assetPrefix: 'christmas_eve',
    assetAliases: ['pinganye'],
    month: 12,
    day: 24,
  ),
  ```
- **固定农历日期**：`LunarHoliday`（如春节正月初一、元宵正月十五、端午五月初五、中秋八月十五）
- **二十四节气**：`SolarTermHoliday`（按太阳黄经 `longitudeDegrees` 计算，如春分 `0.0`、夏至 `90.0`、秋分 `180.0`、冬至 `270.0`）
- **特殊农历规则**：参考 `LunarNewYearEveHoliday`（除夕，大年初一前一天）继承 `Holiday` 实现 `matchesDate` 与 `overlapsRange`。

> **注意注册顺序**：`HolidayRegistry.findHolidayForRange` 会按 `holidays` 列表顺序返回第一个与时间区间重叠的节日；若两个节日日期相邻（如平安夜 12/24 与圣诞节 12/25），请确认在周视图等跨天区间下的优先顺序符合预期。

---

## 3. 自动生效的展示场景（通常无需额外改 UI 代码）

注册进 `HolidayRegistry.holidays` 后，以下场景会自动生效：

1. **时间轴 Batch 堆叠装饰**（`lib/ui/batch_stack.dart`）：当时间轴分辨率 ≤ 1 周且 batch 时间范围覆盖该节日时显示。
2. **相册预览拍立得贴纸**（`lib/ui/batch_preview.dart`）：命中该节日的照片以 30% 概率显示，且同一 batch 内若有节日照片至少保证 1 张显示。
3. **分享卡片模板贴纸**（`lib/share/share_card.dart`、`lib/share/share_print.dart`、`lib/share/share_live_layers.dart`）：命中该节日的照片 100% 显示（受「显示节日贴纸」设置开关控制），覆盖所有拍立得边框模板与无边框模板（含实况预览与原生实况导出）。

---

## 4. 补充测试并验证 (`test/holiday_test.dart`)

1. 在 `test/holiday_test.dart` 中补充：
   - `HolidayRegistry.findHolidayForDate(...)` 命中该节日的日期断言（含 `id` 与 `name`）。
   - 将新节日 `id` 加入贴纸路径/变体测试列表，验证 `variantForSeed` 与 `assets/holidays/<prefix>_[123].png` 路径正确。
   - 若涉及相邻节日或跨年/农历边界，补充 `overlapsRange` 边界断言。
2. 运行测试：
   ```bash
   flutter test test/holiday_test.dart test/file_length_test.dart
   ```
