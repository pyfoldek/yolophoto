import "package:ente_components/ente_components.dart";
import "package:ente_components/hugeicons.dart";
import "package:ente_pure_utils/ente_pure_utils.dart";
import "package:flutter/material.dart";
import "package:photos/ui/tools/photo_review/review_old_photos_page.dart";
import "package:photos/ui/viewer/search_tab/search_tab_horizontal_scroll.dart";
import "package:photos/yolo/color_index.dart";
import "package:photos/yolo/ui/color_search_page.dart";
import "package:photos/yolo/yolo_strings.dart";

/// Colour search and quick clean-up at the top of the search tab.
class YoloToolsSection extends StatelessWidget {
  const YoloToolsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.componentColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: searchTabSectionHorizontalPadding,
            ),
            child: Text(
              yolo(context, "По цвету", "By colour"),
              style: TextStyles.display3.copyWith(color: colors.textBase),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 56,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: searchTabSectionHorizontalPadding,
              ),
              itemCount: PhotoColor.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final color = PhotoColor.values[i];
                return ColorSwatchButton(
                  color: color,
                  selected: false,
                  onTap: () => routeToPage(
                    context,
                    ColorSearchPage(initialColor: color),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: searchTabSectionHorizontalPadding,
            ),
            child: SettingsItem(
              title: yolo(context, "Разобрать фото", "Tidy up photos"),
              subtitle: yolo(
                context,
                "Свайпом: оставить или удалить",
                "Swipe to keep or delete",
              ),
              icon: HugeIcons.strokeRoundedSwipeLeft01,
              onTap: () async {
                await routeToPage(context, const ReviewOldPhotosPage());
              },
            ),
          ),
        ],
      ),
    );
  }
}
