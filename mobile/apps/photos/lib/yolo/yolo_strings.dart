import "package:flutter/widgets.dart";

/// Picks the Russian or English text for screens that exist only in YoloPhoto.
String yolo(BuildContext context, String ru, String en) =>
    Localizations.localeOf(context).languageCode == "ru" ? ru : en;
