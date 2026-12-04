enum InstaMediaType {
  reel('REEL'),
  videoPost('VIDEO'),
  photoPost('PHOTO'),
  carousel('CAROUSEL');

  const InstaMediaType(this.badge);
  final String badge;
}

class InstaStreamOption {
  const InstaStreamOption({
    required this.id,
    required this.label,
    required this.qualityBadge,
    required this.container,
    required this.resolution,
    required this.sizeBytes,
    required this.url,
    required this.isVideo,
    this.slideIndex = 1,
    this.thumbnailUrl,
  });

  final String id;
  final String label;
  final String qualityBadge;
  final String container;
  final String resolution;
  final int sizeBytes;
  final String url;
  final bool isVideo;
  final int slideIndex;
  final String? thumbnailUrl;

  String get formattedSize {
    if (sizeBytes <= 0) return isVideo ? 'Direct Stream' : 'HD Image';
    final mb = sizeBytes / (1024 * 1024);
    if (mb >= 1.0) {
      return '${mb.toStringAsFixed(1)} MB';
    }
    final kb = sizeBytes / 1024;
    return '${kb.toStringAsFixed(0)} KB';
  }
}

class InstaCoverOption {
  const InstaCoverOption({
    required this.id,
    required this.label,
    required this.resolution,
    required this.url,
    this.slideIndex = 1,
  });

  final String id;
  final String label;
  final String resolution;
  final String url;
  final int slideIndex;
}

class InstaPostDetails {
  const InstaPostDetails({
    required this.shortcode,
    required this.canonicalUrl,
    required this.title,
    required this.caption,
    required this.hashtags,
    required this.authorUsername,
    required this.authorFullName,
    required this.authorAvatarUrl,
    required this.mediaType,
    required this.durationSeconds,
    required this.likeCount,
    required this.viewCount,
    required this.audioTitle,
    required this.primaryThumbnailUrl,
    required this.mediaOptions,
    required this.coverOptions,
  });

  final String shortcode;
  final String canonicalUrl;
  final String title;
  final String caption;
  final List<String> hashtags;
  final String authorUsername;
  final String authorFullName;
  final String authorAvatarUrl;
  final InstaMediaType mediaType;
  final int durationSeconds;
  final int likeCount;
  final int viewCount;
  final String audioTitle;
  final String primaryThumbnailUrl;
  final List<InstaStreamOption> mediaOptions;
  final List<InstaCoverOption> coverOptions;

  String get formattedDuration {
    if (durationSeconds <= 0) return mediaType.badge;
    final mins = durationSeconds ~/ 60;
    final secs = durationSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  List<InstaStreamOption> get videoOptions =>
      mediaOptions.where((m) => m.isVideo).toList(growable: false);

  List<InstaStreamOption> get photoOptions =>
      mediaOptions.where((m) => !m.isVideo).toList(growable: false);
}

enum DownloadPhase {
  idle,
  connecting,
  downloading,
  saving,
  completed,
  cancelled,
  error,
}

class ActiveDownloadTask {
  const ActiveDownloadTask({
    required this.optionId,
    required this.label,
    required this.phase,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.statusText = 'Connecting...',
  });

  final String optionId;
  final String label;
  final DownloadPhase phase;
  final int receivedBytes;
  final int totalBytes;
  final String statusText;

  double? get progress {
    if (totalBytes <= 0) return null;
    return (receivedBytes / totalBytes).clamp(0.0, 1.0);
  }
}

class SavedMediaRecord {
  const SavedMediaRecord({
    required this.id,
    required this.shortcode,
    required this.title,
    required this.author,
    required this.qualityLabel,
    required this.container,
    required this.filePath,
    required this.savedAt,
    required this.sizeBytes,
    required this.savedToGallery,
    required this.thumbnailUrl,
    this.publicDownloadsUri,
  });

  final String id;
  final String shortcode;
  final String title;
  final String author;
  final String qualityLabel;
  final String container;
  final String filePath;
  final DateTime savedAt;
  final int sizeBytes;
  final bool savedToGallery;
  final String thumbnailUrl;
  final String? publicDownloadsUri;

  String get formattedSize {
    if (sizeBytes <= 0) return '0 KB';
    final mb = sizeBytes / (1024 * 1024);
    if (mb >= 1.0) return '${mb.toStringAsFixed(1)} MB';
    final kb = sizeBytes / 1024;
    return '${kb.toStringAsFixed(0)} KB';
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'shortcode': shortcode,
    'title': title,
    'author': author,
    'qualityLabel': qualityLabel,
    'container': container,
    'filePath': filePath,
    'savedAt': savedAt.toIso8601String(),
    'sizeBytes': sizeBytes,
    'savedToGallery': savedToGallery,
    'thumbnailUrl': thumbnailUrl,
    'publicDownloadsUri': publicDownloadsUri,
  };

  factory SavedMediaRecord.fromJson(Map<String, dynamic> json) {
    return SavedMediaRecord(
      id: (json['id'] as String?) ?? '',
      shortcode: (json['shortcode'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Instagram Media',
      author: (json['author'] as String?) ?? '@instagram',
      qualityLabel: (json['qualityLabel'] as String?) ?? 'HD',
      container: (json['container'] as String?) ?? 'mp4',
      filePath: (json['filePath'] as String?) ?? '',
      savedAt:
          DateTime.tryParse((json['savedAt'] as String?) ?? '') ??
          DateTime.now(),
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      savedToGallery: (json['savedToGallery'] as bool?) ?? false,
      thumbnailUrl: (json['thumbnailUrl'] as String?) ?? '',
      publicDownloadsUri: json['publicDownloadsUri'] as String?,
    );
  }
}

class SampleReelItem {
  const SampleReelItem({
    required this.shortcode,
    required this.url,
    required this.title,
    required this.author,
    required this.badge,
    required this.durationLabel,
  });

  final String shortcode;
  final String url;
  final String title;
  final String author;
  final String badge;
  final String durationLabel;
}

