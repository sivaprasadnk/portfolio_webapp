import 'package:flutter/foundation.dart';
import 'package:insta_downloader_mobile/data/repositories/insta_downloader_repository.dart';
import 'package:insta_downloader_mobile/data/services/app_update_service.dart';
import 'package:insta_downloader_mobile/data/services/insta_extractor_service.dart';
import 'package:insta_downloader_mobile/data/services/media_storage_service.dart';
import 'package:insta_downloader_mobile/domain/models/insta_models.dart';

class InstaDownloaderViewModel extends ChangeNotifier {
  InstaDownloaderViewModel({
    InstaDownloaderRepository? repository,
    AppUpdateService? updateService,
  }) : _repository = repository ?? InstaDownloaderRepository(),
       _updateService = updateService ?? AppUpdateService();

  final InstaDownloaderRepository _repository;
  final AppUpdateService _updateService;

  bool _isDarkMode = true;
  bool get isDarkMode => _isDarkMode;

  bool _isExtracting = false;
  bool get isExtracting => _isExtracting;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  InstaPostDetails? _currentPost;
  InstaPostDetails? get currentPost => _currentPost;

  ActiveDownloadTask? _activeTask;
  ActiveDownloadTask? get activeTask => _activeTask;

  List<SavedMediaRecord> _savedRecords = const [];
  List<SavedMediaRecord> get savedRecords => _savedRecords;

  SavedMediaRecord? _lastSavedRecord;
  SavedMediaRecord? get lastSavedRecord => _lastSavedRecord;

  AppVersionInfo _versionInfo = const AppVersionInfo(
    appName: 'Insta Downloader',
    packageName: 'dev.sivaprasadnk.insta_downloader_mobile',
    version: '1.0.0',
    buildNumber: '1',
  );
  AppVersionInfo get versionInfo => _versionInfo;

  bool _isCheckingForUpdate = false;
  bool get isCheckingForUpdate => _isCheckingForUpdate;

  bool _isDownloadingUpdate = false;
  bool get isDownloadingUpdate => _isDownloadingUpdate;

  AppUpdateCandidate? _availableUpdate;
  AppUpdateCandidate? get availableUpdate => _availableUpdate;

  String? _updateStatusMessage;
  String? get updateStatusMessage => _updateStatusMessage;

  int _downloadRunToken = 0;

  bool get isBusyWithDownload =>
      _activeTask != null &&
      (_activeTask!.phase == DownloadPhase.connecting ||
          _activeTask!.phase == DownloadPhase.downloading ||
          _activeTask!.phase == DownloadPhase.saving);

  Future<void> initialize() async {
    _versionInfo = await _updateService.getCurrentVersionInfo();
    _savedRecords = await _repository.loadSavedLibrary();
    notifyListeners();
  }

  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  void clearMessages() {
    _errorMessage = null;
    _statusMessage = null;
    _lastSavedRecord = null;
    notifyListeners();
  }

  Future<void> extractFromUrl(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      _errorMessage =
          'Paste an Instagram Reel, Post, or IGTV link first, or tap a sample Reel below.';
      _statusMessage = null;
      _lastSavedRecord = null;
      notifyListeners();
      return;
    }

    _isExtracting = true;
    _errorMessage = null;
    _statusMessage = null;
    _lastSavedRecord = null;
    notifyListeners();

    try {
      final post = await _repository.extractPost(trimmed);
      _currentPost = post;
      _statusMessage =
          'Extracted ${post.mediaOptions.length} stream(s) from ${post.authorUsername}';
    } catch (e) {
      if (e is DownloadCancelledException) {
        _statusMessage = 'Extraction cancelled.';
      } else if (e is FormatException) {
        _errorMessage = e.message;
      } else {
        _errorMessage = e.toString().replaceAll('SocketException: ', '');
      }
    } finally {
      _isExtracting = false;
      notifyListeners();
    }
  }

  Future<SavedMediaRecord?> downloadStreamOption(
    InstaStreamOption option,
  ) async {
    final post = _currentPost;
    if (post == null || isBusyWithDownload) return null;

    final token = ++_downloadRunToken;
    _errorMessage = null;
    _statusMessage = null;
    _lastSavedRecord = null;
    _activeTask = ActiveDownloadTask(
      optionId: option.id,
      label: option.label,
      phase: DownloadPhase.connecting,
      statusText: 'Connecting to Instagram CDN...',
    );
    notifyListeners();

    try {
      final record = await _repository.downloadAndSaveMedia(
        post: post,
        option: option,
        onProgress: (received, total) {
          if (token != _downloadRunToken) return;
          final mbDone = (received / (1024 * 1024)).toStringAsFixed(1);
          final status = total > 0
              ? 'Downloading $mbDone / ${(total / (1024 * 1024)).toStringAsFixed(1)} MB (${((received / total) * 100).clamp(0, 100).toStringAsFixed(0)}%)'
              : 'Downloading $mbDone MB...';
          _activeTask = ActiveDownloadTask(
            optionId: option.id,
            label: option.label,
            phase: DownloadPhase.downloading,
            receivedBytes: received,
            totalBytes: total,
            statusText: status,
          );
          notifyListeners();
        },
      );

      if (token != _downloadRunToken) return null;

      _savedRecords = await _repository.loadSavedLibrary();
      _activeTask = null;
      _lastSavedRecord = record;
      _statusMessage = record.savedToGallery
          ? 'Saved "${option.label}" to Gallery (${MediaStorageService.galleryAlbumName})!'
          : 'Saved "${option.label}" to Downloads & Library!';
      notifyListeners();
      return record;
    } catch (e) {
      if (token != _downloadRunToken) return null;
      _activeTask = null;
      if (e is DownloadCancelledException) {
        _statusMessage = 'Download cancelled.';
      } else {
        _errorMessage = 'Download failed: $e';
      }
      notifyListeners();
      return null;
    }
  }

  Future<SavedMediaRecord?> downloadCoverOption(InstaCoverOption cover) async {
    final post = _currentPost;
    if (post == null || isBusyWithDownload) return null;

    final token = ++_downloadRunToken;
    _errorMessage = null;
    _statusMessage = null;
    _lastSavedRecord = null;
    _activeTask = ActiveDownloadTask(
      optionId: cover.id,
      label: cover.label,
      phase: DownloadPhase.connecting,
      statusText: 'Fetching HD Cover...',
    );
    notifyListeners();

    try {
      final record = await _repository.downloadAndSaveCover(
        post: post,
        cover: cover,
        onProgress: (received, total) {
          if (token != _downloadRunToken) return;
          _activeTask = ActiveDownloadTask(
            optionId: cover.id,
            label: cover.label,
            phase: DownloadPhase.downloading,
            receivedBytes: received,
            totalBytes: total,
            statusText: 'Saving HD Cover...',
          );
          notifyListeners();
        },
      );
      if (token != _downloadRunToken) return null;
      _savedRecords = await _repository.loadSavedLibrary();
      _activeTask = null;
      _lastSavedRecord = record;
      _statusMessage = record.savedToGallery
          ? 'Saved "${cover.label}" to Gallery (${MediaStorageService.galleryAlbumName})!'
          : 'Saved "${cover.label}" to Downloads & Library!';
      notifyListeners();
      return record;
    } catch (e) {
      if (token != _downloadRunToken) return null;
      _activeTask = null;
      if (e is DownloadCancelledException) {
        _statusMessage = 'Download cancelled.';
      } else {
        _errorMessage = 'Cover save failed: $e';
      }
      notifyListeners();
      return null;
    }
  }

  Future<SavedMediaRecord?> exportCaptionAndHashtags() async {
    final post = _currentPost;
    if (post == null) return null;
    try {
      final record = await _repository.saveCaptionAndHashtags(post);
      _savedRecords = await _repository.loadSavedLibrary();
      _statusMessage = 'Saved Caption & Hashtags (.txt) to Library!';
      notifyListeners();
      return record;
    } catch (e) {
      _errorMessage = 'Could not save caption: $e';
      notifyListeners();
      return null;
    }
  }

  Future<SavedMediaRecord?> exportMetadataJson() async {
    final post = _currentPost;
    if (post == null) return null;
    try {
      final record = await _repository.saveMetadataJson(post);
      _savedRecords = await _repository.loadSavedLibrary();
      _statusMessage = 'Saved Post Metadata (.json) to Library!';
      notifyListeners();
      return record;
    } catch (e) {
      _errorMessage = 'Could not save metadata: $e';
      notifyListeners();
      return null;
    }
  }

  void cancelActiveDownload() {
    _downloadRunToken++;
    _repository.cancelActiveDownload();
    _activeTask = null;
    _statusMessage = 'Download cancelled.';
    notifyListeners();
  }

  Future<void> deleteSavedRecord(SavedMediaRecord record) async {
    await _repository.deleteLibraryRecord(record);
    if (_lastSavedRecord?.id == record.id) {
      _lastSavedRecord = null;
    }
    _savedRecords = await _repository.loadSavedLibrary();
    notifyListeners();
  }

  Future<void> clearSavedLibrary() async {
    await _repository.clearLibrary();
    _lastSavedRecord = null;
    _savedRecords = const [];
    notifyListeners();
  }

  Future<void> shareSavedRecord(SavedMediaRecord record) async {
    await _repository.shareLibraryRecord(record);
  }

  Future<void> openSystemDownloads() async {
    await _repository.openDownloadsFolder();
  }

  Future<AppUpdateCandidate?> checkForUpdates({bool silent = false}) async {
    if (_isCheckingForUpdate) return _availableUpdate;
    _isCheckingForUpdate = true;
    if (!silent) {
      _updateStatusMessage = 'Checking for updates...';
    }
    notifyListeners();

    try {
      final found = await _updateService.checkForUpdate(current: _versionInfo);
      _availableUpdate = found;
      if (found != null) {
        _updateStatusMessage =
            'Update available: v${found.latestVersion} (Build ${found.latestBuildNumber})';
      } else if (!silent) {
        _updateStatusMessage =
            'You are on the latest version (${_versionInfo.displayLabel}).';
      }
      return found;
    } catch (_) {
      if (!silent) {
        _updateStatusMessage = 'You are on the latest version.';
      }
      return null;
    } finally {
      _isCheckingForUpdate = false;
      notifyListeners();
    }
  }

  Future<void> downloadAvailableUpdate([AppUpdateCandidate? explicit]) async {
    final resolvedCandidate = explicit ?? _availableUpdate;
    if (resolvedCandidate == null || _isDownloadingUpdate) return;
    final candidate = resolvedCandidate;
    _isDownloadingUpdate = true;
    _updateStatusMessage = 'Starting update download...';
    notifyListeners();

    try {
      final launched = await _updateService.triggerUpdateDownload(candidate);
      _updateStatusMessage = launched
          ? 'Update download started for v${candidate.latestVersion}.'
          : 'Could not launch update URL.';
    } finally {
      _isDownloadingUpdate = false;
      notifyListeners();
    }
  }
}

