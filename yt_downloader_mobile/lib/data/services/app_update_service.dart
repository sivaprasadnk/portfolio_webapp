import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

enum AppUpdateSource {
  playStore('Google Play'),
  github('GitHub Release');

  const AppUpdateSource(this.label);
  final String label;
}

class AppVersionDetailsModel {
  const AppVersionDetailsModel({
    required this.version,
    required this.buildNumber,
    required this.packageName,
  });

  final String version;
  final String buildNumber;
  final String packageName;

  static const AppVersionDetailsModel fallback = AppVersionDetailsModel(
    version: '1.0.1',
    buildNumber: '2',
    packageName: 'dev.sivaprasadnk.yt_downloader_mobile',
  );

  int get buildCode => int.tryParse(buildNumber) ?? 0;

  String get fullVersion =>
      buildNumber.isNotEmpty ? '$version+$buildNumber' : version;

  String get displayLabel =>
      buildNumber.isNotEmpty ? 'v$version (Build $buildNumber)' : 'v$version';
}

class AppUpdateCandidate {
  const AppUpdateCandidate({
    required this.version,
    required this.source,
    this.buildNumber,
    this.apkDownloadUrl,
    this.releasePageUrl,
    this.releaseNotes = '',
    this.playImmediateAllowed = false,
    this.playFlexibleAllowed = false,
    this.playAlreadyDownloaded = false,
  });

  final String version;
  final int? buildNumber;
  final AppUpdateSource source;
  final String? apkDownloadUrl;
  final String? releasePageUrl;
  final String releaseNotes;
  final bool playImmediateAllowed;
  final bool playFlexibleAllowed;
  final bool playAlreadyDownloaded;

  String get versionBadge {
    if (version.isNotEmpty) {
      return version.startsWith('v') ? version : 'v$version';
    }
    if (buildNumber != null) {
      return 'Build $buildNumber';
    }
    return 'Latest';
  }
}

class AppUpdateService {
  AppUpdateService({http.Client? httpClient})
      : _http = httpClient ?? http.Client();

  final http.Client _http;

  static const String defaultPackageId =
      'dev.sivaprasadnk.yt_downloader_mobile';

  static const List<String> _dedicatedGithubLatestEndpoints = [
    'https://api.github.com/repos/sivaprasadnk/yt_downloader_mobile/releases/latest',
    'https://api.github.com/repos/sivaprasadnk/yt-downloader/releases/latest',
  ];

  static const String _monorepoReleasesEndpoint =
      'https://api.github.com/repos/sivaprasadnk/portfolio_webapp/releases?per_page=10';

  Future<AppVersionDetailsModel> loadVersionInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return AppVersionDetailsModel(
        version: info.version.isNotEmpty
            ? info.version
            : AppVersionDetailsModel.fallback.version,
        buildNumber: info.buildNumber,
        packageName: info.packageName.isNotEmpty
            ? info.packageName
            : defaultPackageId,
      );
    } catch (_) {
      return AppVersionDetailsModel.fallback;
    }
  }

  /// Checks Google Play Store In-App Update first, then falls back to GitHub Releases.
  Future<AppUpdateCandidate?> checkForUpdate({
    required AppVersionDetailsModel current,
  }) async {
    // 1. Google Play Store In-App Update first
    final playCandidate = await _checkPlayStoreUpdate(current);
    if (playCandidate != null) {
      return playCandidate;
    }

    // 2. GitHub Releases fallback
    return _checkGithubReleases(current);
  }

  Future<AppUpdateCandidate?> _checkPlayStoreUpdate(
    AppVersionDetailsModel current,
  ) async {
    if (kIsWeb || !Platform.isAndroid) return null;
    try {
      final info = await InAppUpdate.checkForUpdate()
          .timeout(const Duration(seconds: 6));

      if (info.installStatus == InstallStatus.downloaded) {
        return AppUpdateCandidate(
          version: '',
          buildNumber: info.availableVersionCode,
          source: AppUpdateSource.playStore,
          playAlreadyDownloaded: true,
          playImmediateAllowed: info.immediateUpdateAllowed,
          playFlexibleAllowed: info.flexibleUpdateAllowed,
          releasePageUrl:
              'https://play.google.com/store/apps/details?id=${current.packageName}',
        );
      }

      final isAvailable = info.updateAvailability ==
              UpdateAvailability.updateAvailable ||
          info.updateAvailability ==
              UpdateAvailability.developerTriggeredUpdateInProgress;

      if (isAvailable) {
        return AppUpdateCandidate(
          version: '',
          buildNumber: info.availableVersionCode,
          source: AppUpdateSource.playStore,
          playImmediateAllowed: info.immediateUpdateAllowed ||
              info.updateAvailability ==
                  UpdateAvailability.developerTriggeredUpdateInProgress,
          playFlexibleAllowed: info.flexibleUpdateAllowed,
          releasePageUrl:
              'https://play.google.com/store/apps/details?id=${current.packageName}',
        );
      }
    } catch (_) {
      // Expected when sideloaded or before Play Store listing goes live; fall through to GitHub.
    }
    return null;
  }

  Future<AppUpdateCandidate?> _checkGithubReleases(
    AppVersionDetailsModel current,
  ) async {
    const headers = <String, String>{
      'Accept': 'application/vnd.github+json',
      'User-Agent': 'YT-Downloader-Mobile',
    };

    for (final endpoint in _dedicatedGithubLatestEndpoints) {
      try {
        final res = await _http
            .get(Uri.parse(endpoint), headers: headers)
            .timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final json = jsonDecode(res.body);
          if (json is Map<String, dynamic>) {
            final parsed = _parseGithubRelease(json, current);
            if (parsed != null) return parsed;
          }
        }
      } catch (_) {}
    }

    try {
      final res = await _http
          .get(Uri.parse(_monorepoReleasesEndpoint), headers: headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is! Map<String, dynamic>) continue;
            if (item['draft'] == true || item['prerelease'] == true) continue;
            if (!_isYtDownloaderReleaseInMonorepo(item)) continue;
            final parsed = _parseGithubRelease(item, current);
            if (parsed != null) return parsed;
          }
        }
      }
    } catch (_) {}

    return null;
  }

  static bool _isYtDownloaderReleaseInMonorepo(Map<String, dynamic> release) {
    final tag = ((release['tag_name'] as String?) ?? '').toLowerCase();
    final name = ((release['name'] as String?) ?? '').toLowerCase();
    if (tag.contains('yt') ||
        tag.contains('youtube') ||
        name.contains('yt') ||
        name.contains('youtube')) {
      return true;
    }
    final assets = release['assets'] as List<dynamic>? ?? const [];
    for (final asset in assets) {
      if (asset is! Map<String, dynamic>) continue;
      final assetName = ((asset['name'] as String?) ?? '').toLowerCase();
      if (assetName.endsWith('.apk') &&
          (assetName.contains('yt') || assetName.contains('youtube'))) {
        return true;
      }
    }
    return false;
  }

  static AppUpdateCandidate? _parseGithubRelease(
    Map<String, dynamic> release,
    AppVersionDetailsModel current,
  ) {
    final tagName = (release['tag_name'] as String?)?.trim() ?? '';
    final releaseName = (release['name'] as String?)?.trim() ?? '';
    final parsedVer =
        parseSemVer('$tagName $releaseName') ?? parseSemVer(tagName);
    if (parsedVer == null) return null;

    final (remoteSemVer, remoteBuild) = parsedVer;
    if (!isRemoteNewer(
      remoteVersion: remoteSemVer,
      remoteBuild: remoteBuild,
      currentVersion: current.version,
      currentBuild: current.buildCode,
    )) {
      return null;
    }

    String? apkUrl;
    final assets = release['assets'] as List<dynamic>? ?? const [];
    for (final asset in assets) {
      if (asset is! Map<String, dynamic>) continue;
      final name = ((asset['name'] as String?) ?? '').toLowerCase();
      final url = (asset['browser_download_url'] as String?)?.trim() ?? '';
      if (name.endsWith('.apk') && url.isNotEmpty) {
        apkUrl ??= url;
        // Prefer universal app-release.apk or arm64 build if multiple APKs exist
        if (name.contains('release') && !name.contains('armeabi')) {
          apkUrl = url;
          break;
        }
      }
    }

    final htmlUrl = (release['html_url'] as String?)?.trim();
    final rawNotes = (release['body'] as String?)?.trim() ?? '';
    final cleanNotes = rawNotes.length > 240
        ? '${rawNotes.substring(0, 240).trim()}...'
        : rawNotes;

    return AppUpdateCandidate(
      version: remoteSemVer,
      buildNumber: remoteBuild,
      source: AppUpdateSource.github,
      apkDownloadUrl: apkUrl,
      releasePageUrl: htmlUrl,
      releaseNotes: cleanNotes,
    );
  }

  static (String semVer, int? build)? parseSemVer(String raw) {
    final match = RegExp(r'v?(\d+\.\d+\.\d+)(?:\+(\d+))?').firstMatch(raw);
    if (match == null) return null;
    final semVer = match.group(1)!;
    final build =
        match.group(2) != null ? int.tryParse(match.group(2)!) : null;
    return (semVer, build);
  }

  static bool isRemoteNewer({
    required String remoteVersion,
    required int? remoteBuild,
    required String currentVersion,
    required int currentBuild,
  }) {
    final rParts =
        remoteVersion.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final cParts =
        currentVersion.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (var i = 0; i < 3; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final c = i < cParts.length ? cParts[i] : 0;
      if (r > c) return true;
      if (r < c) return false;
    }
    if (remoteBuild != null && remoteBuild > currentBuild) {
      return true;
    }
    return false;
  }

  Future<bool> performPlayStoreUpdate(
    AppUpdateCandidate candidate, {
    required String packageName,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      if (candidate.playAlreadyDownloaded) {
        await InAppUpdate.completeFlexibleUpdate();
        return true;
      }
      if (candidate.playImmediateAllowed) {
        final res = await InAppUpdate.performImmediateUpdate();
        if (res == AppUpdateResult.success) return true;
      }
      if (candidate.playFlexibleAllowed) {
        final flexRes = await InAppUpdate.startFlexibleUpdate();
        if (flexRes == AppUpdateResult.success) {
          await InAppUpdate.completeFlexibleUpdate();
          return true;
        }
      }
    } catch (_) {}

    return openPlayStoreListing(packageName);
  }

  Future<bool> openPlayStoreListing(String packageName) async {
    final marketUri = Uri.parse('market://details?id=$packageName');
    final webUri =
        Uri.parse('https://play.google.com/store/apps/details?id=$packageName');
    try {
      if (await canLaunchUrl(marketUri)) {
        return await launchUrl(marketUri, mode: LaunchMode.externalApplication);
      }
      return await launchUrl(webUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  Future<bool> openExternalReleasePage(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _http.close();
  }
}

