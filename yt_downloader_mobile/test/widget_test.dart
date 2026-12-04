import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:yt_downloader_mobile/data/services/app_update_service.dart';
import 'package:yt_downloader_mobile/data/services/media_storage_service.dart';
import 'package:yt_downloader_mobile/data/services/yt_extractor_service.dart';
import 'package:yt_downloader_mobile/domain/models/yt_models.dart';
import 'package:yt_downloader_mobile/main.dart';
import 'package:yt_downloader_mobile/ui/view_models/yt_downloader_view_model.dart';

class _FakeAppUpdateService extends AppUpdateService {
  _FakeAppUpdateService({this.nextUpdate});

  AppUpdateCandidate? nextUpdate;
  int checkCount = 0;
  int playStoreUpdateCount = 0;

  @override
  Future<AppVersionDetailsModel> loadVersionInfo() async {
    return const AppVersionDetailsModel(
      version: '1.0.1',
      buildNumber: '2',
      packageName: 'dev.sivaprasadnk.yt_downloader_mobile',
    );
  }

  @override
  Future<AppUpdateCandidate?> checkForUpdate({
    required AppVersionDetailsModel current,
  }) async {
    checkCount++;
    return nextUpdate;
  }

  @override
  Future<bool> performPlayStoreUpdate(
    AppUpdateCandidate candidate, {
    required String packageName,
  }) async {
    playStoreUpdateCount++;
    return true;
  }

  @override
  void dispose() {}
}

class _FakeExtractorService extends YtExtractorService {
  Completer<void>? downloadGate;
  bool ignoreCancelSignal = false;
  int downloadedUrlCount = 0;

  @override
  Future<YtVideoInfo> extractVideo(
    ParsedYoutubeTarget target, {
    String customEndpoint = '',
    bool allowAv1Mux = true,
  }) async {
    return YtVideoInfo(
      videoId: target.videoId,
      title: 'Me at the zoo',
      author: 'jawed',
      urlKind: target.kind,
      publishedText: '2005-04-23',
      lengthSeconds: 19,
      viewCount: 348000000,
      likeCount: 16500000,
      rating: 4.9,
      activeProviderNode: 'On-Device YouTube Engine',
      videoStreams: const [
        YtStreamOption(
          itag: '18',
          qualityLabel: '360p',
          container: 'mp4',
          codecs: 'avc1.42001E, mp4a.40.2',
          mimeType: 'video/mp4',
          downloadUrl: 'https://example.com/video.mp4',
          isAudioOnly: false,
          isCombined: true,
          resolutionHeight: 360,
          fps: 30,
          bitrate: 500000,
          contentLengthBytes: 2 * 1024 * 1024,
        ),
      ],
      audioStreams: const [
        YtStreamOption(
          itag: '140',
          qualityLabel: '128 kbps',
          container: 'm4a',
          codecs: 'mp4a.40.2',
          mimeType: 'audio/mp4',
          downloadUrl: 'https://example.com/audio.m4a',
          isAudioOnly: true,
          isCombined: false,
          bitrate: 128000,
          contentLengthBytes: 512 * 1024,
        ),
      ],
      thumbnails: YtThumbnailOption.buildForVideo(target.videoId),
    );
  }

  @override
  Future<void> downloadStreamToFile(
    YtStreamOption stream,
    String destPath, {
    required YtCancelToken cancelToken,
    void Function(int received, int? total)? onProgress,
  }) async {
    final total = stream.contentLengthBytes ?? (2 * 1024 * 1024);
    onProgress?.call(total ~/ 2, total);

    if (downloadGate != null) {
      final completer = Completer<void>();
      cancelToken.addListener(() {
        if (!ignoreCancelSignal && !completer.isCompleted) {
          completer.completeError(const YtDownloadCancelledException());
        }
      });
      downloadGate!.future.then((_) {
        if (!completer.isCompleted) completer.complete();
      });
      await completer.future;
    }

    if (cancelToken.isCancelled) {
      throw const YtDownloadCancelledException();
    }

    onProgress?.call(total, total);
  }

  @override
  Future<void> downloadUrlToFile(
    String rawUrl,
    String destPath, {
    Map<String, String>? headers,
    int? expectedBytes,
    int? durationSeconds,
    int initialChunkSize = 512 * 1024,
    YtCancelToken? cancelToken,
    void Function(int received, int? total)? onProgress,
    Future<Uri?> Function(int startTimeSecs)? refreshStreamUriOn403,
  }) async {
    downloadedUrlCount++;
    const total = 18 * 1024 * 1024;
    onProgress?.call(total ~/ 2, total);
    if (cancelToken?.isCancelled == true) {
      throw const YtDownloadCancelledException();
    }
    onProgress?.call(total, total);
  }

  @override
  void dispose() {}
}

class _InMemoryStorageService extends MediaStorageService {
  final List<SavedMediaItem> _items = [];
  int galleryVideoSaveCount = 0;
  int muxCallCount = 0;
  int downloadsSaveCount = 0;
  int openedDownloadsCount = 0;
  String? initialSharedText;
  final List<String> sharedTextsOut = [];
  void Function(String sharedText)? _sharedListener;

  void emitIncomingSharedLink(String text) {
    _sharedListener?.call(text);
  }

  @override
  Future<String> allocateDestinationPath(String rawFileName) async {
    return '/mock/library/$rawFileName';
  }

  @override
  Future<List<SavedMediaItem>> loadSavedItems() async {
    return List<SavedMediaItem>.unmodifiable(_items);
  }

  @override
  Future<SavedMediaItem> registerSavedFile({
    required String videoId,
    required String title,
    required String filePath,
    required String formatBadge,
    required SavedMediaKind kind,
    bool savedToGallery = false,
    bool savedToDownloads = false,
  }) async {
    final item = SavedMediaItem(
      id: 'item_${_items.length + 1}_$videoId',
      videoId: videoId,
      title: title,
      fileName: filePath.split('/').last,
      filePath: filePath,
      formatBadge: formatBadge,
      sizeBytes: 2 * 1024 * 1024,
      kind: kind,
      savedAt: DateTime(2026, 11, 14, 12, 0),
      savedToGallery: savedToGallery,
      savedToDownloads: savedToDownloads,
    );
    _items.insert(0, item);
    return item;
  }

  @override
  Future<SavedMediaItem> markSavedToGallery(SavedMediaItem target) async {
    final updated = target.copyWith(savedToGallery: true);
    final idx = _items.indexWhere((e) => e.id == target.id);
    if (idx >= 0) _items[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteSavedItem(SavedMediaItem target) async {
    _items.removeWhere((e) => e.id == target.id);
  }

  @override
  Future<void> clearLibrary() async {
    _items.clear();
  }

  @override
  Future<void> deleteTempFile(String filePath) async {}

  @override
  Future<void> saveVideoToGallery(String filePath) async {
    galleryVideoSaveCount++;
  }

  @override
  Future<void> saveImageToGallery(String filePath) async {}

  @override
  Future<bool> muxVideoAndAudio({
    required String videoPath,
    required String audioPath,
    required String outputPath,
    required String container,
  }) async {
    muxCallCount++;
    return true;
  }

  @override
  Future<bool> saveFileToPublicDownloads(
    String filePath, {
    required String fileName,
    required String mimeType,
  }) async {
    downloadsSaveCount++;
    return true;
  }

  @override
  Future<bool> openDownloadsFolder() async {
    openedDownloadsCount++;
    return true;
  }

  @override
  Future<void> shareText(String text) async {
    sharedTextsOut.add(text);
  }

  @override
  Future<String?> consumeInitialSharedText() async {
    final val = initialSharedText;
    initialSharedText = null;
    return val;
  }

  @override
  void listenForSharedText(void Function(String sharedText) onShared) {
    _sharedListener = onShared;
  }
}

void main() {
  group('ParsedYoutubeTarget.tryParse', () {
    test('parses standard watch, shorts, music, youtu.be, and raw IDs', () {
      final watch = ParsedYoutubeTarget.tryParse(
        'https://www.youtube.com/watch?v=jNQXAC9IVRw&t=15s',
      );
      expect(watch, isNotNull);
      expect(watch!.videoId, 'jNQXAC9IVRw');
      expect(watch.kind, YtUrlKind.watch);
      expect(watch.startSeconds, 15);

      final shorts = ParsedYoutubeTarget.tryParse(
        'https://youtube.com/shorts/_cMxraX_5RE?feature=share',
      );
      expect(shorts, isNotNull);
      expect(shorts!.videoId, '_cMxraX_5RE');
      expect(shorts.kind, YtUrlKind.shorts);

      final music = ParsedYoutubeTarget.tryParse(
        'https://music.youtube.com/watch?v=aqz-KE-bpKQ',
      );
      expect(music, isNotNull);
      expect(music!.kind, YtUrlKind.music);

      final raw = ParsedYoutubeTarget.tryParse('jNQXAC9IVRw');
      expect(raw, isNotNull);
      expect(raw!.kind, YtUrlKind.rawId);
    });

    test('extracts YouTube link embedded inside mobile Share-sheet text', () {
      final shared = ParsedYoutubeTarget.tryParse(
        'Watch "Me at the zoo" on YouTube! https://youtu.be/jNQXAC9IVRw?si=abc123.',
      );
      expect(shared, isNotNull);
      expect(shared!.videoId, 'jNQXAC9IVRw');
      expect(shared.kind, YtUrlKind.shortLink);
    });

    test('parses ytdownloader:// custom deep links', () {
      final deepByParam = ParsedYoutubeTarget.tryParse(
        'ytdownloader://watch?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3DjNQXAC9IVRw',
      );
      expect(deepByParam, isNotNull);
      expect(deepByParam!.videoId, 'jNQXAC9IVRw');

      final deepById = ParsedYoutubeTarget.tryParse(
        'ytdownloader://watch/jNQXAC9IVRw',
      );
      expect(deepById, isNotNull);
      expect(deepById!.videoId, 'jNQXAC9IVRw');
    });
  });

  group('AppUpdateService version comparison', () {
    test('parses semver and build numbers and compares remote releases', () {
      expect(
        AppUpdateService.parseSemVer('yt-downloader-v1.0.2+3'),
        ('1.0.2', 3),
      );
      expect(AppUpdateService.parseSemVer('v1.2.0'), ('1.2.0', null));

      expect(
        AppUpdateService.isRemoteNewer(
          remoteVersion: '1.0.2',
          remoteBuild: null,
          currentVersion: '1.0.1',
          currentBuild: 2,
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isRemoteNewer(
          remoteVersion: '1.0.1',
          remoteBuild: 3,
          currentVersion: '1.0.1',
          currentBuild: 2,
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isRemoteNewer(
          remoteVersion: '1.0.1',
          remoteBuild: 2,
          currentVersion: '1.0.1',
          currentBuild: 2,
        ),
        isFalse,
      );
    });
  });

  group('MediaStorageService disk persistence', () {
    test('allocates unique file paths, persists index, and deletes cleanly',
        () async {
      final tempDir =
          await Directory.systemTemp.createTemp('yt_dl_storage_test_');
      try {
        final service =
            MediaStorageService(baseDirectoryResolver: () async => tempDir);

        final path1 = await service.allocateDestinationPath('Me_at_zoo.mp4');
        await File(path1).writeAsBytes(List<int>.filled(4096, 1), flush: true);

        final saved = await service.registerSavedFile(
          videoId: 'jNQXAC9IVRw',
          title: 'Me at the zoo',
          filePath: path1,
          formatBadge: '360p MP4',
          kind: SavedMediaKind.video,
        );
        expect(saved.sizeBytes, 4096);

        // Second allocation with same name gets _(2) suffix instead of clobbering
        final path2 = await service.allocateDestinationPath('Me_at_zoo.mp4');
        expect(path2, contains('Me_at_zoo_(2).mp4'));

        final loaded = await service.loadSavedItems();
        expect(loaded.length, 1);
        expect(loaded.first.title, 'Me at the zoo');

        await service.deleteSavedItem(saved);
        expect(await service.loadSavedItems(), isEmpty);
        expect(await File(path1).exists(), isFalse);
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });

  testWidgets(
    'extracts video, renders inline tile progress + Cancel, and saves to Library',
    (tester) async {
      final extractor = _FakeExtractorService();
      final storage = _InMemoryStorageService();
      final vm = YtDownloaderViewModel(
        extractorService: extractor,
        storageService: storage,
        updateService: _FakeAppUpdateService(),
      );
      addTearDown(vm.dispose);

      await tester.pumpWidget(YtDownloaderMobileApp(viewModel: vm));
      await tester.pump();

      // Enter URL and extract
      await tester.enterText(
        find.byKey(const ValueKey('yt_url_input')),
        'https://youtu.be/jNQXAC9IVRw',
      );
      await tester.pump();
      expect(find.textContaining('SHARE LINK • jNQXAC9IVRw'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('yt_extract_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Me at the zoo'), findsOneWidget);

      const tileId = 'stream_18_v_mp4';
      final saveBtn = find.byKey(const ValueKey('download_btn_$tileId'));

      // ScrollListView down so the lazy stream tile builds into the viewport
      await tester.scrollUntilVisible(
        saveBtn,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();

      expect(find.text('360p'), findsOneWidget);
      expect(saveBtn, findsOneWidget);

      // Start gated download to verify inline progress + Cancel inside tile
      extractor.downloadGate = Completer<void>();
      await tester.tap(saveBtn);
      await tester.pump();

      expect(
        find.byKey(const ValueKey('inline_progress_$tileId')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('cancel_download_$tileId')),
        findsOneWidget,
      );
      expect(find.textContaining('1.0 / 2.0 MB (50%)'), findsOneWidget);

      // Test cancelling inline
      await tester.tap(find.byKey(const ValueKey('cancel_download_$tileId')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const ValueKey('inline_progress_$tileId')),
        findsNothing,
      );
      expect(vm.savedItems, isEmpty);

      // Now run download to completion
      extractor.downloadGate = null;
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(vm.savedItems.length, 1);
      expect(storage.galleryVideoSaveCount, 1);

      // Switch to Library tab and verify saved item card renders
      await tester.tap(find.text('Library'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Offline Downloads Library'), findsOneWidget);
      expect(find.text('360p MP4'), findsOneWidget);
      expect(find.text('IN GALLERY'), findsOneWidget);
      expect(find.text('IN DOWNLOADS'), findsOneWidget);
    },
  );

  test(
    'downloads paired HD video-only + M4A audio stream and muxes into single MP4',
    () async {
      final extractor = _FakeExtractorService();
      final storage = _InMemoryStorageService();
      final vm = YtDownloaderViewModel(
        extractorService: extractor,
        storageService: storage,
        updateService: _FakeAppUpdateService(),
      );
      addTearDown(vm.dispose);

      await vm.fetchMedia('https://www.youtube.com/watch?v=jNQXAC9IVRw');

      const audioTrack = YtStreamOption(
        itag: '140',
        qualityLabel: '128 kbps',
        container: 'm4a',
        codecs: 'mp4a.40.2',
        mimeType: 'audio/mp4',
        downloadUrl: 'https://example.com/audio.m4a',
        isAudioOnly: true,
        isCombined: false,
        bitrate: 128000,
        contentLengthBytes: 1024 * 1024,
      );
      const hdVideo = YtStreamOption(
        itag: '137',
        qualityLabel: '1080p',
        container: 'mp4',
        codecs: 'avc1.640028',
        mimeType: 'video/mp4',
        downloadUrl: 'https://example.com/video_1080p.mp4',
        isAudioOnly: false,
        isCombined: false,
        resolutionHeight: 1080,
        fps: 30,
        bitrate: 4000000,
        contentLengthBytes: 8 * 1024 * 1024,
        pairedAudioStream: audioTrack,
      );

      expect(hdVideo.hasAudio, isTrue);
      expect(hdVideo.totalEstimatedBytes, 9 * 1024 * 1024);

      final feedback = await vm.downloadStream(hdVideo);
      expect(feedback.isError, isFalse);
      expect(storage.muxCallCount, 1);
      expect(storage.galleryVideoSaveCount, 1);
      expect(storage.downloadsSaveCount, 1);
      expect(vm.savedItems.first.formatBadge, '1080p MP4');
    },
  );

  test(
    'cancelActiveDownload clears UI state synchronously even if socket hangs',
    () async {
      final extractor = _FakeExtractorService()
        ..downloadGate = Completer<void>()
        ..ignoreCancelSignal = true;
      final storage = _InMemoryStorageService();
      final vm = YtDownloaderViewModel(
        extractorService: extractor,
        storageService: storage,
        updateService: _FakeAppUpdateService(),
      );
      addTearDown(() {
        final gate = extractor.downloadGate;
        if (gate != null && !gate.isCompleted) {
          gate.complete();
        }
        vm.dispose();
      });

      await vm.fetchMedia('https://youtu.be/jNQXAC9IVRw');
      final stream = vm.videoInfo!.videoStreams.first;
      final downloadFuture = vm.downloadStream(stream);

      // Give downloadStream microtask time to reach downloadGate
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(vm.activeDownloadId, isNotNull);

      // Cancel must reset activeDownloadId synchronously on the exact same tick
      vm.cancelActiveDownload();
      expect(vm.activeDownloadId, isNull);
      expect(vm.downloadProgress, isNull);
      expect(vm.downloadStageLabel, isEmpty);

      // Unblock hung background future and ensure it cleanly reports cancelled
      extractor.downloadGate!.complete();
      final result = await downloadFuture;
      expect(result.wasCancelled, isTrue);
      expect(vm.savedItems, isEmpty);
    },
  );

  test(
    'downloadUrlToFile refreshes stream URL on HTTP 403 epbp window and reaches 100%',
    () async {
      final previousOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = previousOverrides);

      final payload = List<int>.generate(300 * 1024, (i) => i & 0xFF);
      var refreshCount = 0;

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final tempDir = await Directory.systemTemp.createTemp('yt_403_test_');
      final extractor = YtExtractorService();

      try {
        server.listen((req) async {
          final token = req.uri.queryParameters['token'] ?? 'initial';
          final range = req.headers.value(HttpHeaders.rangeHeader) ?? '';
          final match = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(range);
          final start = int.parse(match!.group(1)!);
          final end = int.parse(match.group(2)!).clamp(0, payload.length - 1);

          // Simulate YouTube ANDROID epbp returning 403 past 128 KB on initial token
          if (token == 'initial' && start >= 128 * 1024) {
            req.response.statusCode = HttpStatus.forbidden;
            await req.response.close();
            return;
          }

          final slice = payload.sublist(start, end + 1);
          req.response
            ..statusCode = HttpStatus.partialContent
            ..headers.set(
              HttpHeaders.contentRangeHeader,
              'bytes $start-$end/${payload.length}',
            )
            ..contentLength = slice.length
            ..add(slice);
          await req.response.close();
        });

        final baseUrl = 'http://${server.address.host}:${server.port}/video';
        final outPath = '${tempDir.path}/out.mp4';
        final cancelToken = YtCancelToken();

        await extractor.downloadUrlToFile(
          '$baseUrl?token=initial',
          outPath,
          headers: const {
            'User-Agent':
                'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip',
          },
          expectedBytes: payload.length,
          durationSeconds: 120,
          initialChunkSize: 128 * 1024,
          cancelToken: cancelToken,
          refreshStreamUriOn403: (seekSecs) async {
            refreshCount++;
            return Uri.parse('$baseUrl?token=refreshed_$seekSecs');
          },
        );

        final savedBytes = await File(outPath).readAsBytes();
        expect(refreshCount, 1);
        expect(savedBytes.length, payload.length);
        expect(savedBytes, payload);
      } finally {
        extractor.dispose();
        await server.close(force: true);
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    },
  );

  testWidgets(
    'checks for update on launch, shows only Version + Update in Settings, and downloads update',
    (tester) async {
      final extractor = _FakeExtractorService();
      final storage = _InMemoryStorageService();
      final updater = _FakeAppUpdateService(
        nextUpdate: const AppUpdateCandidate(
          version: '1.1.0',
          buildNumber: 5,
          source: AppUpdateSource.github,
          apkDownloadUrl: 'https://example.com/YT_Downloader_v1.1.0.apk',
          releaseNotes: 'Faster 4K muxing and Play Store in-app updates.',
        ),
      );
      final vm = YtDownloaderViewModel(
        extractorService: extractor,
        storageService: storage,
        updateService: updater,
      );
      addTearDown(vm.dispose);

      vm.initialize();
      await tester.pumpWidget(YtDownloaderMobileApp(viewModel: vm));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(updater.checkCount, 1);
      expect(vm.availableUpdate?.version, '1.1.0');

      // Launch update check prompts the user automatically
      expect(find.byKey(const ValueKey('launch_update_dialog')), findsOneWidget);
      expect(find.text('Update Available'), findsOneWidget);
      expect(find.textContaining('v1.1.0'), findsWidgets);

      // Dismiss launch dialog and inspect Settings sheet directly
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('yt_settings_button')));
      await tester.pumpAndSettle();

      // Settings shows ONLY version info + Check/Download Update (all old options removed)
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Version 1.0.1 • Build 2'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('download_update_button')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('check_update_button')), findsOneWidget);

      expect(find.text('VISUAL STYLE'), findsNothing);
      expect(find.text('DYNAMIC BACKGROUND'), findsNothing);
      expect(find.text('COLOR PALETTE'), findsNothing);
      expect(find.text('CUSTOM STREAM NODE (OPTIONAL)'), findsNothing);
      expect(find.text('Dark Studio Theme'), findsNothing);
      expect(find.text('Auto-Save MP4 & Covers to Gallery'), findsNothing);

      // Trigger update download from Settings
      await tester.tap(find.byKey(const ValueKey('download_update_button')));
      await tester.pumpAndSettle();

      expect(extractor.downloadedUrlCount, 1);
      expect(storage.downloadsSaveCount, 1);
      expect(storage.openedDownloadsCount, 1);
    },
  );

  testWidgets(
    'receives shared YouTube links from external apps and shares links out',
    (tester) async {
      final extractor = _FakeExtractorService();
      final storage = _InMemoryStorageService()
        ..initialSharedText =
            'Check this out https://youtu.be/jNQXAC9IVRw?si=extshare';
      final vm = YtDownloaderViewModel(
        extractorService: extractor,
        storageService: storage,
        updateService: _FakeAppUpdateService(),
      );
      addTearDown(vm.dispose);

      await vm.initialize();
      await tester.pumpWidget(YtDownloaderMobileApp(viewModel: vm));
      await tester.pumpAndSettle();

      // Cold-start shared link auto-extracted
      expect(vm.videoInfo?.videoId, 'jNQXAC9IVRw');
      expect(find.text('Me at the zoo'), findsOneWidget);

      // Outgoing Share button in the URL card shares the YouTube link
      await tester.tap(
        find.byKey(const ValueKey('yt_share_input_link_button')),
      );
      await tester.pump();
      expect(storage.sharedTextsOut, isNotEmpty);
      expect(
        storage.sharedTextsOut.last,
        contains('https://www.youtube.com/watch?v=jNQXAC9IVRw'),
      );

      // Warm-resume incoming link while user is on Library tab switches back to Downloader and extracts
      vm.setSelectedNavIndex(1);
      await tester.pump();
      expect(vm.selectedNavIndex, 1);

      storage.emitIncomingSharedLink(
        'https://youtube.com/shorts/_cMxraX_5RE?feature=share',
      );
      await tester.pumpAndSettle();

      expect(vm.selectedNavIndex, 0);
      expect(vm.videoInfo?.videoId, '_cMxraX_5RE');
    },
  );
}
