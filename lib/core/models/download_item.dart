enum DownloadStatus {
  pending,
  downloading,
  completed,
  failed,
  paused,
}

class DownloadItem {
  final String id;
  final String messageId;
  final String title;
  final String speaker;
  final String audioUrl;
  final String localFilePath;
  final int totalBytes;
  final int downloadedBytes;
  final DownloadStatus status;
  final DateTime? completedAt;

  const DownloadItem({
    required this.id,
    required this.messageId,
    required this.title,
    required this.speaker,
    required this.audioUrl,
    required this.localFilePath,
    required this.totalBytes,
    required this.downloadedBytes,
    required this.status,
    this.completedAt,
  });

  double get progress => totalBytes > 0 ? downloadedBytes / totalBytes : 0.0;

  bool get isCompleted => status == DownloadStatus.completed;

  String get sizeFormatted {
    final mb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
    return '$mb MB';
  }

  DownloadItem copyWith({
    String? audioUrl,
    String? localFilePath,
    int? totalBytes,
    int? downloadedBytes,
    DownloadStatus? status,
    DateTime? completedAt,
  }) {
    return DownloadItem(
      id: id,
      messageId: messageId,
      title: title,
      speaker: speaker,
      audioUrl: audioUrl ?? this.audioUrl,
      localFilePath: localFilePath ?? this.localFilePath,
      totalBytes: totalBytes ?? this.totalBytes,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      status: status ?? this.status,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  factory DownloadItem.fromMap(Map<String, dynamic> map) {
    DownloadStatus status = DownloadStatus.pending;
    final statusStr = map['status'] as String?;
    if (statusStr == 'downloading') status = DownloadStatus.downloading;
    if (statusStr == 'completed') status = DownloadStatus.completed;
    if (statusStr == 'failed') status = DownloadStatus.failed;
    if (statusStr == 'paused') status = DownloadStatus.paused;

    return DownloadItem(
      id: map['id'] as String? ?? '',
      messageId: map['messageId'] as String? ?? '',
      title: map['title'] as String? ?? '',
      speaker: map['speaker'] as String? ?? '',
      audioUrl: map['audioUrl'] as String? ?? '',
      localFilePath: map['localFilePath'] as String? ?? '',
      totalBytes: map['totalBytes'] as int? ?? 0,
      downloadedBytes: map['downloadedBytes'] as int? ?? 0,
      status: status,
      completedAt: map['completedAt'] != null
          ? DateTime.tryParse(map['completedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'messageId': messageId,
      'title': title,
      'speaker': speaker,
      'audioUrl': audioUrl,
      'localFilePath': localFilePath,
      'totalBytes': totalBytes,
      'downloadedBytes': downloadedBytes,
      'status': status.name,
      'completedAt': completedAt?.toIso8601String(),
    };
  }
}

