import "dart:io";
import "dart:typed_data";

import "package:flutter_test/flutter_test.dart";
import "package:photos/yolo/metadata_cleaner.dart";

const _secret = "SECRET-GPS-55.7558";

bool _holds(List<int> data, String text) =>
    String.fromCharCodes(data).contains(text);

List<int> _be32(int v) => [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255];
List<int> _le32(int v) => _be32(v).reversed.toList();

List<int> _segment(int marker, List<int> body) => [
  0xFF, marker, (body.length + 2) >> 8, (body.length + 2) & 255, ...body, //
];

List<int> _exif(int orientation) => [
  ..."Exif".codeUnits, 0, 0, //
  0x49, 0x49, 0x2A, 0, 8, 0, 0, 0, 1, 0,
  0x12, 0x01, 3, 0, 1, 0, 0, 0, orientation, 0, 0, 0,
  0, 0, 0, 0, ..._secret.codeUnits,
];

Uint8List _jpeg({int orientation = 6}) => Uint8List.fromList([
  0xFF, 0xD8, //
  ..._segment(0xE0, [..."JFIF".codeUnits, 0, 1, 1, 0, 0, 1, 0, 1, 0, 0]),
  ..._segment(0xE1, _exif(orientation)),
  ..._segment(0xE1, "http://ns.adobe.com/xap/1.0/ $_secret".codeUnits),
  ..._segment(0xE2, "ICC_PROFILE colours".codeUnits),
  ..._segment(0xE2, "MPF $_secret".codeUnits),
  ..._segment(0xED, "Photoshop $_secret".codeUnits),
  ..._segment(0xFE, _secret.codeUnits),
  ..._segment(0xDB, [1, 2, 3]),
  ..._segment(0xDA, [1]),
  10, 20, 0xFF, 0x00, 30, 0xFF, 0xD0, 40, 0xFF, 0xD9,
  ..."trailing video $_secret".codeUnits,
]);

List<int> _box(String type, List<int> body) => [
  ..._be32(body.length + 8), ...type.codeUnits, ...body, //
];

List<int> _handler(String type) =>
    _box("hdlr", [0, 0, 0, 0, 0, 0, 0, 0, ...type.codeUnits, 0, 0, 0, 0]);

List<int> _track(String handler, int offset, int size) => _box("trak", [
  ..._box("tkhd", [0, 0, 0, 0, 9, 9, 9, 9, 9, 9, 9, 9, 0, 0, 0, 1]),
  ..._box("mdia", [
    ..._handler(handler),
    ..._box("minf", [
      ..._box("stbl", [
        ..._box("stsc", [
          0, 0, 0, 0, ..._be32(1), ..._be32(1), ..._be32(1), ..._be32(1), //
        ]),
        ..._box("stsz", [0, 0, 0, 0, ..._be32(size), ..._be32(1)]),
        ..._box("stco", [0, 0, 0, 0, ..._be32(1), ..._be32(offset)]),
      ]),
    ]),
  ]),
]);

void main() {
  test("JPEG keeps the picture, colours and rotation only", () {
    final result = stripImage(_jpeg())!;
    expect(_holds(result, _secret), isFalse);
    expect(_holds(result, "ICC_PROFILE"), isTrue);
    expect(_holds(result, "JFIF"), isTrue);
    expect(result.sublist(result.length - 2), [0xFF, 0xD9]);
    expect(
      _holds(result, String.fromCharCodes([10, 20, 255, 0, 30, 255, 208, 40])),
      isTrue,
    );
    // The new Exif block survives a second pass with the same rotation.
    expect(stripImage(result), result);
    expect(_holds(result, String.fromCharCodes([0x01, 0x12, 0, 3])), isTrue);
  });

  test("an upright JPEG gets no Exif block at all", () {
    expect(_holds(stripImage(_jpeg(orientation: 1))!, "Exif"), isFalse);
  });

  test("a cut-off JPEG is not reported as clean", () {
    final data = _jpeg();
    expect(stripImage(data.sublist(0, 60)), isNull);
  });

  test("PNG loses text and Exif chunks", () {
    List<int> chunk(String type, List<int> body) => [
      ..._be32(body.length), ...type.codeUnits, ...body, 0, 0, 0, 0, //
    ];
    final result = stripImage(
      Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
        ...chunk("IHDR", List.filled(13, 1)),
        ...chunk("tEXt", _secret.codeUnits),
        ...chunk("eXIf", _secret.codeUnits),
        ...chunk("IDAT", [1, 2, 3]),
        ...chunk("IEND", []),
      ]),
    )!;
    expect(_holds(result, _secret), isFalse);
    expect(_holds(result, "IDAT"), isTrue);
    expect(_holds(result, "IEND"), isTrue);
  });

  test("WebP loses Exif and XMP and stops announcing them", () {
    List<int> chunk(String type, List<int> body) => [
      ...type.codeUnits, ..._le32(body.length), ...body, //
      if (body.length.isOdd) 0,
    ];
    final body = [
      ..."WEBP".codeUnits,
      ...chunk("VP8X", [0x3C, 0, 0, 0, 1, 0, 0, 1, 0, 0]),
      ...chunk("VP8 ", [1, 2, 3]),
      ...chunk("EXIF", _secret.codeUnits),
      ...chunk("XMP ", _secret.codeUnits),
    ];
    final result = stripImage(
      Uint8List.fromList([..."RIFF".codeUnits, ..._le32(body.length), ...body]),
    )!;
    expect(_holds(result, _secret), isFalse);
    expect(result[20], 0x30);
    expect(
      ByteData.sublistView(result).getUint32(4, Endian.little),
      result.length - 8,
    );
  });

  test("video keeps its size and sound, loses place, dates and GPS trail", () {
    final directory = Directory.systemTemp.createTempSync("yolo");
    addTearDown(() => directory.deleteSync(recursive: true));
    final ftyp = _box("ftyp", "isom0000".codeUnits);
    final media = [..."PICTURE".codeUnits, ..._secret.codeUnits];
    final mediaStart = ftyp.length + 8;
    final source = File("${directory.path}/a.mp4")
      ..writeAsBytesSync([
        ...ftyp,
        ..._box("mdat", media),
        ..._box("moov", [
          ..._box("mvhd", [0, 0, 0, 0, 9, 9, 9, 9, 9, 9, 9, 9, 0, 0, 3, 232]),
          ..._track("vide", mediaStart, 7),
          ..._track("meta", mediaStart + 7, _secret.length),
          ..._box("udta", _box("\u00A9xyz", _secret.codeUnits)),
        ]),
        ..._box("uuid", _secret.codeUnits),
      ]);
    final before = source.readAsBytesSync();
    final target = "${directory.path}/b.mp4";
    cleanIsoVideo(source.path, target);
    final after = File(target).readAsBytesSync();
    expect(after.length, before.length);
    expect(_holds(after, "PICTURE"), isTrue);
    expect(_holds(after, _secret), isFalse);
    expect(_holds(after, String.fromCharCodes([9, 9, 9, 9])), isFalse);
    expect(source.readAsBytesSync(), before);
  });

  test("a damaged video is refused", () {
    final directory = Directory.systemTemp.createTempSync("yolo");
    addTearDown(() => directory.deleteSync(recursive: true));
    final source = File("${directory.path}/a.mp4")
      ..writeAsBytesSync([
        ..._box("ftyp", "isom0000".codeUnits),
        ..._be32(9000),
        ..."moov".codeUnits,
        1,
      ]);
    expect(
      () => cleanIsoVideo(source.path, "${directory.path}/b.mp4"),
      throwsA(isA<MetadataNotRemovable>()),
    );
  });
}
