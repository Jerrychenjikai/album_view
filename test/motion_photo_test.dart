import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:album_viewer/loaders/motion_photo.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _fakeMp4Payload() {
  // Minimal valid ISO BMFF `ftyp` box (24 bytes) + dummy `mdat` payload.
  final builder = BytesBuilder();
  builder.add([
    0x00, 0x00, 0x00, 0x18, // box size = 24
    0x66, 0x74, 0x79, 0x70, // 'ftyp'
    0x6D, 0x70, 0x34, 0x32, // 'mp42'
    0x00, 0x00, 0x00, 0x00, // minor version
    0x6D, 0x70, 0x34, 0x32, // 'mp42'
    0x69, 0x73, 0x6F, 0x6D, // 'isom'
  ]);
  builder.add(List<int>.filled(64, 0xAB));
  return builder.toBytes();
}

Uint8List _jpegWithXmp(String xmp, {Uint8List? appended}) {
  final builder = BytesBuilder();
  // SOI
  builder.add([0xFF, 0xD8]);
  // APP1 marker + XMP payload
  final xmpBytes = utf8.encode(xmp);
  builder.add([0xFF, 0xE1, 0x00, 0x00]);
  builder.add(xmpBytes);
  // Dummy JPEG body + EOI
  builder.add(List<int>.filled(128, 0x11));
  builder.add([0xFF, 0xD9]);
  if (appended != null) {
    builder.add(appended);
  }
  return builder.toBytes();
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('motion_photo_test_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('detects standard Android Motion Photo v2 (GCamera:MotionPhoto)', () async {
    final mp4 = _fakeMp4Payload();
    final xmp = '''
<x:xmpmeta xmlns:x="adobe:ns:meta/">
  <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
    <rdf:Description GCamera:MotionPhoto="1" GCamera:MotionPhotoVersion="1">
      <Container:Directory>
        <rdf:Seq>
          <rdf:li rdf:parseType="Resource">
            <Container:Item Item:Mime="image/jpeg" Item:Semantic="Primary"/>
          </rdf:li>
          <rdf:li rdf:parseType="Resource">
            <Container:Item Item:Mime="video/mp4" Item:Semantic="MotionPhoto" Item:Length="${mp4.length}"/>
          </rdf:li>
        </rdf:Seq>
      </Container:Directory>
    </rdf:Description>
  </rdf:RDF>
</x:xmpmeta>
''';
    final file = File('${tempDir.path}/pixel_motion.jpg');
    final bytes = _jpegWithXmp(xmp, appended: mp4);
    await file.writeAsBytes(bytes);

    final span = await probeMotionPhoto(file);
    expect(span, isNotNull);
    expect(span!.offset, bytes.length - mp4.length);
    expect(span.length, mp4.length);
  });

  test('detects legacy Android MicroVideo v1 (GCamera:MicroVideoOffset)', () async {
    final mp4 = _fakeMp4Payload();
    final xmp = '''
<x:xmpmeta xmlns:x="adobe:ns:meta/">
  <rdf:RDF>
    <rdf:Description GCamera:MicroVideo="1" GCamera:MicroVideoVersion="1" GCamera:MicroVideoOffset="${mp4.length}"/>
  </rdf:RDF>
</x:xmpmeta>
''';
    final file = File('${tempDir.path}/legacy_microvideo.jpg');
    final bytes = _jpegWithXmp(xmp, appended: mp4);
    await file.writeAsBytes(bytes);

    final span = await probeMotionPhoto(file);
    expect(span, isNotNull);
    expect(span!.offset, bytes.length - mp4.length);
    expect(span.length, mp4.length);
  });

  test('detects Samsung MotionPhoto_Data with SEFT trailer', () async {
    final mp4 = _fakeMp4Payload();
    final builder = BytesBuilder();
    builder.add([0xFF, 0xD8]);
    builder.add(List<int>.filled(200, 0x22));
    builder.add([0xFF, 0xD9]);
    builder.add(ascii.encode('MotionPhoto_Data'));
    final expectedOffset = builder.length;
    builder.add(mp4);
    builder.add(ascii.encode('SEFT'));

    final file = File('${tempDir.path}/samsung_motion.jpg');
    final bytes = builder.toBytes();
    await file.writeAsBytes(bytes);

    final span = await probeMotionPhoto(file);
    expect(span, isNotNull);
    expect(span!.offset, expectedOffset);
    expect(span.length, bytes.length - expectedOffset);
  });

  test('returns null for ordinary JPEG without Motion Photo metadata', () async {
    final file = File('${tempDir.path}/normal.jpg');
    await file.writeAsBytes(_jpegWithXmp('<x:xmpmeta><rdf:RDF/></x:xmpmeta>'));

    final span = await probeMotionPhoto(file);
    expect(span, isNull);
  });

  test('rejects Motion Photo XMP when trailing bytes are not a valid MP4 ftyp box', () async {
    final fakeBytes = Uint8List.fromList(List<int>.filled(88, 0x33));
    final xmp = '''
<x:xmpmeta>
  <rdf:Description GCamera:MicroVideo="1" GCamera:MicroVideoOffset="${fakeBytes.length}"/>
</x:xmpmeta>
''';
    final file = File('${tempDir.path}/corrupt_motion.jpg');
    await file.writeAsBytes(_jpegWithXmp(xmp, appended: fakeBytes));

    final span = await probeMotionPhoto(file);
    expect(span, isNull);
  });
}
