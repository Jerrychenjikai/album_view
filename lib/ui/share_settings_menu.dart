import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../share/share_card.dart';
import '../theme/app_theme.dart';
import 'share_color_picker.dart';

/// Custom template editing options displayed in `ShareSettingsMenu` when
/// editing or previewing a custom template.
class ShareCustomTemplateOptions {
  final CustomShareBorderStyle borderStyle;
  final Color borderColor;
  final List<Color> themeColors;
  final double blurStrength;
  final bool isLandscape;
  final CustomShareLayoutArrangement arrangement;
  final ValueChanged<CustomShareBorderStyle> onBorderStyleChanged;
  final ValueChanged<Color> onBorderColorChanged;
  final ValueChanged<Color> onBorderColorChangeEnd;
  final ValueChanged<double> onBlurStrengthChanged;
  final ValueChanged<double> onBlurStrengthChangeEnd;
  final ValueChanged<CustomShareLayoutArrangement> onArrangementChanged;

  const ShareCustomTemplateOptions({
    required this.borderStyle,
    required this.borderColor,
    required this.themeColors,
    required this.blurStrength,
    required this.isLandscape,
    required this.arrangement,
    required this.onBorderStyleChanged,
    required this.onBorderColorChanged,
    required this.onBorderColorChangeEnd,
    required this.onBlurStrengthChanged,
    required this.onBlurStrengthChangeEnd,
    required this.onArrangementChanged,
  });
}

/// Per-photo Live Photo export settings displayed in `ShareSettingsMenu`.
class ShareLivePhotoOption {
  final String assetId;
  /// 1-based selection index (1, 2, or 3) matching the thumbnail strip badge.
  final int order;
  final bool enabled;
  final bool includeAudio;

  const ShareLivePhotoOption({
    required this.assetId,
    required this.order,
    required this.enabled,
    required this.includeAudio,
  });
}

/// Top-bar dropdown menu for configuring Polaroid caption font, language,
/// date format, and per-photo Live Photo options in the share/export sheet.
class ShareSettingsMenu extends StatelessWidget {
  final ShareCaptionFont captionFont;
  final String captionLanguage;
  final ShareDateFormat dateFormat;
  final bool showCity;
  final bool showHolidayStickers;
  final List<ShareLivePhotoOption> livePhotoOptions;
  final ShareCustomTemplateOptions? customOptions;
  final bool compactButton;
  final ValueChanged<ShareCaptionFont> onCaptionFontChanged;
  final ValueChanged<String> onCaptionLanguageChanged;
  final ValueChanged<ShareDateFormat> onDateFormatChanged;
  final ValueChanged<bool> onShowCityChanged;
  final ValueChanged<bool> onShowHolidayStickersChanged;
  final void Function(String assetId, bool enabled) onLivePhotoEnabledChanged;
  final void Function(String assetId, bool includeAudio) onLivePhotoAudioChanged;

  const ShareSettingsMenu({
    super.key,
    required this.captionFont,
    required this.captionLanguage,
    required this.dateFormat,
    required this.showCity,
    required this.showHolidayStickers,
    this.livePhotoOptions = const [],
    this.customOptions,
    this.compactButton = false,
    required this.onCaptionFontChanged,
    required this.onCaptionLanguageChanged,
    required this.onDateFormatChanged,
    required this.onShowCityChanged,
    required this.onShowHolidayStickersChanged,
    required this.onLivePhotoEnabledChanged,
    required this.onLivePhotoAudioChanged,
  });

  static final DateTime _sampleDate = DateTime(2024, 6, 2);

  String _orderLabel(AppLocalizations l10n, ShareDateOrder order) => switch (order) {
        ShareDateOrder.mdy => l10n.shareDateOrderMdy,
        ShareDateOrder.dmy => l10n.shareDateOrderDmy,
        ShareDateOrder.ymd => l10n.shareDateOrderYmd,
      };

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
      child: Text(
        title,
        style: const TextStyle(
          color: DeskColors.muted,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isEnglish = captionLanguage != 'zh';
    final custom = customOptions;
    final polaroidEnabled = custom?.borderStyle.isPolaroid ?? true;
    final borderColorEnabled = custom != null && custom.borderStyle != CustomShareBorderStyle.none;
    final disabledPaper = DeskColors.muted.withValues(alpha: 0.45);
    final menuStyle = MenuStyle(
      backgroundColor: const WidgetStatePropertyAll(DeskColors.raised),
      side: const WidgetStatePropertyAll(BorderSide(color: DeskColors.line)),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
    );
    const itemStyle = ButtonStyle(
      foregroundColor: WidgetStatePropertyAll(DeskColors.paper),
      iconColor: WidgetStatePropertyAll(DeskColors.muted),
    );

    return MenuAnchor(
      style: menuStyle,
      menuChildren: [
        if (custom != null) ...[
          SubmenuButton(
            menuStyle: menuStyle,
            style: itemStyle,
            menuChildren: [
              for (final style in CustomShareBorderStyle.values)
                MenuItemButton(
                  style: itemStyle,
                  closeOnActivate: false,
                  onPressed: () => custom.onBorderStyleChanged(style),
                  child: Text(
                    style.localizedLabel(l10n),
                    style: TextStyle(
                      color: custom.borderStyle == style ? DeskColors.amber : DeskColors.paper,
                      fontWeight: custom.borderStyle == style ? FontWeight.w600 : FontWeight.w400,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
            child: Text(
              l10n.shareBorderStyle,
              style: const TextStyle(color: DeskColors.paper, fontSize: 13),
            ),
          ),
          if (borderColorEnabled)
            SubmenuButton(
              menuStyle: menuStyle,
              style: itemStyle,
              menuChildren: [
                ShareBorderColorPicker(
                  color: custom.borderColor,
                  themeColors: custom.themeColors,
                  onColorChanged: custom.onBorderColorChanged,
                  onColorChangeEnd: custom.onBorderColorChangeEnd,
                ),
              ],
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: custom.borderColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: DeskColors.line, width: 1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l10n.shareBorderColor,
                    style: const TextStyle(color: DeskColors.paper, fontSize: 13),
                  ),
                ],
              ),
            )
          else
            MenuItemButton(
              style: itemStyle,
              onPressed: null,
              child: Text(
                l10n.shareBorderColor,
                style: TextStyle(color: disabledPaper, fontSize: 13),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
            child: SizedBox(
              width: 216,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.shareBlurBackground,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: DeskColors.paper, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(custom.blurStrength * 100).round()}%',
                        style: const TextStyle(color: DeskColors.muted, fontSize: 11),
                      ),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: DeskColors.amber,
                      inactiveTrackColor: DeskColors.line,
                      thumbColor: DeskColors.amber,
                      overlayColor: DeskColors.amber.withValues(alpha: 0.18),
                      trackHeight: 2.5,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 13),
                    ),
                    child: Slider(
                      key: const ValueKey('share-blur-slider'),
                      value: custom.blurStrength.clamp(0.0, 1.0),
                      min: 0.0,
                      max: 1.0,
                      onChanged: custom.onBlurStrengthChanged,
                      onChangeEnd: custom.onBlurStrengthChangeEnd,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SubmenuButton(
            menuStyle: menuStyle,
            style: itemStyle,
            menuChildren: [
              for (final option in CustomShareLayoutArrangement.optionsFor(isLandscape: custom.isLandscape))
                MenuItemButton(
                  style: itemStyle,
                  closeOnActivate: false,
                  onPressed: () => custom.onArrangementChanged(option),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: custom.arrangement == option ? DeskColors.amber : Colors.transparent,
                            width: 1.2,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          option.iconAsset,
                          width: 26,
                          height: 26,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const SizedBox(width: 26, height: 26),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        option.localizedLabel(l10n),
                        style: TextStyle(
                          color: custom.arrangement == option ? DeskColors.amber : DeskColors.paper,
                          fontWeight: custom.arrangement == option ? FontWeight.w600 : FontWeight.w400,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            child: Text(
              l10n.shareLayoutArrangement,
              style: const TextStyle(color: DeskColors.paper, fontSize: 13),
            ),
          ),
          const Divider(height: 8, thickness: 1, color: DeskColors.line),
        ],
        if (polaroidEnabled)
          SubmenuButton(
            menuStyle: menuStyle,
            style: itemStyle,
            menuChildren: [
              for (final font in ShareCaptionFont.values)
                MenuItemButton(
                  style: itemStyle,
                  leadingIcon: Icon(
                    Icons.check,
                    size: 16,
                    color: captionFont == font ? DeskColors.amber : Colors.transparent,
                  ),
                  onPressed: () => onCaptionFontChanged(font),
                  child: Text(
                    font.localizedLabel(l10n),
                    style: TextStyle(
                      color: captionFont == font ? DeskColors.amber : DeskColors.paper,
                      fontFamily: font.fontFamily,
                      fontSize: font == ShareCaptionFont.standard ? 13 : 15,
                    ),
                  ),
                ),
            ],
            child: Text(
              l10n.shareSettingsFont,
              style: const TextStyle(color: DeskColors.paper, fontSize: 13),
            ),
          )
        else
          MenuItemButton(
            style: itemStyle,
            onPressed: null,
            child: Text(
              l10n.shareSettingsFont,
              style: TextStyle(color: disabledPaper, fontSize: 13),
            ),
          ),
        if (polaroidEnabled)
          SubmenuButton(
            menuStyle: menuStyle,
            style: itemStyle,
            menuChildren: [
              for (final entry in [('zh', l10n.shareLanguageZh), ('en', l10n.shareLanguageEn)])
                MenuItemButton(
                  style: itemStyle,
                  leadingIcon: Icon(
                    Icons.check,
                    size: 16,
                    color: captionLanguage == entry.$1 ? DeskColors.amber : Colors.transparent,
                  ),
                  onPressed: () => onCaptionLanguageChanged(entry.$1),
                  child: Text(
                    entry.$2,
                    style: TextStyle(
                      color: captionLanguage == entry.$1 ? DeskColors.amber : DeskColors.paper,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
            child: Text(
              l10n.shareSettingsLanguage,
              style: const TextStyle(color: DeskColors.paper, fontSize: 13),
            ),
          )
        else
          MenuItemButton(
            style: itemStyle,
            onPressed: null,
            child: Text(
              l10n.shareSettingsLanguage,
              style: TextStyle(color: disabledPaper, fontSize: 13),
            ),
          ),
        if (polaroidEnabled)
          SubmenuButton(
            menuStyle: menuStyle,
            style: itemStyle,
            menuChildren: [
              _sectionHeader(l10n.shareDateSeparator),
              for (final separator in ShareDateSeparator.values)
                MenuItemButton(
                  style: itemStyle,
                  closeOnActivate: false,
                  leadingIcon: Icon(
                    Icons.check,
                    size: 16,
                    color: dateFormat.separator == separator ? DeskColors.amber : Colors.transparent,
                  ),
                  onPressed: () => onDateFormatChanged(dateFormat.copyWith(separator: separator)),
                  child: Text(
                    sharePolaroidTimeLabel(
                      _sampleDate,
                      languageCode: captionLanguage,
                      dateFormat: dateFormat.copyWith(separator: separator),
                    ),
                    style: TextStyle(
                      color: dateFormat.separator == separator ? DeskColors.amber : DeskColors.paper,
                      fontSize: 13,
                    ),
                  ),
                ),
              if (isEnglish) ...[
                const Divider(height: 8, thickness: 1, color: DeskColors.line),
                _sectionHeader(l10n.shareDateOrder),
                for (final order in ShareDateOrder.values)
                  MenuItemButton(
                    style: itemStyle,
                    closeOnActivate: false,
                    leadingIcon: Icon(
                      Icons.check,
                      size: 16,
                      color: dateFormat.order == order ? DeskColors.amber : Colors.transparent,
                    ),
                    onPressed: () => onDateFormatChanged(dateFormat.copyWith(order: order)),
                    child: Text(
                      _orderLabel(l10n, order),
                      style: TextStyle(
                        color: dateFormat.order == order ? DeskColors.amber : DeskColors.paper,
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
              const Divider(height: 8, thickness: 1, color: DeskColors.line),
              CheckboxMenuButton(
                value: dateFormat.showYear,
                closeOnActivate: false,
                style: itemStyle,
                onChanged: (value) => onDateFormatChanged(
                  dateFormat.copyWith(showYear: value ?? !dateFormat.showYear),
                ),
                child: Text(
                  l10n.shareDateShowYear,
                  style: const TextStyle(color: DeskColors.paper, fontSize: 13),
                ),
              ),
            ],
            child: Text(
              l10n.shareSettingsDateFormat,
              style: const TextStyle(color: DeskColors.paper, fontSize: 13),
            ),
          )
        else
          MenuItemButton(
            style: itemStyle,
            onPressed: null,
            child: Text(
              l10n.shareSettingsDateFormat,
              style: TextStyle(color: disabledPaper, fontSize: 13),
            ),
          ),
        const Divider(height: 8, thickness: 1, color: DeskColors.line),
        CheckboxMenuButton(
          value: polaroidEnabled && showCity,
          closeOnActivate: false,
          style: itemStyle,
          onChanged: polaroidEnabled ? (value) => onShowCityChanged(value ?? !showCity) : null,
          child: Text(
            l10n.shareShowCity,
            style: TextStyle(color: polaroidEnabled ? DeskColors.paper : disabledPaper, fontSize: 13),
          ),
        ),
        CheckboxMenuButton(
          value: showHolidayStickers,
          closeOnActivate: false,
          style: itemStyle,
          onChanged: (value) => onShowHolidayStickersChanged(value ?? !showHolidayStickers),
          child: Text(
            l10n.shareShowHolidayStickers,
            style: const TextStyle(color: DeskColors.paper, fontSize: 13),
          ),
        ),
        if (livePhotoOptions.isNotEmpty) ...[
          const Divider(height: 8, thickness: 1, color: DeskColors.line),
          SubmenuButton(
            menuStyle: menuStyle,
            style: itemStyle,
            menuChildren: [
              for (var i = 0; i < livePhotoOptions.length; i++) ...[
                if (i > 0) const Divider(height: 8, thickness: 1, color: DeskColors.line),
                _sectionHeader(l10n.shareLivePhotoItem(livePhotoOptions[i].order)),
                CheckboxMenuButton(
                  value: livePhotoOptions[i].enabled,
                  closeOnActivate: false,
                  style: itemStyle,
                  onChanged: (value) => onLivePhotoEnabledChanged(
                    livePhotoOptions[i].assetId,
                    value ?? !livePhotoOptions[i].enabled,
                  ),
                  child: Text(
                    l10n.shareLiveIncludeMotion,
                    style: const TextStyle(color: DeskColors.paper, fontSize: 13),
                  ),
                ),
                CheckboxMenuButton(
                  value: livePhotoOptions[i].includeAudio,
                  closeOnActivate: false,
                  style: itemStyle,
                  onChanged: livePhotoOptions[i].enabled
                      ? (value) => onLivePhotoAudioChanged(
                            livePhotoOptions[i].assetId,
                            value ?? !livePhotoOptions[i].includeAudio,
                          )
                      : null,
                  child: Text(
                    l10n.shareLiveIncludeAudio,
                    style: TextStyle(
                      color: livePhotoOptions[i].enabled
                          ? DeskColors.paper
                          : DeskColors.muted.withValues(alpha: 0.45),
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
            child: Text(
              l10n.shareAsLivePhoto,
              style: const TextStyle(color: DeskColors.paper, fontSize: 13),
            ),
          ),
        ],
      ],
      builder: (context, controller, _) {
        return TextButton(
          onPressed: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.shareSettings, style: const TextStyle(color: DeskColors.paper)),
              const SizedBox(width: 2),
              const Icon(Icons.arrow_drop_down, size: 18, color: DeskColors.muted),
            ],
          ),
        );
      },
    );
  }
}
