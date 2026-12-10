import 'dart:math' as math;
import 'dart:typed_data';

import 'package:exif/exif.dart';

import '../../models/media_asset.dart';

class ExifParsed {
  final int? width;
  final int? height;
  final DateTime? capturedAt;
  final CameraInfo camera;
  final GpsInfo? gps;

  const ExifParsed({
    this.width,
    this.height,
    this.capturedAt,
    this.camera = CameraInfo.empty,
    this.gps,
  });

  bool get isEmpty =>
      width == null &&
      height == null &&
      capturedAt == null &&
      camera.isEmpty &&
      gps == null;
}

Future<ExifParsed> readExifParsed(Uint8List bytes) async {
  try {
    final tags = await readExifFromBytes(bytes, strict: false, details: false);
    if (tags.isEmpty) return const ExifParsed();
    return exifFromTags(tags);
  } catch (_) {
    return const ExifParsed();
  }
}

ExifParsed exifFromTags(Map<String, IfdTag> tags) {
  String? text(List<String> names) {
    final tag = _findTag(tags, names);
    final value = tag?.printable.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  double? number(List<String> names) {
    final value = text(names);
    if (value == null) return null;
    return parseLeadingNumber(value);
  }

  int? orientation;
  final orientationTag = _findTag(tags, const ['Image Orientation']);
  if (orientationTag != null) {
    final values = orientationTag.values;
    if (values is IfdInts && values.length > 0) {
      final raw = values.firstAsInt();
      if (raw >= 1 && raw <= 8) orientation = raw;
    } else {
      final parsed = parseLeadingNumber(orientationTag.printable.trim())?.round();
      if (parsed != null && parsed >= 1 && parsed <= 8) orientation = parsed;
    }
  }

  final captured = parseExifDate(
    text(const ['EXIF DateTimeOriginal', 'Image DateTime', 'EXIF DateTimeDigitized']),
  );
  final iso = number(const [
    'EXIF ISOSpeedRatings',
    'EXIF PhotographicSensitivity',
    'EXIF RecommendedExposureIndex',
  ])?.round();

  var aperture = number(const ['EXIF FNumber']);
  if (aperture == null) {
    final apexAperture = number(const ['EXIF ApertureValue']);
    if (apexAperture != null && apexAperture > 0 && apexAperture < 20) {
      aperture = math.pow(2.0, apexAperture / 2.0).toDouble();
    }
  }

  var exposureSeconds = number(const ['EXIF ExposureTime']);
  if (exposureSeconds == null) {
    final apexShutter = number(const ['EXIF ShutterSpeedValue']);
    if (apexShutter != null && apexShutter > -10 && apexShutter < 20) {
      exposureSeconds = math.pow(2.0, -apexShutter).toDouble();
    }
  }

  return ExifParsed(
    width: number(const ['EXIF ExifImageWidth', 'Image ImageWidth'])?.round(),
    height: number(const ['EXIF ExifImageLength', 'Image ImageLength'])?.round(),
    capturedAt: captured,
    camera: CameraInfo(
      make: text(const ['Image Make']),
      model: text(const ['Image Model']),
      lensMake: text(const ['EXIF LensMake']),
      lensModel: text(const ['EXIF LensModel']),
      focalLengthMm: number(const ['EXIF FocalLength']),
      focalLength35mm: number(const ['EXIF FocalLengthIn35mmFilm']),
      aperture: aperture,
      iso: iso,
      exposureSeconds: exposureSeconds,
      exifOrientation: orientation,
    ),
    gps: parseGpsTags(
      text(const ['GPS GPSLatitude']),
      text(const ['GPS GPSLatitudeRef']),
      text(const ['GPS GPSLongitude']),
      text(const ['GPS GPSLongitudeRef']),
      number(const ['GPS GPSAltitude']),
    ),
  );
}

IfdTag? _findTag(Map<String, IfdTag> tags, List<String> names) {
  if (tags.isEmpty) return null;
  final lower = <String, IfdTag>{};
  for (final entry in tags.entries) {
    lower[entry.key.toLowerCase()] = entry.value;
  }
  for (final name in names) {
    final found = lower[name.toLowerCase()];
    if (found != null) return found;
  }
  return null;
}

double? parseLeadingNumber(String printable) {
  final fraction = RegExp(r'([-+]?\d+(?:\.\d+)?)\s*/\s*([-+]?\d+(?:\.\d+)?)').firstMatch(printable);
  if (fraction != null) {
    final denominator = double.parse(fraction.group(2)!);
    if (denominator == 0) return null;
    return double.parse(fraction.group(1)!) / denominator;
  }
  final match = RegExp(r'[-+]?\d+(?:\.\d+)?').firstMatch(printable);
  if (match == null) return null;
  return double.parse(match.group(0)!);
}

DateTime? parseExifDate(String? printable) {
  if (printable == null) return null;
  final match = RegExp(r'(\d{4}):(\d{2}):(\d{2})[ T](\d{2}):(\d{2}):(\d{2})').firstMatch(printable);
  if (match == null) return null;
  final date = DateTime(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
    int.parse(match.group(4)!),
    int.parse(match.group(5)!),
    int.parse(match.group(6)!),
  );
  final latest = DateTime.now().add(const Duration(days: 2));
  if (date.year < 1975 || date.isAfter(latest)) return null;
  return date;
}

GpsInfo? parseGpsTags(
  String? latitude,
  String? latitudeRef,
  String? longitude,
  String? longitudeRef,
  double? altitude,
) {
  final lat = parseDms(latitude, latitudeRef);
  final lng = parseDms(longitude, longitudeRef);
  if (lat == null || lng == null) return null;
  if (lat.abs() > 90 || lng.abs() > 180) return null;
  if (lat == 0 && lng == 0) return null;
  return GpsInfo(latitude: lat, longitude: lng, altitude: altitude);
}

double? parseDms(String? printable, String? ref) {
  if (printable == null || printable.trim().isEmpty) return null;
  final pieces = printable.split(RegExp(r'[,;\[\]]')).map((part) => part.trim()).where((part) => part.isNotEmpty);
  final numbers = <double>[];
  for (final piece in pieces) {
    final value = parseLeadingNumber(piece);
    if (value != null) numbers.add(value);
  }
  if (numbers.isEmpty) {
    final value = parseLeadingNumber(printable);
    if (value == null) return null;
    numbers.add(value);
  }
  var degrees = numbers.first;
  if (numbers.length >= 3) {
    degrees = numbers[0] + numbers[1] / 60 + numbers[2] / 3600;
  } else if (numbers.length == 2) {
    degrees = numbers[0] + numbers[1] / 60;
  }
  final mark = (ref ?? '').trim().toUpperCase();
  if (mark.startsWith('S') || mark.startsWith('W')) degrees = -degrees.abs();
  return degrees;
}
