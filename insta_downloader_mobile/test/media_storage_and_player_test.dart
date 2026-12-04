import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:insta_downloader_mobile/data/services/media_storage_service.dart';
import 'package:insta_downloader_mobile/domain/models/insta_models.dart';
import 'package:insta_downloader_mobile/ui/views/media_preview_dialog.dart';

void main() {
  test(
    'shouldSaveToPublicDownloads skips Android Downloads when already saved to Gallery',
    () {
      expect(
        MediaStorageService.shouldSaveToPublicDownloads(
          isWeb: false,
          isAndroid: true,
          savedToGallery: true,
        ),
        isFalse,
      );
      expect(
        MediaStorageService.shouldSaveToPublicDownloads(
          isWeb: false,
          isAndroid: true,
          savedToGallery: false,
        ),
        isTrue,
      );
      expect(
        MediaStorageService.shouldSaveToPublicDownloads(
          isWeb: true,
          isAndroid: true,
          savedToGallery: false,
        ),
        isFalse,
      );
      expect(
        MediaStorageService.shouldSaveToPublicDownloads(
          isWeb: false,
          isAndroid: false,
          savedToGallery: false,
        ),
        isFalse,
      );
    },
  );

  test('isVideoRecord and isImageRecord classify extensions cleanly', () {
    final videoRec = SavedMediaRecord(
      id: 'v1',
      shortcode: 'abc',
      title: 'Reel Video',
      author: '@creator',
      qualityLabel: '720p MP4',
      container: 'MP4',
      filePath: '/tmp/v1.mp4',
      savedAt: DateTime(2026),
      sizeBytes: 1024,
      savedToGallery: true,
      thumbnailUrl: '',
    );
    final imgRec = SavedMediaRecord(
      id: 'i1',
      shortcode: 'abc',
      title: 'Photo Slide',
      author: '@creator',
      qualityLabel: 'HD JPG',
      container: 'JPG',
      filePath: '/tmp/i1.jpg',
      savedAt: DateTime(2026),
      sizeBytes: 512,
      savedToGallery: true,
      thumbnailUrl: '',
    );
    final txtRec = SavedMediaRecord(
      id: 't1',
      shortcode: 'abc',
      title: 'Caption',
      author: '@creator',
      qualityLabel: 'TXT',
      container: 'TXT',
      filePath: '/tmp/t1.txt',
      savedAt: DateTime(2026),
      sizeBytes: 128,
      savedToGallery: false,
      thumbnailUrl: '',
    );

    expect(isVideoRecord(videoRec), isTrue);
    expect(isImageRecord(videoRec), isFalse);
    expect(isImageRecord(imgRec), isTrue);
    expect(isVideoRecord(imgRec), isFalse);
    expect(isVideoRecord(txtRec), isFalse);
    expect(isImageRecord(txtRec), isFalse);
  });

  testWidgets('text saved record preview renders contents and close/share actions', (
    tester,
  ) async {
    final tempDir = Directory.systemTemp.createTempSync('insta_preview_test_');
    addTearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final txtFile = File('${tempDir.path}/caption.txt')
      ..writeAsStringSync('Sample Instagram caption #reels');

    final record = SavedMediaRecord(
      id: 'txt_1',
      shortcode: 'Chunk8',
      title: 'Caption Export',
      author: '@creator',
      qualityLabel: 'Caption (.txt)',
      container: 'TXT',
      filePath: txtFile.path,
      savedAt: DateTime(2026, 11, 15),
      sizeBytes: txtFile.lengthSync(),
      savedToGallery: false,
      thumbnailUrl: '',
    );

    var shared = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showSavedMediaPreviewDialog(
                context: context,
                record: record,
                onShare: (_) async {
                  shared = true;
                },
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      if (find.text('Sample Instagram caption #reels').evaluate().isNotEmpty) {
        break;
      }
    }

    expect(find.text('Caption Export'), findsOneWidget);
    expect(find.text('Sample Instagram caption #reels'), findsOneWidget);

    await tester.tap(find.byTooltip('Share'));
    await tester.pump();
    expect(shared, isTrue);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Caption Export'), findsNothing);
  });

  testWidgets('video preview shows helpful message when local file is missing', (
    tester,
  ) async {
    final missingVideo = SavedMediaRecord(
      id: 'vid_missing',
      shortcode: 'Chunk8',
      title: 'Missing Reel',
      author: '@creator',
      qualityLabel: '720p MP4',
      container: 'MP4',
      filePath: '/nonexistent/path/missing_reel.mp4',
      savedAt: DateTime(2026, 11, 15),
      sizeBytes: 2048,
      savedToGallery: true,
      thumbnailUrl: '',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showSavedMediaPreviewDialog(
                context: context,
                record: missingVideo,
                onShare: (_) async {},
              ),
              child: const Text('Play'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Missing Reel'), findsOneWidget);
    expect(find.text('Local file not found on device.'), findsOneWidget);
  });
}
