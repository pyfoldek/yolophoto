import "dart:async";

import "package:ente_components/ente_components.dart";
import "package:flutter/material.dart";
import "package:photos/core/event_bus.dart";
import "package:photos/events/files_updated_event.dart";
import "package:photos/models/file/file.dart";
import "package:photos/models/file_load_result.dart";
import "package:photos/models/gallery_type.dart";
import "package:photos/models/selected_files.dart";
import "package:photos/ui/viewer/actions/file_selection_overlay_bar.dart";
import "package:photos/ui/viewer/gallery/empty_state.dart";
import "package:photos/ui/viewer/gallery/gallery.dart";
import "package:photos/ui/viewer/gallery/state/gallery_boundaries_provider.dart";
import "package:photos/ui/viewer/gallery/state/gallery_files_inherited_widget.dart";
import "package:photos/ui/viewer/gallery/state/selection_state.dart";
import "package:photos/yolo/color_index.dart";
import "package:photos/yolo/yolo_strings.dart";

class ColorSearchPage extends StatefulWidget {
  const ColorSearchPage({this.initialColor, super.key});

  final PhotoColor? initialColor;

  @override
  State<ColorSearchPage> createState() => _ColorSearchPageState();
}

class _ColorSearchPageState extends State<ColorSearchPage> {
  static const _maxColors = 3;

  final _index = ColorIndex.instance;
  final _selectedFiles = SelectedFiles();
  late final Set<PhotoColor> _colors = {?widget.initialColor};
  List<EnteFile> _files = const [];
  int _version = 0;
  Timer? _liveUpdate;
  bool _wasRunning = false;

  @override
  void initState() {
    super.initState();
    _index.addListener(_onIndexChanged);
    unawaited(_index.refresh());
    unawaited(_search());
  }

  @override
  void dispose() {
    _liveUpdate?.cancel();
    _index.removeListener(_onIndexChanged);
    _selectedFiles.dispose();
    super.dispose();
  }

  void _onIndexChanged() {
    if (!mounted) return;
    setState(() {});
    if (_wasRunning && !_index.isRunning) {
      _liveUpdate?.cancel();
      _liveUpdate = null;
      unawaited(_search());
    } else if (_index.isRunning) {
      _liveUpdate ??= Timer(const Duration(seconds: 2), () {
        _liveUpdate = null;
        unawaited(_search());
      });
    }
    _wasRunning = _index.isRunning;
  }

  Future<void> _search() async {
    final wanted = Set.of(_colors);
    final files = await _index.search(wanted);
    if (!mounted ||
        wanted.length != _colors.length ||
        !wanted.containsAll(_colors) ||
        // Rebuilding the grid would drop the selection being made.
        _selectedFiles.files.isNotEmpty) {
      return;
    }
    if (files.length == _files.length && _version > 0) {
      var same = true;
      for (var i = 0; same && i < files.length; i++) {
        same = files[i].generatedID == _files[i].generatedID;
      }
      if (same) return;
    }
    setState(() {
      _files = files;
      _version++;
    });
  }

  void _toggle(PhotoColor color) {
    _selectedFiles.clearAll();
    setState(() {
      if (!_colors.remove(color)) {
        if (_colors.length == _maxColors) _colors.remove(_colors.first);
        _colors.add(color);
      }
    });
    unawaited(_search());
  }

  @override
  Widget build(BuildContext context) {
    final files = _files;
    return GalleryBoundariesProvider(
      child: GalleryFilesState(
        child: Scaffold(
          appBar: AppBar(
            toolbarHeight: 72,
            leadingWidth: 70,
            leading: Center(
              child: IconButtonComponent(
                variant: IconButtonComponentVariant.primary,
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
            title: Text(
              yolo(context, "Поиск по цвету", "Search by colour"),
              style: TextStyles.display3.copyWith(
                color: context.componentColors.textBase,
              ),
            ),
          ),
          body: Column(
            children: [
              _swatches(),
              _status(),
              Expanded(
                child: SelectionState(
                  selectedFiles: _selectedFiles,
                  child: Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      Gallery(
                        key: ValueKey(_version),
                        initialFiles: files,
                        asyncLoader: (start, end, {limit, asc}) async =>
                            FileLoadResult(files, false),
                        reloadEvent: Bus.instance.on<FilesUpdatedEvent>(),
                        removalEventTypes: const {
                          EventType.deletedFromRemote,
                          EventType.deletedFromEverywhere,
                          EventType.hide,
                        },
                        tagPrefix: "yolo_color_search",
                        selectedFiles: _selectedFiles,
                        galleryType: GalleryType.searchResults,
                        enableFileGrouping: false,
                        emptyState: EmptyState(text: _emptyText()),
                      ),
                      FileSelectionOverlayBar(
                        GalleryType.searchResults,
                        _selectedFiles,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _emptyText() => _colors.isEmpty
      ? yolo(
          context,
          "Выберите цвет, можно до трёх сразу",
          "Pick a colour, or up to three",
        )
      : yolo(context, "Таких фото пока нет", "No such photos yet");

  Widget _swatches() {
    return SizedBox(
      height: 72,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: PhotoColor.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final color = PhotoColor.values[i];
          return ColorSwatchButton(
            color: color,
            selected: _colors.contains(color),
            onTap: () => _toggle(color),
          );
        },
      ),
    );
  }

  Widget _status() {
    final skipped = _index.skipped;
    if (!_index.isRunning && skipped == 0) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _index.isRunning
                ? yolo(
                    context,
                    "Разбираю цвета: ${_index.done} из ${_index.total}",
                    "Reading colours: ${_index.done} of ${_index.total}",
                  )
                : yolo(
                    context,
                    "Без миниатюры на телефоне: $skipped. Они появятся в "
                        "поиске, когда вы пролистаете до них в галерее.",
                    "No thumbnail on the phone: $skipped. They join the "
                        "search once you scroll past them in the gallery.",
                  ),
            style: TextStyles.mini.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (_index.isRunning && _index.total > 0) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: _index.done / _index.total,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
          ],
        ],
      ),
    );
  }
}

class ColorSwatchButton extends StatelessWidget {
  const ColorSwatchButton({
    required this.color,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final PhotoColor color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: yolo(context, color.ru, color.en),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Motion.standard,
          width: 56,
          decoration: BoxDecoration(
            color: color.swatch,
            borderRadius: BorderRadius.circular(selected ? 18 : 28),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 3 : 1,
            ),
          ),
          child: selected
              ? Icon(
                  Icons.check_rounded,
                  color: YoloStyle.onColor(color.swatch),
                )
              : null,
        ),
      ),
    );
  }
}
