import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../models/media_asset.dart';
import '../share/share_card.dart';
import '../share/share_live_photo_composer.dart';
import '../theme/app_theme.dart';
import 'preview/image_preview_stage.dart';
import 'preview/preview_gesture_controller.dart';
import 'preview/share_live_photo_session.dart';
import 'preview/share_thumb_tile.dart';
import 'share_custom_editor_controller.dart';
import 'share_export_helper.dart';
import 'share_settings_menu.dart';
import 'share_sheet_chrome.dart';
import 'share_template_gallery.dart';
import 'video_playback.dart';

part 'share_sheet_render.dart';

class ShareSheet extends StatefulWidget {
  final List<MediaAsset> items;
  final Future<String?> Function(MediaAsset asset) resolveOriginal;
  final Future<bool> Function(MediaAsset asset)? checkLivePhoto;
  final Future<String?> Function(MediaAsset asset)? resolveLivePhotoVideo;
  final VideoPlayback Function()? videoPlaybackFactory;
  final Future<bool> Function({
    required String stillPath,
    required List<ShareLivePhotoSlotInput> slots,
    Rect? shareOrigin,
  })? onExportLivePhoto;
  final void Function(List<MediaAsset> assets) onNeedThumbs;
  final VoidCallback onClose;
  final Offset? originGlobal;
  final CustomShareTemplateStore? customTemplateStore;

  const ShareSheet({
    super.key,
    required this.items,
    required this.resolveOriginal,
    required this.onNeedThumbs,
    required this.onClose,
    this.checkLivePhoto,
    this.resolveLivePhotoVideo,
    this.videoPlaybackFactory,
    this.onExportLivePhoto,
    this.originGlobal,
    this.customTemplateStore,
  });

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> with TickerProviderStateMixin {
  final List<String> _picked = [];
  final GlobalKey _exportKey = GlobalKey();
  final GlobalKey _stageKey = GlobalKey();
  final GlobalKey _bodyKey = GlobalKey();
  final GlobalKey<ShareTemplateGalleryState> _galleryKey = GlobalKey<ShareTemplateGalleryState>();
  final Map<String, ({int gen, Uint8List bytes})> _thumbCards = {};
  final Map<String, ({int gen, Uint8List bytes})> _previewCards = {};
  final Map<String, ({int gen, Uint8List bytes})> _exportCards = {};
  final Map<String, ({int gen, int liveGen, ShareCardLayers layers})> _liveLayers = {};
  final Set<String> _thumbInFlight = {};
  final Set<String> _previewInFlight = {};
  final Set<String> _liveLayersInFlight = {};
  final Set<String> _visibleGalleryStyles = {};
  bool _galleryRenderScheduled = false;
  int? _activeCategoryIndex;
  int _styleIndexInCategory = 0;
  int _detailTicket = 0;
  bool _detailExiting = false;
  bool _confirmingDelete = false;
  int _customSaveTicket = 0;
  bool _liveScrubRendering = false;
  bool _liveScrubDirty = false;
  ShareCaptionFont _captionFont = ShareCaptionFont.standard;
  String? _captionLanguage;
  ShareDateFormat _dateFormat = const ShareDateFormat();
  bool _showCity = true;
  bool _showHolidayStickers = true;
  final Map<String, bool> _livePhotos = {};
  final Map<String, bool> _livePhotoEnabled = {};
  final Map<String, bool> _livePhotoAudio = {};
  final Set<String> _liveChecked = {};
  int _stickerRoll = 0;
  final math.Random _stickerRandom = math.Random();
  int _contentGen = 0;
  int _liveConfigGen = 0;
  int _previewTicket = 0;
  String _note = '';
  double _strip = 0;
  double _thumbStride = 66;
  double _maxStrip = 0;
  int _snapGen = 0;
  bool _exporting = false;
  bool _closing = false;
  final Set<String> _thumbAsked = {};
  late final AnimationController _spread;
  late final AnimationController _detailPop;
  late final PreviewGestureController _preview;
  late final ShareLivePhotoSession _liveSession;
  late final ShareCustomEditorController _custom;

  List<MediaAsset> get _images => widget.items.where((item) => item.kind == MediaKind.image).toList();

  List<MediaAsset> get _pickedAssets {
    final images = _images;
    final picked = <MediaAsset>[];
    for (final id in _picked) {
      for (final item in images) {
        if (item.id == id) {
          picked.add(item);
          break;
        }
      }
    }
    return picked;
  }

  List<MediaAsset> get _foregroundAssets {
    final picked = _pickedAssets;
    if (!_custom.creatingNew) return picked;
    return picked.length > 1 ? picked.sublist(1) : const [];
  }

  List<MediaAsset> get _pickedLiveAssets => [
        for (final asset in _foregroundAssets)
          if (_livePhotos[asset.id] == true && (_livePhotoEnabled[asset.id] ?? true)) asset,
      ];

  List<ShareLivePhotoOption> get _livePhotoOptions {
    final picked = _foregroundAssets;
    return [
      for (var i = 0; i < picked.length; i++)
        if (_livePhotos[picked[i].id] == true)
          ShareLivePhotoOption(
            assetId: picked[i].id,
            order: i + 1,
            enabled: _livePhotoEnabled[picked[i].id] ?? true,
            includeAudio: _livePhotoAudio[picked[i].id] ?? true,
          ),
    ];
  }

  bool get _liveShareActive => _pickedLiveAssets.isNotEmpty;

  List<ShareTemplateGroup> get _templateGroups => _custom.groups;

  bool get _inDetailPreview => _activeCategoryIndex != null || _custom.creatingNew;

  bool get _isCustomDetailMode =>
      _custom.creatingNew ||
      (_activeCategoryIndex != null &&
          _activeCategoryIndex! < _templateGroups.length &&
          _templateGroups[_activeCategoryIndex!].category == ShareTemplateCategory.custom);

  List<ShareStyle> get _activeCategoryStyles {
    if (_custom.creatingNew) {
      return const [ShareStyle(ShareCustomEditorController.draftStyleId, 'Custom', ShareTemplateCategory.custom)];
    }
    if (_activeCategoryIndex == null || _activeCategoryIndex! >= _templateGroups.length) return const [];
    return _templateGroups[_activeCategoryIndex!].styles;
  }

  ShareStyle? get _activeStyle {
    final styles = _activeCategoryStyles;
    if (!_inDetailPreview || styles.isEmpty) return null;
    return styles[_styleIndexInCategory.clamp(0, styles.length - 1)];
  }

  double get _detailProgress {
    if (!_inDetailPreview) return 0.0;
    final raw = _detailPop.value.clamp(0.0, 1.0);
    return _detailExiting ? Curves.easeInCubic.transform(raw) : Curves.easeOutCubic.transform(raw);
  }

  @override
  void initState() {
    super.initState();
    _spread = AnimationController(vsync: this, duration: const Duration(milliseconds: 560))
      ..addListener(() {
        if (mounted) setState(() {});
      });
    _detailPop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 320),
    )..addListener(() {
        if (mounted) setState(() {});
      });
    _preview = PreviewGestureController(vsync: this);
    _liveSession = ShareLivePhotoSession(
      resolveLivePhotoVideo: widget.resolveLivePhotoVideo,
      playbackFactory: widget.videoPlaybackFactory,
    )..addListener(() {
        if (mounted) setState(() {});
      });
    _custom = ShareCustomEditorController(store: widget.customTemplateStore);
    _custom.loadAll().then((_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isMobile) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _spread.value = 1;
      } else {
        _spread.animateTo(1, curve: Curves.easeOutCubic);
      }
      _invalidateAndRebuild();
    });
  }

  @override
  void dispose() {
    _custom.clearEditing();
    _liveSession.dispose();
    _spread.dispose();
    _detailPop.dispose();
    _preview.dispose();
    super.dispose();
  }

  bool get _isMobile =>
      defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;

  void _checkLivePhoto(MediaAsset asset) {
    final check = widget.checkLivePhoto;
    if (check == null || !_liveChecked.add(asset.id)) return;
    check(asset).then((isLive) {
      if (!mounted) return;
      if (_livePhotos[asset.id] != isLive) {
        setState(() => _livePhotos[asset.id] = isLive);
        if (isLive && (_livePhotoEnabled[asset.id] ?? true)) {
          _liveConfigGen++;
          _liveLayers.clear();
          final activeStyle = _activeStyle;
          if (activeStyle != null) {
            _ensureLiveLayers(activeStyle.id, _contentGen, _liveConfigGen);
          }
        }
      }
    });
  }

  Set<int> _liveIndicesFor(List<MediaAsset> picked) => {
        for (var i = 0; i < picked.length; i++)
          if (_livePhotos[picked[i].id] == true && (_livePhotoEnabled[picked[i].id] ?? true)) i,
      };

  @override
  void didUpdateWidget(ShareSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_picked.isEmpty) return;
    var changed = false;
    for (final id in _picked) {
      final before = _lookup(oldWidget.items, id);
      final after = _lookup(widget.items, id);
      if (before?.thumbnailPath != after?.thumbnailPath || before?.hasThumbnail != after?.hasThumbnail) {
        changed = true;
        break;
      }
    }
    if (changed) _invalidateAndRebuild();
  }

  MediaAsset? _lookup(List<MediaAsset> items, String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  void _askThumb(MediaAsset asset) {
    if (asset.hasThumbnail || _thumbAsked.contains(asset.id)) return;
    _thumbAsked.add(asset.id);
    widget.onNeedThumbs([asset]);
  }

  String get _effectiveCaptionLanguage =>
      _captionLanguage ?? (Localizations.maybeLocaleOf(context)?.languageCode == 'en' ? 'en' : 'zh');

  Future<ShareRenderPayload> _collectPayload({required bool useThumbnails}) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    return collectSharePayload(
      assets: _foregroundAssets,
      useThumbnails: useThumbnails,
      resolveOriginal: widget.resolveOriginal,
      onNeedThumb: _askThumb,
      watermark: l10n?.shareWatermark ?? 'LightTable',
      languageCode: _effectiveCaptionLanguage,
      captionFont: _captionFont,
      dateFormat: _dateFormat,
      showCity: _showCity,
      showHolidayStickers: _showHolidayStickers,
      stickerRoll: _stickerRoll,
    );
  }

  void _invalidateAndRebuild() {
    _contentGen++;
    if (_inDetailPreview) {
      _ensureStyleCards();
    } else {
      _ensureVisibleGalleryThumbs();
    }
  }

  void _onGalleryStyleVisibilityChanged(String styleId, bool visible) {
    if (visible) {
      if (_visibleGalleryStyles.add(styleId)) {
        _scheduleVisibleGalleryThumbs();
      }
    } else {
      _visibleGalleryStyles.remove(styleId);
    }
  }

  void _scheduleVisibleGalleryThumbs() {
    if (_galleryRenderScheduled || _inDetailPreview) return;
    _galleryRenderScheduled = true;
    scheduleMicrotask(() {
      _galleryRenderScheduled = false;
      if (!mounted || _inDetailPreview) return;
      _ensureVisibleGalleryThumbs();
    });
  }

  Future<void> _ensureVisibleGalleryThumbs() async {
    if (_inDetailPreview) return;
    final gen = _contentGen;
    final needed = [
      for (final styleId in _visibleGalleryStyles)
        if (_thumbCards[styleId]?.gen != gen && !_thumbInFlight.contains('$gen:$styleId'))
          styleId,
    ];
    if (needed.isEmpty) return;
    final thumbPayload = await _collectPayload(useThumbnails: true);
    if (!mounted || gen != _contentGen || _inDetailPreview) return;
    for (final styleId in needed) {
      if (!mounted || gen != _contentGen || _inDetailPreview) return;
      if (!_visibleGalleryStyles.contains(styleId)) continue;
      await _renderThumbnailForStyle(styleId, gen, thumbPayload);
    }
  }

  void _enterDetailPreview(int categoryIndex, int styleIndex) {
    _detailTicket++;
    _detailExiting = false;
    _liveSession.clear();
    _preview.resetAll();
    final group = _templateGroups[categoryIndex];
    if (group.category == ShareTemplateCategory.custom && styleIndex < group.styles.length) {
      final template = _custom.findById(group.styles[styleIndex].id);
      if (template != null) {
        _custom.loadExisting(template);
        _custom.loadThemeColorsForExisting(template).then((_) {
          if (mounted) setState(() {});
        });
      }
    } else {
      _custom.clearEditing();
    }
    setState(() {
      _activeCategoryIndex = categoryIndex;
      _styleIndexInCategory = styleIndex;
      _confirmingDelete = false;
      _note = '';
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _detailPop.value = 1;
    } else {
      _detailPop.forward(from: 0);
    }
    for (final asset in _foregroundAssets) {
      _checkLivePhoto(asset);
    }
    _ensureStyleCards();
  }

  void _enterNewCustomTemplate() {
    _detailTicket++;
    _detailExiting = false;
    _liveSession.clear();
    _preview.resetAll();
    _custom.startNew();
    setState(() {
      _activeCategoryIndex = _custom.customCategoryIndex;
      _styleIndexInCategory = 0;
      _confirmingDelete = false;
      _note = '';
    });
    if (MediaQuery.disableAnimationsOf(context)) {
      _detailPop.value = 1;
    } else {
      _detailPop.forward(from: 0);
    }
    for (final asset in _foregroundAssets) {
      _checkLivePhoto(asset);
    }
    _invalidateAndRebuild();
  }

  void _exitDetailPreview() {
    if (!_inDetailPreview || _detailExiting) return;
    final ticket = ++_detailTicket;
    final wasCreating = _custom.creatingNew;
    _liveSession.clear();
    _preview.clearActiveGestures();
    void finishExit() {
      _preview.resetAll();
      final wasAutoSavedNew = wasCreating && _custom.editingId != null;
      _custom.clearEditing();
      if (wasAutoSavedNew && _picked.isNotEmpty) {
        _picked.removeAt(0);
      }
      if (_picked.length > 3) _picked.removeRange(3, _picked.length);
      setState(() {
        _activeCategoryIndex = null;
        _detailExiting = false;
        _confirmingDelete = false;
        _note = '';
      });
      _scheduleVisibleGalleryThumbs();
    }
    if (MediaQuery.disableAnimationsOf(context) || wasCreating) {
      _detailPop.value = 0;
      finishExit();
      return;
    }
    final jumped = _activeCategoryIndex != null &&
        (_galleryKey.currentState?.ensureStyleVisible(_activeCategoryIndex!, _styleIndexInCategory) ?? false);
    setState(() {
      _detailExiting = true;
      _note = '';
    });
    void startReverse() {
      if (!mounted || ticket != _detailTicket) return;
      _detailPop.reverse().whenComplete(() {
        if (!mounted || ticket != _detailTicket) return;
        finishExit();
      });
    }
    if (jumped) {
      WidgetsBinding.instance.addPostFrameCallback((_) => startReverse());
    } else {
      startReverse();
    }
  }

  Future<void> _onDeleteCustomPressed() async {
    if (_custom.editingId == null) return;
    if (!_confirmingDelete) {
      setState(() => _confirmingDelete = true);
      return;
    }
    final deletingId = _custom.editingId!;
    await _custom.deleteCurrent();
    if (!mounted) return;
    _thumbCards.remove(deletingId);
    _previewCards.remove(deletingId);
    _exportCards.remove(deletingId);
    _detailPop.value = 0;
    _preview.resetAll();
    if (_picked.length > 3) _picked.removeRange(3, _picked.length);
    setState(() {
      _activeCategoryIndex = null;
      _detailExiting = false;
      _confirmingDelete = false;
      _note = '';
    });
    _scheduleVisibleGalleryThumbs();
  }

  void _toggle(MediaAsset asset) {
    _liveSession.clear();
    final maxPick = _custom.creatingNew ? 4 : 3;
    final prevBgId = _custom.creatingNew && _picked.isNotEmpty ? _picked.first : null;
    setState(() {
      _confirmingDelete = false;
      if (_picked.contains(asset.id)) {
        _picked.remove(asset.id);
        _note = '';
      } else if (_picked.length >= maxPick) {
        final l10n = AppLocalizations.of(context);
        _note = _custom.creatingNew ? l10n.shareMaxFour : l10n.shareMaxThree;
        return;
      } else {
        _picked.add(asset.id);
        _note = '';
      }
      if (_custom.creatingNew) {
        final nextBgId = _picked.isNotEmpty ? _picked.first : null;
        if (nextBgId != prevBgId) {
          _thumbCards.remove(ShareCustomEditorController.draftStyleId);
          _previewCards.remove(ShareCustomEditorController.draftStyleId);
          _exportCards.remove(ShareCustomEditorController.draftStyleId);
          _preview.resetAll();
          if (nextBgId == null) {
            _custom.clearDraftBackground();
          }
        }
      }
    });
    if (_inDetailPreview && _foregroundAssets.any((a) => a.id == asset.id)) {
      _checkLivePhoto(asset);
    }
    _invalidateAndRebuild();
  }

  void _stepStyle(int step) {
    if (_custom.creatingNew) return;
    final styles = _activeCategoryStyles;
    if (styles.isEmpty) return;
    final next = (_styleIndexInCategory + step).clamp(0, styles.length - 1);
    if (next == _styleIndexInCategory) return;
    _liveSession.clear();
    _preview.resetAll();
    if (_isCustomDetailMode) {
      final template = _custom.findById(styles[next].id);
      if (template != null) {
        _custom.loadExisting(template);
        _custom.loadThemeColorsForExisting(template).then((_) {
          if (mounted) setState(() {});
        });
      }
    }
    setState(() {
      _styleIndexInCategory = next;
      _confirmingDelete = false;
    });
    if (_activeCategoryIndex != null) {
      _galleryKey.currentState?.ensureStyleVisible(_activeCategoryIndex!, next);
    }
    _ensureStyleCards();
  }

  void _applySetting(VoidCallback mutate, SharePreviewUpdateMode mode) {
    setState(() {
      _confirmingDelete = false;
      mutate();
    });
    _requestPreviewUpdate(mode);
  }

  void _setCaptionFont(ShareCaptionFont font) {
    if (_captionFont == font) return;
    _applySetting(() => _captionFont = font, SharePreviewUpdateMode.full);
  }

  void _setCaptionLanguage(String languageCode) {
    if (_effectiveCaptionLanguage == languageCode) return;
    _applySetting(() => _captionLanguage = languageCode, SharePreviewUpdateMode.full);
  }

  void _setDateFormat(ShareDateFormat format) {
    if (_dateFormat == format) return;
    _applySetting(() => _dateFormat = format, SharePreviewUpdateMode.full);
  }

  void _setShowCity(bool value) {
    if (_showCity == value) return;
    _applySetting(() => _showCity = value, SharePreviewUpdateMode.full);
  }

  void _setShowHolidayStickers(bool value) {
    if (_showHolidayStickers == value) return;
    _applySetting(() {
      _showHolidayStickers = value;
      if (value) {
        var next = _stickerRandom.nextInt(1 << 30) + 1;
        if (next == _stickerRoll) next++;
        _stickerRoll = next;
      }
    }, SharePreviewUpdateMode.full);
  }

  void _setLivePhotoEnabled(String assetId, bool value) {
    if ((_livePhotoEnabled[assetId] ?? true) == value) return;
    _liveConfigGen++;
    _liveSession.clear();
    _liveLayers.clear();
    _applySetting(
      () => _livePhotoEnabled[assetId] = value,
      SharePreviewUpdateMode.liveLayersOnly,
    );
  }

  void _setLivePhotoAudio(String assetId, bool value) {
    if ((_livePhotoAudio[assetId] ?? true) == value) return;
    setState(() => _livePhotoAudio[assetId] = value);
    _liveSession.updateAudio(assetId, value);
  }

  void _onPreviewTap(Offset global, {required bool insideItem}) {
    if (_confirmingDelete) setState(() => _confirmingDelete = false);
    if (!insideItem || !_liveShareActive) return;
    _liveSession.togglePlayPause(_pickedLiveAssets, includeAudioById: _livePhotoAudio);
  }

  Widget _settingsMenu(BuildContext context) {
    return ShareSettingsMenu(
      captionFont: _captionFont,
      captionLanguage: _effectiveCaptionLanguage,
      dateFormat: _dateFormat,
      showCity: _showCity,
      showHolidayStickers: _showHolidayStickers,
      livePhotoOptions: _livePhotoOptions,
      customOptions: _isCustomDetailMode
          ? ShareCustomTemplateOptions(
              borderStyle: _custom.borderStyle,
              borderColor: _custom.borderColor,
              themeColors: _custom.themeColors,
              blurStrength: _custom.blurStrength,
              isLandscape: _custom.isLandscape,
              arrangement: _custom.arrangement,
              onBorderStyleChanged: (v) => _applySetting(
                () => _custom.setBorderStyle(v),
                SharePreviewUpdateMode.fullAndSaveCustom,
              ),
              onBorderColorChanged: (c) => _applySetting(
                () => _custom.setBorderColor(c),
                SharePreviewUpdateMode.lowResLive,
              ),
              onBorderColorChangeEnd: (c) => _applySetting(
                () => _custom.setBorderColor(c),
                SharePreviewUpdateMode.fullAndSaveCustom,
              ),
              onBlurStrengthChanged: (v) => _applySetting(
                () => _custom.setBlurStrength(v, scrubbing: true),
                SharePreviewUpdateMode.lowResLive,
              ),
              onBlurStrengthChangeEnd: (v) => _applySetting(
                () => _custom.setBlurStrength(v, scrubbing: false),
                SharePreviewUpdateMode.fullAndRecacheBlur,
              ),
              onArrangementChanged: (v) => _applySetting(
                () => _custom.setArrangement(v),
                SharePreviewUpdateMode.fullAndSaveCustom,
              ),
            )
          : null,
      onCaptionFontChanged: _setCaptionFont,
      onCaptionLanguageChanged: _setCaptionLanguage,
      onDateFormatChanged: _setDateFormat,
      onShowCityChanged: _setShowCity,
      onShowHolidayStickersChanged: _setShowHolidayStickers,
      onLivePhotoEnabledChanged: _setLivePhotoEnabled,
      onLivePhotoAudioChanged: _setLivePhotoAudio,
    );
  }

  Future<void> _requestClose() async {
    if (_closing) return;
    _liveSession.clear();
    _preview.clearActiveGestures();
    setState(() => _closing = true);
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (!reduce && _spread.value > 0.02) {
      await _spread.animateBack(0, duration: const Duration(milliseconds: 420), curve: Curves.easeIn);
    }
    if (mounted) widget.onClose();
  }

  Future<void> _export() async {
    final styleId = _activeStyle?.id;
    if (_exporting || styleId == null) return;
    if (_custom.creatingNew && _pickedAssets.isEmpty) {
      setState(() => _note = AppLocalizations.of(context).shareCustomNeedBackground);
      return;
    }
    _liveSession.pauseAll();
    final gen = _contentGen;
    setState(() => _exporting = true);
    try {
      if (_custom.creatingNew) {
        await _syncCustomDraftBackground(useThumbnails: false);
        if (!mounted) return;
      }
      final cached = _exportCards[styleId];
      var bytes = cached != null && cached.gen == gen ? cached.bytes : null;
      if (bytes == null || bytes.isEmpty) {
        final payload = await _collectPayload(useThumbnails: false);
        if (!mounted) return;
        bytes = await composeShareCard(
          payload.photos,
          styleId: styleId,
          watermark: payload.watermark,
          photoDates: payload.dates,
          photoLocations: payload.locations,
          photoSeeds: payload.seeds,
          languageCode: payload.languageCode,
          captionFont: payload.captionFont,
          dateFormat: payload.dateFormat,
          showHolidayStickers: payload.showHolidayStickers,
        );
        if (!mounted) return;
        if (gen == _contentGen) {
          _exportCards[styleId] = (gen: gen, bytes: bytes);
        }
      }
      if (bytes.isEmpty) return;
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'lighttable-share.jpg'));
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      final node = _exportKey.currentContext?.findRenderObject();
      final box = node is RenderBox && node.hasSize ? node : null;
      final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
      final l10n = AppLocalizations.of(context);
      if (_liveShareActive && widget.resolveLivePhotoVideo != null) {
        final picked = _foregroundAssets;
        final payload = await _collectPayload(useThumbnails: false);
        if (!mounted) return;
        final exportedLive = await exportShareLivePhoto(
          stillFile: file,
          stillBytes: bytes,
          styleId: styleId,
          pickedAssets: picked,
          liveIndices: _liveIndicesFor(picked),
          payload: payload,
          resolveLivePhotoVideo: widget.resolveLivePhotoVideo!,
          includeAudioById: _livePhotoAudio,
          origin: origin,
          fileName: l10n.shareFileName,
          subject: l10n.appTitle,
          customExporter: widget.onExportLivePhoto,
        );
        if (exportedLive || !mounted) return;
      }
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/jpeg', name: l10n.shareFileName)],
        subject: l10n.appTitle,
        sharePositionOrigin: origin,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _note = AppLocalizations.of(context).shareSystemFailed);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Offset _localOrigin(Size size) {
    final global = widget.originGlobal;
    final box = context.findRenderObject() as RenderBox?;
    if (global == null || box == null || !box.hasSize) {
      return Offset(size.width / 2, size.height / 2);
    }
    return box.globalToLocal(global);
  }

  Rect? _galleryCardRect(String styleId) {
    final bodyBox = _bodyKey.currentContext?.findRenderObject() as RenderBox?;
    return _galleryKey.currentState?.cardRectIn(bodyBox, styleId);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isMobile) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final categoryStyles = _activeCategoryStyles;
    final activeStyle = _activeStyle;
    final images = _images;
    final t = _spread.value.clamp(0.0, 1.0);
    final chrome = ((t - 0.08) / 0.45).clamp(0.0, 1.0);
    final previewOpacity = _closing ? t : chrome;
    final popT = _detailProgress;
    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final origin = _localOrigin(size);
          final padding = MediaQuery.paddingOf(context);
          const thumbW = 58.0;
          const thumbH = 76.0;
          const stride = 66.0;
          final maxStrip = (24 + images.length * stride - 8 - size.width).clamp(0.0, 100000.0);
          _thumbStride = stride;
          _maxStrip = maxStrip;
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: Opacity(
                    opacity: t,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: const ColoredBox(color: Color(0x8C1A1612)),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: _closing || chrome < 0.4,
                  child: SafeArea(
                    left: false,
                    right: false,
                    child: Column(
                      children: [
                        ShareSheetTopBar(
                          horizontalPadding: EdgeInsets.only(left: padding.left, right: padding.right),
                          chromeOpacity: chrome,
                          inDetailPreview: _inDetailPreview,
                          detailExiting: _detailExiting,
                          detailProgress: popT,
                          activeStyle: activeStyle,
                          styleIndexInCategory: _styleIndexInCategory,
                          categoryStyleCount: _custom.creatingNew ? 0 : categoryStyles.length,
                          exporting: _exporting,
                          isCustomMode: _isCustomDetailMode,
                          canDeleteCustom: _custom.editingId != null,
                          confirmingDelete: _confirmingDelete,
                          exportKey: _exportKey,
                          settingsMenu: _settingsMenu(context),
                          onCloseSheet: _requestClose,
                          onExitDetail: _exitDetailPreview,
                          onExport: _export,
                          onDeleteCustom: _onDeleteCustomPressed,
                        ),
                        Expanded(
                          child: Stack(
                            key: _bodyKey,
                            fit: StackFit.expand,
                            children: [
                              IgnorePointer(
                                ignoring: _inDetailPreview,
                                child: ListenableBuilder(
                                  listenable: _preview,
                                  builder: (context, child) => Opacity(
                                    opacity: (previewOpacity * (1 - popT * _preview.dismissFade))
                                        .clamp(0.0, 1.0)
                                        .toDouble(),
                                    child: child,
                                  ),
                                  child: ShareTemplateGallery(
                                    key: _galleryKey,
                                    groups: _templateGroups,
                                    thumbCards: _thumbCards,
                                    horizontalPadding: EdgeInsets.only(left: padding.left, right: padding.right),
                                    hiddenStyleId: _inDetailPreview && !_custom.creatingNew ? activeStyle?.id : null,
                                    onVisibleChanged: _onGalleryStyleVisibilityChanged,
                                    onSelectTemplate: _enterDetailPreview,
                                    onAddCustomTemplate: _enterNewCustomTemplate,
                                  ),
                                ),
                              ),
                              if (_inDetailPreview && activeStyle != null)
                                Opacity(
                                  opacity: previewOpacity,
                                  child: _custom.creatingNew && _pickedAssets.isEmpty
                                      ? Center(
                                          child: Text(
                                            l10n.shareCustomNeedBackground,
                                            style: const TextStyle(color: DeskColors.muted, fontSize: 14),
                                          ),
                                        )
                                      : ImagePreviewStage(
                                          key: _stageKey,
                                          controller: _preview,
                                          itemCount: categoryStyles.length,
                                          currentIndex: _styleIndexInCategory.clamp(0, categoryStyles.length - 1),
                                          onStep: _stepStyle,
                                          itemSizeBuilder: (viewport, index) =>
                                              fitPreviewAspect(viewport, categoryStyles[index].aspectRatio),
                                          transitionProgress: popT,
                                          originRect: _custom.creatingNew ? null : _galleryCardRect(activeStyle.id),
                                          enabled: !_closing && !_detailExiting && _detailPop.value > 0.95,
                                          enableHorizontalSwipe: !_custom.creatingNew,
                                          enableDismissSwipe: true,
                                          enableTrackpadDismiss: false,
                                          enableRightDragPan: false,
                                          clipBehavior: _closing || popT < 0.999 ? Clip.none : Clip.hardEdge,
                                          onDismiss: _exitDetailPreview,
                                          onTap: _onPreviewTap,
                                          itemBuilder: (context, index, {required isCurrent}) =>
                                              _previewCard(categoryStyles[index].id, isCurrent: isCurrent, popT: popT),
                                        ),
                                ),
                              ShareFloatingHint(
                                text: _note.isEmpty
                                    ? (_custom.creatingNew
                                        ? l10n.shareCustomHint
                                        : (_inDetailPreview ? l10n.shareHint : l10n.shareGalleryHint))
                                    : _note,
                                isWarning: _note.isNotEmpty,
                                opacity: previewOpacity,
                                horizontalPadding: EdgeInsets.only(left: padding.left, right: padding.right),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 96),
                      ],
                    ),
                  ),
                ),
              ),
              for (var index = 0; index < images.length; index++)
                () {
                  final pickOrder = _picked.indexOf(images[index].id);
                  final badgeLabel = _custom.creatingNew && pickOrder >= 0
                      ? (pickOrder == 0 ? l10n.shareBgBadge : '$pickOrder')
                      : null;
                  return ShareFlyingThumb(
                    asset: images[index],
                    index: index,
                    count: images.length,
                    origin: origin,
                    t: t,
                    size: size,
                    padding: padding,
                    thumbW: thumbW,
                    thumbH: thumbH,
                    stride: stride,
                    strip: _strip,
                    pickOrder: pickOrder,
                    badgeLabel: badgeLabel,
                    onToggle: () => _toggle(images[index]),
                    onDragDown: () => _snapGen += 1,
                    onDragDelta: (dx) => setState(() => _strip = (_strip - dx).clamp(0.0, maxStrip)),
                    onDragEnd: _snapStrip,
                    onNeedThumb: _askThumb,
                  );
                }(),
            ],
          );
        },
      ),
    );
  }

  Widget _previewCard(String styleId, {required bool isCurrent, required double popT}) {
    final cachedLive = _liveLayers[styleId];
    final itemKey = styleId == ShareCustomEditorController.draftStyleId
        ? '$styleId:${_custom.draftBackgroundAssetId ?? ''}'
        : styleId;
    return SharePreviewCard(
      styleId: styleId,
      itemKey: itemKey,
      isCurrent: isCurrent,
      popT: popT,
      thumbBytes: _thumbCards[styleId]?.bytes,
      previewBytes: _previewCards[styleId]?.bytes,
      liveShareActive: _liveShareActive,
      pickedAssets: _foregroundAssets,
      liveSession: _liveSession,
      liveLayers: (cachedLive != null && cachedLive.gen == _contentGen && cachedLive.liveGen == _liveConfigGen)
          ? cachedLive.layers
          : null,
    );
  }

  void _snapStrip() {
    final target = nearestSharePhotoEdge(_strip, _thumbStride, _maxStrip);
    if ((target - _strip).abs() < 0.5) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _strip = target);
      return;
    }
    final from = _strip;
    final gen = ++_snapGen;
    final start = DateTime.now();
    void tick() {
      if (!mounted || gen != _snapGen) return;
      final raw = (DateTime.now().difference(start).inMilliseconds / 180).clamp(0.0, 1.0);
      final eased = 1 - math.pow(1 - raw, 3).toDouble();
      setState(() => _strip = from + (target - from) * eased);
      if (raw < 1) Timer(const Duration(milliseconds: 16), tick);
    }
    tick();
  }
}
