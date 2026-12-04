import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:insta_downloader_mobile/data/repositories/insta_downloader_repository.dart';
import 'package:insta_downloader_mobile/data/services/app_update_service.dart';
import 'package:insta_downloader_mobile/data/services/insta_extractor_service.dart';
import 'package:insta_downloader_mobile/data/services/media_storage_service.dart';
import 'package:insta_downloader_mobile/domain/models/insta_models.dart';
import 'package:insta_downloader_mobile/main.dart';
import 'package:insta_downloader_mobile/ui/view_models/insta_downloader_view_model.dart';

class _InMemoryStorageService extends MediaStorageService {
  final List<SavedMediaRecord> _records = [];

  @override
  Future<List<SavedMediaRecord>> loadSavedRecords() async =>
      List.unmodifiable(_records);

  @override
  Future<SavedMediaRecord> persistTextAsset({
    required String content,
    required String shortcode,
    required String title,
    required String author,
    required String qualityLabel,
    required String extension,
    required String thumbnailUrl,
  }) async {
    final rec = SavedMediaRecord(
      id: '${shortcode}_${DateTime.now().millisecondsSinceEpoch}',
      shortcode: shortcode,
      title: title,
      author: author,
      qualityLabel: qualityLabel,
      container: extension.toUpperCase(),
      filePath: '/mock/insta_library/$shortcode.$extension',
      savedAt: DateTime.now(),
      sizeBytes: content.length,
      savedToGallery: false,
      thumbnailUrl: thumbnailUrl,
    );
    _records.insert(0, rec);
    return rec;
  }

  @override
  Future<void> deleteRecord(SavedMediaRecord record) async {
    _records.removeWhere((r) => r.id == record.id);
  }

  @override
  Future<void> clearAllRecords() async {
    _records.clear();
  }

  @override
  Future<void> deleteTempFile(String? path) async {}
}

class _FakeUpdateService extends AppUpdateService {
  @override
  Future<AppVersionInfo> getCurrentVersionInfo() async {
    return const AppVersionInfo(
      appName: 'Insta Downloader',
      packageName: 'dev.sivaprasadnk.insta_downloader_mobile',
      version: '1.0.0',
      buildNumber: '1',
    );
  }

  @override
  Future<AppUpdateCandidate?> checkForUpdate({
    required AppVersionInfo current,
  }) async {
    return null;
  }
}

void main() {
  group('InstaExtractorService URL & shortcode parsing', () {
    test('extracts shortcode from standard Reel and Post URLs', () {
      final r1 = InstaExtractorService.parseShortcode(
        'https://www.instagram.com/reel/C8ReelsNeon1/?igsh=MzRlODBiNWFlZA==',
      );
      expect(r1?.shortcode, 'C8ReelsNeon1');
      expect(r1?.typeHint, InstaMediaType.reel);

      final r2 = InstaExtractorService.parseShortcode(
        'https://www.instagram.com/p/C7SynthStudio/',
      );
      expect(r2?.shortcode, 'C7SynthStudio');

      final shared = InstaExtractorService.extractInstagramUrlFromText(
        'Watch this awesome reel! https://www.instagram.com/reel/C9AlpineDrone/?utm_source=ig_web_copy_link',
      );
      expect(
        shared,
        'https://www.instagram.com/reel/C9AlpineDrone/?utm_source=ig_web_copy_link',
      );
    });

    test('parses HTML meta tags and extracts Reel video via MockClient', () async {
      const sampleMeta =
          '<meta name="twitter:title" content="@instagram"/><meta property="og:description" content="Cat Reel #cats"/><meta property="og:video" content="/videos/Chunk8-jurw/1?audio=1"/>';
      expect(
        InstaExtractorService.extractHtmlMetaTag(sampleMeta, 'twitter:title'),
        '@instagram',
      );
      expect(
        InstaExtractorService.extractHtmlMetaTag(sampleMeta, 'og:video'),
        '/videos/Chunk8-jurw/1?audio=1',
      );

      final extractor = InstaExtractorService(
        clientFactory: () => MockClient((request) async {
          final url = request.url.toString();
          if (url.contains('eeinstagram.com/reel/Chunk8-jurw')) {
            return http.Response(sampleMeta, 200);
          }
          if (url.contains('eeinstagram.com/videos/Chunk8-jurw/1')) {
            return http.Response(
              '',
              302,
              headers: {
                'location': 'https://scontent.cdninstagram.com/o1/v/t2/reel.mp4',
                'x-video-width': '720',
                'x-video-height': '1280',
              },
            );
          }
          if (url.contains('eeinstagram.com/images/Chunk8-jurw/1')) {
            return http.Response(
              '',
              302,
              headers: {
                'location': 'https://scontent.cdninstagram.com/v/cover.jpg',
              },
            );
          }
          if (request.method == 'HEAD' && url.contains('reel.mp4')) {
            return http.Response('', 200, headers: {'content-length': '918120'});
          }
          return http.Response('ok', 200);
        }),
      );

      final reel = await extractor.extractPost(
        'https://www.instagram.com/reel/Chunk8-jurw/',
      );
      expect(reel.videoOptions, hasLength(1));
      expect(reel.videoOptions.first.container, 'MP4');
      expect(reel.videoOptions.first.resolution, '720x1280');
      expect(reel.videoOptions.first.sizeBytes, 918120);
      expect(
        reel.videoOptions.first.url,
        'https://scontent.cdninstagram.com/o1/v/t2/reel.mp4',
      );
      expect(reel.coverOptions, hasLength(1));
    });

    test('sanitizes Post not found placeholder metadata cleanly', () async {
      final extractor = InstaExtractorService(
        clientFactory: () => MockClient((request) async {
          final url = request.url.toString();
          if (url.contains('eeinstagram.com/reel/NoMeta123')) {
            return http.Response(
              '<meta name="twitter:title" content="Post not found"/>'
              '<meta property="og:description" content="Post not found"/>',
              200,
            );
          }
          if (url.contains('eeinstagram.com/videos/NoMeta123/1')) {
            return http.Response(
              '',
              302,
              headers: {
                'location': 'https://scontent.cdninstagram.com/o1/v/t2/reel.mp4',
                'x-video-width': '1080',
                'x-video-height': '1920',
              },
            );
          }
          return http.Response('', 404);
        }),
      );

      final reel = await extractor.extractPost(
        'https://www.instagram.com/reel/NoMeta123/',
      );
      expect(reel.videoOptions, hasLength(1));
      expect(reel.title, isEmpty);
      expect(reel.caption, isEmpty);
      expect(reel.authorUsername, isEmpty);
      expect(reel.audioTitle, isEmpty);
    });
  });

  group('InstaDownloaderMobileApp UI & ViewModel', () {
    testWidgets('renders home screen, extracts sample Reel, and opens Settings', (
      WidgetTester tester,
    ) async {
      final storage = _InMemoryStorageService();
      final repo = InstaDownloaderRepository(storageService: storage);
      final vm = InstaDownloaderViewModel(
        repository: repo,
        updateService: _FakeUpdateService(),
      );

      await tester.pumpWidget(
        InstaDownloaderMobileApp(
          viewModel: vm,
          enableLaunchSideEffects: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Insta Downloader'), findsOneWidget);
      expect(find.text('Extract Reel'), findsOneWidget);

      // Tap sample reel chip
      final chipFinder = find.text('@neonvisuals.studio (1080p REEL)');
      await tester.ensureVisible(chipFinder);
      await tester.pumpAndSettle();
      await tester.tap(chipFinder);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(
        find.text('Cyberpunk Night City Motion Reel • 60FPS Vertical Cut'),
        findsOneWidget,
      );
      expect(find.text('1080p Full HD Reel (MP4 + Audio)'), findsOneWidget);

      // Open Settings sheet and verify Version Info + Check for Update
      await tester.tap(find.byTooltip('Settings & Updates'));
      await tester.pumpAndSettle();

      expect(find.text('Version 1.0.0 • Build 1'), findsOneWidget);
      expect(find.text('Check for Update'), findsOneWidget);
    });
  });
}
