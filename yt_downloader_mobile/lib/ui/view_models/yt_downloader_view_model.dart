import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../data/services/app_update_service.dart';
import '../../data/services/media_storage_service.dart';
import '../../data/services/yt_extractor_service.dart';
import '../../domain/models/yt_models.dart';
import '../core/app_theme.dart';

enum YtMediaTab {
  video('Video'),
  audio('Audio'),
  thumbnails('Covers'),
  tools('Tools');

  const YtMediaTab(this.label);
  final String label;
}

enum YtContainerFilter {
  all('All'),
  mp4('MP4'),
  webm('WebM');

  const YtContainerFilter(this.label);
  final String label;
}

class YtActionFeedback {
  const YtActionFeedback({
    required this.message,
    this.isError = false,
    this.wasCancelled = false,
    this.savedItem,
  });

  final String message;
  final bool isError;
  final bool wasCancelled;
  final SavedMediaItem? savedItem;
}

class YtDownloaderViewModel extends ChangeNotifier {
  YtDownloaderViewModel({
    YtExtractorService? extractorService,
    MediaStorageService? storageService,
    AppUpdateService? updateService,
  })  : _extractor = extractorService ?? YtExtractorService(),
        _storage = storageService ?? MediaStorageService(),
        _updater = updateService ?? AppUpdateService();

  final YtExtractorService _extractor;
  final MediaStorageService _storage;
  final AppUpdateService _updater;

  bool _disposed = false;

  @override
  void notifyListeners() {
    if (!_disposed) {
      super.notifyListeners();
    }
  }

  YtThemeConfig _themeConfig = const YtThemeConfig();
  YtThemeConfig get themeConfig => _themeConfig;

  int _selectedNavIndex = 0;
  int get selectedNavIndex => _selectedNavIndex;

  SavedMediaKind? _libraryFilterKind;
  SavedMediaKind? get libraryFilterKind => _libraryFilterKind;

  String _rawUrlInput = '';
  String get rawUrlInput => _rawUrlInput;

  ParsedYoutubeTarget? _parsedTarget;
  ParsedYoutubeTarget? get parsedTarget => _parsedTarget;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  YtVideoInfo? _videoInfo;
  YtVideoInfo? get videoInfo => _videoInfo;

  YtMediaTab _activeTab = YtMediaTab.video;
  YtMediaTab get activeTab => _activeTab;

  YtContainerFilter _containerFilter = YtContainerFilter.all;
  YtContainerFilter get containerFilter => _containerFilter;

  bool _autoSaveToGallery = true;
  bool get autoSaveToGallery => _autoSaveToGallery;

  String _customEndpoint = '';
  String get customEndpoint => _customEndpoint;

  // Inline per-tile download progress state (rendered directly inside the active tile)
  String? _activeDownloadId;
  String? get activeDownloadId => _activeDownloadId;

  double? _downloadProgress;
  double? get downloadProgress => _downloadProgress;

  String _downloadStageLabel = '';
  String get downloadStageLabel => _downloadStageLabel;

  YtCancelToken? _activeCancelToken;

  // App Version & Update State
  AppVersionDetailsModel _appVersionInfo = AppVersionDetailsModel.fallback;
  AppVersionDetailsModel get appVersionInfo => _appVersionInfo;

  bool _isCheckingUpdate = false;
  bool get isCheckingUpdate => _isCheckingUpdate;

  bool _isDownloadingUpdate = false;
  bool get isDownloadingUpdate => _isDownloadingUpdate;

  double? _updateDownloadProgress;
  double? get updateDownloadProgress => _updateDownloadProgress;

  String _updateStatusMessage = 'Check for latest version';
  String get updateStatusMessage => _updateStatusMessage;

  AppUpdateCandidate? _availableUpdate;
  AppUpdateCandidate? get availableUpdate => _availableUpdate;

  bool _pendingLaunchUpdatePrompt = false;
  YtCancelToken? _updateCancelToken;

  List<SavedMediaItem> _savedItems = const [];
  List<SavedMediaItem> get savedItems => _savedItems;

  List<SavedMediaItem> get filteredSavedItems {
    if (_libraryFilterKind == null) return _savedItems;
    return _savedItems.where((e) => e.kind == _libraryFilterKind).toList();
  }

  List<YtStreamOption> get filteredVideoStreams {
    final streams = _videoInfo?.videoStreams ?? const [];
    switch (_containerFilter) {
      case YtContainerFilter.all:
        return streams;
      case YtContainerFilter.mp4:
        return streams
            .where((s) => s.container.toLowerCase() == 'mp4')
            .toList();
      case YtContainerFilter.webm:
        return streams
            .where((s) => s.container.toLowerCase() == 'webm')
            .toList();
    }
  }

  static String streamTileId(YtStreamOption s) =>
      'stream_${s.itag}_${s.isAudioOnly ? 'a' : 'v'}_${s.container}';

  static String thumbnailTileId(YtThumbnailOption t) => 'thumb_${t.id}';

  static String captionTileId(YtCaptionOption c) =>
      'caption_${c.languageCode}_${c.label}';

  static const String metadataTileId = 'tool_metadata_json';

  Future<void> initialize() async {
    _appVersionInfo = await _updater.loadVersionInfo();
    _updateStatusMessage = 'Installed ${_appVersionInfo.displayLabel}';
    _savedItems = await _storage.loadSavedItems();
    notifyListeners();

    // Automatically check for updates on app launch (Play Store first -> GitHub)
    unawaited(checkForUpdates(isAutoLaunchCheck: true));

    _storage.listenForSharedText((sharedText) {
      final parsed = ParsedYoutubeTarget.tryParse(sharedText);
      if (parsed != null) {
        _selectedNavIndex = 0;
        final cleanUrl = parsed.canonicalWatchUrl;
        updateUrlInput(cleanUrl);
        fetchMedia(cleanUrl);
      }
    });

    final initialShared = await _storage.consumeInitialSharedText();
    if (initialShared != null) {
      final parsed = ParsedYoutubeTarget.tryParse(initialShared);
      if (parsed != null) {
        _selectedNavIndex = 0;
        final cleanUrl = parsed.canonicalWatchUrl;
        updateUrlInput(cleanUrl);
        await fetchMedia(cleanUrl);
      }
    }
  }

  AppUpdateCandidate? consumePendingLaunchUpdatePrompt() {
    if (_pendingLaunchUpdatePrompt && _availableUpdate != null) {
      _pendingLaunchUpdatePrompt = false;
      return _availableUpdate;
    }
    return null;
  }

  Future<YtActionFeedback> checkForUpdates({
    bool isAutoLaunchCheck = false,
  }) async {
    if (_isCheckingUpdate || _isDownloadingUpdate) {
      return YtActionFeedback(message: _updateStatusMessage);
    }

    _isCheckingUpdate = true;
    _updateStatusMessage = 'Checking for updates...';
    notifyListeners();

    try {
      _appVersionInfo = await _updater.loadVersionInfo();
      final candidate = await _updater.checkForUpdate(current: _appVersionInfo);

      if (candidate != null) {
        _availableUpdate = candidate;
        _updateStatusMessage =
            'Update ${candidate.versionBadge} available (${candidate.source.label})';
        if (isAutoLaunchCheck) {
          _pendingLaunchUpdatePrompt = true;
        }
        return YtActionFeedback(
          message:
              'Update ${candidate.versionBadge} is available (${candidate.source.label})!',
        );
      } else {
        _availableUpdate = null;
        _updateStatusMessage =
            'Up to date (${_appVersionInfo.displayLabel})';
        return YtActionFeedback(
          message:
              'You are on the latest version (${_appVersionInfo.displayLabel}).',
        );
      }
    } catch (e) {
      _updateStatusMessage =
          'Could not check updates (${_appVersionInfo.displayLabel})';
      return YtActionFeedback(
        message: 'Update check failed: ${e.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    } finally {
      _isCheckingUpdate = false;
      notifyListeners();
    }
  }

  void cancelUpdateDownload() {
    final token = _updateCancelToken;
    _updateCancelToken = null;
    _isDownloadingUpdate = false;
    _updateDownloadProgress = null;
    if (_availableUpdate != null) {
      _updateStatusMessage =
          'Update ${_availableUpdate!.versionBadge} available (${_availableUpdate!.source.label})';
    }
    notifyListeners();
    token?.cancel();
  }

  Future<YtActionFeedback> downloadAvailableUpdate() async {
    if (_isDownloadingUpdate) {
      return const YtActionFeedback(message: 'Update download already in progress.');
    }

    var resolvedCandidate = _availableUpdate;
    if (resolvedCandidate == null) {
      await checkForUpdates();
      resolvedCandidate = _availableUpdate;
      if (resolvedCandidate == null) {
        return YtActionFeedback(
          message:
              'You are on the latest version (${_appVersionInfo.displayLabel}).',
        );
      }
    }
    final candidate = resolvedCandidate;

    if (candidate.source == AppUpdateSource.playStore) {
      _isDownloadingUpdate = true;
      _updateDownloadProgress = null;
      _updateStatusMessage = 'Updating via Google Play...';
      notifyListeners();

      try {
        final ok = await _updater.performPlayStoreUpdate(
          candidate,
          packageName: _appVersionInfo.packageName,
        );
        _updateStatusMessage = ok
            ? 'Google Play update initiated'
            : 'Opened Google Play Store';
        return YtActionFeedback(
          message: ok
              ? 'Google Play update initiated.'
              : 'Opened Google Play Store to update.',
        );
      } finally {
        _isDownloadingUpdate = false;
        notifyListeners();
      }
    }

    // GitHub Release APK download
    final apkUrl = candidate.apkDownloadUrl;
    if (apkUrl != null && apkUrl.isNotEmpty) {
      final cancelToken = YtCancelToken();
      _updateCancelToken = cancelToken;
      _isDownloadingUpdate = true;
      _updateDownloadProgress = 0.0;
      _updateStatusMessage =
          'Connecting to download ${candidate.versionBadge}...';
      notifyListeners();

      final safeTag = candidate.versionBadge.replaceAll(
        RegExp(r'[^a-zA-Z0-9._-]+'),
        '_',
      );
      final bundleFileName = 'StreamSave_Release_$safeTag.bin';
      String? tempApkPath;

      try {
        tempApkPath = await _storage.allocateDestinationPath(bundleFileName);
        var lastUiMs = 0;

        await _extractor.downloadUrlToFile(
          apkUrl,
          tempApkPath,
          headers: const {'User-Agent': 'StreamSave-Studio-Mobile'},
          cancelToken: cancelToken,
          onProgress: (received, total) {
            if (cancelToken.isCancelled ||
                !identical(_updateCancelToken, cancelToken)) {
              return;
            }
            final now = DateTime.now().millisecondsSinceEpoch;
            final done = total != null && total > 0 && received >= total;
            if (!done && received > 0 && now - lastUiMs < 80) return;
            lastUiMs = now;

            final recvMb = (received / (1024 * 1024)).toStringAsFixed(1);
            if (total != null && total > 0) {
              final pct = (received / total).clamp(0.0, 1.0);
              final totalMb = (total / (1024 * 1024)).toStringAsFixed(1);
              _updateDownloadProgress = pct;
              _updateStatusMessage =
                  'Downloading ${candidate.versionBadge} • $recvMb / $totalMb MB (${(pct * 100).round()}%)';
            } else {
              _updateDownloadProgress = null;
              _updateStatusMessage =
                  'Downloading ${candidate.versionBadge} • $recvMb MB';
            }
            notifyListeners();
          },
        );

        if (cancelToken.isCancelled) {
          throw const YtDownloadCancelledException();
        }

        final savedToDownloads = await _storage.saveFileToPublicDownloads(
          tempApkPath,
          fileName: bundleFileName,
          mimeType: 'application/octet-stream',
        );
        if (savedToDownloads) {
          await _tryDeletePath(tempApkPath);
          await _storage.openDownloadsFolder();
          _updateStatusMessage =
              'Saved $bundleFileName to Downloads/StreamSave Studio';
          return YtActionFeedback(
            message:
                'Downloaded $bundleFileName to Downloads/StreamSave Studio.',
          );
        } else {
          await _storage.shareFile(tempApkPath, title: 'StreamSave Release');
          _updateStatusMessage = 'Downloaded $bundleFileName';
          return YtActionFeedback(
            message: 'Downloaded $bundleFileName.',
          );
        }
      } on YtDownloadCancelledException {
        if (tempApkPath != null) {
          await _tryDeletePath(tempApkPath);
        }
        return const YtActionFeedback(
          message: 'Update download cancelled.',
          wasCancelled: true,
        );
      } catch (e) {
        if (tempApkPath != null) {
          await _tryDeletePath(tempApkPath);
        }
        if (cancelToken.isCancelled) {
          return const YtActionFeedback(
            message: 'Update download cancelled.',
            wasCancelled: true,
          );
        }
        _updateStatusMessage = 'Update download failed';
        return YtActionFeedback(
          message:
              'Update download failed: ${e.toString().replaceFirst('Exception: ', '')}',
          isError: true,
        );
      } finally {
        if (identical(_updateCancelToken, cancelToken)) {
          _updateCancelToken = null;
          _isDownloadingUpdate = false;
          _updateDownloadProgress = null;
          notifyListeners();
        }
      }
    }

    final pageUrl = candidate.releasePageUrl;
    if (pageUrl != null && pageUrl.isNotEmpty) {
      await _updater.openExternalReleasePage(pageUrl);
      return YtActionFeedback(
        message: 'Opened ${candidate.versionBadge} download page.',
      );
    }

    return const YtActionFeedback(
      message: 'No downloadable APK asset attached to this release yet.',
      isError: true,
    );
  }

  void setSelectedNavIndex(int index) {
    if (_selectedNavIndex == index) return;
    _selectedNavIndex = index;
    notifyListeners();
  }

  void setLibraryFilterKind(SavedMediaKind? kind) {
    if (_libraryFilterKind == kind) return;
    _libraryFilterKind = kind;
    notifyListeners();
  }

  void updateUrlInput(String value) {
    _rawUrlInput = value;
    _parsedTarget = ParsedYoutubeTarget.tryParse(value);
    if (_errorMessage != null) {
      _errorMessage = null;
    }
    notifyListeners();
  }

  void clearInput() {
    _rawUrlInput = '';
    _parsedTarget = null;
    _errorMessage = null;
    notifyListeners();
  }

  void setActiveTab(YtMediaTab tab) {
    if (_activeTab == tab) return;
    _activeTab = tab;
    notifyListeners();
  }

  void setContainerFilter(YtContainerFilter filter) {
    if (_containerFilter == filter) return;
    _containerFilter = filter;
    notifyListeners();
  }

  void setAutoSaveToGallery(bool enabled) {
    if (_autoSaveToGallery == enabled) return;
    _autoSaveToGallery = enabled;
    notifyListeners();
  }

  void setCustomEndpoint(String endpoint) {
    _customEndpoint = endpoint.trim();
    notifyListeners();
  }

  void updateTheme(YtThemeConfig next) {
    _themeConfig = next;
    notifyListeners();
  }

  Future<void> fetchMedia([String? explicitInput]) async {
    if (explicitInput != null) {
      _rawUrlInput = explicitInput;
      _parsedTarget = ParsedYoutubeTarget.tryParse(explicitInput);
    }

    final target = _parsedTarget ?? ParsedYoutubeTarget.tryParse(_rawUrlInput);
    if (target == null) {
      _errorMessage =
          'Enter or paste a valid YouTube Watch, Shorts, Music, Live, or youtu.be link.';
      notifyListeners();
      return;
    }

    _parsedTarget = target;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final allowAv1Mux = await _storage.supportsAv1Muxing();
      final info = await _extractor.extractVideo(
        target,
        customEndpoint: _customEndpoint,
        allowAv1Mux: allowAv1Mux,
      );
      _videoInfo = info;
      if (target.kind == YtUrlKind.music && info.audioStreams.isNotEmpty) {
        _activeTab = YtMediaTab.audio;
      } else if (!info.hasMediaStreams) {
        _activeTab = YtMediaTab.thumbnails;
      } else if (_activeTab == YtMediaTab.thumbnails ||
          _activeTab == YtMediaTab.tools) {
        _activeTab = YtMediaTab.video;
      }
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void cancelActiveDownload() {
    final token = _activeCancelToken;
    _activeCancelToken = null;
    _activeDownloadId = null;
    _downloadProgress = null;
    _downloadStageLabel = '';
    notifyListeners();
    token?.cancel();
  }

  Future<YtActionFeedback> downloadStream(YtStreamOption stream) async {
    final info = _videoInfo;
    if (info == null) {
      return const YtActionFeedback(
        message: 'Extract a video first.',
        isError: true,
      );
    }
    if (_activeDownloadId != null) {
      return const YtActionFeedback(
        message: 'Another download is currently in progress.',
        isError: true,
      );
    }

    final tileId = streamTileId(stream);
    final cancelToken = YtCancelToken();
    _activeCancelToken = cancelToken;
    _activeDownloadId = tileId;
    _downloadProgress = 0.0;
    _downloadStageLabel = 'Connecting...';
    notifyListeners();

    final qualitySlug = stream.qualityLabel
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '')
        .toLowerCase();
    final desiredName =
        '${info.sanitizedBaseName}_${qualitySlug.isEmpty ? stream.itag : qualitySlug}.${stream.fileExtension}';

    String? allocatedDestPath;
    try {
      final destPath = await _storage.allocateDestinationPath(desiredName);
      allocatedDestPath = destPath;
      if (cancelToken.isCancelled) {
        throw const YtDownloadCancelledException();
      }
      var lastNotifiedMs = 0;

      void updateProgressUi(int received, int? total, {String? prefix}) {
        if (cancelToken.isCancelled ||
            !identical(_activeCancelToken, cancelToken)) {
          return;
        }
        final now = DateTime.now().millisecondsSinceEpoch;
        final isComplete = total != null && total > 0 && received >= total;
        if (!isComplete && received > 0 && now - lastNotifiedMs < 80) return;
        lastNotifiedMs = now;

        final recvMb = (received / (1024 * 1024)).toStringAsFixed(1);
        final tag = prefix != null && prefix.isNotEmpty ? '$prefix • ' : '';
        if (total != null && total > 0) {
          final pct = (received / total).clamp(0.0, 1.0);
          final totalMb = (total / (1024 * 1024)).toStringAsFixed(1);
          _downloadProgress = pct;
          _downloadStageLabel =
              '$tag$recvMb / $totalMb MB (${(pct * 100).round()}%)';
        } else {
          _downloadProgress = null;
          _downloadStageLabel = '$tag$recvMb MB downloaded';
        }
        notifyListeners();
      }

      final pairedAudio = (!stream.isAudioOnly && !stream.isCombined)
          ? stream.pairedAudioStream
          : null;

      if (pairedAudio != null) {
        final videoTempPath = '$destPath.part_v.${stream.fileExtension}';
        final audioTempPath = '$destPath.part_a.${pairedAudio.fileExtension}';
        final estVideoBytes = stream.contentLengthBytes ?? 0;
        final estAudioBytes = pairedAudio.contentLengthBytes ?? 0;
        final combinedEst =
            (estVideoBytes > 0 && estAudioBytes > 0)
                ? estVideoBytes + estAudioBytes
                : null;
        var completedVideoBytes = 0;

        try {
          await _extractor.downloadStreamToFile(
            stream,
            videoTempPath,
            cancelToken: cancelToken,
            onProgress: (received, total) {
              completedVideoBytes = received;
              updateProgressUi(
                received,
                combinedEst ?? total,
                prefix: 'Video',
              );
            },
          );

          if (cancelToken.isCancelled) {
            throw const YtDownloadCancelledException();
          }

          await _extractor.downloadStreamToFile(
            pairedAudio,
            audioTempPath,
            cancelToken: cancelToken,
            onProgress: (received, total) {
              final combinedRecv = completedVideoBytes + received;
              final fallbackTotal =
                  (completedVideoBytes > 0 && total != null && total > 0)
                      ? completedVideoBytes + total
                      : null;
              updateProgressUi(
                combinedRecv,
                combinedEst ?? fallbackTotal,
                prefix: 'Audio',
              );
            },
          );

          if (cancelToken.isCancelled) {
            throw const YtDownloadCancelledException();
          }

          if (identical(_activeCancelToken, cancelToken)) {
            _downloadProgress = 0.98;
            _downloadStageLabel = 'Merging HD Video + Audio...';
            notifyListeners();
          }

          final muxedOk = await _storage.muxVideoAndAudio(
            videoPath: videoTempPath,
            audioPath: audioTempPath,
            outputPath: destPath,
            container: stream.fileExtension,
          );

          if (cancelToken.isCancelled) {
            throw const YtDownloadCancelledException();
          }

          if (!muxedOk) {
            final vFile = File(videoTempPath);
            if (await vFile.exists()) {
              await vFile.rename(destPath);
            }
          }
        } catch (_) {
          await _tryDeletePath(videoTempPath);
          await _tryDeletePath(audioTempPath);
          await _tryDeletePath(destPath);
          rethrow;
        } finally {
          await _tryDeletePath(videoTempPath);
          await _tryDeletePath(audioTempPath);
        }
      } else {
        await _extractor.downloadStreamToFile(
          stream,
          destPath,
          cancelToken: cancelToken,
          onProgress: (received, total) => updateProgressUi(received, total),
        );
      }

      if (cancelToken.isCancelled) {
        await _tryDeletePath(destPath);
        throw const YtDownloadCancelledException();
      }

      var exportedToGallery = false;
      if (_autoSaveToGallery &&
          !stream.isAudioOnly &&
          stream.fileExtension == 'mp4') {
        if (identical(_activeCancelToken, cancelToken)) {
          _downloadStageLabel = 'Saving to Gallery...';
          notifyListeners();
        }
        try {
          await _storage.saveVideoToGallery(destPath);
          exportedToGallery = true;
        } catch (_) {
          exportedToGallery = false;
        }
      }

      final exportedToDownloads = await _storage.saveFileToPublicDownloads(
        destPath,
        fileName: desiredName,
        mimeType: stream.mimeTypeForExport,
      );

      final badge =
          '${stream.qualityLabel} ${stream.fileExtension.toUpperCase()}';
      final saved = await _storage.registerSavedFile(
        videoId: info.videoId,
        title: info.title,
        filePath: destPath,
        formatBadge: badge,
        kind: stream.isAudioOnly ? SavedMediaKind.audio : SavedMediaKind.video,
        savedToGallery: exportedToGallery,
        savedToDownloads: exportedToDownloads,
      );
      _savedItems = await _storage.loadSavedItems();

      return YtActionFeedback(
        message: exportedToGallery
            ? 'Saved ${saved.formatBadge} to Gallery & Downloads'
            : (exportedToDownloads
                ? 'Saved ${saved.formatBadge} to Downloads & Library (${saved.formattedSize})'
                : 'Saved ${saved.formatBadge} to Library (${saved.formattedSize})'),
        savedItem: saved,
      );
    } on YtDownloadCancelledException {
      if (allocatedDestPath != null) {
        await _tryDeletePath(allocatedDestPath);
      }
      return const YtActionFeedback(
        message: 'Download cancelled.',
        wasCancelled: true,
      );
    } catch (e) {
      if (cancelToken.isCancelled) {
        if (allocatedDestPath != null) {
          await _tryDeletePath(allocatedDestPath);
        }
        return const YtActionFeedback(
          message: 'Download cancelled.',
          wasCancelled: true,
        );
      }
      return YtActionFeedback(
        message:
            'Download failed: ${e.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    } finally {
      if (identical(_activeCancelToken, cancelToken)) {
        _activeCancelToken = null;
        _activeDownloadId = null;
        _downloadProgress = null;
        _downloadStageLabel = '';
        notifyListeners();
      }
    }
  }

  Future<YtActionFeedback> downloadThumbnail(YtThumbnailOption option) async {
    final info = _videoInfo;
    if (info == null) {
      return const YtActionFeedback(
        message: 'Extract a video first.',
        isError: true,
      );
    }
    if (_activeDownloadId != null) {
      return const YtActionFeedback(
        message: 'Another download is currently in progress.',
        isError: true,
      );
    }

    final tileId = thumbnailTileId(option);
    final cancelToken = YtCancelToken();
    _activeCancelToken = cancelToken;
    _activeDownloadId = tileId;
    _downloadProgress = null;
    _downloadStageLabel = 'Fetching HD cover...';
    notifyListeners();

    final desiredName = '${info.sanitizedBaseName}_${option.id}.jpg';
    String? allocatedDestPath;

    try {
      final destPath = await _storage.allocateDestinationPath(desiredName);
      allocatedDestPath = destPath;
      await _extractor.downloadThumbnailToFile(
        option,
        info.videoId,
        destPath,
        cancelToken: cancelToken,
        onProgress: (received, total) {
          if (cancelToken.isCancelled ||
              !identical(_activeCancelToken, cancelToken)) {
            return;
          }
          if (total != null && total > 0) {
            _downloadProgress = (received / total).clamp(0.0, 1.0);
          }
          notifyListeners();
        },
      );

      if (cancelToken.isCancelled) {
        await _tryDeletePath(destPath);
        throw const YtDownloadCancelledException();
      }

      var exportedToGallery = false;
      if (_autoSaveToGallery) {
        if (identical(_activeCancelToken, cancelToken)) {
          _downloadStageLabel = 'Saving to Gallery...';
          notifyListeners();
        }
        try {
          await _storage.saveImageToGallery(destPath);
          exportedToGallery = true;
        } catch (_) {
          exportedToGallery = false;
        }
      }

      final saved = await _storage.registerSavedFile(
        videoId: info.videoId,
        title: info.title,
        filePath: destPath,
        formatBadge: '${option.resolution} JPG',
        kind: SavedMediaKind.thumbnail,
        savedToGallery: exportedToGallery,
      );
      _savedItems = await _storage.loadSavedItems();

      return YtActionFeedback(
        message: exportedToGallery
            ? 'Saved cover image to Gallery & Library'
            : 'Saved cover image to Library',
        savedItem: saved,
      );
    } on YtDownloadCancelledException {
      if (allocatedDestPath != null) {
        await _tryDeletePath(allocatedDestPath);
      }
      return const YtActionFeedback(
        message: 'Cover download cancelled.',
        wasCancelled: true,
      );
    } catch (e) {
      if (cancelToken.isCancelled) {
        if (allocatedDestPath != null) {
          await _tryDeletePath(allocatedDestPath);
        }
        return const YtActionFeedback(
          message: 'Cover download cancelled.',
          wasCancelled: true,
        );
      }
      return YtActionFeedback(
        message: e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (identical(_activeCancelToken, cancelToken)) {
        _activeCancelToken = null;
        _activeDownloadId = null;
        _downloadProgress = null;
        _downloadStageLabel = '';
        notifyListeners();
      }
    }
  }

  Future<YtActionFeedback> downloadCaption(YtCaptionOption caption) async {
    final info = _videoInfo;
    if (info == null) {
      return const YtActionFeedback(
        message: 'Extract a video first.',
        isError: true,
      );
    }
    if (_activeDownloadId != null) {
      return const YtActionFeedback(
        message: 'Another download is currently in progress.',
        isError: true,
      );
    }

    _activeDownloadId = captionTileId(caption);
    _downloadProgress = null;
    _downloadStageLabel = 'Saving subtitles...';
    notifyListeners();

    final desiredName =
        '${info.sanitizedBaseName}_${caption.languageCode}.vtt';

    try {
      final destPath = await _storage.allocateDestinationPath(desiredName);
      await _extractor.downloadCaptionToFile(caption, destPath);
      final exportedToDownloads = await _storage.saveFileToPublicDownloads(
        destPath,
        fileName: desiredName,
        mimeType: 'text/vtt',
      );

      final saved = await _storage.registerSavedFile(
        videoId: info.videoId,
        title: info.title,
        filePath: destPath,
        formatBadge: '${caption.languageCode.toUpperCase()} VTT',
        kind: SavedMediaKind.subtitle,
        savedToDownloads: exportedToDownloads,
      );
      _savedItems = await _storage.loadSavedItems();

      return YtActionFeedback(
        message: exportedToDownloads
            ? 'Saved ${caption.label} subtitles to Downloads & Library'
            : 'Saved ${caption.label} subtitles to Library',
        savedItem: saved,
      );
    } catch (e) {
      return YtActionFeedback(
        message: 'Subtitle export failed: ${e.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    } finally {
      _activeDownloadId = null;
      _downloadProgress = null;
      _downloadStageLabel = '';
      notifyListeners();
    }
  }

  Future<YtActionFeedback> exportMetadataJson() async {
    final info = _videoInfo;
    if (info == null) {
      return const YtActionFeedback(
        message: 'Extract a video first.',
        isError: true,
      );
    }

    _activeDownloadId = metadataTileId;
    _downloadStageLabel = 'Writing JSON...';
    notifyListeners();

    try {
      final destPath = await _storage.allocateDestinationPath(
        '${info.sanitizedBaseName}_metadata.json',
      );
      final payload = {
        'videoId': info.videoId,
        'url': info.watchUrl,
        'title': info.title,
        'author': info.author,
        'authorUrl': info.authorUrl,
        'publishedText': info.publishedText,
        'lengthSeconds': info.lengthSeconds,
        'formattedDuration': info.formattedDuration,
        'viewCount': info.viewCount,
        'likeCount': info.likeCount,
        'dislikeCount': info.dislikeCount,
        'rating': info.rating,
        'providerNode': info.activeProviderNode,
        'videoStreamCount': info.videoStreams.length,
        'audioStreamCount': info.audioStreams.length,
        'description': info.description,
        'exportedAt': DateTime.now().toIso8601String(),
      };
      final formatted = const JsonEncoder.withIndent('  ').convert(payload);
      final file = File(destPath);
      await file.parent.create(recursive: true);
      await file.writeAsString(formatted, flush: true);
      final exportedToDownloads = await _storage.saveFileToPublicDownloads(
        destPath,
        fileName: '${info.sanitizedBaseName}_metadata.json',
        mimeType: 'application/json',
      );

      final saved = await _storage.registerSavedFile(
        videoId: info.videoId,
        title: info.title,
        filePath: destPath,
        formatBadge: 'META JSON',
        kind: SavedMediaKind.metadata,
        savedToDownloads: exportedToDownloads,
      );
      _savedItems = await _storage.loadSavedItems();

      return YtActionFeedback(
        message: 'Saved video metadata JSON to Library',
        savedItem: saved,
      );
    } catch (e) {
      return YtActionFeedback(
        message: 'Metadata export failed: $e',
        isError: true,
      );
    } finally {
      _activeDownloadId = null;
      _downloadStageLabel = '';
      notifyListeners();
    }
  }

  Future<void> shareCurrentVideoLink() async {
    final info = _videoInfo;
    if (info != null) {
      await _storage.shareText('${info.title}\n${info.watchUrl}');
      return;
    }
    final target = _parsedTarget ?? ParsedYoutubeTarget.tryParse(_rawUrlInput);
    if (target != null) {
      await _storage.shareText(target.canonicalWatchUrl);
    }
  }

  Future<YtActionFeedback> shareSavedItem(SavedMediaItem item) async {
    try {
      await _storage.shareFile(item.filePath, title: item.title);
      return YtActionFeedback(message: 'Shared ${item.fileName}');
    } catch (e) {
      return YtActionFeedback(
        message: 'Unable to open share sheet: $e',
        isError: true,
      );
    }
  }

  Future<YtActionFeedback> saveItemToGallery(SavedMediaItem item) async {
    try {
      if (item.kind == SavedMediaKind.video) {
        await _storage.saveVideoToGallery(item.filePath);
      } else if (item.kind == SavedMediaKind.thumbnail) {
        await _storage.saveImageToGallery(item.filePath);
      } else {
        await _storage.shareFile(item.filePath, title: item.title);
        return YtActionFeedback(
          message: 'Opened ${item.fileName} in system sheet',
        );
      }
      await _storage.markSavedToGallery(item);
      _savedItems = await _storage.loadSavedItems();
      notifyListeners();
      return YtActionFeedback(
        message: 'Saved ${item.fileName} to Gallery (${MediaStorageService.galleryAlbumName})',
      );
    } catch (e) {
      return YtActionFeedback(
        message:
            'Could not save directly to Gallery (try Share -> Save to Files): $e',
        isError: true,
      );
    }
  }

  Future<void> openDeviceGallery() async {
    try {
      await _storage.openGallery();
    } catch (_) {}
  }

  Future<void> deleteSavedItem(SavedMediaItem item) async {
    await _storage.deleteSavedItem(item);
    _savedItems = await _storage.loadSavedItems();
    notifyListeners();
  }

  Future<void> clearLibrary() async {
    await _storage.clearLibrary();
    _savedItems = const [];
    notifyListeners();
  }

  Future<void> reloadVideoFromLibrary(SavedMediaItem item) async {
    _selectedNavIndex = 0;
    final url = 'https://www.youtube.com/watch?v=${item.videoId}';
    updateUrlInput(url);
    await fetchMedia(url);
  }

  Future<void> _tryDeletePath(String path) async {
    await _storage.deleteTempFile(path);
  }

  @override
  void dispose() {
    _disposed = true;
    _activeCancelToken?.cancel();
    _updateCancelToken?.cancel();
    _extractor.dispose();
    _updater.dispose();
    super.dispose();
  }
}

