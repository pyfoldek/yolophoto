import "dart:io";
import "dart:isolate";
import "dart:math";
import "dart:typed_data";

import "package:flutter_image_compress/flutter_image_compress.dart";
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";

/// Thrown when a file cannot be proven free of metadata.
class MetadataNotRemovable implements Exception {
  const MetadataNotRemovable(this.reason);

  final String reason;

  @override
  String toString() => "MetadataNotRemovable: $reason";
}

/// Makes copies of photos and videos without location, camera or author data.
///
/// The originals are never touched. Every path either returns a cleaned copy
/// or throws, so a caller cannot mistake an untouched file for a clean one.
class MetadataCleaner {
  MetadataCleaner._();

  static const _directoryName = "yolo_clean_share";
  static const _copyLifetime = Duration(hours: 6);

  static Future<String> cleanCopy(String sourcePath) async {
    final directory = await _newDirectory();
    final target = p.join(directory.path, p.basename(sourcePath));
    try {
      return await _clean(sourcePath, target);
    } catch (_) {
      await directory.delete(recursive: true);
      rethrow;
    }
  }

  static Future<String> _clean(String source, String target) async {
    final header = await _readHeader(source);
    if (isIsoMedia(header) && !isIsoImage(header)) {
      await Isolate.run(() => cleanIsoVideo(source, target));
      return target;
    }
    if (_isStrippableImage(header)) {
      final cleaned = await Isolate.run(() async {
        final result = stripImage(await File(source).readAsBytes());
        if (result == null) return false;
        await File(target).writeAsBytes(result);
        return true;
      });
      if (cleaned) return target;
    }
    return _reencode(source, p.setExtension(target, ".jpg"));
  }

  /// HEIC, AVIF and anything unusual is redrawn from pixels.
  static Future<String> _reencode(String source, String target) async {
    Uint8List? pixels;
    try {
      pixels = await FlutterImageCompress.compressWithFile(
        source,
        minWidth: 100000,
        minHeight: 100000,
        quality: 95,
        keepExif: false,
      );
    } catch (e) {
      throw MetadataNotRemovable("cannot decode: $e");
    }
    final cleaned = pixels == null || pixels.isEmpty
        ? null
        : stripImage(pixels);
    if (cleaned == null) {
      throw const MetadataNotRemovable("unsupported image format");
    }
    await File(target).writeAsBytes(cleaned);
    return target;
  }

  static Future<Uint8List> _readHeader(String path) async {
    final file = await File(path).open();
    try {
      return await file.read(32);
    } finally {
      await file.close();
    }
  }

  static Future<Directory> _newDirectory() async {
    final root = Directory(
      p.join((await getTemporaryDirectory()).path, _directoryName),
    );
    await root.create(recursive: true);
    // The share sheet never says when it is done, so old copies go next time.
    final limit = DateTime.now().subtract(_copyLifetime);
    await for (final entry in root.list()) {
      if ((await entry.stat()).modified.isBefore(limit)) {
        await entry.delete(recursive: true);
      }
    }
    return root.createTemp("s");
  }
}

bool _matches(Uint8List data, int offset, List<int> expected) {
  if (offset < 0 || data.length < offset + expected.length) return false;
  for (var i = 0; i < expected.length; i++) {
    if (data[offset + i] != expected[i]) return false;
  }
  return true;
}

bool _isJpeg(Uint8List d) => _matches(d, 0, const [0xFF, 0xD8, 0xFF]);
bool _isPng(Uint8List d) => _matches(d, 0, _pngSignature);
bool _isGif(Uint8List d) => _matches(d, 0, "GIF8".codeUnits);
bool _isWebp(Uint8List d) =>
    _matches(d, 0, "RIFF".codeUnits) && _matches(d, 8, "WEBP".codeUnits);

bool _isStrippableImage(Uint8List d) =>
    _isJpeg(d) || _isPng(d) || _isGif(d) || _isWebp(d);

bool isIsoMedia(Uint8List d) => const [
  "ftyp",
  "moov",
  "mdat",
  "wide",
  "free",
].any((type) => _matches(d, 4, type.codeUnits));

bool isIsoImage(Uint8List d) => const [
  "heic", "heix", "hevc", "hevx", "heim", "heis", "mif1", "msf1", //
  "avif", "avis",
].any((brand) => _matches(d, 8, brand.codeUnits));

/// Returns the image without metadata, or null if it has to be redrawn.
Uint8List? stripImage(Uint8List data) {
  try {
    if (_isJpeg(data)) return _stripJpeg(data);
    if (_isPng(data)) return _stripPng(data);
    if (_isWebp(data)) return _stripWebp(data);
    if (_isGif(data)) return _stripGif(data);
  } on RangeError {
    return null;
  }
  return null;
}

// JPEG

Uint8List? _stripJpeg(Uint8List d) {
  final kept = BytesBuilder(copy: false);
  var orientation = 1;
  var i = 2;
  while (true) {
    if (d[i] != 0xFF) return null;
    while (d[i + 1] == 0xFF) {
      i++;
    }
    final marker = d[i + 1];
    if (marker == 0xD9) {
      // Whatever follows the picture (motion video, gain maps, vendor
      // trailers) carries its own metadata, so the copy ends here.
      kept.add(const [0xFF, 0xD9]);
      break;
    }
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
      i += 2;
      continue;
    }
    final length = (d[i + 2] << 8) | d[i + 3];
    final end = i + 2 + length;
    if (length < 2 || end > d.length) return null;
    if (marker == 0xE1 && _matches(d, i + 4, _exifHeader)) {
      orientation = _exifOrientation(d, i + 10, end) ?? orientation;
    }
    if (_keepJpegSegment(d, i, marker)) {
      kept.add(Uint8List.sublistView(d, i, end));
    }
    i = end;
    if (marker != 0xDA) continue;
    final scanStart = i;
    while (d[i] != 0xFF ||
        d[i + 1] == 0x00 ||
        (d[i + 1] >= 0xD0 && d[i + 1] <= 0xD7)) {
      i++;
    }
    kept.add(Uint8List.sublistView(d, scanStart, i));
  }
  final out = BytesBuilder(copy: false)..add(const [0xFF, 0xD8]);
  if (orientation > 1 && orientation <= 8) {
    out.add(_orientationSegment(orientation));
  }
  out.add(kept.takeBytes());
  return out.takeBytes();
}

const _exifHeader = [0x45, 0x78, 0x69, 0x66, 0, 0];

bool _keepJpegSegment(Uint8List d, int i, int marker) {
  if (marker == 0xFE) return false;
  if (marker < 0xE0 || marker > 0xEF) return true;
  return switch (marker) {
    0xE0 => _matches(d, i + 4, "JFIF".codeUnits),
    0xE2 => _matches(d, i + 4, "ICC_PROFILE".codeUnits),
    0xEE => _matches(d, i + 4, "Adobe".codeUnits),
    _ => false,
  };
}

int? _exifOrientation(Uint8List d, int tiff, int end) {
  if (tiff + 8 > end) return null;
  final endian = d[tiff] == 0x49 ? Endian.little : Endian.big;
  final view = ByteData.sublistView(d, tiff, end);
  final ifd = view.getUint32(4, endian);
  if (ifd + 2 > view.lengthInBytes) return null;
  final count = view.getUint16(ifd, endian);
  for (var n = 0; n < count; n++) {
    final entry = ifd + 2 + n * 12;
    if (entry + 12 > view.lengthInBytes) return null;
    if (view.getUint16(entry, endian) == 0x0112) {
      return view.getUint16(entry + 8, endian);
    }
  }
  return null;
}

/// An Exif block with a single tag, so that rotated photos stay upright.
List<int> _orientationSegment(int orientation) => [
  0xFF, 0xE1, 0x00, 0x22, ..._exifHeader, //
  0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08,
  0x00, 0x01,
  0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01,
  0x00, orientation, 0x00, 0x00,
  0x00, 0x00, 0x00, 0x00,
];

// PNG

const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
const _pngChunks = {
  "IHDR", "PLTE", "IDAT", "IEND", "tRNS", "gAMA", "cHRM", "sRGB", "iCCP", //
  "sBIT", "bKGD", "pHYs", "acTL", "fcTL", "fdAT", "cICP", "mDCV", "cLLI",
};

Uint8List? _stripPng(Uint8List d) {
  final view = ByteData.sublistView(d);
  final out = BytesBuilder(copy: false)..add(_pngSignature);
  var i = 8;
  while (true) {
    final end = i + 12 + view.getUint32(i);
    if (end > d.length) return null;
    final type = String.fromCharCodes(d, i + 4, i + 8);
    if (_pngChunks.contains(type)) {
      out.add(Uint8List.sublistView(d, i, end));
    }
    i = end;
    if (type == "IEND") return out.takeBytes();
  }
}

// WebP

const _webpChunks = {"VP8 ", "VP8L", "VP8X", "ANIM", "ANMF", "ALPH", "ICCP"};

Uint8List? _stripWebp(Uint8List d) {
  final view = ByteData.sublistView(d);
  final limit = min(d.length, 8 + view.getUint32(4, Endian.little));
  final body = BytesBuilder();
  var i = 12;
  while (i + 8 <= limit) {
    final type = String.fromCharCodes(d, i, i + 4);
    final size = view.getUint32(i + 4, Endian.little);
    final end = i + 8 + size + (size & 1);
    if (i + 8 + size > d.length) return null;
    if (_webpChunks.contains(type)) {
      final chunk = Uint8List.fromList(d.sublist(i, min(end, d.length)));
      // The flags must not promise the Exif and XMP chunks removed here.
      if (type == "VP8X") chunk[8] &= ~0x0C;
      body.add(chunk);
    }
    i = end;
  }
  final size = ByteData(4)..setUint32(0, body.length + 4, Endian.little);
  return (BytesBuilder()
        ..add("RIFF".codeUnits)
        ..add(size.buffer.asUint8List())
        ..add("WEBP".codeUnits)
        ..add(body.takeBytes()))
      .takeBytes();
}

// GIF

Uint8List? _stripGif(Uint8List d) {
  int colorTable(int flags) =>
      flags & 0x80 == 0 ? 0 : 3 * (1 << ((flags & 7) + 1));
  int skipBlocks(int i) {
    while (d[i] != 0) {
      i += d[i] + 1;
    }
    return i + 1;
  }

  final out = BytesBuilder(copy: false);
  var i = 13 + colorTable(d[10]);
  out.add(Uint8List.sublistView(d, 0, i));
  while (true) {
    final start = i;
    switch (d[i]) {
      case 0x3B:
        out.addByte(0x3B);
        return out.takeBytes();
      case 0x2C:
        i = skipBlocks(i + 10 + colorTable(d[i + 9]) + 1);
        out.add(Uint8List.sublistView(d, start, i));
      case 0x21:
        final label = d[i + 1];
        i = skipBlocks(i + 2);
        final keep =
            label == 0xF9 ||
            (label == 0xFF &&
                (_matches(d, start + 3, "NETSCAPE2.0".codeUnits) ||
                    _matches(d, start + 3, "ANIMEXTS1.0".codeUnits)));
        if (keep) out.add(Uint8List.sublistView(d, start, i));
      default:
        return null;
    }
  }
}

// MP4, MOV, 3GP

class _Box {
  const _Box(this.type, this.start, this.body, this.end);

  final String type;
  final int start;
  final int body;
  final int end;
}

const _maxIndexSize = 256 * 1024 * 1024;
const _privateBoxes = {"udta", "meta", "uuid", "sefd", "mpvd", "loci"};
const _videoTopBoxes = {
  "ftyp", "moov", "mdat", "free", "skip", "wide", "pnot", "moof", "mfra", //
  "sidx", "styp", "prft", "ssix",
};

/// Copies a video and blanks its private boxes in place.
///
/// Sizes and offsets stay the same, so the picture and sound are untouched.
void cleanIsoVideo(String source, String target) {
  final copy = File(source).copySync(target);
  final file = copy.openSync(mode: FileMode.append);
  try {
    final length = file.lengthSync();
    var hasIndex = false;
    for (final box in _topBoxes(file, length)) {
      if (box.type == "moov") {
        hasIndex = true;
        _cleanMovieIndex(file, box);
      } else if (!_videoTopBoxes.contains(box.type)) {
        _blankBox(file, box);
      }
    }
    if (!hasIndex) throw const MetadataNotRemovable("no movie index");
  } on RangeError {
    throw const MetadataNotRemovable("damaged movie index");
  } finally {
    file.closeSync();
  }
}

List<_Box> _topBoxes(RandomAccessFile file, int length) {
  final boxes = <_Box>[];
  var i = 0;
  while (i < length) {
    if (length - i < 8) {
      _zero(file, i, length);
      break;
    }
    file.setPositionSync(i);
    final box = _readBox(file.readSync(16), 0, i, length);
    if (box == null) throw const MetadataNotRemovable("damaged video");
    boxes.add(box);
    i = box.end;
  }
  return boxes;
}

/// Reads the box header at [at]; [base] shifts the result to file positions.
_Box? _readBox(Uint8List d, int at, int base, int limit) {
  final view = ByteData.sublistView(d);
  var size = view.getUint32(at);
  final type = String.fromCharCodes(d, at + 4, at + 8);
  var header = 8;
  if (size == 1) {
    size = view.getUint64(at + 8);
    header = 16;
  } else if (size == 0) {
    size = limit - base;
  }
  if (size < header || base + size > limit) return null;
  return _Box(type, base, base + header, base + size);
}

List<_Box> _children(Uint8List d, int start, int end) {
  final boxes = <_Box>[];
  var i = start;
  // QuickTime may end a list with four zero bytes.
  while (end - i >= 8) {
    final box = _readBox(d, i, i, end);
    if (box == null) throw const MetadataNotRemovable("damaged video");
    boxes.add(box);
    i = box.end;
  }
  return boxes;
}

void _cleanMovieIndex(RandomAccessFile file, _Box moov) {
  final size = moov.end - moov.start;
  if (size > _maxIndexSize) {
    throw const MetadataNotRemovable("movie index is too large");
  }
  file.setPositionSync(moov.start);
  final d = file.readSync(size);
  final samples = <(int, int)>[];

  void blank(_Box box) {
    d.setRange(box.start + 4, box.start + 8, "free".codeUnits);
    d.fillRange(box.body, box.end, 0);
  }

  void clearDates(_Box box) {
    final width = d[box.body] == 1 ? 8 : 4;
    d.fillRange(box.body + 4, box.body + 4 + width * 2, 0);
  }

  void visit(int start, int end) {
    for (final box in _children(d, start, end)) {
      switch (box.type) {
        case "mvhd" || "tkhd" || "mdhd":
          clearDates(box);
        case "trak":
          if (_isMetadataTrack(d, box)) {
            samples.addAll(_trackSamples(d, box));
            blank(box);
          } else {
            visit(box.body, box.end);
          }
        case "mdia" || "minf" || "edts" || "mvex":
          visit(box.body, box.end);
        default:
          if (_privateBoxes.contains(box.type)) blank(box);
      }
    }
  }

  visit(moov.body - moov.start, size);
  file.setPositionSync(moov.start);
  file.writeFromSync(d);
  final length = file.lengthSync();
  for (final (start, end) in samples) {
    if (start < 0 || end > length) {
      throw const MetadataNotRemovable("damaged metadata track");
    }
    _zero(file, start, end);
  }
}

_Box? _find(Uint8List d, _Box parent, List<String> path) {
  _Box? box = parent;
  for (final type in path) {
    if (box == null) return null;
    box = _children(
      d,
      box.body,
      box.end,
    ).where((child) => child.type == type).firstOrNull;
  }
  return box;
}

/// Tracks other than picture, sound and subtitles can hold a GPS trail.
bool _isMetadataTrack(Uint8List d, _Box track) {
  final handler = _find(d, track, const ["mdia", "hdlr"]);
  if (handler == null) return true;
  final type = String.fromCharCodes(d, handler.body + 8, handler.body + 12);
  return !const {
    "vide", "soun", "text", "sbtl", "subt", "clcp", "auxv", "pict", //
  }.contains(type);
}

List<(int, int)> _trackSamples(Uint8List d, _Box track) {
  final table = _find(d, track, const ["mdia", "minf", "stbl"]);
  if (table == null) return const [];
  final sizes =
      _find(d, table, const ["stsz"]) ??
      (throw const MetadataNotRemovable("unknown metadata track"));
  final chunkMap =
      _find(d, table, const ["stsc"]) ??
      (throw const MetadataNotRemovable("unknown metadata track"));
  final wide = _find(d, table, const ["co64"]);
  final offsets =
      wide ??
      _find(d, table, const ["stco"]) ??
      (throw const MetadataNotRemovable("unknown metadata track"));
  final view = ByteData.sublistView(d);
  final fixedSize = view.getUint32(sizes.body + 4);
  final sampleCount = view.getUint32(sizes.body + 8);
  final runCount = view.getUint32(chunkMap.body + 4);
  final chunkCount = view.getUint32(offsets.body + 4);
  final result = <(int, int)>[];
  var sample = 0;
  var run = 0;
  for (var chunk = 1; chunk <= chunkCount; chunk++) {
    while (run + 1 < runCount &&
        view.getUint32(chunkMap.body + 8 + (run + 1) * 12) <= chunk) {
      run++;
    }
    final perChunk = view.getUint32(chunkMap.body + 8 + run * 12 + 4);
    final start = wide != null
        ? view.getUint64(offsets.body + 8 + (chunk - 1) * 8)
        : view.getUint32(offsets.body + 8 + (chunk - 1) * 4);
    var end = start;
    for (var n = 0; n < perChunk && sample < sampleCount; n++, sample++) {
      end += fixedSize != 0
          ? fixedSize
          : view.getUint32(sizes.body + 12 + sample * 4);
    }
    result.add((start, end));
  }
  if (sample != sampleCount) {
    throw const MetadataNotRemovable("damaged metadata track");
  }
  return result;
}

void _blankBox(RandomAccessFile file, _Box box) {
  file.setPositionSync(box.start + 4);
  file.writeFromSync("free".codeUnits);
  _zero(file, box.body, box.end);
}

void _zero(RandomAccessFile file, int start, int end) {
  final zeros = Uint8List(min(1 << 20, max(0, end - start)));
  file.setPositionSync(start);
  var left = end - start;
  while (left > 0) {
    final count = min(left, zeros.length);
    file.writeFromSync(zeros, 0, count);
    left -= count;
  }
}
