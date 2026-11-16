import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/models/message.dart';
import '../../core/services/audio/player_controller.dart';
import '../../core/services/download/download_manager.dart';
import '../../core/services/repositories/messages_repository.dart';
import '../../core/services/storage/local_storage.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

class DownloadsScreen extends StatefulWidget {
  final DownloadManager downloadManager;
  final PlayerController playerController;
  final MessagesRepository? messagesRepository;
  final LocalStorage? storage;

  const DownloadsScreen({
    super.key,
    required this.downloadManager,
    required this.playerController,
    this.messagesRepository,
    this.storage,
  });

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> {
  late bool _wifiOnly;

  @override
  void initState() {
    super.initState();
    _wifiOnly = widget.storage?.getDownloadWifiOnly() ?? true;
  }

  void _toggleWifiOnly(bool val) {
    setState(() => _wifiOnly = val);
    widget.storage?.setDownloadWifiOnly(val);
  }

  Future<void> _playDownloadedItem(String messageId, String title, String speaker, String audioUrl) async {
    // If repository available, fetch full message
    Message? msg;
    if (widget.messagesRepository != null) {
      try {
        final messages = await widget.messagesRepository!.getMessages();
        msg = messages.cast<Message?>().firstWhere(
              (m) => m?.id == messageId,
              orElse: () => null,
            );
      } catch (_) {}
    }
    msg ??= Message(
      id: messageId,
      title: title,
      speaker: speaker,
      date: DateTime.now(),
      seriesId: 'downloaded',
      partNumber: 1,
      scriptureRef: 'Audio Message',
      scriptureTranslation: 'NKJV',
      duration: const Duration(minutes: 60),
      youtubeVideoId: '',
      audioUrl: audioUrl,
      standardAudioSizeBytes: 25165824,
      highAudioSizeBytes: 50331648,
      thumbnailUrl: 'https://images.unsplash.com/photo-1507692049790-de58290a4334?w=600&auto=format&fit=crop',
    );
    await widget.playerController.playMessage(msg);
  }

  void _confirmDelete(BuildContext context, String messageId, String title) {
    final colors = context.hofColors;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text('Delete Download', style: AppTypography.titleMedium(color: colors.textPrimary)),
        content: Text(
          'Remove "$title" from your offline storage?',
          style: AppTypography.bodyMedium(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: AppTypography.labelMedium(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: AppColors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.downloadManager.deleteDownload(messageId);
            },
            child: Text('Delete', style: AppTypography.labelMedium(color: AppColors.white)),
          ),
        ],
      ),
    );
  }

  void _confirmClearAll(BuildContext context) {
    final colors = context.hofColors;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        title: Text('Clear All Downloads', style: AppTypography.titleMedium(color: colors.textPrimary)),
        content: Text(
          'This will remove all downloaded audio messages from your device.',
          style: AppTypography.bodyMedium(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: AppTypography.labelMedium(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.error,
              foregroundColor: AppColors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.downloadManager.deleteAllDownloads();
            },
            child: Text('Clear All', style: AppTypography.labelMedium(color: AppColors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.hofColors;

    return Scaffold(
      appBar: AppBar(
        title: Text('Downloads & Storage', style: AppTypography.titleMedium(color: colors.textPrimary)),
        actions: [
          ListenableBuilder(
            listenable: widget.downloadManager,
            builder: (context, _) {
              if (widget.downloadManager.completedDownloads.isEmpty) return const SizedBox.shrink();
              return IconButton(
                icon: Icon(LucideIcons.trash2, size: 20, color: colors.textSecondary),
                tooltip: 'Clear All',
                onPressed: () => _confirmClearAll(context),
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: widget.downloadManager,
        builder: (context, _) {
          final items = widget.downloadManager.completedDownloads;
          final storageUsed = widget.downloadManager.totalStorageUsedFormatted;

          return ListView(
            padding: AppSpacing.screenPaddingAll,
            children: [
              // Storage Info Card
              Container(
                padding: const EdgeInsets.all(AppSpacing.s16),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: AppRadii.borderLg,
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: colors.brandTint,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(LucideIcons.hardDrive, color: colors.brand, size: 22),
                        ),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Offline Audio Storage',
                                style: AppTypography.titleSmall(color: colors.textPrimary),
                              ),
                              Text(
                                '$storageUsed used (${items.length} ${items.length == 1 ? 'message' : 'messages'})',
                                style: AppTypography.caption(color: colors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: AppSpacing.s24),
                    // Wi-Fi Only Switch
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Download on Wi-Fi Only',
                                style: AppTypography.bodyMedium(color: colors.textPrimary),
                              ),
                              Text(
                                'Prevents consuming your mobile data bundle.',
                                style: AppTypography.caption(color: colors.textMuted),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: _wifiOnly,
                          activeTrackColor: colors.brand,
                          onChanged: _toggleWifiOnly,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s20),

              Text(
                'DOWNLOADED MESSAGES',
                style: AppTypography.labelSmall(color: colors.textMuted, weight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.s8),

              if (items.isEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: AppRadii.borderMd,
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    children: [
                      Icon(LucideIcons.downloadCloud, size: 44, color: colors.textMuted),
                      const SizedBox(height: AppSpacing.s12),
                      Text(
                        'No Offline Downloads',
                        style: AppTypography.titleMedium(color: colors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tap the download icon on any message in the library to listen offline without internet.',
                        textAlign: TextAlign.center,
                        style: AppTypography.caption(color: colors.textSecondary),
                      ),
                    ],
                  ),
                )
              else
                ...items.map((item) {
                  final mb = (item.totalBytes / (1024 * 1024)).toStringAsFixed(1);
                  return Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.s8),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: AppRadii.borderMd,
                      border: Border.all(color: colors.border),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: colors.surfaceAlt,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: Icon(LucideIcons.play, color: colors.brand, size: 18),
                          onPressed: () => _playDownloadedItem(
                            item.messageId,
                            item.title,
                            item.speaker,
                            item.audioUrl,
                          ),
                        ),
                      ),
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleSmall(color: colors.textPrimary),
                      ),
                      subtitle: Text(
                        '${item.speaker} • $mb MB',
                        style: AppTypography.caption(color: colors.textSecondary),
                      ),
                      trailing: IconButton(
                        icon: Icon(LucideIcons.trash2, size: 18, color: colors.textMuted),
                        onPressed: () => _confirmDelete(context, item.messageId, item.title),
                      ),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}
