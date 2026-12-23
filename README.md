<p align="center"><img src="docs/icon.svg" width="120" alt="YoloPhoto"></p>

<h1 align="center">YoloPhoto</h1>

<p align="center">Шифрованная галерея, которая убирает место съёмки<br>перед отправкой</p>

<p align="center">
  <img src="https://img.shields.io/badge/Android-8%2B-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Android: 8+">
  <a href="https://github.com/ente/ente"><img src="https://img.shields.io/badge/%D0%BE%D1%81%D0%BD%D0%BE%D0%B2%D0%B0-Ente_Photos_1.3.72-6750A4?style=for-the-badge" alt="основа: Ente Photos 1.3.72"></a>
  <img src="https://img.shields.io/badge/%D0%BB%D0%B8%D1%86%D0%B5%D0%BD%D0%B7%D0%B8%D1%8F-AGPL--3.0-4F378B?style=for-the-badge" alt="лицензия: AGPL-3.0">
</p>

<p align="center"><a href="https://yolo.pyfold.org"><b>Скачать APK</b></a></p>

Приложение лежит в `mobile/apps/photos`, вариант сборки `yolo`, пакет `org.pyfold.yolophoto`. Ставится рядом с обычным Ente.

## Что изменено

- Палитра Material 3 от любого цвета или от обоев, 6 характеров палитры, чёрный фон.
- Скругления, размер строк, скругление фото и отступы настраиваются.
- Плавающая нижняя панель, крупные карточки и кнопки, свои иконка и заставка.
- Перед отправкой из фото и видео убираются место, модель телефона и автор.
- Скромный режим, замок переворотом, запрет скриншотов.
- Поиск по цвету, считается только на телефоне.
- Удалены Sentry, push через Firebase, отправка источника установки и проверка обновлений Ente.

Новый код лежит в `mobile/apps/photos/lib/yolo` и
`mobile/packages/ente_components/lib/theme/yolo_style.dart`.

## Сборка

Нужны Flutter, Rust с целью `aarch64-linux-android`, `cargo-ndk`, Android SDK и NDK 28.2.

1. `cd rust && cargo codegen frb photos` (создаёт привязки Rust, их нет в архиве)
2. Создать `mobile/apps/photos/android/key.properties` со своим ключом:
   `storeFile`, `storePassword`, `keyAlias`, `keyPassword`
3. `cd mobile/apps/photos && flutter pub get`
4. `flutter build apk --release --flavor yolo --dart-define=cronetHttpNoPlay=true --target-platform android-arm64`
   Свой сервер задаётся ключом `--dart-define=endpoint=https://адрес`, без него используется сервер Ente.

## Лицензия

[AGPL-3.0](LICENSE), как у оригинала. Неофициальный форк, с Ente не связан.
