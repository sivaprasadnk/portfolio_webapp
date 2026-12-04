import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:insta_downloader_mobile/domain/models/insta_models.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class MediaStorageService {
  static const MethodChannel _nativeChannel = MethodChannel(
    'dev.sivaprasadnk.insta_downloader_mobile/native_media',
  );
  static const String _indexFileName = 'insta_library_index.json';
  static const String galleryAlbumName = 'Insta Downloader';

  Future<Directory> getLibraryDirectory() async {
    final baseDir = await getApplicationDocumentsDirectory();
    final libDir = Directory('${baseDir.path}/insta_library');
    if (!await libDir.exists()) {
      await libDir.create(recursive: true);
    }
    return libDir;
  }

  Future<Directory> getTempWorkDirectory() async {
    final tempDir = await getTemporaryDirectory();
    final workDir = Directory('${tempDir.path}/insta_work');
    if (!await workDir.exists()) {
      await workDir.create(recursive: true);
    }
    return workDir;
  }

  String sanitizeFileName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'insta_media';
    return cleaned.length > 72 ? cleaned.substring(0, 72).trim() : cleaned;
  }

  Future<List<SavedMediaRecord>> loadSavedRecords() async {
    try {
      final dir = await getLibraryDirectory();
      final indexFile = File('${dir.path}/$_indexFileName');
      if (!await indexFile.exists()) return const [];
      final content = await indexFile.readAsString();
      final decoded = jsonDecode(content);
      if (decoded is! List) return const [];
      final records = <SavedMediaRecord>[];
      for (final raw in decoded) {
        if (raw is Map<String, dynamic>) {
          final record = SavedMediaRecord.fromJson(raw);
          if (record.filePath.isNotEmpty &&
              await File(record.filePath).exists()) {
            records.add(record);
          }
        }
      }
      records.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      return records;
    } catch (_) {
      return const [];
    }
  }

  @visibleForTesting
  static bool shouldSaveToPublicDownloads({
    required bool isWeb,
    required bool isAndroid,
    required bool savedToGallery,
  }) => !isWeb && isAndroid && !savedToGallery;

  Future<SavedMediaRecord> persistDownloadedFile({
    required File tempFile,
    required String shortcode,
    required String title,
    required String author,
    required String qualityLabel,
    required String container,
    required String thumbnailUrl,
  }) async {
    final libDir = await getLibraryDirectory();
    final safeBase = sanitizeFileName('${author}_${shortcode}_$qualityLabel');
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final ext = container.toLowerCase().replaceAll('.', '');
    final fileName = '${safeBase}_$timestamp.$ext';
    final destPath = '${libDir.path}/$fileName';

    final savedFile = await tempFile.copy(destPath);
    await deleteTempFile(tempFile.path);
    final sizeBytes = await savedFile.length();

    var savedToGallery = false;
    final lowerExt = ext.toLowerCase();
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      try {
        if (lowerExt == 'mp4' || lowerExt == 'mov') {
          await Gal.putVideo(savedFile.path, album: galleryAlbumName);
          savedToGallery = true;
        } else if (lowerExt == 'jpg' ||
            lowerExt == 'jpeg' ||
            lowerExt == 'png') {
          await Gal.putImage(savedFile.path, album: galleryAlbumName);
          savedToGallery = true;
        }
      } catch (_) {
        savedToGallery = false;
      }
    }

    String? publicDownloadsUri;
    // Only save to MediaStore.Downloads when the file was not already added
    // to the device Gallery (e.g., non-media .txt/.json exports or fallback),
    // so media files are never duplicated on the device.
    if (shouldSaveToPublicDownloads(
      isWeb: kIsWeb,
      isAndroid: Platform.isAndroid,
      savedToGallery: savedToGallery,
    )) {
      try {
        final mimeType = switch (lowerExt) {
          'mp4' => 'video/mp4',
          'jpg' || 'jpeg' => 'image/jpeg',
          'png' => 'image/png',
          'txt' => 'text/plain',
          'json' => 'application/json',
          _ => 'application/octet-stream',
        };
        publicDownloadsUri = await _nativeChannel.invokeMethod<String>(
          'saveFileToPublicDownloads',
          {
            'filePath': savedFile.path,
            'fileName': fileName,
            'mimeType': mimeType,
          },
        );
      } catch (_) {
        publicDownloadsUri = null;
      }
    }

    final record = SavedMediaRecord(
      id: '${shortcode}_$timestamp',
      shortcode: shortcode,
      title: title,
      author: author,
      qualityLabel: qualityLabel,
      container: ext.toUpperCase(),
      filePath: savedFile.path,
      savedAt: DateTime.now(),
      sizeBytes: sizeBytes,
      savedToGallery: savedToGallery,
      thumbnailUrl: thumbnailUrl,
      publicDownloadsUri: publicDownloadsUri,
    );

    final existing = await loadSavedRecords();
    final updated = [record, ...existing];
    await _saveIndex(updated);
    return record;
  }

  Future<SavedMediaRecord> persistTextAsset({
    required String content,
    required String shortcode,
    required String title,
    required String author,
    required String qualityLabel,
    required String extension,
    required String thumbnailUrl,
  }) async {
    final workDir = await getTempWorkDirectory();
    final tempFile = File(
      '${workDir.path}/text_${DateTime.now().millisecondsSinceEpoch}.$extension',
    );
    await tempFile.writeAsString(content, flush: true);
    return persistDownloadedFile(
      tempFile: tempFile,
      shortcode: shortcode,
      title: title,
      author: author,
      qualityLabel: qualityLabel,
      container: extension,
      thumbnailUrl: thumbnailUrl,
    );
  }

  Future<void> deleteRecord(SavedMediaRecord record) async {
    try {
      final f = File(record.filePath);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
    final existing = await loadSavedRecords();
    final filtered = existing.where((r) => r.id != record.id).toList();
    await _saveIndex(filtered);
  }

  Future<void> clearAllRecords() async {
    final existing = await loadSavedRecords();
    for (final rec in existing) {
      try {
        final f = File(rec.filePath);
        if (await f.exists()) {
          await f.delete();
        }
      } catch (_) {}
    }
    await _saveIndex(const []);
  }

  Future<void> shareRecord(SavedMediaRecord record) async {
    final file = File(record.filePath);
    if (!await file.exists()) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: '${record.title} (${record.author})',
      ),
    );
  }

  Future<bool> openSystemDownloadsFolder() async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final ok = await _nativeChannel.invokeMethod<bool>(
          'openDownloadsFolder',
        );
        return ok ?? false;
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  Future<void> deleteTempFile(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }

  Future<void> _saveIndex(List<SavedMediaRecord> records) async {
    final dir = await getLibraryDirectory();
    final indexFile = File('${dir.path}/$_indexFileName');
    final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
    await indexFile.writeAsString(encoded, flush: true);
  }
}

