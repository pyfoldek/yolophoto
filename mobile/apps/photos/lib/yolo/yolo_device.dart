import "dart:async";
import "dart:io";

import "package:ente_lock_screen/lock_screen_settings.dart";
import "package:ente_lock_screen/ui/app_lock.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:logging/logging.dart";
import "package:photos/services/app_navigation_service.dart";
import "package:photos/yolo/yolo_settings.dart";

/// Talks to the Android side: wallpaper colour and the face-down sensor.
class YoloDevice with WidgetsBindingObserver {
  YoloDevice._();

  static final YoloDevice instance = YoloDevice._();

  static const _channel = MethodChannel("yolophoto/device");
  final _logger = Logger("YoloDevice");
  bool _started = false;

  Future<void> start() async {
    if (_started || !Platform.isAndroid) return;
    _started = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == "faceDown") await _lock();
    });
    WidgetsBinding.instance.addObserver(this);
    await syncFlipToLock();
    await refreshWallpaperColor();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(refreshWallpaperColor());
    }
  }

  Future<void> syncFlipToLock() async {
    await _invoke<void>("watchFaceDown", YoloSettings.instance.flipToLock);
  }

  /// Returns null before Android 12, which has no wallpaper palette.
  Future<Color?> wallpaperColor() async {
    final value = await _invoke<int>("wallpaperColor");
    return value == null ? null : Color(value);
  }

  Future<void> refreshWallpaperColor() async {
    if (!YoloSettings.instance.useWallpaperColor) return;
    final color = await wallpaperColor();
    if (color != null) await YoloSettings.instance.setStyle(seed: color);
  }

  Future<void> _lock() async {
    final context = AppNavigationService.instance.navigatorKey.currentContext;
    if (context != null &&
        context.mounted &&
        await LockScreenSettings.instance.shouldShowLockScreen() &&
        context.mounted) {
      unawaited(AppLock.of(context)?.showLockScreen(manual: true));
    }
    await _invoke<void>("hideApp");
  }

  Future<T?> _invoke<T>(String method, [Object? argument]) async {
    if (!Platform.isAndroid) return null;
    try {
      return await _channel.invokeMethod<T>(method, argument);
    } on PlatformException catch (e) {
      _logger.warning("$method failed", e);
    } on MissingPluginException {
      _logger.info("$method is not available here");
    }
    return null;
  }
}
