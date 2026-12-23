import "package:ente_components/ente_components.dart";
import "package:ente_components/hugeicons.dart";
import "package:ente_lock_screen/lock_screen_settings.dart";
import "package:ente_pure_utils/ente_pure_utils.dart";
import "package:flutter/material.dart";
import "package:photos/core/event_bus.dart";
import "package:photos/events/gallery_layout_changed_event.dart";
import "package:photos/ui/settings/security/security_settings_page.dart";
import "package:photos/yolo/yolo_device.dart";
import "package:photos/yolo/yolo_settings.dart";
import "package:photos/yolo/yolo_strings.dart";

class PrivacySettingsPage extends StatefulWidget {
  const PrivacySettingsPage({super.key});

  @override
  State<PrivacySettingsPage> createState() => _PrivacySettingsPageState();
}

class _PrivacySettingsPageState extends State<PrivacySettingsPage> {
  final _settings = YoloSettings.instance;

  String _t(String ru, String en) => yolo(context, ru, en);

  @override
  Widget build(BuildContext context) {
    return SettingsPageScaffold(
      title: _t("Приватность", "Privacy"),
      children: [
        MenuGroupComponent(
          items: [
            _toggle(
              title: _t("Чистить фото перед отправкой", "Clean before sharing"),
              subtitle: _t(
                "Убирать место, модель телефона и автора",
                "Remove location, phone model and author",
              ),
              icon: HugeIcons.strokeRoundedLocationRemove01,
              value: () => _settings.cleanBeforeSharing,
              onChanged: () async =>
                  _settings.cleanBeforeSharing = !_settings.cleanBeforeSharing,
            ),
            _toggle(
              title: _t("Скромный режим", "Modest mode"),
              subtitle: _t(
                "Размывать миниатюры в галерее",
                "Blur thumbnails in the gallery",
              ),
              icon: HugeIcons.strokeRoundedBlur,
              value: () => _settings.modestMode,
              onChanged: () async {
                _settings.modestMode = !_settings.modestMode;
                Bus.instance.fire(GalleryLayoutChangedEvent());
              },
            ),
            _toggle(
              title: _t("Замок переворотом", "Flip to lock"),
              subtitle: _t(
                "Положите телефон экраном вниз, и галерея скроется",
                "Lay the phone face down to hide the gallery",
              ),
              icon: HugeIcons.strokeRoundedRotateSquare,
              value: () => _settings.flipToLock,
              onChanged: () async {
                _settings.flipToLock = !_settings.flipToLock;
                await YoloDevice.instance.syncFlipToLock();
              },
            ),
            _toggle(
              title: _t("Запретить скриншоты", "Block screenshots"),
              subtitle: _t(
                "И скрыть приложение в списке недавних",
                "And hide the app in the recents list",
              ),
              icon: HugeIcons.strokeRoundedCameraOff01,
              value: () => _settings.blockScreenshots,
              onChanged: () async {
                _settings.blockScreenshots = !_settings.blockScreenshots;
                LockScreenSettings.keepScreenPrivate =
                    _settings.blockScreenshots;
                await LockScreenSettings.instance.refreshScreenCover();
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        SettingsItem(
          title: _t("Блокировка и вход", "App lock and sign-in"),
          subtitle: _t(
            "Замок переворотом просит код, если он задан здесь",
            "Flip to lock asks for the code you set here",
          ),
          subtitleMaxLines: 2,
          icon: HugeIcons.strokeRoundedSquareLock02,
          onTap: () async {
            await routeToPage(context, const SecuritySettingsPage());
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 20, 8, 24),
          child: Text(
            _t(
              "Отчёты об ошибках и сведения об источнике установки "
                  "никуда не отправляются: этот код удалён.",
              "Crash reports and install source data are never sent: "
                  "that code is removed.",
            ),
            style: TextStyles.mini.copyWith(
              color: context.componentColors.textLight,
            ),
          ),
        ),
      ],
    );
  }

  Widget _toggle({
    required String title,
    required String subtitle,
    required List<List<dynamic>> icon,
    required bool Function() value,
    required Future<void> Function() onChanged,
  }) {
    return SettingsItem(
      title: title,
      subtitle: subtitle,
      subtitleMaxLines: 2,
      icon: icon,
      trailing: ToggleSwitchComponent.async(
        value: value,
        onChanged: () async {
          await onChanged();
          if (mounted) setState(() {});
        },
      ),
    );
  }
}
