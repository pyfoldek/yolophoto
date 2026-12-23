import "dart:async";
import "dart:convert";
import "dart:io";
import "dart:math";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:flutter/material.dart";
import "package:logging/logging.dart";
import "package:path/path.dart" as p;
import "package:path_provider/path_provider.dart";
import "package:photos/core/event_bus.dart";
import "package:photos/events/user_logged_out_event.dart";
import "package:photos/models/file/file.dart";
import "package:photos/module/download/thumbnail.dart";
import "package:photos/services/search_service.dart";

enum PhotoColor {
  red(Color(0xFFE5484D), "Красный", "Red"),
  orange(Color(0xFFF08C00), "Оранжевый", "Orange"),
  yellow(Color(0xFFF5D90A), "Жёлтый", "Yellow"),
  green(Color(0xFF46A758), "Зелёный", "Green"),
  teal(Color(0xFF12A594), "Бирюзовый", "Teal"),
  blue(Color(0xFF3E63DD), "Синий", "Blue"),
  purple(Color(0xFF8E4EC6), "Фиолетовый", "Purple"),
  pink(Color(0xFFE93D82), "Розовый", "Pink"),
  brown(Color(0xFF8D5A3B), "Коричневый", "Brown"),
  black(Color(0xFF111113), "Чёрный", "Black"),
  gray(Color(0xFF8B8D98), "Серый", "Gray"),
  white(Color(0xFFFFFFFF), "Белый", "White");

  const PhotoColor(this.swatch, this.ru, this.en);

  final Color swatch;
  final String ru;
  final String en;
}

/// Names the colour of one pixel the way a person would.
PhotoColor classifyColor(int r, int g, int b) {
  final high = max(r, max(g, b));
  final low = min(r, min(g, b));
  final delta = high - low;
  if (high < 46) return PhotoColor.black;
  final saturation = delta / high;
  if (saturation < 0.16) {
    if (high > 205) return PhotoColor.white;
    return high < 72 ? PhotoColor.black : PhotoColor.gray;
  }
  double hue;
  if (high == r) {
    hue = 60 * ((g - b) / delta);
  } else if (high == g) {
    hue = 60 * ((b - r) / delta) + 120;
  } else {
    hue = 60 * ((r - g) / delta) + 240;
  }
  if (hue < 0) hue += 360;
  if (hue >= 12 && hue < 48 && high < 165) return PhotoColor.brown;
  if (hue < 14 || hue >= 346) return PhotoColor.red;
  if (hue < 42) return PhotoColor.orange;
  if (hue < 68) return PhotoColor.yellow;
  if (hue < 158) return PhotoColor.green;
  if (hue < 194) return PhotoColor.teal;
  if (hue < 256) return PhotoColor.blue;
  if (hue < 292) return PhotoColor.purple;
  return PhotoColor.pink;
}

/// Share of the picture taken by each [PhotoColor], from 0 to 255.
Uint8List colorShares(Uint8List rgba) {
  final counts = List.filled(PhotoColor.values.length, 0);
  final pixels = rgba.length ~/ 4;
  for (var i = 0; i < pixels * 4; i += 4) {
    counts[classifyColor(rgba[i], rgba[i + 1], rgba[i + 2]).index]++;
  }
  return Uint8List.fromList([
    for (final count in counts) pixels == 0 ? 0 : count * 255 ~/ pixels,
  ]);
}

/// On-device index of the main colours of every photo.
class ColorIndex extends ChangeNotifier {
  ColorIndex._() {
    Bus.instance.on<UserLoggedOutEvent>().listen((_) => clear().ignore());
  }

  static final ColorIndex instance = ColorIndex._();

  /// A colour counts when it fills about an eighth of the picture.
  static const _minShare = 32;
  static const _side = 24;
  static const _workers = 4;

  final _logger = Logger("ColorIndex");
  final Map<String, Uint8List> _shares = {};
  Future<void>? _loading;
  bool _running = false;
  int _generation = 0;

  int done = 0;
  int total = 0;

  /// Cloud photos whose thumbnail has not been downloaded yet.
  int skipped = 0;

  bool get isRunning => _running;

  static String? _key(EnteFile file) {
    final uploaded = file.uploadedFileID;
    if (uploaded != null && uploaded != -1) return "u$uploaded";
    final local = file.localID;
    return local == null ? null : "l$local";
  }

  Future<List<EnteFile>> search(Set<PhotoColor> colors) async {
    if (colors.isEmpty) return const [];
    await _load();
    final files = await SearchService.instance.getAllFilesForSearch();
    final matches = <(EnteFile, int)>[];
    for (final file in files) {
      final shares = _shares[_key(file)];
      if (shares == null) continue;
      var weakest = 255;
      for (final color in colors) {
        weakest = min(weakest, shares[color.index]);
      }
      if (weakest >= _minShare) matches.add((file, weakest));
    }
    matches.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final match in matches) match.$1];
  }

  /// Reads the colours of photos that are not in the index yet.
  Future<void> refresh() async {
    if (_running) return;
    _running = true;
    final generation = _generation;
    try {
      await _load();
      final files = await SearchService.instance.getAllFilesForSearch();
      final pending = [
        for (final file in files)
          if (_key(file) case final key? when !_shares.containsKey(key)) file,
      ];
      total = files.length;
      done = files.length - pending.length;
      skipped = 0;
      notifyListeners();
      final queue = pending.iterator;
      var sinceSave = 0;
      Future<void> work() async {
        while (generation == _generation && queue.moveNext()) {
          final file = queue.current;
          final shares = await _read(file);
          if (generation != _generation) return;
          if (shares == null) {
            skipped++;
          } else {
            _shares[_key(file)!] = shares;
            sinceSave++;
          }
          done++;
          if (done % 25 == 0) notifyListeners();
          if (sinceSave >= 500) {
            sinceSave = 0;
            await _save();
          }
        }
      }

      await Future.wait([for (var i = 0; i < _workers; i++) work()]);
      if (generation == _generation) await _save();
    } catch (e, s) {
      _logger.warning("colour indexing stopped", e, s);
    } finally {
      _running = false;
      notifyListeners();
    }
  }

  Future<void> clear() async {
    _generation++;
    _shares.clear();
    final file = await _file();
    if (file.existsSync()) await file.delete();
    notifyListeners();
  }

  Future<Uint8List?> _read(EnteFile file) async {
    try {
      final Uint8List? bytes;
      if (file.isRemoteOnlyFile) {
        final cached = cachedThumbnailPath(file);
        bytes = await cached.exists() ? await cached.readAsBytes() : null;
      } else {
        bytes = await getThumbnailFromLocal(file);
      }
      if (bytes == null) return null;
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: _side,
        targetHeight: _side,
      );
      final image = (await codec.getNextFrame()).image;
      try {
        final data = await image.toByteData();
        return data == null ? null : colorShares(data.buffer.asUint8List());
      } finally {
        image.dispose();
        codec.dispose();
      }
    } catch (e) {
      _logger.info("skipping an unreadable thumbnail: $e");
      return null;
    }
  }

  Future<File> _file() async => File(
    p.join((await getApplicationSupportDirectory()).path, "yolo_colors.json"),
  );

  Future<void> _load() => _loading ??= () async {
    final file = await _file();
    if (!file.existsSync()) return;
    try {
      final data = jsonDecode(await file.readAsString()) as Map;
      for (final entry in data.entries) {
        final shares = base64Decode(entry.value as String);
        if (shares.length == PhotoColor.values.length) {
          _shares[entry.key as String] = shares;
        }
      }
    } on FormatException catch (e) {
      _logger.warning("colour index is damaged, starting over", e);
    }
  }();

  Future<void> _save() async {
    final file = await _file();
    final text = jsonEncode({
      for (final entry in _shares.entries) entry.key: base64Encode(entry.value),
    });
    final draft = File("${file.path}.tmp");
    await draft.writeAsString(text, flush: true);
    await draft.rename(file.path);
  }
}
