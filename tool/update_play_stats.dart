import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

const _apps = <String, String>{
  'moviezapp': 'com.spverse.moviezapp',
  'qr_code_studio': 'dev.sivaprasadnk.qr_code_studio_mobile',
  'sp_video_downloader': 'dev.sivaprasadnk.universal_video_downloader_mobile',
  'pdf_studio': 'com.sptpra.pdf_creator',
  'starry_weather': 'dev.sivaprasadnk.weather_app',
  'feed_the_monster': 'dev.sivaprasadnk.feed_the_monster',
};

final _domDownloadsRegex = RegExp(
  r'>([^<]{1,20})</div>\s*<div[^>]*>Downloads</div>',
);
final _jsonDownloadsRegex = RegExp(
  r'\["([0-9,.]+[KMB]?\+)",\s*\d+,\s*\d+,\s*"([^"]+)"\]',
);

Future<void> main() async {
  final results = <String, Map<String, String>>{};
  final client = http.Client();

  try {
    for (final entry in _apps.entries) {
      final id = entry.key;
      final packageId = entry.value;
      final url = Uri.parse(
        'https://play.google.com/store/apps/details?id=$packageId&hl=en&gl=US',
      );
      try {
        final resp = await client.get(
          url,
          headers: const {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
                    '(KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          },
        ).timeout(const Duration(seconds: 15));

        if (resp.statusCode != 200) {
          stdout.writeln('$id ($packageId): HTTP ${resp.statusCode} (skipped)');
          continue;
        }

        final domMatch = _domDownloadsRegex.firstMatch(resp.body);
        final jsonMatch = _jsonDownloadsRegex.firstMatch(resp.body);
        final installs = domMatch?.group(1)?.trim() ??
            jsonMatch?.group(1)?.trim();

        if (installs != null && installs.isNotEmpty) {
          results[id] = {
            'packageId': packageId,
            'installs': installs,
          };
          stdout.writeln('$id ($packageId): $installs');
        } else {
          stdout.writeln('$id ($packageId): install count not found');
        }
      } catch (e) {
        stderr.writeln('$id ($packageId): failed ($e)');
      }
    }
  } finally {
    client.close();
  }

  final output = {
    'updatedAt': DateTime.now().toUtc().toIso8601String(),
    'apps': results,
  };

  final file = File('web/projects/play_stats.json');
  await file.writeAsString(
    '${const JsonEncoder.withIndent('  ').convert(output)}\n',
  );
  stdout.writeln('Wrote ${file.path} (${results.length} live apps).');
}
