import 'dart:convert';
import 'dart:io';

import 'package:insta_downloader_mobile/data/services/insta_extractor_service.dart';
import 'package:insta_downloader_mobile/data/services/media_storage_service.dart';
import 'package:insta_downloader_mobile/domain/models/insta_models.dart';

class InstaDownloaderRepository {
  InstaDownloaderRepository({
    InstaExtractorService? extractorService,
    MediaStorageService? storageService,
  }) : _extractorService = extractorService ?? InstaExtractorService(),
       _storageService = storageService ?? MediaStorageService();

  final InstaExtractorService _extractorService;
  final MediaStorageService _storageService;

  InstaExtractorService get extractorService => _extractorService;
  MediaStorageService get storageService => _storageService;

  Future<InstaPostDetails> extractPost(String rawUrl) {
    return _extractorService.extractPost(rawUrl);
  }

  void cancelActiveDownload() {
    _extractorService.cancelActiveOperations();
  }

  Future<SavedMediaRecord> downloadAndSaveMedia({
    required InstaPostDetails post,
    required InstaStreamOption option,
    required void Function(int receivedBytes, int totalBytes) onProgress,
  }) async {
    final workDir = await _storageService.getTempWorkDirectory();
    final ext = option.container.toLowerCase();
    final tempFile = File(
      '${workDir.path}/dl_${post.shortcode}_${option.id}_${DateTime.now().millisecondsSinceEpoch}.$ext',
    );

    try {
      await _extractorService.downloadMediaOption(
        option: option,
        destinationFile: tempFile,
        onProgress: onProgress,
      );

      return await _storageService.persistDownloadedFile(
        tempFile: tempFile,
        shortcode: post.shortcode,
        title: post.title,
        author: post.authorUsername,
        qualityLabel: option.label,
        container: option.container,
        thumbnailUrl: option.thumbnailUrl ?? post.primaryThumbnailUrl,
      );
    } finally {
      await _storageService.deleteTempFile(tempFile.path);
    }
  }

  Future<SavedMediaRecord> downloadAndSaveCover({
    required InstaPostDetails post,
    required InstaCoverOption cover,
    required void Function(int receivedBytes, int totalBytes) onProgress,
  }) async {
    final asStreamOption = InstaStreamOption(
      id: cover.id,
      label: cover.label,
      qualityBadge: 'COVER JPG',
      container: 'JPG',
      resolution: cover.resolution,
      sizeBytes: 0,
      url: cover.url,
      isVideo: false,
      slideIndex: cover.slideIndex,
      thumbnailUrl: cover.url,
    );
    return downloadAndSaveMedia(
      post: post,
      option: asStreamOption,
      onProgress: onProgress,
    );
  }

  Future<SavedMediaRecord> saveCaptionAndHashtags(InstaPostDetails post) {
    final buffer = StringBuffer()
      ..writeln('Title: ${post.title}')
      ..writeln('Creator: ${post.authorFullName} (${post.authorUsername})')
      ..writeln('URL: ${post.canonicalUrl}')
      ..writeln('Audio: ${post.audioTitle}')
      ..writeln()
      ..writeln('--- CAPTION ---')
      ..writeln(post.caption.isNotEmpty ? post.caption : '(No caption text)')
      ..writeln();
    if (post.hashtags.isNotEmpty) {
      buffer
        ..writeln('--- HASHTAGS (${post.hashtags.length}) ---')
        ..writeln(post.hashtags.join(' '));
    }

    return _storageService.persistTextAsset(
      content: buffer.toString(),
      shortcode: post.shortcode,
      title: post.title,
      author: post.authorUsername,
      qualityLabel: 'Caption & Hashtags',
      extension: 'txt',
      thumbnailUrl: post.primaryThumbnailUrl,
    );
  }

  Future<SavedMediaRecord> saveMetadataJson(InstaPostDetails post) {
    final payload = const JsonEncoder.withIndent('  ').convert({
      'shortcode': post.shortcode,
      'canonicalUrl': post.canonicalUrl,
      'title': post.title,
      'authorUsername': post.authorUsername,
      'authorFullName': post.authorFullName,
      'mediaType': post.mediaType.badge,
      'durationSeconds': post.durationSeconds,
      'likeCount': post.likeCount,
      'viewCount': post.viewCount,
      'audioTitle': post.audioTitle,
      'caption': post.caption,
      'hashtags': post.hashtags,
      'mediaCount': post.mediaOptions.length,
      'exportedAt': DateTime.now().toIso8601String(),
    });
    return _storageService.persistTextAsset(
      content: payload,
      shortcode: post.shortcode,
      title: post.title,
      author: post.authorUsername,
      qualityLabel: 'Metadata Snapshot',
      extension: 'json',
      thumbnailUrl: post.primaryThumbnailUrl,
    );
  }

  Future<List<SavedMediaRecord>> loadSavedLibrary() {
    return _storageService.loadSavedRecords();
  }

  Future<void> deleteLibraryRecord(SavedMediaRecord record) {
    return _storageService.deleteRecord(record);
  }

  Future<void> clearLibrary() {
    return _storageService.clearAllRecords();
  }

  Future<void> shareLibraryRecord(SavedMediaRecord record) {
    return _storageService.shareRecord(record);
  }

  Future<bool> openDownloadsFolder() {
    return _storageService.openSystemDownloadsFolder();
  }
}

