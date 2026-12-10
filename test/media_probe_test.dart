import 'dart:io';
import 'dart:typed_data';

import 'package:album_viewer/loaders/media_probe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('extracts iPhone HEIC camera, exposure, GPS, orientation, and largest ispe size', () async {
    final tiff = _buildSampleIphoneTiff();
    final heic = _buildHeic(
      majorBrand: 'heic',
      ispeSizes: const [(512, 512), (4032, 3024)],
      exifTiff: tiff,
      exifPrefix: [0x45, 0x78, 0x69, 0x66, 0x00, 0x00], // Exif\0\0
      mdatPaddingBeforeExif: 128,
    );

    final probed = await probeHeader(heic, '.HEIC');
    expect(probed.width, 4032);
    expect(probed.height, 3024);
    expect(probed.camera.make, 'Apple');
    expect(probed.camera.model, 'iPhone 15 Pro');
    expect(probed.camera.lensModel, 'iPhone 15 Pro back triple camera 6.765mm f/1.78');
    expect(probed.camera.focalLengthMm, closeTo(6.765, 0.001));
    expect(probed.camera.focalLength35mm, closeTo(24, 0.01));
    expect(probed.camera.aperture, closeTo(1.78, 0.01));
    expect(probed.camera.exposureSeconds, closeTo(1 / 120, 0.0001));
    expect(probed.camera.iso, 64);
    expect(probed.camera.exifOrientation, 6);
    expect(probed.capturedAt, DateTime(2025, 5, 1, 14, 23, 10));
    expect(probed.gps, isNotNull);
    expect(probed.gps!.latitude, closeTo(37.3346, 0.001));
    expect(probed.gps!.longitude, closeTo(-122.0090, 0.001));
  });

  test('probeFile extracts HEIC EXIF located past 2 MB inside mdat', () async {
    final tiff = _buildSampleIphoneTiff();
    final heic = _buildHeic(
      majorBrand: 'heic',
      ispeSizes: const [(4032, 3024)],
      exifTiff: tiff,
      exifPrefix: [0x45, 0x78, 0x69, 0x66, 0x00, 0x00],
      mdatPaddingBeforeExif: 2 * 1024 * 1024 + 4096,
    );

    final dir = await Directory.systemTemp.createTemp('album_viewer_heic_test_');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/IMG_0001.HEIC');
    await file.writeAsBytes(heic);

    final probed = await probeFile(file, '.HEIC');
    expect(probed.width, 4032);
    expect(probed.height, 3024);
    expect(probed.camera.model, 'iPhone 15 Pro');
    expect(probed.camera.aperture, closeTo(1.78, 0.01));
    expect(probed.camera.exposureSeconds, closeTo(1 / 120, 0.0001));
    expect(probed.camera.iso, 64);
  });

  test('probeFile extracts HEIF with mif1 brand, iinf v1, iloc construction_method=1 (idat), and 0-offset EXIF', () async {
    final tiff = _buildSampleIphoneTiff();
    final heif = _buildHeifWithIdat(majorBrand: 'mif1', exifTiff: tiff);

    final dir = await Directory.systemTemp.createTemp('album_viewer_heif_idat_');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/IMG_0002.heif');
    await file.writeAsBytes(heif);

    final probed = await probeFile(file, '.heif');
    expect(probed.width, 4032);
    expect(probed.height, 3024);
    expect(probed.camera.make, 'Apple');
    expect(probed.camera.model, 'iPhone 15 Pro');
    expect(probed.camera.aperture, closeTo(1.78, 0.01));
    expect(probed.camera.iso, 64);
  });

  test('probeFile extracts HEIC when meta box is placed after mdat', () async {
    final tiff = _buildSampleIphoneTiff();
    final heic = _buildHeic(
      majorBrand: 'heix',
      ispeSizes: const [(4032, 3024)],
      exifTiff: tiff,
      exifPrefix: [0x45, 0x78, 0x69, 0x66, 0x00, 0x00],
      mdatPaddingBeforeExif: 256,
      metaAfterMdat: true,
    );

    final dir = await Directory.systemTemp.createTemp('album_viewer_heic_after_');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/IMG_0003.heic');
    await file.writeAsBytes(heic);

    final probed = await probeFile(file, '.heic');
    expect(probed.camera.model, 'iPhone 15 Pro');
    expect(probed.camera.iso, 64);
    expect(probed.camera.exposureSeconds, closeTo(1 / 120, 0.0001));
  });

  test('probeFile extracts Apple ProRAW DNG exposure metadata', () async {
    final tiff = _buildSampleIphoneTiff();
    final dir = await Directory.systemTemp.createTemp('album_viewer_dng_test_');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/IMG_0004.DNG');
    await file.writeAsBytes(tiff);

    final probed = await probeFile(file, '.DNG');
    expect(probed.camera.make, 'Apple');
    expect(probed.camera.model, 'iPhone 15 Pro');
    expect(probed.camera.aperture, closeTo(1.78, 0.01));
    expect(probed.camera.exposureSeconds, closeTo(1 / 120, 0.0001));
    expect(probed.camera.iso, 64);
  });

  test('probeHeader extracts JPEG EXIF even after a large APP2 ICC profile (> 4 KB)', () async {
    final tiff = _buildSampleIphoneTiff();
    final iccPayload = List<int>.filled(6000, 0x42);
    final app2Length = iccPayload.length + 2;
    final app1Data = [...'Exif\x00\x00'.codeUnits, ...tiff];
    final app1Length = app1Data.length + 2;

    final jpeg = Uint8List.fromList([
      0xFF, 0xD8, // SOI
      0xFF, 0xE2, (app2Length >> 8) & 0xFF, app2Length & 0xFF, ...iccPayload,
      0xFF, 0xE1, (app1Length >> 8) & 0xFF, app1Length & 0xFF, ...app1Data,
      0xFF, 0xC0, 0x00, 0x0B, 0x08, 0x0B, 0xD0, 0x0F, 0xC0, 0x01, 0x01, 0x11, 0x00,
      0xFF, 0xD9, // EOI
    ]);

    final probed = await probeHeader(jpeg, '.jpg');
    expect(probed.camera.make, 'Apple');
    expect(probed.camera.model, 'iPhone 15 Pro');
    expect(probed.camera.aperture, closeTo(1.78, 0.01));
    expect(probed.camera.exposureSeconds, closeTo(1 / 120, 0.0001));
    expect(probed.camera.iso, 64);
    expect(probed.camera.exifOrientation, 6);
  });
}

List<int> _u16be(int v) => [(v >> 8) & 0xFF, v & 0xFF];
List<int> _u32be(int v) => [(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];

List<int> _box(String type, List<int> content) {
  final size = 8 + content.length;
  return [..._u32be(size), ...type.codeUnits, ...content];
}

Uint8List _buildHeic({
  required String majorBrand,
  required List<(int, int)> ispeSizes,
  required Uint8List exifTiff,
  required List<int> exifPrefix,
  required int mdatPaddingBeforeExif,
  bool metaAfterMdat = false,
}) {
  final ftyp = _box('ftyp', [
    ...majorBrand.codeUnits,
    ..._u32be(0),
    ...'mif1heic'.codeUnits,
  ]);

  final exifItemPayload = <int>[
    ..._u32be(exifPrefix.length),
    ...exifPrefix,
    ...exifTiff,
  ];

  List<int> buildMeta(int exifFileOffset) {
    final ipcoChildren = <int>[
      for (final (w, h) in ispeSizes)
        ..._box('ispe', [0, 0, 0, 0, ..._u32be(w), ..._u32be(h)]),
    ];
    final iprp = _box('iprp', _box('ipco', ipcoChildren));

    final infeImage = _box('infe', [
      2, 0, 0, 0, // version 2
      ..._u16be(1), // item_ID = 1
      ..._u16be(0), // protection
      ...'hvc1'.codeUnits,
      0, // item_name
    ]);
    final infeExif = _box('infe', [
      2, 0, 0, 0, // version 2
      ..._u16be(2), // item_ID = 2
      ..._u16be(0), // protection
      ...'Exif'.codeUnits,
      0, // item_name
    ]);
    final iinf = _box('iinf', [
      0, 0, 0, 0, // version 0
      ..._u16be(2), // entry_count
      ...infeImage,
      ...infeExif,
    ]);

    final iloc = _box('iloc', [
      0, 0, 0, 0, // version 0
      0x44, // offset_size=4, length_size=4
      0x00, // base_offset_size=0, reserved=0
      ..._u16be(1), // item_count = 1
      ..._u16be(2), // item_ID = 2 (Exif)
      ..._u16be(0), // data_reference_index = 0
      ..._u16be(1), // extent_count = 1
      ..._u32be(exifFileOffset),
      ..._u32be(exifItemPayload.length),
    ]);

    return _box('meta', [0, 0, 0, 0, ...iinf, ...iloc, ...iprp]);
  }

  final mdatContent = Uint8List(mdatPaddingBeforeExif + exifItemPayload.length);
  mdatContent.setRange(mdatPaddingBeforeExif, mdatContent.length, exifItemPayload);
  final mdat = _box('mdat', mdatContent);

  if (metaAfterMdat) {
    final exifOffset = ftyp.length + 8 + mdatPaddingBeforeExif;
    final meta = buildMeta(exifOffset);
    return Uint8List.fromList([...ftyp, ...mdat, ...meta]);
  }

  final metaPlaceholder = buildMeta(0);
  final exifOffset = ftyp.length + metaPlaceholder.length + 8 + mdatPaddingBeforeExif;
  final meta = buildMeta(exifOffset);
  return Uint8List.fromList([...ftyp, ...meta, ...mdat]);
}

Uint8List _buildHeifWithIdat({
  required String majorBrand,
  required Uint8List exifTiff,
}) {
  final ftyp = _box('ftyp', [
    ...majorBrand.codeUnits,
    ..._u32be(0),
    ...'mif1heic'.codeUnits,
  ]);

  final exifItemPayload = <int>[
    ..._u32be(0), // exif_tiff_header_offset = 0 (no Exif\0\0 prefix)
    ...exifTiff,
  ];
  final idat = _box('idat', [0xAA, 0xBB, 0xCC, 0xDD, ...exifItemPayload]);

  final iprp = _box('iprp', _box('ipco', _box('ispe', [0, 0, 0, 0, ..._u32be(4032), ..._u32be(3024)])));
  final infeExif = _box('infe', [
    3, 0, 0, 0, // version 3 (32-bit item_ID)
    ..._u32be(7), // item_ID = 7
    ..._u16be(0), // protection
    ...'Exif'.codeUnits,
    0,
  ]);
  final iinf = _box('iinf', [
    1, 0, 0, 0, // version 1 (32-bit entry_count)
    ..._u32be(1),
    ...infeExif,
  ]);
  final iloc = _box('iloc', [
    1, 0, 0, 0, // version 1
    0x44, // offset_size=4, length_size=4
    0x00, // base_offset_size=0, index_size=0
    ..._u16be(1), // item_count = 1
    ..._u16be(7), // item_ID = 7
    ..._u16be(1), // construction_method = 1 (idat)
    ..._u16be(0), // data_reference_index = 0
    ..._u16be(1), // extent_count = 1
    ..._u32be(4), // offset inside idat (after 4 pad bytes)
    ..._u32be(exifItemPayload.length),
  ]);
  final meta = _box('meta', [0, 0, 0, 0, ...iinf, ...iloc, ...idat, ...iprp]);
  return Uint8List.fromList([...ftyp, ...meta]);
}

/// Builds a valid big-endian TIFF/EXIF block matching typical iPhone 15 Pro tags.
Uint8List _buildSampleIphoneTiff() {
  final out = BytesBuilder();

  void writeU16(int v) => out.add(_u16be(v));
  void writeU32(int v) => out.add(_u32be(v));

  // Header: MM\0* + IFD0 offset (8)
  out.add([0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08]);

  // Strings and rationals data pool starts after IFD0.
  // IFD0 has 5 entries: Make, Model, Orientation, ExifIFDPointer, GPSInfoIFDPointer.
  // IFD0 size = 2 + 5 * 12 + 4 = 66 bytes -> ends at offset 74.
  const ifd0Count = 5;
  const dataStart = 8 + 2 + ifd0Count * 12 + 4; // 74

  final dataPool = BytesBuilder();
  int alloc(List<int> bytes) {
    final offset = dataStart + dataPool.length;
    dataPool.add(bytes);
    if (bytes.length.isOdd) dataPool.addByte(0);
    return offset;
  }

  List<int> ascii(String s) => [...s.codeUnits, 0];

  final makeBytes = ascii('Apple');
  final makeOff = alloc(makeBytes);

  final modelBytes = ascii('iPhone 15 Pro');
  final modelOff = alloc(modelBytes);

  final lensBytes = ascii('iPhone 15 Pro back triple camera 6.765mm f/1.78');
  final lensOff = alloc(lensBytes);

  final dateBytes = ascii('2025:05:01 14:23:10');
  final dateOff = alloc(dateBytes);

  final exposureOff = alloc([..._u32be(1), ..._u32be(120)]); // 1/120 s
  final fnumberOff = alloc([..._u32be(178), ..._u32be(100)]); // f/1.78
  final focalOff = alloc([..._u32be(6765), ..._u32be(1000)]); // 6.765 mm

  // GPS: 37° 20' 4.56" N, 122° 0' 32.4" W
  final latOff = alloc([
    ..._u32be(37), ..._u32be(1),
    ..._u32be(20), ..._u32be(1),
    ..._u32be(456), ..._u32be(100),
  ]);
  final lngOff = alloc([
    ..._u32be(122), ..._u32be(1),
    ..._u32be(0), ..._u32be(1),
    ..._u32be(3240), ..._u32be(100),
  ]);

  // Build EXIF SubIFD (7 entries)
  final exifIfdOffset = dataStart + dataPool.length;
  final exifEntries = <List<int>>[
    // 0x829A ExposureTime (RATIONAL=5, count=1)
    [..._u16be(0x829A), ..._u16be(5), ..._u32be(1), ..._u32be(exposureOff)],
    // 0x829D FNumber (RATIONAL=5, count=1)
    [..._u16be(0x829D), ..._u16be(5), ..._u32be(1), ..._u32be(fnumberOff)],
    // 0x8827 ISOSpeedRatings (SHORT=3, count=1, inline value 64)
    [..._u16be(0x8827), ..._u16be(3), ..._u32be(1), ..._u16be(64), 0, 0],
    // 0x9003 DateTimeOriginal (ASCII=2)
    [..._u16be(0x9003), ..._u16be(2), ..._u32be(dateBytes.length), ..._u32be(dateOff)],
    // 0x920A FocalLength (RATIONAL=5, count=1)
    [..._u16be(0x920A), ..._u16be(5), ..._u32be(1), ..._u32be(focalOff)],
    // 0xA405 FocalLengthIn35mmFilm (SHORT=3, count=1, inline value 24)
    [..._u16be(0xA405), ..._u16be(3), ..._u32be(1), ..._u16be(24), 0, 0],
    // 0xA434 LensModel (ASCII=2)
    [..._u16be(0xA434), ..._u16be(2), ..._u32be(lensBytes.length), ..._u32be(lensOff)],
  ];
  dataPool.add(_u16be(exifEntries.length));
  for (final e in exifEntries) {
    dataPool.add(e);
  }
  dataPool.add(_u32be(0)); // next IFD = 0

  // Build GPS SubIFD (4 entries)
  final gpsIfdOffset = dataStart + dataPool.length;
  final gpsEntries = <List<int>>[
    // 0x0001 GPSLatitudeRef ('N\0', inline)
    [..._u16be(0x0001), ..._u16be(2), ..._u32be(2), 0x4E, 0x00, 0x00, 0x00],
    // 0x0002 GPSLatitude (RATIONAL=5, count=3)
    [..._u16be(0x0002), ..._u16be(5), ..._u32be(3), ..._u32be(latOff)],
    // 0x0003 GPSLongitudeRef ('W\0', inline)
    [..._u16be(0x0003), ..._u16be(2), ..._u32be(2), 0x57, 0x00, 0x00, 0x00],
    // 0x0004 GPSLongitude (RATIONAL=5, count=3)
    [..._u16be(0x0004), ..._u16be(5), ..._u32be(3), ..._u32be(lngOff)],
  ];
  dataPool.add(_u16be(gpsEntries.length));
  for (final e in gpsEntries) {
    dataPool.add(e);
  }
  dataPool.add(_u32be(0));

  // Now write IFD0
  writeU16(ifd0Count);
  // 0x010F Make
  out.add([..._u16be(0x010F), ..._u16be(2), ..._u32be(makeBytes.length), ..._u32be(makeOff)]);
  // 0x0110 Model
  out.add([..._u16be(0x0110), ..._u16be(2), ..._u32be(modelBytes.length), ..._u32be(modelOff)]);
  // 0x0112 Orientation = 6 (Rotated 90 CW)
  out.add([..._u16be(0x0112), ..._u16be(3), ..._u32be(1), ..._u16be(6), 0, 0]);
  // 0x8769 ExifIFDPointer
  out.add([..._u16be(0x8769), ..._u16be(4), ..._u32be(1), ..._u32be(exifIfdOffset)]);
  // 0x8825 GPSInfoIFDPointer
  out.add([..._u16be(0x8825), ..._u16be(4), ..._u32be(1), ..._u32be(gpsIfdOffset)]);
  // Next IFD offset = 0
  writeU32(0);

  out.add(dataPool.takeBytes());
  return out.takeBytes();
}
