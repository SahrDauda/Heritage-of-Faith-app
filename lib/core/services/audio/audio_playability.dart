import '../../models/message.dart';
import '../download/download_manager.dart';
import '../repositories/messages_repository.dart';
import 'player_controller.dart';

/// Shared single source of truth for determining whether a [Message] has an
/// available, playable audio source and should appear in Audio listings.
class AudioPlayability {
  AudioPlayability._();

  static bool isPlayable(
    Message message, {
    MessagesRepository? repository,
    PlayerController? playerController,
    DownloadManager? downloadManager,
  }) {
    if (downloadManager != null && downloadManager.isDownloaded(message.id)) {
      return true;
    }
    if (!message.hasAudio) {
      return false;
    }
    if (playerController != null &&
        playerController.isMessageMarkedUnplayable(message)) {
      return false;
    }
    if (repository != null && !repository.isAudioPlayable(message)) {
      return false;
    }
    return true;
  }

  static List<Message> filterPlayable(
    Iterable<Message> messages, {
    MessagesRepository? repository,
    PlayerController? playerController,
    DownloadManager? downloadManager,
  }) {
    return messages
        .where(
          (m) => isPlayable(
            m,
            repository: repository,
            playerController: playerController,
            downloadManager: downloadManager,
          ),
        )
        .toList();
  }
}
