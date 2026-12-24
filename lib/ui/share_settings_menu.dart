import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../share/share_card.dart';
import '../theme/app_theme.dart';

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
        ),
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
        ),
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
        ),
        const Divider(height: 8, thickness: 1, color: DeskColors.line),
        CheckboxMenuButton(
          value: showCity,
          closeOnActivate: false,
          style: itemStyle,
          onChanged: (value) => onShowCityChanged(value ?? !showCity),
          child: Text(
            l10n.shareShowCity,
            style: const TextStyle(color: DeskColors.paper, fontSize: 13),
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
