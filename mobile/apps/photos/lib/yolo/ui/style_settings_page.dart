import "package:ente_components/ente_components.dart";
import "package:ente_components/hugeicons.dart";
import "package:flutter/material.dart";
import "package:photos/core/event_bus.dart";
import "package:photos/events/gallery_layout_changed_event.dart";
import "package:photos/ui/notification/toast.dart";
import "package:photos/yolo/yolo_device.dart";
import "package:photos/yolo/yolo_settings.dart";
import "package:photos/yolo/yolo_strings.dart";

/// Colours, shapes and gallery look, all applied on the spot.
class StyleSettingsPage extends StatefulWidget {
  const StyleSettingsPage({super.key});

  @override
  State<StyleSettingsPage> createState() => _StyleSettingsPageState();
}

class _StyleSettingsPageState extends State<StyleSettingsPage> {
  final _settings = YoloSettings.instance;
  final _style = YoloStyle.instance;

  late double _hue = HSVColor.fromColor(_style.seed).hue;
  late double _corner = _style.cornerScale;
  late double _tileRadius = _settings.tileRadius;
  late double _tileGap = _settings.tileGap;

  String _t(String ru, String en) => yolo(context, ru, en);

  @override
  Widget build(BuildContext context) {
    return SettingsPageScaffold(
      title: _t("Стиль", "Style"),
      children: [
        _Preview(cornerScale: _corner, tileRadius: _tileRadius, gap: _tileGap),
        _title(_t("Дизайн", "Design")),
        _card([
          _chips(
            const [false, true],
            _style.material,
            (material) => material ? "Material" : _t("Новый", "New"),
            (material) {
              _settings.setStyle(material: material);
            },
          ),
        ]),
        _title(_t("Цвет", "Colour")),
        _card([
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [for (final seed in YoloStyle.presets) _swatch(seed)],
          ),
          const SizedBox(height: 16),
          _HueSlider(
            hue: _hue,
            label: _t("Свой оттенок", "Custom hue"),
            onChanged: (value) => setState(() => _hue = value),
            onChangeEnd: (value) =>
                _pickSeed(HSVColor.fromAHSV(1, value, 0.65, 0.75).toColor()),
          ),
        ]),
        const SizedBox(height: 8),
        _toggle(
          title: _t("Цвет обоев", "Wallpaper colour"),
          subtitle: _t("Палитра следует за обоями", "Follow the wallpaper"),
          icon: HugeIcons.strokeRoundedImage02,
          value: () => _settings.useWallpaperColor,
          onChanged: _toggleWallpaper,
        ),
        const SizedBox(height: 8),
        _toggle(
          title: _t("Чёрный фон", "Pure black"),
          subtitle: _t("Для OLED в тёмной теме", "For OLED in dark theme"),
          icon: HugeIcons.strokeRoundedMoon02,
          value: () => _style.amoled,
          onChanged: () => _settings.setStyle(amoled: !_style.amoled),
        ),
        _title(_t("Характер палитры", "Palette mood")),
        _card([
          _chips(YoloVariant.values, _style.variant, _variantName, (variant) {
            _settings.setStyle(variant: variant);
          }),
        ]),
        _title(_t("Форма", "Shape")),
        _card([
          _slider(
            label: _t("Скругление", "Corners"),
            value: _corner,
            min: YoloStyle.minCornerScale,
            max: YoloStyle.maxCornerScale,
            text: "${(_corner * 100).round()}%",
            onChanged: (value) => _corner = value,
            onChangeEnd: (value) => _settings.setStyle(cornerScale: value),
          ),
          const SizedBox(height: 8),
          _label(_t("Размер строк", "Row size")),
          const SizedBox(height: 12),
          _chips(const [0, 1, 2], _style.density, _densityName, (density) {
            _settings.setStyle(density: density);
          }),
        ]),
        _title(_t("Галерея", "Gallery")),
        _card([
          _slider(
            label: _t("Скругление фото", "Photo corners"),
            value: _tileRadius,
            min: 0,
            max: YoloSettings.maxTileRadius,
            text: "${_tileRadius.round()}",
            onChanged: (value) => _tileRadius = value,
            onChangeEnd: (value) {
              _settings.tileRadius = value;
              _refreshGalleries();
            },
          ),
          const SizedBox(height: 8),
          _slider(
            label: _t("Отступ между фото", "Gap between photos"),
            value: _tileGap,
            min: 0,
            max: YoloSettings.maxTileGap,
            text: "${_tileGap.round()}",
            onChanged: (value) => _tileGap = value.roundToDouble(),
            onChangeEnd: (value) {
              _settings.tileGap = value.roundToDouble();
              _refreshGalleries();
            },
          ),
        ]),
        const SizedBox(height: 8),
        _toggle(
          title: _t("Подписи в нижней панели", "Labels in the bottom bar"),
          icon: HugeIcons.strokeRoundedLayoutGrid,
          value: () => _settings.showNavLabels,
          onChanged: () async =>
              _settings.showNavLabels = !_settings.showNavLabels,
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Future<void> _pickSeed(Color seed) async {
    _settings.useWallpaperColor = false;
    await _settings.setStyle(seed: seed);
    if (mounted) {
      setState(() => _hue = HSVColor.fromColor(seed).hue);
    }
  }

  Future<void> _toggleWallpaper() async {
    if (_settings.useWallpaperColor) {
      _settings.useWallpaperColor = false;
      return;
    }
    final color = await YoloDevice.instance.wallpaperColor();
    if (!mounted) return;
    if (color == null) {
      showShortToast(context, _t("Нужен Android 12", "Needs Android 12"));
      return;
    }
    _settings.useWallpaperColor = true;
    await _settings.setStyle(seed: color);
    if (mounted) setState(() => _hue = HSVColor.fromColor(color).hue);
  }

  void _refreshGalleries() => Bus.instance.fire(GalleryLayoutChangedEvent());

  String _variantName(YoloVariant variant) => switch (variant) {
    YoloVariant.soft => _t("Мягкая", "Soft"),
    YoloVariant.vivid => _t("Сочная", "Vivid"),
    YoloVariant.playful => _t("Игривая", "Playful"),
    YoloVariant.exact => _t("Точная", "Exact"),
    YoloVariant.calm => _t("Спокойная", "Calm"),
    YoloVariant.mono => _t("Без цвета", "Mono"),
  };

  String _densityName(int density) => switch (density) {
    0 => _t("Плотно", "Compact"),
    1 => _t("Обычно", "Regular"),
    _ => _t("Крупно", "Large"),
  };

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 24, 8, 12),
    child: Text(
      text,
      style: TextStyles.large.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _label(String text) => Text(
    text,
    style: TextStyles.body.copyWith(color: context.componentColors.textBase),
  );

  Widget _card(List<Widget> children) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: context.componentColors.fillLight,
      borderRadius: YoloStyle.radius(Radii.button),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _toggle({
    required String title,
    String? subtitle,
    required List<List<dynamic>> icon,
    required bool Function() value,
    required Future<void> Function() onChanged,
  }) {
    return SettingsItem(
      title: title,
      subtitle: subtitle,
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

  Widget _swatch(Color seed) {
    final selected = !_settings.useWallpaperColor && _style.seed == seed;
    return Semantics(
      button: true,
      selected: selected,
      label: _t("Цвет", "Colour"),
      child: GestureDetector(
        onTap: () => _pickSeed(seed),
        child: AnimatedContainer(
          duration: Motion.standard,
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: seed,
            borderRadius: BorderRadius.circular(selected ? 16 : 24),
          ),
          child: selected
              ? const Icon(Icons.check_rounded, color: Colors.white)
              : null,
        ),
      ),
    );
  }

  Widget _chips<T>(
    List<T> values,
    T selected,
    String Function(T) name,
    ValueChanged<T> onSelected,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final value in values)
          ChoiceChip(
            label: Text(name(value)),
            selected: value == selected,
            showCheckmark: false,
            onSelected: (_) => setState(() => onSelected(value)),
            labelStyle: TextStyles.body.copyWith(
              color: value == selected ? scheme.onPrimary : scheme.onSurface,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            backgroundColor: scheme.surfaceContainerHighest,
            selectedColor: scheme.primary,
            side: BorderSide.none,
            shape: RoundedRectangleBorder(borderRadius: YoloStyle.radius(18)),
          ),
      ],
    );
  }

  Widget _slider({
    required String label,
    required double value,
    required double min,
    required double max,
    required String text,
    required ValueChanged<double> onChanged,
    required ValueChanged<double> onChangeEnd,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _label(label)),
            Text(
              text,
              style: TextStyles.bodyBold.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          label: label,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          onChanged: (value) => setState(() => onChanged(value)),
          onChangeEnd: onChangeEnd,
        ),
      ],
    );
  }
}

class _HueSlider extends StatelessWidget {
  const _HueSlider({
    required this.hue,
    required this.label,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final double hue;
  final String label;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          height: 28,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              colors: [
                for (var hue = 0.0; hue <= 360; hue += 30)
                  HSVColor.fromAHSV(1, hue % 360, 0.65, 0.85).toColor(),
              ],
            ),
          ),
        ),
        SliderTheme(
          data: const SliderThemeData(
            trackHeight: 28,
            activeTrackColor: Colors.transparent,
            inactiveTrackColor: Colors.transparent,
            thumbColor: Colors.white,
            overlayColor: Colors.transparent,
            thumbShape: RoundSliderThumbShape(enabledThumbRadius: 12),
            trackShape: RoundedRectSliderTrackShape(),
          ),
          child: Slider(
            value: hue.clamp(0, 359),
            max: 359,
            label: label,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            semanticFormatterCallback: (value) => "$label ${value.round()}",
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
      ],
    );
  }
}

/// A small gallery that reacts while the sliders move.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.cornerScale,
    required this.tileRadius,
    required this.gap,
  });

  final double cornerScale;
  final double tileRadius;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = [
      scheme.primary,
      scheme.tertiaryContainer,
      scheme.secondary,
      scheme.primaryContainer,
      scheme.tertiary,
      scheme.secondaryContainer,
      scheme.primaryFixedDim,
      scheme.outline,
    ];
    Widget row(int start) => Row(
      children: [
        for (var i = 0; i < 4; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(
            child: AspectRatio(
              aspectRatio: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors[start + i],
                  borderRadius: BorderRadius.circular(tileRadius.clamp(0, 18)),
                ),
              ),
            ),
          ),
        ],
      ],
    );
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(Radii.button * cornerScale),
        ),
        child: Column(
          children: [
            row(0),
            SizedBox(height: gap),
            row(4),
          ],
        ),
      ),
    );
  }
}
