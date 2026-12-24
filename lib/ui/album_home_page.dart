import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../loaders/image_loader.dart';
import '../models/media_asset.dart';
import '../models/media_batch.dart';
import '../share/share_card.dart';
import '../state/album_controller.dart';
import '../theme/app_theme.dart';
import '../timeline/timeline_metrics.dart';
import 'batch_preview.dart';
import 'share_sheet.dart';
import 'timeline_board.dart';

class AlbumHomePage extends StatefulWidget {
  final AlbumController controller;

  const AlbumHomePage({super.key, required this.controller});

  @override
  State<AlbumHomePage> createState() => _AlbumHomePageState();
}

class _AlbumHomePageState extends State<AlbumHomePage> {
  AlbumController get controller => widget.controller;
  double _track = 640;
  List<MediaBatch>? _cachedBatches;
  (int, QuickRange, MediaKind?, double, double, int)? _layoutKey;

  bool _picking = false;
  bool _shareArmed = false;
  MediaBatch? _shareBatch;
  Offset? _shareOrigin;

  @override
  void initState() {
    super.initState();
    controller.addListener(_onChange);
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bootMac());
    } else {
      controller.reload();
    }
  }

  @override
  void dispose() {
    controller.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  /// While a zoom gesture is in progress the groupings stay put, so don't
  /// rebuild every stack on each wheel tick. Progress ticks that don't add
  /// photos reuse the same arrangement too.
  List<MediaBatch> _layout(double track) {
    if (controller.zooming && _cachedBatches != null) return _cachedBatches!;
    final key = (
      identityHashCode(controller.master),
      controller.quickRange,
      controller.kind,
      controller.viewport.pixelsPerDay,
      track,
      controller.coverRevision,
    );
    final cached = _cachedBatches;
    if (cached != null && _layoutKey == key) return cached;
    final next = controller.layout(track);
    _layoutKey = key;
    _cachedBatches = next;
    return next;
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.minus): () => _zoom(1 / 1.18),
        const SingleActivator(LogicalKeyboardKey.equal): () => _zoom(1.18),
        const SingleActivator(LogicalKeyboardKey.numpadAdd): () => _zoom(1.18),
        const SingleActivator(LogicalKeyboardKey.numpadSubtract): () => _zoom(1 / 1.18),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            controller.panBy(-120, viewWidth: MediaQuery.sizeOf(context).width),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            controller.panBy(120, viewWidth: MediaQuery.sizeOf(context).width),
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_shareBatch != null) {
            setState(() {
              _shareBatch = null;
              _shareOrigin = null;
            });
          } else if (_shareArmed) {
            setState(() => _shareArmed = false);
          } else if (controller.previewItems.isNotEmpty) {
            controller.closePreview();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: Stack(
            children: [
              Column(
                children: [
                  _Toolbar(
                    controller: controller,
                    track: _track,
                    onFolder: _editFolder,
                    shareArmed: _shareArmed,
                    onShare: _onPhone ? _toggleShare : null,
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, boardConstraints) {
                        final safeBottom = MediaQuery.paddingOf(context).bottom;
                        final track = (boardConstraints.maxHeight - safeBottom - TimelineMetrics.rulerHeight - 16)
                            .clamp(1.0, 10000.0)
                            .toDouble();
                        if ((track - _track).abs() > 1) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted && (_track - track).abs() > 1) setState(() => _track = track);
                          });
                        }
                        final batches = _layout(track);
                        return TimelineBoard(
                          controller: controller,
                          trackHeight: track,
                          viewWidth: boardConstraints.maxWidth,
                          batches: batches,
                          shareArmed: _shareArmed,
                          onShareBatch: _tryShare,
                        );
                      },
                    ),
                  ),
                ],
              ),
              if (controller.previewItems.isNotEmpty)
                Positioned.fill(
                  child: BatchPreview(
                    items: controller.previewItems,
                    rows: TimelineMetrics.laneCount(_track),
                    resolution: controller.resolutionFor(_track),
                    originGlobal: controller.previewOrigin,
                    onClose: controller.closePreview,
                    locateLabel: _onPhone
                        ? AppLocalizations.of(context).locateInAlbum
                        : AppLocalizations.of(context).locateInFolder,
                    resolveOriginal: controller.loader.materializeOriginal,
                    checkLivePhoto: _onPhone ? controller.loader.isLivePhoto : null,
                    resolveLivePhotoVideo: _onPhone ? controller.loader.materializeLivePhotoVideo : null,
                    onReveal: _revealAsset,
                    onFocusPage: controller.prioritizeThumbs,
                  ),
                ),
              if (_onPhone && _shareBatch != null)
                Positioned.fill(
                  child: ShareSheet(
                    items: _shareItems(),
                    originGlobal: _shareOrigin,
                    onNeedThumbs: controller.prioritizeThumbs,
                    resolveOriginal: controller.loader.materializeOriginal,
                    checkLivePhoto: controller.loader.isLivePhoto,
                    resolveLivePhotoVideo: controller.loader.materializeLivePhotoVideo,
                    onClose: () => setState(() {
                      _shareBatch = null;
                      _shareOrigin = null;
                    }),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool get _onPhone =>
      defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;

  Future<void> _revealAsset(MediaAsset asset) async {
    try {
      await controller.loader.reveal(asset);
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final text = error is LibraryException ? error.localized(l10n) : l10n.cannotOpenPhoto;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  void _zoom(double factor) {
    final width = MediaQuery.sizeOf(context).width;
    controller.zoomAt(focalScreenX: width / 2, factor: factor, viewWidth: width);
  }

  void _toggleShare() {
    setState(() {
      _shareArmed = !_shareArmed;
      if (!_shareArmed) {
        _shareBatch = null;
        _shareOrigin = null;
      }
    });
  }

  void _tryShare(MediaBatch batch, Offset? origin) {
    final l10n = AppLocalizations.of(context);
    if (batch.items.length > sharePhotoLimit) {
      _toast(l10n.shareLimitExceeded);
      return;
    }
    if (!batch.items.any((item) => item.kind == MediaKind.image)) {
      _toast(l10n.shareNoPhotos);
      return;
    }
    setState(() {
      _shareBatch = batch;
      _shareOrigin = origin;
    });
    final photos = [for (final item in batch.items) if (item.kind == MediaKind.image) item];
    controller.prioritizeThumbs(photos.take(8).toList());
  }

  List<MediaAsset> _shareItems() {
    final batch = _shareBatch;
    if (batch == null) return const [];
    final byId = {for (final asset in controller.master) asset.id: asset};
    return [for (final item in batch.items) byId[item.id] ?? item];
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(behavior: SnackBarBehavior.floating, content: Text(text)),
    );
  }

  Future<void> _bootMac() async {
    if (!mounted) return;
    final stored = await controller.loader.storedImagePath();
    if (!mounted) return;
    if (stored == null || stored.isEmpty) {
      await _pickMacFolder();
      return;
    }
    await controller.reload();
  }

  Future<void> _pickMacFolder() async {
    if (_picking) return;
    _picking = true;
    try {
      final stored = await controller.loader.storedImagePath();
      final initial = stored != null && stored.startsWith('/') ? stored : null;
      final picked = await getDirectoryPath(
        initialDirectory: initial,
        confirmButtonText: mounted ? AppLocalizations.of(context).choose : 'Choose',
      );
      if (!mounted) return;
      if (picked == null || picked.trim().isEmpty) {
        if (controller.master.isEmpty && !controller.loading) {
          await controller.reload();
        }
        return;
      }
      await controller.setFolder(picked.trim());
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      if (error is LibraryException) {
        controller.rawError = error;
        controller.error = error.localized(l10n);
      } else {
        controller.rawError = null;
        controller.error = l10n.cannotOpenFolderPicker;
      }
      setState(() {});
    } finally {
      _picking = false;
    }
  }

  Future<void> _editFolder() async {
    final mobile = defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;
    if (mobile || !controller.loader.canConfigureFolder) return;
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      await _pickMacFolder();
      return;
    }
    final stored = await controller.loader.storedImagePath();
    if (!mounted) return;
    final field = TextEditingController(text: stored ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          backgroundColor: DeskColors.raised,
          title: Text(l10n.folderDialogTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.folderDialogBody,
                style: const TextStyle(color: DeskColors.muted, fontSize: 13, height: 1.45),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: field,
                autofocus: true,
                style: const TextStyle(color: DeskColors.paper),
                decoration: const InputDecoration(
                  hintText: r'D:\Photos',
                  hintStyle: TextStyle(color: DeskColors.muted),
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: DeskColors.line)),
                  focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: DeskColors.amber)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
            TextButton(
              onPressed: () => Navigator.pop(context, field.text),
              child: Text(l10n.save),
            ),
          ],
        );
      },
    );
    field.dispose();
    if (result == null) return;
    await controller.setFolder(result);
  }
}

class _Toolbar extends StatelessWidget {
  final AlbumController controller;
  final double track;
  final VoidCallback onFolder;
  final bool shareArmed;
  final VoidCallback? onShare;

  const _Toolbar({
    required this.controller,
    required this.track,
    required this.onFolder,
    required this.shareArmed,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final resolution = controller.resolutionFor(track);
    final mobile = defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;
    final allowFolder = controller.loader.canConfigureFolder && !mobile;
    final sourceText = controller.localizedSourceLabel(l10n);
    final errorText = controller.localizedError(l10n);
    final safe = MediaQuery.paddingOf(context);
    final horizontalPadding = EdgeInsets.only(left: 16 + safe.left, right: 8 + safe.right);
    return Container(
      padding: EdgeInsets.only(top: 8 + safe.top, bottom: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: DeskColors.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: horizontalPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(l10n.appTitle, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: 1.2)),
                    const Spacer(),
                    if (controller.limitsImportByDate) _ImportYearsMenu(controller: controller),
                    Text(resolution.localizedScaleLabel(l10n), style: const TextStyle(color: DeskColors.muted, fontSize: 13)),
                    const SizedBox(width: 4),
                    _IconButton(
                      tooltip: l10n.todayTooltip,
                      label: l10n.today,
                      onPressed: () => controller.revealToday(MediaQuery.sizeOf(context).width),
                    ),
                    if (allowFolder)
                      _IconButton(
                        tooltip: defaultTargetPlatform == TargetPlatform.macOS ? l10n.chooseFolderTooltip : l10n.photoFolderTooltip,
                        label: l10n.sourceLabel,
                        onPressed: onFolder,
                      ),
                    if (allowFolder)
                      _IconButton(
                        tooltip: l10n.updateTooltip,
                        label: l10n.updateLabel,
                        onPressed: () => controller.reload(refresh: true),
                      ),
                    if (!controller.loading && (errorText != null || controller.master.isEmpty))
                      _IconButton(tooltip: l10n.reloadTooltip, label: l10n.reloadLabel, onPressed: () => controller.reload()),
                    if (onShare != null && !shareArmed)
                      _IconButton(tooltip: l10n.shareTooltip, label: l10n.shareLabel, onPressed: onShare!),
                  ],
                ),
                if (onShare != null && shareArmed)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.tapBatchToShare, style: const TextStyle(color: DeskColors.amber, fontSize: 13)),
                        TextButton(
                          onPressed: onShare,
                          style: TextButton.styleFrom(
                            foregroundColor: DeskColors.paper,
                            minimumSize: const Size(44, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          child: Text(l10n.cancel),
                        ),
                      ],
                    ),
                  ),
                if (controller.loading)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: controller.scanFraction,
                            minHeight: 4,
                            color: DeskColors.amber,
                            backgroundColor: DeskColors.line,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          controller.localizedScanLabel(l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: DeskColors.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                if (!controller.loading && sourceText.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, right: 8),
                    child: Text(
                      sourceText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: DeskColors.muted, fontSize: 12),
                    ),
                  ),
                if (errorText != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 8),
                    child: Text(
                      errorText,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFFE07A62), fontSize: 12, height: 1.35),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: horizontalPadding,
            child: Row(
              children: [
                for (final range in QuickRange.values)
                  _Chip(
                    label: switch (range) {
                      QuickRange.all => l10n.rangeAll,
                      QuickRange.days7 => l10n.rangeDays7,
                      QuickRange.days30 => l10n.rangeDays30,
                      QuickRange.thisYear => l10n.rangeThisYear,
                    },
                    selected: controller.quickRange == range,
                    onTap: () => controller.setQuickRange(range),
                  ),
                _Chip(
                  label: l10n.kindPhotos,
                  selected: controller.kind == MediaKind.image,
                  onTap: () => controller.setKind(controller.kind == MediaKind.image ? null : MediaKind.image),
                ),
                _Chip(
                  label: l10n.kindVideos,
                  selected: controller.kind == MediaKind.video,
                  onTap: () => controller.setKind(controller.kind == MediaKind.video ? null : MediaKind.video),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ImportYearsMenu extends StatelessWidget {
  final AlbumController controller;

  const _ImportYearsMenu({required this.controller});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final years = controller.importYears;
    final label = years <= 0 ? l10n.importAllYears : l10n.importRecentYears(years);
    return PopupMenuButton<int>(
      tooltip: l10n.importYearsTooltip,
      initialValue: years,
      color: DeskColors.raised,
      onSelected: controller.setImportYears,
      itemBuilder: (context) => [
        for (final value in const [0, 1, 2, 3, 5])
          PopupMenuItem<int>(
            value: value,
            child: Text(value == 0 ? l10n.allYearsOption : l10n.recentYearsOption(value)),
          ),
        ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          label,
          style: TextStyle(
            color: years <= 0 ? DeskColors.paper : DeskColors.amber,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Chip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? DeskColors.amber : Colors.transparent,
        borderRadius: BorderRadius.circular(99),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(99),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: selected ? DeskColors.amber : DeskColors.line),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? DeskColors.ink : DeskColors.paper,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconButton extends StatelessWidget {
  final String label;
  final String tooltip;
  final VoidCallback onPressed;

  const _IconButton({required this.label, required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: DeskColors.paper,
          minimumSize: const Size(44, 40),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        child: Text(label),
      ),
    );
  }
}
