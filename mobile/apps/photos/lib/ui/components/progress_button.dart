import "dart:math" as math;

import "package:ente_components/ente_components.dart";
import "package:flutter/material.dart";

class ProgressButton extends StatelessWidget {
  const ProgressButton({
    required this.label,
    required this.onTap,
    this.variant = ButtonComponentVariant.primary,
    this.isDisabled = false,
    this.shouldShowSuccessState = true,
    this.progressLabel,
    this.progress,
    super.key,
  });

  final String label;
  final Future<void> Function() onTap;
  final ButtonComponentVariant variant;
  final bool isDisabled;
  final bool shouldShowSuccessState;
  final String? progressLabel;
  final double? progress;

  static final _progressInset =
      Radii.button - math.sqrt(Spacing.xs * (2 * Radii.button - Spacing.xs));

  /// The accent, moved towards the label colour until it reads against the
  /// button: the palette can be any colour, so a fixed shade is not enough.
  static Color _barColor(ColorTokens colors) {
    final surface = colors.fillBase.computeLuminance();
    for (var step = 0.0; step < 1; step += 0.1) {
      final color = Color.lerp(colors.primaryDark, colors.textReverse, step)!;
      final accent = color.computeLuminance();
      final contrast =
          (math.max(accent, surface) + 0.05) /
          (math.min(accent, surface) + 0.05);
      if (contrast >= 3) return color;
    }
    return colors.textReverse;
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = progressLabel != null;
    return ClipRRect(
      borderRadius: Radii.buttonBorder,
      clipBehavior: isBusy ? Clip.antiAlias : Clip.none,
      child: Stack(
        children: [
          ButtonComponent(
            label: progressLabel ?? label,
            variant: isBusy ? ButtonComponentVariant.neutral : variant,
            isDisabled: isDisabled && !isBusy,
            isBusy: isBusy,
            onTap: onTap,
            shouldSurfaceExecutionStates: !isBusy,
            shouldShowSuccessState: shouldShowSuccessState,
          ),
          if (isBusy)
            Positioned(
              left: _progressInset,
              right: _progressInset,
              bottom: 0,
              height: Spacing.xs,
              child: LinearProgressIndicator(
                value: progress,
                color: _barColor(context.componentColors),
                backgroundColor: Colors.transparent,
                borderRadius: BorderRadius.zero,
                trackGap: 0,
                stopIndicatorRadius: 0,
              ),
            ),
        ],
      ),
    );
  }
}
