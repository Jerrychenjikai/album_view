part of 'share_sheet.dart';

/// Preview update modes exposed by [_ShareSheetState] so settings controls
/// (sliders, color wheel, toggles, submenus) are decoupled from rendering
/// and caching internals.
enum SharePreviewUpdateMode {
  /// Single-flight coalesced low-resolution (420px) refresh for continuous
  /// interactive scrubbing (e.g. blur slider or color wheel drag).
  lowResLive,

  /// Rebuilds only Live Photo overlay layers (keeps static thumbnail/preview intact).
  liveLayersOnly,

  /// Full refresh: updates thumbnail, medium (1728px) preview, and Live Photo
  /// layers when active.
  full,

  /// Persists custom template JSON changes, then performs a full refresh.
  fullAndSaveCustom,

  /// Persists custom template JSON and regenerates the 3-tier blurred
  /// background caches, then performs a full refresh.
  fullAndRecacheBlur,
}

/// Card thumbnail, preview, and Live Photo layer rendering helpers for
/// [_ShareSheetState].
extension _ShareSheetRender on _ShareSheetState {
  /// Unified entry point for any setting change (built-in or custom) to
  /// request a preview refresh.
  void _requestPreviewUpdate(SharePreviewUpdateMode mode) {
    switch (mode) {
      case SharePreviewUpdateMode.lowResLive:
        final activeId = _activeStyle?.id;
        if (activeId != null) _previewCards.remove(activeId);
        unawaited(_pumpLowResLiveRender());
      case SharePreviewUpdateMode.liveLayersOnly:
        if (_liveShareActive && _activeStyle != null) {
          unawaited(_ensureLiveLayers(_activeStyle!.id, _contentGen, _liveConfigGen));
        }
      case SharePreviewUpdateMode.full:
        _invalidateAndRebuild();
      case SharePreviewUpdateMode.fullAndSaveCustom:
        unawaited(_saveAndFullRefresh(recacheBlur: false));
      case SharePreviewUpdateMode.fullAndRecacheBlur:
        unawaited(_saveAndFullRefresh(recacheBlur: true));
    }
  }

  Future<void> _saveAndFullRefresh({required bool recacheBlur}) async {
    if (_isCustomDetailMode) {
      await _autoSaveCustomTemplate(backgroundChanged: false, recacheBlur: recacheBlur);
      if (!mounted || !_inDetailPreview) return;
    }
    _invalidateAndRebuild();
  }
  void _updateState(VoidCallback fn) {
    if (mounted) {
      // ignore: invalid_use_of_protected_member
      setState(fn);
    }
  }

  Future<void> _syncCustomDraftBackground({required bool useThumbnails}) async {
    if (!_custom.creatingNew) return;
    final picked = _pickedAssets;
    if (picked.isEmpty) {
      _custom.clearDraftBackground();
      return;
    }
    final bgAsset = picked.first;
    final bgChanged = bgAsset.id != _custom.draftBackgroundAssetId;
    final needFullUpgrade = !useThumbnails && !_custom.draftBackgroundIsFullRes;
    if (!bgChanged && !needFullUpgrade && _custom.savedBackgroundAssetId == bgAsset.id) return;
    final bytes = await loadShareAssetBytes(
      bgAsset,
      useThumbnails: useThumbnails,
      resolveOriginal: widget.resolveOriginal,
      onNeedThumb: _askThumb,
    );
    if (!mounted) return;
    // Guard against stale async read if user already picked a different background.
    if (_pickedAssets.isEmpty || _pickedAssets.first.id != bgAsset.id) return;
    await _custom.updateDraftBackground(
      bgAsset.id,
      bytes,
      isFullRes: !useThumbnails,
      knownWidth: bgAsset.width?.toDouble(),
      knownHeight: bgAsset.height?.toDouble(),
    );
    if (!mounted || _pickedAssets.isEmpty || _pickedAssets.first.id != bgAsset.id) return;
    _updateState(() {});
    if (bgChanged || _custom.savedBackgroundAssetId != bgAsset.id) {
      unawaited(
        _autoSaveCustomTemplate(
          backgroundChanged: true,
          backgroundAssetId: bgAsset.id,
          prefetchedFullBg: useThumbnails ? null : bytes,
        ),
      );
    }
  }

  Future<void> _autoSaveCustomTemplate({
    required bool backgroundChanged,
    bool recacheBlur = false,
    String? backgroundAssetId,
    Uint8List? prefetchedFullBg,
  }) async {
    if (!_isCustomDetailMode) return;
    final ticket = ++_customSaveTicket;
    Uint8List? fullBg = prefetchedFullBg;
    final targetBgId = backgroundAssetId ??
        (_custom.creatingNew && _pickedAssets.isNotEmpty ? _pickedAssets.first.id : null);
    if (backgroundChanged && _custom.creatingNew && fullBg == null) {
      if (_pickedAssets.isEmpty) return;
      final bgAsset = _pickedAssets.first;
      fullBg = await loadShareAssetBytes(
        bgAsset,
        useThumbnails: false,
        resolveOriginal: widget.resolveOriginal,
        onNeedThumb: _askThumb,
      );
      if (!mounted || ticket != _customSaveTicket) return;
      if (_pickedAssets.isEmpty || _pickedAssets.first.id != bgAsset.id) return;
    }
    final l10n = AppLocalizations.of(context);
    final saved = await _custom.autoSaveCurrent(
      defaultNameBuilder: (index) => l10n.shareCustomTemplateName(index),
      fullBackgroundBytes: fullBg,
      backgroundAssetId: targetBgId,
      recacheBlur: recacheBlur,
    );
    if (!mounted || saved == null) return;
    _thumbCards.remove(saved.id);
    _previewCards.remove(saved.id);
    _exportCards.remove(saved.id);
    _updateState(() {});
  }

  /// Single-flight coalesced low-res (420px) thumbnail rendering for any
  /// continuous interactive control (blur slider, color wheel, etc.): never
  /// starts a second render until the previous one completes, always catching
  /// up to the latest value.
  Future<void> _pumpLowResLiveRender() async {
    if (_liveScrubRendering) {
      _liveScrubDirty = true;
      return;
    }
    _liveScrubRendering = true;
    try {
      do {
        _liveScrubDirty = false;
        final activeId = _activeStyle?.id;
        if (activeId == null || !_inDetailPreview) break;
        if (_custom.creatingNew && _pickedAssets.isEmpty) break;
        final gen = ++_contentGen;
        final payload = await _collectPayload(useThumbnails: true);
        if (!mounted || !_inDetailPreview) break;
        final thumb = await composeShareCardThumbnail(
          payload.photos,
          styleId: activeId,
          watermark: payload.watermark,
          photoDates: payload.dates,
          photoLocations: payload.locations,
          photoSeeds: payload.seeds,
          languageCode: payload.languageCode,
          captionFont: payload.captionFont,
          dateFormat: payload.dateFormat,
          showHolidayStickers: payload.showHolidayStickers,
        );
        if (!mounted || !_inDetailPreview) break;
        _updateState(() {
          _thumbCards[activeId] = (gen: gen, bytes: thumb);
          _previewCards.remove(activeId);
        });
      } while (_liveScrubDirty && mounted && _inDetailPreview);
    } catch (_) {
    } finally {
      _liveScrubRendering = false;
    }
  }

  Future<void> _ensureLiveLayers(String styleId, int gen, int liveGen) async {
    if (!_liveShareActive) return;
    final cached = _liveLayers[styleId];
    if (cached != null && cached.gen == gen && cached.liveGen == liveGen) return;
    final key = '$gen:$liveGen:$styleId';
    if (_liveLayersInFlight.contains(key)) return;
    _liveLayersInFlight.add(key);
    try {
      final liveIndices = _liveIndicesFor(_foregroundAssets);
      if (liveIndices.isEmpty) return;
      final payload = await _collectPayload(useThumbnails: false);
      if (!mounted || gen != _contentGen || liveGen != _liveConfigGen) return;
      final layers = await composeShareCardLayers(
        payload.photos,
        livePhotoIndices: liveIndices,
        styleId: styleId,
        watermark: payload.watermark,
        photoDates: payload.dates,
        photoLocations: payload.locations,
        photoSeeds: payload.seeds,
        languageCode: payload.languageCode,
        captionFont: payload.captionFont,
        dateFormat: payload.dateFormat,
        showHolidayStickers: payload.showHolidayStickers,
        maxDimension: sharePreviewMaxDimension,
      );
      if (!mounted || gen != _contentGen || liveGen != _liveConfigGen) return;
      _updateState(() => _liveLayers[styleId] = (gen: gen, liveGen: liveGen, layers: layers));
    } catch (_) {
    } finally {
      _liveLayersInFlight.remove(key);
    }
  }

  Future<void> _renderThumbnailForStyle(
    String styleId,
    int gen,
    ShareRenderPayload payload,
  ) async {
    final flightKey = '$gen:$styleId';
    if (_thumbCards[styleId]?.gen == gen || _thumbInFlight.contains(flightKey)) return;
    _thumbInFlight.add(flightKey);
    try {
      final thumb = await composeShareCardThumbnail(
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
      if (!mounted || gen != _contentGen) return;
      _updateState(() {
        _thumbCards[styleId] = (gen: gen, bytes: thumb);
        if (_previewCards[styleId]?.gen != gen) {
          _previewCards.remove(styleId);
        }
      });
    } catch (_) {
      if (!mounted || gen != _contentGen) return;
      if (styleId == _activeStyle?.id && _previewCards[styleId] == null) {
        _updateState(() => _note = AppLocalizations.of(context).shareCardError);
      }
    } finally {
      _thumbInFlight.remove(flightKey);
    }
  }

  Future<Uint8List?> _renderPreviewForStyle(String styleId, int gen) async {
    final existing = _previewCards[styleId];
    if (existing != null && existing.gen == gen) return existing.bytes;
    final flightKey = '$gen:$styleId';
    if (_previewInFlight.contains(flightKey)) return null;
    _previewInFlight.add(flightKey);
    try {
      final payload = await _collectPayload(useThumbnails: false);
      if (!mounted || gen != _contentGen) return null;
      final preview = await composeShareCardPreview(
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
      if (!mounted || gen != _contentGen) return null;
      _updateState(() => _previewCards[styleId] = (gen: gen, bytes: preview));
      return preview;
    } catch (_) {
      if (!mounted || gen != _contentGen) return null;
      if (styleId == _activeStyle?.id) {
        _updateState(() => _note = AppLocalizations.of(context).shareCardError);
      }
      return null;
    } finally {
      _previewInFlight.remove(flightKey);
    }
  }

  Future<void> _ensureStyleCards() async {
    final styles = _activeCategoryStyles;
    if (styles.isEmpty) return;
    final gen = _contentGen;
    final previewTicket = ++_previewTicket;
    if (_custom.creatingNew) {
      if (_pickedAssets.isEmpty) return;
      await _syncCustomDraftBackground(useThumbnails: true);
      if (!mounted || gen != _contentGen || !_inDetailPreview) return;
    }
    final activeIndex = _styleIndexInCategory.clamp(0, styles.length - 1);
    final activeId = styles[activeIndex].id;
    final neighborIndices = <int>[
      if (activeIndex + 1 < styles.length) activeIndex + 1,
      if (activeIndex - 1 >= 0) activeIndex - 1,
    ];
    final needAnyThumb = _thumbCards[activeId]?.gen != gen ||
        neighborIndices.any((idx) => _thumbCards[styles[idx].id]?.gen != gen);
    if (needAnyThumb) {
      final thumbPayload = await _collectPayload(useThumbnails: true);
      if (!mounted || gen != _contentGen || !_inDetailPreview) return;
      await _renderThumbnailForStyle(activeId, gen, thumbPayload);
      if (!mounted || gen != _contentGen || !_inDetailPreview) return;
      for (final idx in neighborIndices) {
        await _renderThumbnailForStyle(styles[idx].id, gen, thumbPayload);
        if (!mounted || gen != _contentGen || !_inDetailPreview) return;
      }
    }
    if (!mounted || gen != _contentGen || previewTicket != _previewTicket || !_inDetailPreview) return;
    if (_custom.creatingNew) {
      await _syncCustomDraftBackground(useThumbnails: false);
      if (!mounted || gen != _contentGen || previewTicket != _previewTicket || !_inDetailPreview) return;
    }
    await _renderPreviewForStyle(activeId, gen);
    if (!mounted || gen != _contentGen || previewTicket != _previewTicket || !_inDetailPreview) return;
    if (_liveShareActive) {
      unawaited(_ensureLiveLayers(activeId, gen, _liveConfigGen));
    }
  }
}
