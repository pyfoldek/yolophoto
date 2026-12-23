# YoloPhoto

Форк [Ente Photos](https://github.com/ente-io/ente) (тег `photos-v1.3.72`) для Android.
Лицензия исходного проекта, AGPL-3.0, сохраняется. Приложение: `mobile/apps/photos`,
вариант сборки `yolo`, пакет `org.pyfold.yolophoto`, ставится рядом с обычным Ente.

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
