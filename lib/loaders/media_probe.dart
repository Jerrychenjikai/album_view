import 'dart:io';
import 'dart:typed_data';

import 'package:exif/exif.dart';

import '../models/media_asset.dart';
import 'probe/exif_parser.dart';
import 'probe/heif_probe.dart';
import 'probe/image_header_probe.dart';
import 'probe/isobmff_probe.dart';

export 'probe/exif_parser.dart' show parseDms, parseExifDate, parseGpsTags, parseLeadingNumber;

class ProbedMedia {
  final int? width;
  final int? height;
  final Duration? duration;
  final DateTime? capturedAt;
  final CameraInfo camera;
  final GpsInfo? gps;

  const ProbedMedia({
    this.width,
    this.height,
    this.duration,
    this.capturedAt,
    this.camera = CameraInfo.empty,
    this.gps,
  });

  static const empty = ProbedMedia();
}

const imageExtensions = <String>{
  '.jpg',
  '.jpeg',
  '.png',
  '.gif',
  '.webp',
  '.heic',
  '.heif',
  '.bmp',
  '.tif',
  '.tiff',
  '.dng',
};

const videoExtensions = <String>{
  '.mp4',
  '.mov',
  '.m4v',
  '.avi',
  '.mkv',
  '.webm',
  '.3gp',
};

MediaKind? kindForExtension(String extension) {
  final ext = extension.toLowerCase();
  if (imageExtensions.contains(ext)) return MediaKind.image;
  if (videoExtensions.contains(ext)) return MediaKind.video;
  return null;
}

String? mimeForExtension(String extension) {
  switch (extension.toLowerCase()) {
    case '.jpg':
    case '.jpeg':
      return 'image/jpeg';
    case '.png':
      return 'image/png';
    case '.gif':
      return 'image/gif';
    case '.webp':
      return 'image/webp';
    case '.heic':
      return 'image/heic';
    case '.heif':
      return 'image/heif';
    case '.bmp':
      return 'image/bmp';
    case '.tif':
    case '.tiff':
      return 'image/tiff';
    case '.dng':
      return 'image/x-adobe-dng';
    case '.mp4':
    case '.m4v':
      return 'video/mp4';
    case '.mov':
      return 'video/quicktime';
    case '.webm':
      return 'video/webm';
    case '.mkv':
      return 'video/x-matroska';
    case '.avi':
      return 'video/x-msvideo';
    case '.3gp':
      return 'video/3gpp';
    default:
      return null;
  }
}

/// Reads dimensions, duration and EXIF from [file], seeking directly to
/// container metadata when needed (e.g. HEIC EXIF stored past 2 MB, or large
/// ProRAW DNG files).
Future<ProbedMedia> probeFile(File file, String extension) async {
  final ext = extension.toLowerCase();
  if (ext == '.heic' || ext == '.heif') {
    return _probeHeifFileWithExif(file);
  }
  if (ext == '.dng' || ext == '.tif' || ext == '.tiff') {
    return _probeTiffFile(file, ext);
  }
  final header = await _readFileHead(file, 2 * 1024 * 1024);
  return probeHeader(header, ext);
}

Future<Uint8List> _readFileHead(File file, int maxBytes) async {
  final length = await file.length();
  final take = length < maxBytes ? length : maxBytes;
  if (take <= 0) return Uint8List(0);
  final raf = await file.open();
  try {
    return await raf.read(take);
  } finally {
    await raf.close();
  }
}

/// Reads dimensions, duration and EXIF from the leading bytes of a file.
/// [header] should be at least the first 64 KB; 2 MB covers typical EXIF.
Future<ProbedMedia> probeHeader(Uint8List header, String extension) async {
  final ext = extension.toLowerCase();
  final dims = sizeOfImageHeader(header, ext);
  var width = dims?.$1;
  var height = dims?.$2;
  Duration? duration;
  DateTime? capturedAt;
  var camera = CameraInfo.empty;
  GpsInfo? gps;

  if (ext == '.mp4' || ext == '.mov' || ext == '.m4v' || ext == '.3gp') {
    final video = probeIsoBmff(header);
    width ??= video.width;
    height ??= video.height;
    duration = video.duration;
    capturedAt = video.capturedAt;
  } else if (ext == '.heic' || ext == '.heif') {
    final heif = probeHeifBytes(header);
    width ??= heif.width;
    height ??= heif.height;
    if (heif.exifTiff != null) {
      final parsed = await readExifParsed(heif.exifTiff!);
      width ??= parsed.width;
      height ??= parsed.height;
      capturedAt ??= parsed.capturedAt;
      camera = parsed.camera;
      gps = parsed.gps;
    }
  } else if (ext == '.jpg' || ext == '.jpeg') {
    var parsed = await readExifParsed(header);
    if (parsed.isEmpty) {
      final tiff = extractJpegExifFromBytes(header);
      if (tiff != null) {
        parsed = await readExifParsed(tiff);
      }
    }
    width ??= parsed.width;
    height ??= parsed.height;
    capturedAt ??= parsed.capturedAt;
    camera = parsed.camera;
    gps = parsed.gps;
  } else if (ext == '.tif' || ext == '.tiff' || ext == '.dng' || ext == '.png' || ext == '.webp') {
    final parsed = await readExifParsed(header);
    width ??= parsed.width;
    height ??= parsed.height;
    capturedAt ??= parsed.capturedAt;
    camera = parsed.camera;
    gps = parsed.gps;
  }

  return ProbedMedia(
    width: width,
    height: height,
    duration: duration,
    capturedAt: capturedAt,
    camera: camera,
    gps: gps,
  );
}

Future<ProbedMedia> _probeHeifFileWithExif(File file) async {
  final heif = await probeHeifFile(file);
  var width = heif.width;
  var height = heif.height;
  DateTime? capturedAt;
  var camera = CameraInfo.empty;
  GpsInfo? gps;

  if (heif.exifTiff != null) {
    final parsed = await readExifParsed(heif.exifTiff!);
    width ??= parsed.width;
    height ??= parsed.height;
    capturedAt ??= parsed.capturedAt;
    camera = parsed.camera;
    gps = parsed.gps;
  }

  return ProbedMedia(
    width: width,
    height: height,
    capturedAt: capturedAt,
    camera: camera,
    gps: gps,
  );
}

Future<ProbedMedia> _probeTiffFile(File file, String ext) async {
  final head = await _readFileHead(file, 64 * 1024);
  final dims = sizeOfImageHeader(head, ext);
  var width = dims?.$1;
  var height = dims?.$2;
  DateTime? capturedAt;
  var camera = CameraInfo.empty;
  GpsInfo? gps;

  try {
    final tags = await readExifFromFile(file, strict: false, details: false);
    final parsed = exifFromTags(tags);
    width ??= parsed.width;
    height ??= parsed.height;
    capturedAt ??= parsed.capturedAt;
    camera = parsed.camera;
    gps = parsed.gps;
  } catch (_) {
    // Truncated or non-EXIF payloads still keep header dimensions.
  }

  return ProbedMedia(
    width: width,
    height: height,
    capturedAt: capturedAt,
    camera: camera,
    gps: gps,
  );
}
