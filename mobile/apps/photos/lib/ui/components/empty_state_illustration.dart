import "package:flutter/material.dart";
import "package:photos/yolo/ui/yolo_hero.dart";

/// The picture above an empty screen, drawn in the current palette.
class EmptyStateIllustration extends StatelessWidget {
  const EmptyStateIllustration({
    required this.assetPath,
    required this.size,
    super.key,
  });

  final String assetPath;
  final Size size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size.width,
    height: size.height,
    child: const FittedBox(child: YoloHero()),
  );
}
