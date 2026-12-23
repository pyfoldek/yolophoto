import "package:ente_components/ente_components.dart";
import "package:ente_components/hugeicons.dart";
import 'package:flutter/material.dart';
import "package:photos/service_locator.dart";
import "package:photos/ui/common/backup_flow_helper.dart";

class HomeHeaderWidget extends StatefulWidget {
  final Widget centerWidget;
  const HomeHeaderWidget({required this.centerWidget, super.key});

  @override
  State<HomeHeaderWidget> createState() => _HomeHeaderWidgetState();
}

class _HomeHeaderWidgetState extends State<HomeHeaderWidget> {
  @override
  Widget build(BuildContext context) {
    final showAddAlbumAction =
        !isLocalGalleryMode || permissionService.hasGrantedLimitedPermissions();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButtonComponent(
                variant: IconButtonComponentVariant.primary,
                shouldSurfaceExecutionStates: false,
                icon: const HugeIcon(icon: HugeIcons.strokeRoundedMenu01),
                onTap: () {
                  Scaffold.of(context).openDrawer();
                },
              ),
            ],
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: widget.centerWidget,
          ),
          showAddAlbumAction
              ? IconButtonComponent(
                  variant: IconButtonComponentVariant.primary,
                  shouldSurfaceExecutionStates: false,
                  icon: const HugeIcon(icon: HugeIcons.strokeRoundedUpload01),
                  onTap: () async => handleFullPermissionBackupFlow(context),
                )
              : const SizedBox(width: 46, height: 46),
        ],
      ),
    );
  }
}
