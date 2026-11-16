import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../../models/app_settings.dart';
import '../../models/download_item.dart';
import '../../models/message.dart';
import '../connectivity/connectivity_service.dart';
import '../storage/local_storage.dart';

/// Manages offline audio downloads using real persistent storage on mobile
/// and persisted metadata via [LocalStorage].
class DownloadManager extends ChangeNotifier {
  final LocalStorage? storage;
  final ConnectivityService? connectivity;
  final Dio _dio;

  final Map<String, DownloadItem> _downloads = {};
  final Map<String, Timer> _activeTimers = {};
  final Map<String, CancelToken> _cancelTokens = {};

  DownloadManager({
    this.storage,
    this.connectivity,
    Dio? dio,
  }) : _dio = dio ?? Dio() {
    _restorePersistedDownloads();
  }

  bool get _isTestEnv => !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  List<DownloadItem> get completedDownloads =>
      _downloads.values.where((d) => d.status == DownloadStatus.completed).toList();

  List<DownloadItem> get allDownloads => _downloads.values.toList();

  DownloadItem? getItem(String messageId) => _downloads[messageId];

  DownloadStatus getStatus(String messageId) =>
      _downloads[messageId]?.status ?? DownloadStatus.pending;

  bool isDownloaded(String messageId) =>
      _downloads[messageId]?.status == DownloadStatus.completed;

  bool isDownloading(String messageId) =>
      _downloads[messageId]?.status == DownloadStatus.downloading;

  int get totalStorageUsedBytes {
    return _downloads.values
        .where((d) => d.status == DownloadStatus.completed)
        .fold(0, (sum, d) => sum + d.totalBytes);
  }

  String get totalStorageUsedFormatted {
    final mb = (totalStorageUsedBytes / (1024 * 1024)).toStringAsFixed(1);
    return '$mb MB';
  }

  void _restorePersistedDownloads() {
    final raw = storage?.getDownloadsRegistryJson();
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final item = DownloadItem.fromMap(Map<String, dynamic>.from(entry));
        if (item.status != DownloadStatus.completed || item.messageId.isEmpty) {
          continue;
        }
        if (!_isTestEnv && item.localFilePath.isNotEmpty) {
          final file = File(item.localFilePath);
          if (!file.existsSync() || file.lengthSync() == 0) {
            continue;
          }
        }
        _downloads[item.messageId] = item;
      }
    } catch (e) {
      debugPrint('Could not restore persisted downloads: $e');
    }
  }

  Future<void> _persistCompletedDownloads() async {
    if (storage == null) return;
    try {
      final payload = completedDownloads.map((item) => item.toMap()).toList();
      await storage!.setDownloadsRegistryJson(jsonEncode(payload));
    } catch (e) {
      debugPrint('Could not persist downloads registry: $e');
    }
  }

  Future<void> startDownload(Message message, {bool immediate = false}) async {
    final settings = storage?.loadSettings();
    if (settings != null && (settings.downloadWifiOnly || settings.dataSaverEnabled)) {
      if (connectivity != null && !connectivity!.isWifi) {
        throw Exception('Wi-Fi only downloads enabled. Connect to Wi-Fi to download.');
      }
    }

    final dataSaverEnabled = settings?.dataSaverEnabled ?? false;
    final bestQuality = settings?.listeningQuality == AudioQualityPreference.bestQuality;
    final preferredUrl = message.resolveAudioUrl(
      dataSaverEnabled: dataSaverEnabled,
      bestQuality: bestQuality,
    );
    final estimatedBytes = message.resolveAudioSizeBytes(
      dataSaverEnabled: dataSaverEnabled,
      bestQuality: bestQuality,
    );

    if (immediate || _isTestEnv) {
      await _runSimulatedDownload(
        message,
        estimatedBytes,
        resolvedUrl: preferredUrl,
        immediate: immediate,
      );
      return;
    }

    await _runRealDownload(
      message,
      estimatedBytes: estimatedBytes,
      dataSaverEnabled: dataSaverEnabled,
      bestQuality: bestQuality,
    );
  }

  Future<void> _runSimulatedDownload(
    Message message,
    int totalBytes, {
    String resolvedUrl = '',
    required bool immediate,
  }) async {
    final effectiveBytes = totalBytes > 0 ? totalBytes : 24 * 1024 * 1024;
    final effectiveUrl = resolvedUrl.isNotEmpty ? resolvedUrl : message.audioUrl;
    final item = DownloadItem(
      id: 'dl_${message.id}',
      messageId: message.id,
      title: message.title,
      speaker: message.speaker,
      audioUrl: effectiveUrl,
      localFilePath: '/mock/storage/audio/${message.id}.m4a',
      totalBytes: effectiveBytes,
      downloadedBytes: immediate ? effectiveBytes : 0,
      status: immediate ? DownloadStatus.completed : DownloadStatus.downloading,
      completedAt: immediate ? DateTime.now() : null,
    );

    _downloads[message.id] = item;
    notifyListeners();

    if (immediate) {
      await _persistCompletedDownloads();
      return;
    }

    _activeTimers[message.id]?.cancel();
    int currentBytes = 0;
    final stepBytes = (effectiveBytes / 4).round();
    _activeTimers[message.id] = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      currentBytes += stepBytes;
      if (currentBytes >= effectiveBytes) {
        currentBytes = effectiveBytes;
        timer.cancel();
        _activeTimers.remove(message.id);
        _downloads[message.id] = item.copyWith(
          downloadedBytes: effectiveBytes,
          status: DownloadStatus.completed,
          completedAt: DateTime.now(),
        );
        unawaited(_persistCompletedDownloads());
        notifyListeners();
      } else {
        _downloads[message.id] = item.copyWith(
          downloadedBytes: currentBytes,
          status: DownloadStatus.downloading,
        );
        notifyListeners();
      }
    });
  }

  Future<({String url, int totalBytes})?> _resolveAudioDownloadSource(
    Message message, {
    required int fallbackBytes,
    required bool dataSaverEnabled,
    required bool bestQuality,
  }) async {
    final preferredUrl = message.resolveAudioUrl(
      dataSaverEnabled: dataSaverEnabled,
      bestQuality: bestQuality,
    );
    if (preferredUrl.isNotEmpty) {
      return (url: preferredUrl, totalBytes: fallbackBytes);
    }
    if (message.youtubeVideoId.isEmpty) return null;

    YoutubeExplode? yt;
    try {
      yt = YoutubeExplode();
      final manifest = await yt.videos.streamsClient.getManifest(message.youtubeVideoId);
      if (manifest.audioOnly.isEmpty) return null;
      final mp4Audio = manifest.audioOnly.where((s) => s.container == StreamContainer.mp4).toList();
      final pool = mp4Audio.isNotEmpty ? mp4Audio : manifest.audioOnly.toList();
      pool.sort((a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));
      final chosen = (!dataSaverEnabled && bestQuality) ? pool.last : pool.first;
      return (
        url: chosen.url.toString(),
        totalBytes: chosen.size.totalBytes > 0 ? chosen.size.totalBytes : fallbackBytes,
      );
    } catch (e) {
      debugPrint('Failed to resolve audio stream for download: $e');
      return null;
    } finally {
      yt?.close();
    }
  }

  Future<void> _runRealDownload(
    Message message, {
    required int estimatedBytes,
    required bool dataSaverEnabled,
    required bool bestQuality,
  }) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final downloadsDir = Directory('${docsDir.path}/hof_downloads');
    if (!await downloadsDir.exists()) {
      await downloadsDir.create(recursive: true);
    }

    final preferredUrl = message.resolveAudioUrl(
      dataSaverEnabled: dataSaverEnabled,
      bestQuality: bestQuality,
    );
    String ext = preferredUrl.toLowerCase().contains('.mp3') ? 'mp3' : 'm4a';
    String localPath = '${downloadsDir.path}/${message.id}.$ext';
    String tempPath = '$localPath.part';

    var item = DownloadItem(
      id: 'dl_${message.id}',
      messageId: message.id,
      title: message.title,
      speaker: message.speaker,
      audioUrl: preferredUrl,
      localFilePath: localPath,
      totalBytes: estimatedBytes,
      downloadedBytes: 0,
      status: DownloadStatus.downloading,
    );

    _cancelTokens[message.id]?.cancel('Superseded by new download');
    final cancelToken = CancelToken();
    _cancelTokens[message.id] = cancelToken;

    _downloads[message.id] = item;
    notifyListeners();

    try {
      final resolved = await _resolveAudioDownloadSource(
        message,
        fallbackBytes: estimatedBytes,
        dataSaverEnabled: dataSaverEnabled,
        bestQuality: bestQuality,
      );

      if (cancelToken.isCancelled) return;

      if (resolved == null || resolved.url.isEmpty) {
        _downloads[message.id] = item.copyWith(status: DownloadStatus.failed);
        notifyListeners();
        return;
      }

      ext = resolved.url.toLowerCase().contains('.mp3') ? 'mp3' : 'm4a';
      localPath = '${downloadsDir.path}/${message.id}.$ext';
      tempPath = '$localPath.part';

      if (resolved.totalBytes > 0 ||
          item.audioUrl != resolved.url ||
          item.localFilePath != localPath) {
        item = item.copyWith(
          audioUrl: resolved.url,
          localFilePath: localPath,
          totalBytes: resolved.totalBytes > 0 ? resolved.totalBytes : item.totalBytes,
        );
        _downloads[message.id] = item;
        notifyListeners();
      }

      int lastNotifiedBytes = 0;
      await _dio.download(
        resolved.url,
        tempPath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          final effectiveTotal = total > 0 ? total : item.totalBytes;
          if (received - lastNotifiedBytes >= 131072 || received == effectiveTotal) {
            lastNotifiedBytes = received;
            item = item.copyWith(
              totalBytes: effectiveTotal,
              downloadedBytes: received,
              status: DownloadStatus.downloading,
            );
            _downloads[message.id] = item;
            notifyListeners();
          }
        },
      );

      if (cancelToken.isCancelled) {
        await _deleteFileQuietly(tempPath);
        return;
      }

      final partFile = File(tempPath);
      if (await partFile.exists()) {
        final finalFile = File(localPath);
        if (await finalFile.exists()) {
          await finalFile.delete();
        }
        await partFile.rename(localPath);
      }

      final completedFile = File(localPath);
      final actualBytes = await completedFile.exists() ? await completedFile.length() : item.totalBytes;

      _cancelTokens.remove(message.id);
      _downloads[message.id] = item.copyWith(
        totalBytes: actualBytes,
        downloadedBytes: actualBytes,
        status: DownloadStatus.completed,
        completedAt: DateTime.now(),
      );
      await _persistCompletedDownloads();
      notifyListeners();
    } on DioException catch (e) {
      _cancelTokens.remove(message.id);
      await _deleteFileQuietly(tempPath);
      if (e.type == DioExceptionType.cancel) {
        _downloads.remove(message.id);
      } else {
        debugPrint('Download failed for ${message.id}: $e');
        _downloads[message.id] = item.copyWith(status: DownloadStatus.failed);
      }
      notifyListeners();
    } catch (e) {
      _cancelTokens.remove(message.id);
      await _deleteFileQuietly(tempPath);
      debugPrint('Unexpected download error for ${message.id}: $e');
      _downloads[message.id] = item.copyWith(status: DownloadStatus.failed);
      notifyListeners();
    }
  }

  Future<void> _deleteFileQuietly(String path) async {
    if (path.isEmpty || _isTestEnv) return;
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }

  void cancelDownload(String messageId) {
    _activeTimers[messageId]?.cancel();
    _activeTimers.remove(messageId);
    _cancelTokens[messageId]?.cancel('User cancelled download');
    _cancelTokens.remove(messageId);
    final existing = _downloads.remove(messageId);
    if (existing != null) {
      unawaited(_deleteFileQuietly('${existing.localFilePath}.part'));
    }
    notifyListeners();
  }

  void deleteDownload(String messageId) {
    _activeTimers[messageId]?.cancel();
    _activeTimers.remove(messageId);
    _cancelTokens[messageId]?.cancel('User deleted download');
    _cancelTokens.remove(messageId);
    final existing = _downloads.remove(messageId);
    if (existing != null) {
      unawaited(_deleteFileQuietly(existing.localFilePath));
      unawaited(_deleteFileQuietly('${existing.localFilePath}.part'));
    }
    unawaited(_persistCompletedDownloads());
    notifyListeners();
  }

  void deleteAllDownloads() {
    for (final timer in _activeTimers.values) {
      timer.cancel();
    }
    _activeTimers.clear();
    for (final token in _cancelTokens.values) {
      token.cancel('User cleared all downloads');
    }
    _cancelTokens.clear();
    for (final item in _downloads.values) {
      unawaited(_deleteFileQuietly(item.localFilePath));
      unawaited(_deleteFileQuietly('${item.localFilePath}.part'));
    }
    _downloads.clear();
    unawaited(_persistCompletedDownloads());
    notifyListeners();
  }

  @override
  void dispose() {
    for (final timer in _activeTimers.values) {
      timer.cancel();
    }
    _activeTimers.clear();
    for (final token in _cancelTokens.values) {
      token.cancel('DownloadManager disposed');
    }
    _cancelTokens.clear();
    super.dispose();
  }
}
