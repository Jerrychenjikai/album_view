import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Color, Size;

import '../share/custom_share_palette.dart';
import '../share/share_card.dart';

/// Manages custom share template persistence and live editor draft state for
/// `ShareSheet`, keeping `share_sheet.dart` focused on layout & gestures.
class ShareCustomEditorController {
  static const String draftStyleId = '__custom_draft__';

  final CustomShareTemplateStore store;
  List<CustomShareTemplate> templates = [];
  bool creatingNew = false;
  String? editingId;
  CustomShareBorderStyle borderStyle = CustomShareBorderStyle.polaroid;
  Color borderColor = const Color(defaultCustomBorderColorValue);
  List<Color> themeColors = const [];
  double blurStrength = 0.0;
  bool blurScrubbing = false;
  Size canvasSize = const Size(3456.0, 2304.0);
  CustomShareLayoutArrangement arrangement = CustomShareLayoutArrangement.landscapeOverlap;
  Uint8List? draftBackgroundBytes;
  String? draftBackgroundAssetId;
  String? savedBackgroundAssetId;
  bool draftBackgroundIsFullRes = false;

  ShareCustomEditorController({CustomShareTemplateStore? store})
      : store = store ?? const CustomShareTemplateStore();

  bool get isLandscape => canvasSize.width >= canvasSize.height;

  List<ShareStyle> get customStyles => [for (final t in templates) t.toShareStyle()];

  List<ShareTemplateGroup> get groups => buildShareTemplateGroups(customStyles);

  int get customCategoryIndex =>
      groups.indexWhere((g) => g.category == ShareTemplateCategory.custom);

  CustomShareTemplate? findById(String? id) {
    if (id == null) return null;
    for (final t in templates) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> loadAll() async {
    templates = await store.loadAll();
  }

  void startNew() {
    creatingNew = true;
    editingId = null;
    borderStyle = CustomShareBorderStyle.polaroid;
    borderColor = const Color(defaultCustomBorderColorValue);
    themeColors = const [];
    blurStrength = 0.0;
    blurScrubbing = false;
    canvasSize = const Size(3456.0, 2304.0);
    arrangement = CustomShareLayoutArrangement.landscapeOverlap;
    draftBackgroundBytes = null;
    draftBackgroundAssetId = null;
    savedBackgroundAssetId = null;
    draftBackgroundIsFullRes = false;
    syncRuntimeSpec();
  }

  void loadExisting(CustomShareTemplate template) {
    creatingNew = false;
    editingId = template.id;
    borderStyle = template.borderStyle;
    borderColor = template.borderColor;
    themeColors = const [];
    blurStrength = template.blurStrength;
    blurScrubbing = false;
    canvasSize = Size(template.canvasWidth, template.canvasHeight);
    arrangement = template.arrangement;
    draftBackgroundBytes = null;
    draftBackgroundAssetId = null;
    savedBackgroundAssetId = null;
    draftBackgroundIsFullRes = false;
    syncRuntimeSpec();
  }

  Future<void> loadThemeColorsForExisting(CustomShareTemplate template) async {
    if (template.backgroundPath.isEmpty) return;
    final thumbPath = customBackgroundTierPath(template.backgroundPath, tier: 'thumb', blurred: false);
    final file = await File(thumbPath).exists() ? File(thumbPath) : File(template.backgroundPath);
    if (!await file.exists()) return;
    final bytes = await file.readAsBytes();
    if (editingId != template.id) return;
    themeColors = extractBackgroundThemeColors(bytes, count: 5);
  }

  void clearEditing() {
    creatingNew = false;
    editingId = null;
    blurScrubbing = false;
    themeColors = const [];
    draftBackgroundBytes = null;
    draftBackgroundAssetId = null;
    savedBackgroundAssetId = null;
    draftBackgroundIsFullRes = false;
    unregisterCustomShareTemplateSpec(draftStyleId);
  }

  /// Clears in-memory draft background state when the user deselects the
  /// background photo so the next selected photo starts fresh.
  void clearDraftBackground() {
    draftBackgroundAssetId = null;
    draftBackgroundBytes = null;
    draftBackgroundIsFullRes = false;
    themeColors = const [];
    syncRuntimeSpec();
  }

  /// Updates the draft background bytes & orientation from the 1st picked photo.
  Future<void> updateDraftBackground(
    String? assetId,
    Uint8List? bytes, {
    bool isFullRes = false,
    double? knownWidth,
    double? knownHeight,
  }) async {
    final changed = assetId != draftBackgroundAssetId;
    draftBackgroundAssetId = assetId;
    draftBackgroundBytes = bytes;
    if (changed) {
      draftBackgroundIsFullRes = isFullRes;
    } else if (isFullRes) {
      draftBackgroundIsFullRes = true;
    }
    if (bytes != null && bytes.isNotEmpty) {
      final Size nextSize;
      if (!isFullRes && knownWidth != null && knownWidth > 0 && knownHeight != null && knownHeight > 0) {
        const maxEdge = 3456.0;
        final scale = maxEdge / (knownWidth > knownHeight ? knownWidth : knownHeight);
        nextSize = Size((knownWidth * scale).roundToDouble(), (knownHeight * scale).roundToDouble());
      } else {
        nextSize = await customCanvasSizeFromImageBytes(bytes);
      }
      canvasSize = nextSize;
      if (arrangement.isLandscape != isLandscape) {
        arrangement = CustomShareLayoutArrangement.defaultFor(isLandscape: isLandscape);
      }
      if (changed || themeColors.isEmpty) {
        themeColors = extractBackgroundThemeColors(bytes, count: 5);
      }
    }
    syncRuntimeSpec();
  }

  void setBorderStyle(CustomShareBorderStyle value) {
    borderStyle = value;
    syncRuntimeSpec();
  }

  void setBorderColor(Color value) {
    borderColor = value;
    syncRuntimeSpec();
  }

  void setBlurStrength(double value, {required bool scrubbing}) {
    blurStrength = value.clamp(0.0, 1.0);
    blurScrubbing = scrubbing;
    syncRuntimeSpec();
  }

  void setArrangement(CustomShareLayoutArrangement value) {
    arrangement = value;
    syncRuntimeSpec();
  }

  ShareTemplateSpec? syncRuntimeSpec() {
    final existing = findById(editingId);
    if (creatingNew) {
      final hasMatchingSavedBg = existing != null &&
          existing.backgroundPath.isNotEmpty &&
          savedBackgroundAssetId != null &&
          savedBackgroundAssetId == draftBackgroundAssetId;
      final draft = CustomShareTemplate(
        id: draftStyleId,
        name: existing?.name ?? 'Custom',
        backgroundPath: hasMatchingSavedBg ? existing.backgroundPath : '',
        canvasWidth: canvasSize.width,
        canvasHeight: canvasSize.height,
        borderStyle: borderStyle,
        borderColorValue: borderColor.toARGB32(),
        blurStrength: blurStrength,
        arrangement: arrangement,
      );
      final spec = draft.toSpec(
        backgroundBytesOverride: hasMatchingSavedBg ? null : draftBackgroundBytes,
        bypassBlurCache: blurScrubbing,
      );
      registerCustomShareTemplateSpec(spec);
      return spec;
    }
    if (existing == null) return null;
    final updated = existing.copyWith(
      canvasWidth: canvasSize.width,
      canvasHeight: canvasSize.height,
      borderStyle: borderStyle,
      borderColorValue: borderColor.toARGB32(),
      blurStrength: blurStrength,
      arrangement: arrangement,
    );
    final spec = updated.toSpec(bypassBlurCache: blurScrubbing);
    registerCustomShareTemplateSpec(spec);
    return spec;
  }

  Future<void> _saveChain = Future.value();

  /// Auto-saves the current custom template (creating a new JSON entry +
  /// 3-tier sharp/blurred background caches on first save, or updating the
  /// existing entry in place). Serializes concurrent saves and assigns
  /// [editingId] synchronously so rapid taps never create duplicate entries.
  Future<CustomShareTemplate?> autoSaveCurrent({
    required String Function(int nextIndex) defaultNameBuilder,
    Uint8List? fullBackgroundBytes,
    String? backgroundAssetId,
    bool recacheBlur = false,
  }) async {
    final existing = findById(editingId);
    final bgBytes = fullBackgroundBytes ?? draftBackgroundBytes;
    if (existing == null && (bgBytes == null || bgBytes.isEmpty)) return null;
    if (fullBackgroundBytes != null && fullBackgroundBytes.isNotEmpty) {
      final exactSize = await customCanvasSizeFromImageBytes(fullBackgroundBytes);
      if (!creatingNew || backgroundAssetId == null || backgroundAssetId == draftBackgroundAssetId) {
        canvasSize = exactSize;
        if (arrangement.isLandscape != isLandscape) {
          arrangement = CustomShareLayoutArrangement.defaultFor(isLandscape: isLandscape);
        }
      }
    }
    final id = editingId ?? 'custom_${DateTime.now().microsecondsSinceEpoch}';
    final isFirstSave = editingId == null;
    editingId = id;
    final name = existing?.name ?? defaultNameBuilder(templates.length + 1);
    final toSave = CustomShareTemplate(
      id: id,
      name: name,
      backgroundPath: existing?.backgroundPath ?? '',
      canvasWidth: canvasSize.width,
      canvasHeight: canvasSize.height,
      borderStyle: borderStyle,
      borderColorValue: borderColor.toARGB32(),
      blurStrength: blurStrength,
      arrangement: arrangement,
    );
    final bytesToCache = isFirstSave ? bgBytes : fullBackgroundBytes;
    CustomShareTemplate? saved;
    final op = _saveChain.then((_) async {
      templates = await store.save(
        toSave,
        backgroundBytes: bytesToCache,
        recacheBlur: recacheBlur,
      );
      saved = findById(id) ?? toSave;
      if (editingId == id) {
        if (bytesToCache != null && backgroundAssetId != null) {
          savedBackgroundAssetId = backgroundAssetId;
        }
        syncRuntimeSpec();
      }
    });
    _saveChain = op.catchError((_) {});
    await op;
    return saved;
  }

  Future<void> deleteCurrent() async {
    final id = editingId;
    if (id == null) return;
    templates = await store.delete(id);
    clearEditing();
  }
}
