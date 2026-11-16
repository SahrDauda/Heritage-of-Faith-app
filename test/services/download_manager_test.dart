import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hofapp/core/models/download_item.dart';
import 'package:hofapp/core/models/message.dart';
import 'package:hofapp/core/services/download/download_manager.dart';
import 'package:hofapp/core/services/storage/local_storage.dart';

void main() {
  group('DownloadManager Tests', () {
    final testMsg = Message(
      id: 'msg_test_1',
      title: 'Walking in Sonship',
      speaker: 'Pastor Wale',
      date: DateTime(2025, 2, 1),
      seriesId: 'series_sonship',
      partNumber: 1,
      scriptureRef: 'Romans 8:14',
      scriptureTranslation: 'NKJV',
      duration: const Duration(minutes: 50),
      youtubeVideoId: 'video_1',
      audioUrl: 'https://example.com/audio.mp3',
      standardAudioSizeBytes: 10 * 1024 * 1024, // 10 MB
      highAudioSizeBytes: 20 * 1024 * 1024,
      thumbnailUrl: '',
    );

    test('Initial download state is empty', () {
      final manager = DownloadManager();
      expect(manager.allDownloads, isEmpty);
      expect(manager.completedDownloads, isEmpty);
      expect(manager.isDownloaded('msg_test_1'), isFalse);
      expect(manager.isDownloading('msg_test_1'), isFalse);
      expect(manager.totalStorageUsedBytes, 0);
      manager.dispose();
    });

    test('startDownload creates downloading item and completes', () async {
      final manager = DownloadManager();
      await manager.startDownload(testMsg);

      expect(manager.isDownloading('msg_test_1'), isTrue);
      expect(manager.getItem('msg_test_1')?.status, DownloadStatus.downloading);

      // Wait for progress simulation to complete (4 steps * 50ms = 200ms)
      await Future.delayed(const Duration(milliseconds: 350));

      expect(manager.isDownloaded('msg_test_1'), isTrue);
      expect(manager.getItem('msg_test_1')?.status, DownloadStatus.completed);
      expect(manager.totalStorageUsedBytes, testMsg.standardAudioSizeBytes);
      expect(manager.totalStorageUsedFormatted, '10.0 MB');
      manager.dispose();
    });

    test('deleteDownload removes item and frees storage', () async {
      final manager = DownloadManager();
      await manager.startDownload(testMsg, immediate: true);

      expect(manager.isDownloaded('msg_test_1'), isTrue);
      manager.deleteDownload('msg_test_1');

      expect(manager.isDownloaded('msg_test_1'), isFalse);
      expect(manager.getItem('msg_test_1'), isNull);
      expect(manager.totalStorageUsedBytes, 0);
      manager.dispose();
    });

    test('Completed downloads persist in LocalStorage across instances and delete clears persistence', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorage(prefs);

      final manager1 = DownloadManager(storage: storage);
      await manager1.startDownload(testMsg, immediate: true);
      expect(manager1.isDownloaded('msg_test_1'), isTrue);
      expect(storage.getDownloadsRegistryJson(), contains('msg_test_1'));
      manager1.dispose();

      // Second instance restores registry from LocalStorage
      final manager2 = DownloadManager(storage: storage);
      expect(manager2.isDownloaded('msg_test_1'), isTrue);
      expect(manager2.totalStorageUsedBytes, testMsg.standardAudioSizeBytes);

      manager2.deleteDownload('msg_test_1');
      await Future<void>.delayed(Duration.zero);
      manager2.dispose();

      final manager3 = DownloadManager(storage: storage);
      expect(manager3.isDownloaded('msg_test_1'), isFalse);
      expect(manager3.totalStorageUsedBytes, 0);
      manager3.dispose();
    });
  });
}
