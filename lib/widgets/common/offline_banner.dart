import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/constants/app_strings.dart';
import '../../core/services/connectivity/connectivity_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class OfflineBanner extends StatelessWidget {
  final ConnectivityService connectivityService;

  const OfflineBanner({
    super.key,
    required this.connectivityService,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: connectivityService,
      builder: (context, _) {
        if (connectivityService.isOnline) {
          return const SizedBox.shrink();
        }

        final timeFormatted = DateFormat('h:mm a').format(connectivityService.lastOnlineTime);

        return Container(
          width: double.infinity,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s16),
          color: Theme.of(context).brightness == Brightness.dark
              ? AppColors.darkSurfaceAlt
              : AppColors.lightTextPrimary,
          child: Row(
            children: [
              const Icon(
                LucideIcons.cloudOff,
                size: 16,
                color: AppColors.white,
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Text(
                  '${AppStrings.offlineMessage} ($timeFormatted)',
                  style: AppTypography.caption(color: AppColors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

