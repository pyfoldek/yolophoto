import "dart:math";

import "package:ente_components/theme/yolo_style.dart";
import "package:flutter/material.dart";

/// Two stacked photos drawn in the current palette, shown on first launch.
class YoloHero extends StatelessWidget {
  const YoloHero({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox(
        width: 240,
        height: 220,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: -pi / 15,
              child: _card(scheme.tertiaryContainer, null),
            ),
            Transform.rotate(
              angle: pi / 30,
              child: _card(scheme.primaryContainer, _Landscape(scheme)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(Color color, CustomPainter? painter) => Container(
    width: 168,
    height: 168,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(color: color, borderRadius: YoloStyle.radius(48)),
    child: painter == null ? null : CustomPaint(painter: painter),
  );
}

class _Landscape extends CustomPainter {
  const _Landscape(this.scheme);

  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawCircle(
      Offset(w * 0.7, h * 0.3),
      w * 0.12,
      Paint()..color = scheme.tertiary,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.72)
        ..quadraticBezierTo(w * 0.3, h * 0.3, w * 0.62, h * 0.74)
        ..lineTo(w * 0.62, h)
        ..lineTo(0, h),
      Paint()..color = scheme.primary,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.3, h)
        ..quadraticBezierTo(w * 0.72, h * 0.42, w * 1.05, h * 0.85)
        ..lineTo(w * 1.05, h),
      Paint()..color = scheme.secondary,
    );
  }

  @override
  bool shouldRepaint(_Landscape old) => old.scheme != scheme;
}
