import "package:ente_components/theme/text_styles.dart";
import "package:ente_components/theme/yolo_style.dart";
import "package:flutter/material.dart";
import "package:flutter_svg/flutter_svg.dart";

class YoloNavItem {
  const YoloNavItem({
    required this.label,
    required this.identifier,
    required this.outlineAsset,
    required this.filledAsset,
  });

  final String label;
  final String identifier;
  final String outlineAsset;
  final String filledAsset;
}

/// Floating Material 3 bar: a tinted pill slides behind the active tab.
class YoloNavBar extends StatelessWidget {
  const YoloNavBar({
    required this.items,
    required this.selectedIndex,
    required this.showLabels,
    required this.onTap,
    super.key,
  });

  static const height = 72.0;
  static const _inset = 6.0;

  final List<YoloNavItem> items;
  final int selectedIndex;
  final bool showLabels;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = YoloStyle.corner(height / 2);
    final count = items.length;
    final position = count < 2 ? 0.0 : selectedIndex * 2 / (count - 1) - 1;
    return Container(
      height: height,
      constraints: const BoxConstraints(maxWidth: 520),
      padding: const EdgeInsets.all(_inset),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            offset: Offset(0, 6),
            blurRadius: 18,
          ),
        ],
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(position, 0),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / count,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(radius - _inset),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < count; i++)
                Expanded(child: _button(context, items[i], i)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _button(BuildContext context, YoloNavItem item, int index) {
    final scheme = Theme.of(context).colorScheme;
    final selected = index == selectedIndex;
    final color = selected
        ? scheme.onPrimaryContainer
        : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      identifier: item.identifier,
      excludeSemantics: true,
      onTap: () => onTap(index),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(
              selected ? item.filledAsset : item.outlineAsset,
              width: 24,
              height: 24,
              colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
            ),
            if (showLabels) ...[
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                textScaler: TextScaler.noScaling,
                style: TextStyles.tiny.copyWith(
                  color: color,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
