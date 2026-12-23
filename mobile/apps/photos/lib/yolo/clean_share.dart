import "package:ente_components/ente_components.dart";
import "package:flutter/material.dart";
import "package:logging/logging.dart";
import "package:photos/yolo/metadata_cleaner.dart";
import "package:photos/yolo/yolo_settings.dart";
import "package:photos/yolo/yolo_strings.dart";

final _logger = Logger("CleanShare");

class CleanShareResult {
  const CleanShareResult(this.cleaned, this.failed);

  final List<String> cleaned;

  /// Originals that still carry their metadata.
  final List<String> failed;
}

Future<CleanShareResult> cleanForSharing(List<String> paths) async {
  if (!YoloSettings.instance.cleanBeforeSharing) {
    return CleanShareResult(paths, const []);
  }
  final cleaned = <String>[];
  final failed = <String>[];
  for (final path in paths) {
    try {
      cleaned.add(await MetadataCleaner.cleanCopy(path));
    } catch (e, s) {
      _logger.warning("could not clean a file before sharing", e, s);
      failed.add(path);
    }
  }
  return CleanShareResult(cleaned, failed);
}

/// Asks what to do with files that could not be cleaned.
///
/// Returns the files to share, or null when the user backs out.
Future<List<String>?> resolveUncleanFiles(
  BuildContext context,
  CleanShareResult result,
) async {
  if (result.failed.isEmpty) return result.cleaned;
  final count = result.failed.length;
  final total = count + result.cleaned.length;
  return showBottomSheetComponent<List<String>>(
    context: context,
    builder: (sheetContext) => BottomSheetComponent(
      title: yolo(context, "Метаданные остались", "Metadata is still there"),
      message: yolo(
        context,
        "Не удалось очистить файлы: $count из $total. В них могут быть "
            "место съёмки и модель телефона.",
        "Could not clean $count of $total files. They may contain the "
            "location and the phone model.",
      ),
      actions: [
        if (result.cleaned.isNotEmpty)
          ButtonComponent(
            label: yolo(context, "Отправить только чистые", "Send clean only"),
            onTap: () => Navigator.of(sheetContext).pop(result.cleaned),
          ),
        ButtonComponent(
          label: yolo(context, "Отправить как есть", "Send as they are"),
          variant: ButtonComponentVariant.critical,
          onTap: () => Navigator.of(
            sheetContext,
          ).pop([...result.cleaned, ...result.failed]),
        ),
      ],
    ),
  );
}
