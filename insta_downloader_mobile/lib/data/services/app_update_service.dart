import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

enum AppUpdateSource { playStore, githubRelease }

@immutable
class AppVersionInfo {
  const AppVersionInfo({
    required this.appName,
    required this.packageName,
    required this.version,
    required this.buildNumber,
  });

  final String appName;
  final String packageName;
  final String version;
  final String buildNumber;

  String get displayLabel => 'Version $version • Build $buildNumber';
}

@immutable
class AppUpdateCandidate {
  const AppUpdateCandidate({
    required this.latestVersion,
    required this.latestBuildNumber,
    required this.downloadUrl,
    required this.releaseNotes,
    required this.source,
    this.supportsImmediatePlayUpdate = false,
    this.supportsFlexiblePlayUpdate = false,
  });

  final String latestVersion;
  final int latestBuildNumber;
  final String downloadUrl;
  final String releaseNotes;
  final AppUpdateSource source;
  final bool supportsImmediatePlayUpdate;
  final bool supportsFlexiblePlayUpdate;
}

class AppUpdateService {
  static const String _githubReleasesApi =
      'https://api.github.com/repos/sivaprasadnk/portfolio_webapp/releases/latest';
  static const String _fallbackDownloadPage =
      'https://github.com/sivaprasadnk/portfolio_webapp/releases';

  Future<AppVersionInfo> getCurrentVersionInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return AppVersionInfo(
        appName: info.appName.isNotEmpty ? info.appName : 'Insta Downloader',
        packageName: info.packageName.isNotEmpty
            ? info.packageName
            : 'dev.sivaprasadnk.insta_downloader_mobile',
        version: info.version.isNotEmpty ? info.version : '1.0.0',
        buildNumber: info.buildNumber.isNotEmpty ? info.buildNumber : '1',
      );
    } catch (_) {
      return const AppVersionInfo(
        appName: 'Insta Downloader',
        packageName: 'dev.sivaprasadnk.insta_downloader_mobile',
        version: '1.0.0',
        buildNumber: '1',
      );
    }
  }

  Future<AppUpdateCandidate?> checkForUpdate({
    required AppVersionInfo current,
  }) async {
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final playInfo = await InAppUpdate.checkForUpdate().timeout(
          const Duration(seconds: 5),
        );
        if (playInfo.updateAvailability ==
            UpdateAvailability.updateAvailable) {
          final code = playInfo.availableVersionCode ?? 0;
          return AppUpdateCandidate(
            latestVersion: code > 0 ? '1.0.$code' : 'New Release',
            latestBuildNumber: code,
            downloadUrl:
                'https://play.google.com/store/apps/details?id=${current.packageName}',
            releaseNotes:
                'A newer version of Insta Downloader is available on Google Play.',
            source: AppUpdateSource.playStore,
            supportsImmediatePlayUpdate: playInfo.immediateUpdateAllowed,
            supportsFlexiblePlayUpdate: playInfo.flexibleUpdateAllowed,
          );
        }
      } catch (_) {
        // Fall back to GitHub Releases check when side-loaded or Play Store unavailable
      }
    }

    try {
      final response = await http
          .get(
            Uri.parse(_githubReleasesApi),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'InstaDownloaderMobile/1.0.0',
            },
          )
          .timeout(const Duration(seconds: 7));

      if (response.statusCode != 200) return null;
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) return null;

      final rawTag = (data['tag_name'] as String?) ?? '';
      if (!rawTag.toLowerCase().contains('insta') &&
          !rawTag.startsWith('v')) {
        return null;
      }

      final cleanVersion = rawTag
          .replaceAll(RegExp(r'^[^0-9]*'), '')
          .split('+')
          .first
          .trim();
      if (cleanVersion.isEmpty) return null;

      if (!_isRemoteVersionNewer(cleanVersion, current.version)) {
        return null;
      }

      String downloadUrl =
          (data['html_url'] as String?) ?? _fallbackDownloadPage;
      final assets = data['assets'];
      if (assets is List) {
        for (final asset in assets) {
          if (asset is Map<String, dynamic>) {
            final name = ((asset['name'] as String?) ?? '').toLowerCase();
            final browserUrl = asset['browser_download_url'] as String?;
            if (browserUrl != null &&
                name.endsWith('.apk') &&
                (name.contains('insta') || name.contains('reel'))) {
              downloadUrl = browserUrl;
              break;
            }
          }
        }
      }

      return AppUpdateCandidate(
        latestVersion: cleanVersion,
        latestBuildNumber: (int.tryParse(current.buildNumber) ?? 1) + 1,
        downloadUrl: downloadUrl,
        releaseNotes:
            ((data['body'] as String?)?.trim().isNotEmpty ?? false)
            ? (data['body'] as String).trim()
            : 'Performance improvements and updated Instagram Reels extraction.',
        source: AppUpdateSource.githubRelease,
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> triggerUpdateDownload(AppUpdateCandidate candidate) async {
    if (!kIsWeb &&
        Platform.isAndroid &&
        candidate.source == AppUpdateSource.playStore) {
      try {
        if (candidate.supportsImmediatePlayUpdate) {
          await InAppUpdate.performImmediateUpdate();
          return true;
        }
        if (candidate.supportsFlexiblePlayUpdate) {
          await InAppUpdate.startFlexibleUpdate();
          await InAppUpdate.completeFlexibleUpdate();
          return true;
        }
      } catch (_) {
        // Fall through to external link launch
      }
    }

    final uri = Uri.tryParse(candidate.downloadUrl);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  bool _isRemoteVersionNewer(String remote, String local) {
    final rParts = remote
        .split('.')
        .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    final lParts = local
        .split('.')
        .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    final maxLen = rParts.length > lParts.length ? rParts.length : lParts.length;
    for (var i = 0; i < maxLen; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final l = i < lParts.length ? lParts[i] : 0;
      if (r > l) return true;
      if (r < l) return false;
    }
    return false;
  }
}

