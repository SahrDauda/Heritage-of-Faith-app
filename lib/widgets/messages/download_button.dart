import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/download_item.dart';
import '../../core/models/message.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

class DownloadButton extends StatelessWidget {
  final Message message;
  final DownloadManager downloadManager;

  const DownloadButton({
    super.key,
    required this.message,
    required this.downloadManager,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return ListenableBuilder(
      listenable: downloadManager,
      builder: (context, _) {
        final item = downloadManager.getItem(message.id);
        final status = item?.status ?? DownloadStatus.pending;

        if (status == DownloadStatus.completed) {
          return IconButton(
            icon: Icon(LucideIcons.checkCircle2, color: colors.success, size: 20),
            tooltip: 'Downloaded (${item?.sizeFormatted})',
            onPressed: () {
              _showDeleteDialog(context, colors);
            },
          );
        }

        if (status == DownloadStatus.downloading) {
          final progress = item?.progress ?? 0.0;
          return Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                value: progress > 0 ? progress : null,
                strokeWidth: 2,
                color: colors.brand,
              ),
            ),
          );
        }

        if (status == DownloadStatus.failed) {
          return IconButton(
            icon: Icon(LucideIcons.refreshCw, color: colors.error, size: 20),
            tooltip: 'Download failed. Tap to retry',
            onPressed: () => downloadManager.startDownload(message),
          );
        }

        // Idle state: Download icon
        return IconButton(
          icon: Icon(LucideIcons.download, color: colors.textSecondary, size: 20),
          tooltip: message.standardAudioSizeBytes > 0
              ? 'Download audio (${message.standardSizeFormatted})'
              : 'Download audio',
          onPressed: () async {
            try {
              await downloadManager.startDownload(message);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(e.toString().replaceAll('Exception: ', ''), style: AppTypography.bodyMedium(color: AppColors.white)),
                    backgroundColor: colors.error,
                  ),
                );
              }
            }
          },
        );
      },
    );
  }

  void _showDeleteDialog(BuildContext context, HOFColors colors) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text('Delete Download?', style: AppTypography.titleMedium(color: colors.textPrimary)),
        content: Text(
          'Remove "${message.title}" from your downloaded messages to free up storage.',
          style: AppTypography.bodyMedium(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Cancel', style: AppTypography.labelLarge(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: colors.error),
            onPressed: () {
              downloadManager.deleteDownload(message.id);
              Navigator.of(context).pop();
            },
            child: Text('Delete', style: AppTypography.labelLarge(color: AppColors.white)),
          ),
        ],
      ),
    );
  }
}

