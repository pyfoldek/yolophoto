import "package:ente_components/theme/yolo_style.dart";
import "package:ente_lock_screen/lock_screen_settings.dart";
import "package:flutter/material.dart";
import "package:shared_preferences/shared_preferences.dart";

/// Settings that exist only in YoloPhoto.
///
/// Look settings are mirrored into [YoloStyle]; everything else is read
/// directly by the screens and services that need it.
class YoloSettings extends ChangeNotifier {
  YoloSettings._();

  static final YoloSettings instance = YoloSettings._();

  static const _prefix = "yolo.";
  static const maxTileRadius = 28.0;
  static const maxTileGap = 8.0;

  SharedPreferences? _prefs;

  Future<void> init() async {
    if (_prefs != null) return;
    final prefs = await SharedPreferences.getInstance();
    _prefs = prefs;
    LockScreenSettings.keepScreenPrivate = blockScreenshots;
    final variant = prefs.getString("${_prefix}variant");
    final seed = prefs.getInt("${_prefix}seed");
    YoloStyle.instance.update(
      seed: seed == null ? null : Color(seed),
      variant: YoloVariant.values
          .where((value) => value.name == variant)
          .firstOrNull,
      amoled: prefs.getBool("${_prefix}amoled"),
      cornerScale: prefs.getDouble("${_prefix}cornerScale"),
      density: prefs.getInt("${_prefix}density"),
      material: prefs.getBool("${_prefix}material"),
    );
  }

  Future<void> setStyle({
    Color? seed,
    YoloVariant? variant,
    bool? amoled,
    double? cornerScale,
    int? density,
    bool? material,
  }) async {
    final style = YoloStyle.instance;
    style.update(
      seed: seed,
      variant: variant,
      amoled: amoled,
      cornerScale: cornerScale,
      density: density,
      material: material,
    );
    final prefs = _prefs;
    if (prefs == null) return;
    await Future.wait([
      prefs.setInt("${_prefix}seed", style.seed.toARGB32()),
      prefs.setString("${_prefix}variant", style.variant.name),
      prefs.setBool("${_prefix}amoled", style.amoled),
      prefs.setDouble("${_prefix}cornerScale", style.cornerScale),
      prefs.setInt("${_prefix}density", style.density),
      prefs.setBool("${_prefix}material", style.material),
    ]);
  }

  /// Whether the seed colour follows the system wallpaper.
  bool get useWallpaperColor => _bool("wallpaperColor", false);
  set useWallpaperColor(bool value) => _setBool("wallpaperColor", value);

  double get tileRadius => _double("tileRadius", 10);
  set tileRadius(double value) => _setDouble("tileRadius", value);

  double get tileGap => _double("tileGap", 3);
  set tileGap(double value) => _setDouble("tileGap", value);

  bool get showNavLabels => _bool("navLabels", true);
  set showNavLabels(bool value) => _setBool("navLabels", value);

  /// Removes location, camera and author data from photos before sharing.
  bool get cleanBeforeSharing => _bool("cleanBeforeSharing", true);
  set cleanBeforeSharing(bool value) => _setBool("cleanBeforeSharing", value);

  bool get blockScreenshots => _bool("blockScreenshots", false);
  set blockScreenshots(bool value) => _setBool("blockScreenshots", value);

  /// Locks the gallery as soon as the phone is laid face down.
  bool get flipToLock => _bool("flipToLock", false);
  set flipToLock(bool value) => _setBool("flipToLock", value);

  /// Blurs thumbnails so the gallery can be opened next to other people.
  bool get modestMode => _bool("modestMode", false);
  set modestMode(bool value) => _setBool("modestMode", value);

  bool _bool(String key, bool fallback) =>
      _prefs?.getBool("$_prefix$key") ?? fallback;

  double _double(String key, double fallback) =>
      _prefs?.getDouble("$_prefix$key") ?? fallback;

  void _setBool(String key, bool value) {
    _prefs?.setBool("$_prefix$key", value);
    notifyListeners();
  }

  void _setDouble(String key, double value) {
    _prefs?.setDouble("$_prefix$key", value);
    notifyListeners();
  }
}
