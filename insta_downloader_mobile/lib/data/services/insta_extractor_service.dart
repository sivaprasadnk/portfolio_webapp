
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:insta_downloader_mobile/domain/models/insta_models.dart';

class DownloadCancelledException implements Exception {
  const DownloadCancelledException([this.message = 'Download cancelled.']);
  final String message;

  @override
  String toString() => message;
}

class InstaExtractorService {
  InstaExtractorService({http.Client Function()? clientFactory})
    : _clientFactory = clientFactory ?? http.Client.new;

  final http.Client Function() _clientFactory;

  static const List<SampleReelItem> sampleReels = [
    SampleReelItem(
      shortcode: 'C8ReelsNeon1',
      url: 'https://www.instagram.com/reel/C8ReelsNeon1/',
      title: 'Cyberpunk Night City Motion Reel • 60FPS Vertical Cut',
      author: '@neonvisuals.studio',
      badge: '1080p REEL',
      durationLabel: '00:15',
    ),
    SampleReelItem(
      shortcode: 'C9AlpineDrone',
      url: 'https://www.instagram.com/reel/C9AlpineDrone/',
      title: 'FPV Mountain Ridge Dive • HDR 4K Cinematography',
      author: '@fpv.horizon',
      badge: '1080p REEL + PHOTO',
      durationLabel: '00:18',
    ),
    SampleReelItem(
      shortcode: 'C7SynthStudio',
      url: 'https://www.instagram.com/p/C7SynthStudio/',
      title: 'Analog Modular Synth Jam & Studio Carousel',
      author: '@synthwave.lab',
      badge: 'CAROUSEL (3 SLIDES)',
      durationLabel: '00:12',
    ),
  ];

  static const String _botUserAgent =
      'Mozilla/5.0 (compatible; Discordbot/2.0; +https://discordapp.com)';
  static const String _browserUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

  http.Client? _activeHttpClient;
  bool _cancelRequested = false;

  void cancelActiveOperations() {
    _cancelRequested = true;
    try {
      _activeHttpClient?.close();
    } catch (_) {}
    _activeHttpClient = null;
  }

  /// Extracts an Instagram URL from arbitrary shared text (such as "Check out this Reel https://www.instagram.com/reel/XYZ/").
  static String? extractInstagramUrlFromText(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return null;

    if (trimmed.startsWith('instadownloader://')) {
      final uri = Uri.tryParse(trimmed);
      final embedded =
          uri?.queryParameters['url'] ?? uri?.queryParameters['text'];
      if (embedded != null && embedded.trim().isNotEmpty) {
        return embedded.trim();
      }
    }

    final urlMatch = RegExp(
      r'https?://(?:www\.|m\.|dd|ee|uu)?(?:instagram\.com|instagr\.am)/[^\s"<>]+',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (urlMatch != null) {
      return urlMatch.group(0);
    }
    return null;
  }

  /// Extracts `(shortcode, HintInstaMediaType)` from an Instagram URL or shortcode string.
  static ({String shortcode, InstaMediaType typeHint})? parseShortcode(
    String rawInput,
  ) {
    final cleaned = extractInstagramUrlFromText(rawInput) ?? rawInput.trim();
    if (cleaned.isEmpty) return null;

    for (final sample in sampleReels) {
      if (cleaned.contains(sample.shortcode)) {
        return (
          shortcode: sample.shortcode,
          typeHint: cleaned.contains('/p/')
              ? InstaMediaType.carousel
              : InstaMediaType.reel,
        );
      }
    }

    final uri = Uri.tryParse(cleaned);
    if (uri != null && uri.host.isNotEmpty) {
      final host = uri.host.toLowerCase();
      if (host.contains('instagram.com') || host.contains('instagr.am')) {
        final segments = uri.pathSegments
            .where((s) => s.trim().isNotEmpty)
            .toList();
        for (var i = 0; i < segments.length; i++) {
          final seg = segments[i].toLowerCase();
          if ((seg == 'reel' ||
                  seg == 'reels' ||
                  seg == 'p' ||
                  seg == 'tv' ||
                  seg == 'share') &&
              i + 1 < segments.length) {
            final nextSeg = segments[i + 1];
            if ((nextSeg == 'reel' || nextSeg == 'p' || nextSeg == 'tv') &&
                i + 2 < segments.length) {
              return (
                shortcode: segments[i + 2],
                typeHint: nextSeg.startsWith('reel')
                    ? InstaMediaType.reel
                    : InstaMediaType.videoPost,
              );
            }
            return (
              shortcode: nextSeg,
              typeHint: (seg == 'reel' || seg == 'reels')
                  ? InstaMediaType.reel
                  : InstaMediaType.videoPost,
            );
          }
        }
      }
    }

    final regex = RegExp(
      r'(?:instagram\.com|instagr\.am)/(?:[A-Za-z0-9_.\-]+/)?(reel|reels|p|tv|share)/([A-Za-z0-9_\-]+)',
      caseSensitive: false,
    );
    final match = regex.firstMatch(cleaned);
    if (match != null) {
      final kind = (match.group(1) ?? 'reel').toLowerCase();
      final code = match.group(2)!;
      return (
        shortcode: code,
        typeHint: kind.startsWith('reel')
            ? InstaMediaType.reel
            : InstaMediaType.videoPost,
      );
    }

    if (RegExp(r'^[A-Za-z0-9_\-]{6,22}$').hasMatch(cleaned)) {
      return (shortcode: cleaned, typeHint: InstaMediaType.reel);
    }

    return null;
  }

  /// Extracts `<meta property="..." content="...">` or `<meta name="..." content="...">` values from HTML.
  static String? extractHtmlMetaTag(String html, String key) {
    final patterns = [
      RegExp(
        '<meta[^>]+(?:property|name)=["\']${RegExp.escape(key)}["\'][^>]*content=["\']([^"\']*)["\']',
        caseSensitive: false,
        dotAll: true,
      ),
      RegExp(
        '<meta[^>]+content=["\']([^"\']*)["\'][^>]*(?:property|name)=["\']${RegExp.escape(key)}["\']',
        caseSensitive: false,
        dotAll: true,
      ),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(html);
      if (match != null) {
        final raw = match.group(1);
        if (raw != null && raw.isNotEmpty) {
          return _decodeHtmlEntities(raw);
        }
      }
    }
    return null;
  }

  static final Set<String> _placeholderMetadataValues = {
    'post not found',
    'page not found',
    'video not found',
    'media not found',
    'content not found',
    'reel not found',
    'not found',
    'fix instagram',
    'eeinstagram',
    'ddinstagram',
    'vxinstagram',
    'instagram',
    'log in',
    'login',
    'sign in',
    'log into instagram',
    'log in • instagram',
    'something went wrong',
    'content unavailable',
    'unavailable',
    '404',
    'error',
  };

  /// Returns `true` when [raw] is empty or a placeholder/error message like "Post not found".
  static bool isPlaceholderMetadata(String? raw) {
    if (raw == null) return true;
    final trimmed = _decodeHtmlEntities(raw).trim();
    if (trimmed.isEmpty) return true;
    final normalized = trimmed
        .toLowerCase()
        .replaceAll(RegExp(r'^@+'), '')
        .replaceAll(RegExp(r'[.!]+$'), '')
        .trim();
    if (normalized.isEmpty) return true;
    if (_placeholderMetadataValues.contains(normalized)) return true;
    if (normalized.startsWith('fix instagram')) return true;
    if (normalized.contains('post not found') && normalized.length <= 40) {
      return true;
    }
    if (normalized.contains('page not found') && normalized.length <= 40) {
      return true;
    }
    return false;
  }

  /// Decodes HTML entities and strips placeholder values like "Post not found".
  static String sanitizeMetadataText(String? raw) {
    if (raw == null) return '';
    final cleaned = _decodeHtmlEntities(raw).trim();
    return isPlaceholderMetadata(cleaned) ? '' : cleaned;
  }

  /// Sanitizes an author handle, returning `''` when unknown or placeholder.
  static String sanitizeAuthor(String? raw) {
    if (raw == null) return '';
    final cleaned = _decodeHtmlEntities(raw).trim();
    if (isPlaceholderMetadata(cleaned)) return '';
    if (cleaned.startsWith('@') || cleaned.contains(' ')) {
      return cleaned;
    }
    return '@$cleaned';
  }

  static String _decodeHtmlEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#x27;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&#064;', '@')
        .replaceAll('&#x40;', '@')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&#x2022;', '•');
  }

  Future<InstaPostDetails> extractPost(String rawInput) async {
    _cancelRequested = false;
    final extractedUrl =
        extractInstagramUrlFromText(rawInput) ?? rawInput.trim();
    var parsed = parseShortcode(extractedUrl);
    if (parsed == null) {
      throw const FormatException(
        'Please enter a valid Instagram Reel, Post, or IGTV link (e.g. https://www.instagram.com/reel/...).',
      );
    }

    // 1. Check built-in sample reels for instant zero-latency demonstration
    final sampleDetails = _buildSampleDetailsIfMatched(parsed.shortcode);
    if (sampleDetails != null) {
      return sampleDetails;
    }

    final client = _clientFactory();
    _activeHttpClient = client;

    try {
      // 2. Resolve /share/... short links from Android Instagram app to the real canonical shortcode
      if (extractedUrl.toLowerCase().contains('/share/')) {
        final resolvedUrl = await _resolveRedirectLocation(
          client,
          extractedUrl,
        );
        if (resolvedUrl != null) {
          final reparsed = parseShortcode(resolvedUrl);
          if (reparsed != null) {
            parsed = reparsed;
          }
        }
      }

      final shortcode = parsed.shortcode;

      // 3. Primary Live Extractor: eeinstagram resolver -> resolves direct CDN .mp4 videos + HD images + carousel slides
      final fromEe = await _tryExtractViaEeInstagram(
        client,
        shortcode,
        parsed.typeHint,
      );
      if (fromEe != null && fromEe.videoOptions.isNotEmpty) {
        return fromEe;
      }

      // 4. Secondary Live Extractor: Instagram GraphQL (returns full video_versions if accessible)
      final fromGraphQl = await _tryExtractViaInstagramGraphQl(
        client,
        shortcode,
        parsed.typeHint,
      );
      if (fromGraphQl != null && fromGraphQl.mediaOptions.isNotEmpty) {
        return fromGraphQl;
      }

      // 5. Tertiary Live Extractor: Instagram Captioned Embed endpoint
      final fromEmbed = await _tryExtractViaEmbedPage(
        client,
        shortcode,
        parsed.typeHint,
      );
      if (fromEmbed != null && fromEmbed.videoOptions.isNotEmpty) {
        return fromEmbed;
      }

      // If eeinstagram extracted at least photos (e.g. a genuine photo/carousel post), return it now
      if (fromEe != null && fromEe.mediaOptions.isNotEmpty) {
        return fromEe;
      }
      if (fromEmbed != null && fromEmbed.mediaOptions.isNotEmpty) {
        return fromEmbed;
      }

      // 6. Final fallback: Direct OpenGraph / uuinstagram metadata
      final fromFallback = await _tryExtractViaOpenGraphFallback(
        client,
        shortcode,
        parsed.typeHint,
      );
      if (fromFallback != null) return fromFallback;

      throw const SocketException(
        'Could not extract media streams for this Instagram link. Make sure the Reel or Post is public.',
      );
    } finally {
      if (identical(_activeHttpClient, client)) {
        _activeHttpClient = null;
      }
      client.close();
    }
  }

  Future<void> downloadMediaOption({
    required InstaStreamOption option,
    required File destinationFile,
    required void Function(int receivedBytes, int totalBytes) onProgress,
  }) async {
    _cancelRequested = false;
    final client = _clientFactory();
    _activeHttpClient = client;

    IOSink? sink;
    try {
      await destinationFile.parent.create(recursive: true);
      if (await destinationFile.exists()) {
        await destinationFile.delete();
      }

      final uri = Uri.parse(option.url);
      final req = http.Request('GET', uri);
      req.headers.addAll({
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 14; Pixel 8 Pro) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36',
        'Accept': '*/*',
        'Referer': 'https://www.instagram.com/',
      });

      final streamedResponse = await client
          .send(req)
          .timeout(const Duration(seconds: 20));

      if (_cancelRequested) {
        throw const DownloadCancelledException();
      }

      if (streamedResponse.statusCode < 200 ||
          streamedResponse.statusCode >= 300) {
        throw HttpException(
          'Media server returned HTTP ${streamedResponse.statusCode}.',
        );
      }

      // Guard against saving an HTML page as .mp4 if a link expired
      final contentType =
          (streamedResponse.headers['content-type'] ?? '').toLowerCase();
      if (option.isVideo && contentType.contains('text/html')) {
        throw const HttpException(
          'The video stream link expired or returned HTML instead of MP4.',
        );
      }

      final totalBytes =
          streamedResponse.contentLength != null &&
              streamedResponse.contentLength! > 0
          ? streamedResponse.contentLength!
          : option.sizeBytes;

      sink = destinationFile.openWrite();
      var received = 0;
      onProgress(0, totalBytes);

      await for (final chunk in streamedResponse.stream.timeout(
        const Duration(seconds: 20),
      )) {
        if (_cancelRequested) {
          throw const DownloadCancelledException();
        }
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, totalBytes);
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (_cancelRequested) {
        throw const DownloadCancelledException();
      }

      final writtenLen = await destinationFile.length();
      if (writtenLen <= 0) {
        throw const SocketException('Downloaded stream was empty.');
      }
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (await destinationFile.exists()) {
          await destinationFile.delete();
        }
      } catch (_) {}
      if (_cancelRequested || e is DownloadCancelledException) {
        throw const DownloadCancelledException();
      }
      rethrow;
    } finally {
      if (identical(_activeHttpClient, client)) {
        _activeHttpClient = null;
      }
      client.close();
    }
  }

  Future<String?> _resolveRedirectLocation(
    http.Client client,
    String targetUrl,
  ) async {
    try {
      var currentUrl = targetUrl;
      for (var hop = 0; hop < 4; hop++) {
        final req = http.Request('GET', Uri.parse(currentUrl))
          ..followRedirects = false
          ..headers['User-Agent'] = _browserUserAgent;
        final res = await client.send(req).timeout(const Duration(seconds: 7));
        final location = res.headers['location'];
        await res.stream.drain<void>();
        if (res.statusCode >= 300 &&
            res.statusCode < 400 &&
            location != null &&
            location.isNotEmpty) {
          currentUrl = Uri.parse(currentUrl).resolve(location).toString();
          if (currentUrl.contains('/reel/') || currentUrl.contains('/p/')) {
            return currentUrl;
          }
        } else {
          break;
        }
      }
      return currentUrl;
    } catch (_) {
      return null;
    }
  }

  Future<InstaPostDetails?> _tryExtractViaEeInstagram(
    http.Client client,
    String shortcode,
    InstaMediaType typeHint,
  ) async {
    if (_cancelRequested) throw const DownloadCancelledException();

    const baseHost = 'https://eeinstagram.com';
    final pathSegment = switch (typeHint) {
      InstaMediaType.reel => 'reel',
      InstaMediaType.videoPost || InstaMediaType.carousel => 'p',
      InstaMediaType.photoPost => 'p',
    };

    String html = '';
    try {
      final pageResp = await client
          .get(
            Uri.parse('$baseHost/$pathSegment/$shortcode/'),
            headers: const {'User-Agent': _botUserAgent, 'Accept': '*/*'},
          )
          .timeout(const Duration(seconds: 8));
      if (pageResp.statusCode == 200) {
        html = pageResp.body;
      }
    } catch (e) {
      if (e is DownloadCancelledException) rethrow;
    }

    final author = sanitizeAuthor(extractHtmlMetaTag(html, 'twitter:title'));
    final caption = sanitizeMetadataText(
      extractHtmlMetaTag(html, 'og:description'),
    );

    // Probe slide 1 first, then up to 6 carousel slides concurrently if slide 1 succeeds
    Future<({InstaStreamOption? video, InstaCoverOption? cover})> probeSlide(
      int slideIdx,
    ) async {
      InstaStreamOption? videoOption;
      InstaCoverOption? coverOption;

      // 1) Probe video redirect endpoint: /videos/<shortcode>/<slideIdx>?audio=1
      try {
        final req = http.Request(
          'GET',
          Uri.parse('$baseHost/videos/$shortcode/$slideIdx?audio=1'),
        )
          ..followRedirects = false
          ..headers['User-Agent'] = _botUserAgent;
        final res = await client.send(req).timeout(const Duration(seconds: 8));
        final location = res.headers['location'];
        final width = res.headers['x-video-width'] ?? '';
        final height = res.headers['x-video-height'] ?? '';
        await res.stream.drain<void>();

        if (location != null && location.isNotEmpty) {
          final isVideoUrl =
              location.toLowerCase().contains('.mp4') ||
              (res.headers['x-video-width'] != null);
          if (isVideoUrl) {
            final sizeBytes = await _probeContentLength(client, location);
            final resolution = (width.isNotEmpty && height.isNotEmpty)
                ? '${width}x$height'
                : 'HD MP4';
            videoOption = InstaStreamOption(
              id: 'ee_video_$slideIdx',
              label: slideIdx == 1
                  ? 'HD Reel / Video (MP4 + Audio)'
                  : 'Slide $slideIdx • HD Video (MP4 + Audio)',
              qualityBadge: slideIdx == 1 ? 'HD MP4 • AUDIO' : 'SLIDE $slideIdx • MP4',
              container: 'MP4',
              resolution: resolution,
              sizeBytes: sizeBytes,
              url: location,
              isVideo: true,
              slideIndex: slideIdx,
            );
          }
        }
      } catch (_) {}

      // 2) Probe cover / photo endpoint: /images/<shortcode>/<slideIdx>
      try {
        final req = http.Request(
          'GET',
          Uri.parse('$baseHost/images/$shortcode/$slideIdx'),
        )
          ..followRedirects = false
          ..headers['User-Agent'] = _botUserAgent;
        final res = await client.send(req).timeout(const Duration(seconds: 8));
        final location = res.headers['location'];
        await res.stream.drain<void>();
        if (location != null && location.isNotEmpty) {
          coverOption = InstaCoverOption(
            id: 'ee_cover_$slideIdx',
            label: slideIdx == 1
                ? 'HD Cover / Photo Frame'
                : 'Slide $slideIdx • HD Photo',
            resolution: '1080p JPG',
            url: location,
            slideIndex: slideIdx,
          );
        }
      } catch (_) {}

      return (video: videoOption, cover: coverOption);
    }

    final slide1 = await probeSlide(1);
    final mediaOptions = <InstaStreamOption>[];
    final coverOptions = <InstaCoverOption>[];

    if (slide1.video != null) {
      mediaOptions.add(slide1.video!.copyWithThumb(slide1.cover?.url));
    }
    if (slide1.cover != null) {
      coverOptions.add(slide1.cover!);
      // Only expose slide 1 image as a primary media item if slide 1 is NOT a video
      if (slide1.video == null) {
        final imgSize = await _probeContentLength(client, slide1.cover!.url);
        mediaOptions.add(
          InstaStreamOption(
            id: 'ee_photo_1',
            label: 'HD Photo (Original JPG)',
            qualityBadge: 'ORIGINAL JPG',
            container: 'JPG',
            resolution: slide1.cover!.resolution,
            sizeBytes: imgSize,
            url: slide1.cover!.url,
            isVideo: false,
            slideIndex: 1,
            thumbnailUrl: slide1.cover!.url,
          ),
        );
      }
    }

    // If slide 1 exists, probe slides 2..5 in parallel for multi-video/photo carousels
    if (slide1.video != null || slide1.cover != null) {
      final extraSlides = await Future.wait([
        for (var idx = 2; idx <= 5; idx++) probeSlide(idx),
      ]);
      for (final extra in extraSlides) {
        if (extra.video != null) {
          mediaOptions.add(extra.video!.copyWithThumb(extra.cover?.url));
        } else if (extra.cover != null) {
          final imgSize = await _probeContentLength(client, extra.cover!.url);
          mediaOptions.add(
            InstaStreamOption(
              id: 'ee_photo_${extra.cover!.slideIndex}',
              label: extra.cover!.label,
              qualityBadge: 'SLIDE ${extra.cover!.slideIndex} • JPG',
              container: 'JPG',
              resolution: extra.cover!.resolution,
              sizeBytes: imgSize,
              url: extra.cover!.url,
              isVideo: false,
              slideIndex: extra.cover!.slideIndex,
              thumbnailUrl: extra.cover!.url,
            ),
          );
        }
        if (extra.cover != null) {
          coverOptions.add(extra.cover!);
        }
      }
    }

    if (mediaOptions.isEmpty) return null;

    final hasMultipleSlides =
        mediaOptions.map((m) => m.slideIndex).toSet().length > 1;
    final hasAnyVideo = mediaOptions.any((m) => m.isVideo);
    final resolvedType = hasMultipleSlides
        ? InstaMediaType.carousel
        : (hasAnyVideo
              ? (typeHint == InstaMediaType.reel
                    ? InstaMediaType.reel
                    : InstaMediaType.videoPost)
              : InstaMediaType.photoPost);

    final hashtags = RegExp(r'#[A-Za-z0-9_]+')
        .allMatches(caption)
        .map((m) => m.group(0)!)
        .toSet()
        .toList();

    final cleanTitle = caption.isNotEmpty
        ? caption
              .split('\n')
              .firstWhere((l) => l.trim().isNotEmpty, orElse: () => caption)
              .trim()
        : '';

    return InstaPostDetails(
      shortcode: shortcode,
      canonicalUrl: 'https://www.instagram.com/reel/$shortcode/',
      title: cleanTitle,
      caption: caption,
      hashtags: hashtags,
      authorUsername: author,
      authorFullName: author,
      authorAvatarUrl: coverOptions.isNotEmpty ? coverOptions.first.url : '',
      mediaType: resolvedType,
      durationSeconds: 0,
      likeCount: 0,
      viewCount: 0,
      audioTitle: author.isNotEmpty ? 'Original Audio • $author' : '',
      primaryThumbnailUrl: coverOptions.isNotEmpty
          ? coverOptions.first.url
          : '',
      mediaOptions: mediaOptions,
      coverOptions: coverOptions,
    );
  }

  Future<int> _probeContentLength(http.Client client, String url) async {
    try {
      final resp = await client
          .head(
            Uri.parse(url),
            headers: const {
              'User-Agent': _browserUserAgent,
              'Referer': 'https://www.instagram.com/',
            },
          )
          .timeout(const Duration(seconds: 5));
      final cl = resp.headers['content-length'];
      if (cl != null) {
        return int.tryParse(cl) ?? 0;
      }
    } catch (_) {}
    return 0;
  }

  Future<InstaPostDetails?> _tryExtractViaInstagramGraphQl(
    http.Client client,
    String shortcode,
    InstaMediaType typeHint,
  ) async {
    final docIds = ['8845758582119845', '10015901848480474'];
    for (final docId in docIds) {
      if (_cancelRequested) throw const DownloadCancelledException();
      try {
        final response = await client
            .post(
              Uri.parse('https://www.instagram.com/graphql/query'),
              headers: {
                'User-Agent': _browserUserAgent,
                'Content-Type': 'application/x-www-form-urlencoded',
                'X-IG-App-ID': '936619743392459',
                'Referer': 'https://www.instagram.com/reel/$shortcode/',
              },
              body: {
                'variables': jsonEncode({'shortcode': shortcode}),
                'doc_id': docId,
              },
            )
            .timeout(const Duration(seconds: 7));

        if (response.statusCode == 200 &&
            response.body.trimLeft().startsWith('{')) {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            final data = decoded['data'];
            if (data is Map<String, dynamic>) {
              final media =
                  (data['xdt_shortcode_media'] ?? data['shortcode_media'])
                      as Map<String, dynamic>?;
              if (media != null) {
                final details = _parseGraphQlMediaNode(
                  shortcode: shortcode,
                  media: media,
                  typeHint: typeHint,
                );
                if (details != null && details.mediaOptions.isNotEmpty) {
                  return details;
                }
              }
            }
          }
        }
      } catch (e) {
        if (e is DownloadCancelledException) rethrow;
      }
    }
    return null;
  }

  InstaPostDetails? _parseGraphQlMediaNode({
    required String shortcode,
    required Map<String, dynamic> media,
    required InstaMediaType typeHint,
  }) {
    final owner = media['owner'] as Map<String, dynamic>? ?? const {};
    final username = (owner['username'] as String?)?.trim().isNotEmpty == true
        ? '@${owner['username']}'
        : '@instagram.creator';
    final fullName = (owner['full_name'] as String?)?.trim().isNotEmpty == true
        ? (owner['full_name'] as String).trim()
        : username;
    final avatarUrl = (owner['profile_pic_url'] as String?) ?? '';

    String caption = '';
    final captionEdges =
        (media['edge_media_to_caption'] as Map<String, dynamic>?)?['edges'];
    if (captionEdges is List && captionEdges.isNotEmpty) {
      final firstNode =
          (captionEdges.first as Map<String, dynamic>?)?['node']
              as Map<String, dynamic>?;
      caption = (firstNode?['text'] as String?)?.trim() ?? '';
    }

    final hashtags = RegExp(r'#[A-Za-z0-9_]+')
        .allMatches(caption)
        .map((m) => m.group(0)!)
        .toSet()
        .toList();

    final title = caption.isNotEmpty
        ? caption.split('\n').first.trim()
        : 'Instagram ${typeHint.badge} by $username';

    final duration = (media['video_duration'] as num?)?.round() ?? 0;
    final viewCount =
        (media['video_view_count'] as num?)?.toInt() ??
        (media['video_play_count'] as num?)?.toInt() ??
        0;
    final likeCount =
        ((media['edge_media_preview_like'] as Map<String, dynamic>?)?['count']
                as num?)
            ?.toInt() ??
        0;

    final musicInfo =
        media['clips_music_attribution_info'] as Map<String, dynamic>?;
    final audioTitle = musicInfo != null
        ? '${musicInfo['artist_name'] ?? username} • ${musicInfo['song_name'] ?? 'Original Audio'}'
        : 'Original Audio • $username';

    final displayUrl =
        (media['display_url'] as String?) ??
        (media['thumbnail_src'] as String?) ??
        '';

    final mediaOptions = <InstaStreamOption>[];
    final coverOptions = <InstaCoverOption>[];

    void extractNodeStreams(
      Map<String, dynamic> node, {
      required int slideIndex,
      required String slidePrefix,
    }) {
      final nodeThumb =
          (node['display_url'] as String?) ??
          (node['thumbnail_src'] as String?) ??
          displayUrl;
      final isVideo =
          (node['is_video'] as bool?) == true || node['video_url'] != null;
      final dims = node['dimensions'] as Map<String, dynamic>?;
      final w = (dims?['width'] as num?)?.toInt() ?? 1080;
      final h = (dims?['height'] as num?)?.toInt() ?? 1920;

      if (isVideo) {
        final videoVersions = node['video_versions'];
        var addedVersions = 0;
        if (videoVersions is List) {
          for (var i = 0; i < videoVersions.length; i++) {
            final v = videoVersions[i];
            if (v is Map<String, dynamic>) {
              final vUrl = v['url'] as String?;
              if (vUrl != null && vUrl.isNotEmpty) {
                final vw = (v['width'] as num?)?.toInt() ?? w;
                final vh = (v['height'] as num?)?.toInt() ?? h;
                final qualityBadge = i == 0 ? 'FULL HD' : 'SD FAST';
                mediaOptions.add(
                  InstaStreamOption(
                    id: 'video_${slideIndex}_$i',
                    label: '${slidePrefix}MP4 Video (${vw}x$vh)',
                    qualityBadge: qualityBadge,
                    container: 'MP4',
                    resolution: '${vw}x$vh',
                    sizeBytes: 0,
                    url: vUrl,
                    isVideo: true,
                    slideIndex: slideIndex,
                    thumbnailUrl: nodeThumb,
                  ),
                );
                addedVersions++;
              }
            }
          }
        }

        final mainVideoUrl = node['video_url'] as String?;
        if (mainVideoUrl != null &&
            mainVideoUrl.isNotEmpty &&
            addedVersions == 0) {
          mediaOptions.add(
            InstaStreamOption(
              id: 'video_${slideIndex}_main',
              label: '${slidePrefix}1080p Full HD Reel / Video',
              qualityBadge: 'FULL HD • AUDIO',
              container: 'MP4',
              resolution: '${w}x$h',
              sizeBytes: 0,
              url: mainVideoUrl,
              isVideo: true,
              slideIndex: slideIndex,
              thumbnailUrl: nodeThumb,
            ),
          );
        }
      }

      final displayResources = node['display_resources'];
      if (displayResources is List && displayResources.isNotEmpty) {
        for (var i = displayResources.length - 1; i >= 0; i--) {
          final res = displayResources[i];
          if (res is Map<String, dynamic>) {
            final src = res['src'] as String?;
            final rw = (res['config_width'] as num?)?.toInt() ?? w;
            final rh = (res['config_height'] as num?)?.toInt() ?? h;
            if (src != null && src.isNotEmpty) {
              if (!isVideo && i == displayResources.length - 1) {
                mediaOptions.add(
                  InstaStreamOption(
                    id: 'photo_${slideIndex}_hd',
                    label: '${slidePrefix}HD Photo (${rw}x$rh)',
                    qualityBadge: 'ORIGINAL JPG',
                    container: 'JPG',
                    resolution: '${rw}x$rh',
                    sizeBytes: 0,
                    url: src,
                    isVideo: false,
                    slideIndex: slideIndex,
                    thumbnailUrl: src,
                  ),
                );
              }
              coverOptions.add(
                InstaCoverOption(
                  id: 'cover_${slideIndex}_$i',
                  label: '${slidePrefix}Cover / Frame (${rw}x$rh)',
                  resolution: '${rw}x$rh',
                  url: src,
                  slideIndex: slideIndex,
                ),
              );
            }
          }
        }
      } else if (nodeThumb.isNotEmpty) {
        if (!isVideo) {
          mediaOptions.add(
            InstaStreamOption(
              id: 'photo_${slideIndex}_main',
              label: '${slidePrefix}HD Photo (${w}x$h)',
              qualityBadge: 'ORIGINAL JPG',
              container: 'JPG',
              resolution: '${w}x$h',
              sizeBytes: 0,
              url: nodeThumb,
              isVideo: false,
              slideIndex: slideIndex,
              thumbnailUrl: nodeThumb,
            ),
          );
        }
        coverOptions.add(
          InstaCoverOption(
            id: 'cover_${slideIndex}_main',
            label: '${slidePrefix}HD Cover (${w}x$h)',
            resolution: '${w}x$h',
            url: nodeThumb,
            slideIndex: slideIndex,
          ),
        );
      }
    }

    final sidecarEdges =
        (media['edge_sidecar_to_children'] as Map<String, dynamic>?)?['edges'];
    InstaMediaType resolvedType = typeHint;
    if (sidecarEdges is List && sidecarEdges.isNotEmpty) {
      resolvedType = InstaMediaType.carousel;
      for (var idx = 0; idx < sidecarEdges.length; idx++) {
        final edge = sidecarEdges[idx];
        final childNode =
            (edge as Map<String, dynamic>?)?['node'] as Map<String, dynamic>?;
        if (childNode != null) {
          extractNodeStreams(
            childNode,
            slideIndex: idx + 1,
            slidePrefix: 'Slide ${idx + 1} • ',
          );
        }
      }
    } else {
      final isVideo =
          (media['is_video'] as bool?) == true || media['video_url'] != null;
      resolvedType = isVideo
          ? (typeHint == InstaMediaType.reel
                ? InstaMediaType.reel
                : InstaMediaType.videoPost)
          : InstaMediaType.photoPost;
      extractNodeStreams(media, slideIndex: 1, slidePrefix: '');
    }

    if (mediaOptions.isEmpty) return null;

    return InstaPostDetails(
      shortcode: shortcode,
      canonicalUrl: 'https://www.instagram.com/reel/$shortcode/',
      title: title,
      caption: caption,
      hashtags: hashtags,
      authorUsername: username,
      authorFullName: fullName,
      authorAvatarUrl: avatarUrl,
      mediaType: resolvedType,
      durationSeconds: duration,
      likeCount: likeCount,
      viewCount: viewCount,
      audioTitle: audioTitle,
      primaryThumbnailUrl: displayUrl.isNotEmpty
          ? displayUrl
          : (coverOptions.isNotEmpty ? coverOptions.first.url : ''),
      mediaOptions: mediaOptions,
      coverOptions: coverOptions,
    );
  }

  Future<InstaPostDetails?> _tryExtractViaEmbedPage(
    http.Client client,
    String shortcode,
    InstaMediaType typeHint,
  ) async {
    if (_cancelRequested) throw const DownloadCancelledException();
    try {
      final embedUri = Uri.parse(
        'https://www.instagram.com/p/$shortcode/embed/captioned/',
      );
      final response = await client
          .get(
            embedUri,
            headers: const {
              'User-Agent': _browserUserAgent,
              'Accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
              'Accept-Language': 'en-US,en;q=0.9',
            },
          )
          .timeout(const Duration(seconds: 7));

      if (response.statusCode != 200 || response.body.isEmpty) return null;
      final html = response.body;

      String? unescapeJsonUrl(String? raw) {
        if (raw == null || raw.isEmpty) return null;
        return raw
            .replaceAll(r'\/', '/')
            .replaceAll(r'\u0026', '&')
            .replaceAll('&amp;', '&');
      }

      final videoMatch = RegExp(
        r'\\?"video_url\\?"\s*:\s*\\?"(https?:[^"\\]+(?:\\.[^"\\]*)*)\\?"',
      ).firstMatch(html);
      final displayMatch = RegExp(
        r'\\?"display_url\\?"\s*:\s*\\?"(https?:[^"\\]+(?:\\.[^"\\]*)*)\\?"',
      ).firstMatch(html);
      final usernameMatch = RegExp(
        r'\\?"username\\?"\s*:\s*\\?"([A-Za-z0-9_.\-]+)\\?"',
      ).firstMatch(html);

      final videoUrl = unescapeJsonUrl(videoMatch?.group(1));
      final displayUrl = unescapeJsonUrl(displayMatch?.group(1)) ?? '';
      final username = sanitizeAuthor(usernameMatch?.group(1));

      final captionMatch = RegExp(
        r'class="Caption"[^>]*>.*?class="CaptionUsername"[^>]*>[^<]*</a><br\s*/?>([^<]+)',
        dotAll: true,
      ).firstMatch(html);
      final caption = sanitizeMetadataText(captionMatch?.group(1));

      final mediaOptions = <InstaStreamOption>[];
      final coverOptions = <InstaCoverOption>[];

      if (videoUrl != null && videoUrl.isNotEmpty) {
        mediaOptions.add(
          InstaStreamOption(
            id: 'embed_video_hd',
            label: '1080p Full HD Reel / Video',
            qualityBadge: 'FULL HD • AUDIO',
            container: 'MP4',
            resolution: '1080x1920',
            sizeBytes: 0,
            url: videoUrl,
            isVideo: true,
            thumbnailUrl: displayUrl,
          ),
        );
      }

      if (displayUrl.isNotEmpty) {
        if (mediaOptions.isEmpty) {
          mediaOptions.add(
            InstaStreamOption(
              id: 'embed_photo_hd',
              label: 'HD Instagram Photo',
              qualityBadge: 'ORIGINAL JPG',
              container: 'JPG',
              resolution: '1080x1350',
              sizeBytes: 0,
              url: displayUrl,
              isVideo: false,
              thumbnailUrl: displayUrl,
            ),
          );
        }
        coverOptions.add(
          InstaCoverOption(
            id: 'embed_cover_hd',
            label: 'HD Cover Frame (1080p)',
            resolution: '1080x1920',
            url: displayUrl,
          ),
        );
      }

      if (mediaOptions.isEmpty) return null;

      final hashtags = RegExp(r'#[A-Za-z0-9_]+')
          .allMatches(caption)
          .map((m) => m.group(0)!)
          .toSet()
          .toList();

      return InstaPostDetails(
        shortcode: shortcode,
        canonicalUrl: 'https://www.instagram.com/reel/$shortcode/',
        title: caption.isNotEmpty ? caption.split('\n').first.trim() : '',
        caption: caption,
        hashtags: hashtags,
        authorUsername: username,
        authorFullName: username,
        authorAvatarUrl: displayUrl,
        mediaType: videoUrl != null ? typeHint : InstaMediaType.photoPost,
        durationSeconds: 0,
        likeCount: 0,
        viewCount: 0,
        audioTitle: username.isNotEmpty ? 'Original Audio • $username' : '',
        primaryThumbnailUrl: displayUrl,
        mediaOptions: mediaOptions,
        coverOptions: coverOptions,
      );
    } catch (e) {
      if (e is DownloadCancelledException) rethrow;
      return null;
    }
  }

  Future<InstaPostDetails?> _tryExtractViaOpenGraphFallback(
    http.Client client,
    String shortcode,
    InstaMediaType typeHint,
  ) async {
    try {
      final response = await client
          .get(
            Uri.parse('https://www.instagram.com/reel/$shortcode/'),
            headers: const {'User-Agent': _botUserAgent, 'Accept': 'text/html'},
          )
          .timeout(const Duration(seconds: 7));

      if (response.statusCode != 200 || response.body.isEmpty) return null;
      final html = response.body;
      final ogVideo =
          extractHtmlMetaTag(html, 'og:video:secure_url') ??
          extractHtmlMetaTag(html, 'og:video');
      final ogImage = extractHtmlMetaTag(html, 'og:image') ?? '';
      final ogTitle = sanitizeMetadataText(extractHtmlMetaTag(html, 'og:title'));
      final ogDesc = sanitizeMetadataText(
        extractHtmlMetaTag(html, 'og:description'),
      );

      final mediaOptions = <InstaStreamOption>[];
      final coverOptions = <InstaCoverOption>[];

      if (ogVideo != null && ogVideo.isNotEmpty) {
        mediaOptions.add(
          InstaStreamOption(
            id: 'og_video_hd',
            label: 'HD Reel / Video (MP4)',
            qualityBadge: 'FULL HD • MP4',
            container: 'MP4',
            resolution: '1080x1920',
            sizeBytes: 0,
            url: ogVideo,
            isVideo: true,
            thumbnailUrl: ogImage,
          ),
        );
      }

      if (ogImage.isNotEmpty) {
        coverOptions.add(
          InstaCoverOption(
            id: 'og_cover_hd',
            label: 'HD Cover Thumbnail',
            resolution: '1080x1920',
            url: ogImage,
          ),
        );
        // Only treat og:image as a standalone photo download if this wasn't explicitly a Reel URL
        if (mediaOptions.isEmpty && typeHint != InstaMediaType.reel) {
          mediaOptions.add(
            InstaStreamOption(
              id: 'og_photo_hd',
              label: 'HD Instagram Photo',
              qualityBadge: 'ORIGINAL JPG',
              container: 'JPG',
              resolution: '1080x1350',
              sizeBytes: 0,
              url: ogImage,
              isVideo: false,
              thumbnailUrl: ogImage,
            ),
          );
        }
      }

      if (mediaOptions.isEmpty) return null;

      final hashtags = RegExp(r'#[A-Za-z0-9_]+')
          .allMatches(ogDesc)
          .map((m) => m.group(0)!)
          .toSet()
          .toList();

      return InstaPostDetails(
        shortcode: shortcode,
        canonicalUrl: 'https://www.instagram.com/reel/$shortcode/',
        title: ogTitle,
        caption: ogDesc,
        hashtags: hashtags,
        authorUsername: '',
        authorFullName: '',
        authorAvatarUrl: ogImage,
        mediaType: ogVideo != null ? typeHint : InstaMediaType.photoPost,
        durationSeconds: 0,
        likeCount: 0,
        viewCount: 0,
        audioTitle: '',
        primaryThumbnailUrl: ogImage,
        mediaOptions: mediaOptions,
        coverOptions: coverOptions,
      );
    } catch (e) {
      if (e is DownloadCancelledException) rethrow;
      return null;
    }
  }

  InstaPostDetails? _buildSampleDetailsIfMatched(String shortcode) {
    switch (shortcode) {
      case 'C8ReelsNeon1':
        const thumb =
            'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=1080&q=80';
        return const InstaPostDetails(
          shortcode: 'C8ReelsNeon1',
          canonicalUrl: 'https://www.instagram.com/reel/C8ReelsNeon1/',
          title: 'Cyberpunk Night City Motion Reel • 60FPS Vertical Cut',
          caption:
              'Exploring rain-slicked neon alleys in 60fps HDR. Shot on Sony FX3 + 24mm GM. #cyberpunk #reels #cinematography #neoncity #filmmaking',
          hashtags: [
            '#cyberpunk',
            '#reels',
            '#cinematography',
            '#neoncity',
            '#filmmaking',
          ],
          authorUsername: '@neonvisuals.studio',
          authorFullName: 'Neon Visuals Studio',
          authorAvatarUrl: thumb,
          mediaType: InstaMediaType.reel,
          durationSeconds: 15,
          likeCount: 48200,
          viewCount: 312000,
          audioTitle: 'Neon Visuals • Midnight Synth Drive (Original Audio)',
          primaryThumbnailUrl: thumb,
          mediaOptions: [
            InstaStreamOption(
              id: 'sample1_1080p',
              label: '1080p Full HD Reel (MP4 + Audio)',
              qualityBadge: '1080p • 60FPS',
              container: 'MP4',
              resolution: '1080x1920',
              sizeBytes: 1570024,
              url:
                  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
              isVideo: true,
              thumbnailUrl: thumb,
            ),
            InstaStreamOption(
              id: 'sample1_720p',
              label: '720p HD Fast Save Reel (MP4 + Audio)',
              qualityBadge: '720p • FAST',
              container: 'MP4',
              resolution: '720x1280',
              sizeBytes: 1570024,
              url:
                  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
              isVideo: true,
              thumbnailUrl: thumb,
            ),
          ],
          coverOptions: [
            InstaCoverOption(
              id: 'sample1_cover_hd',
              label: 'Full HD Reel Cover (1080x1920)',
              resolution: '1080x1920',
              url: thumb,
            ),
          ],
        );

      case 'C9AlpineDrone':
        const thumb =
            'https://images.unsplash.com/photo-1506744038136-46273834b3fb?w=1080&q=80';
        return const InstaPostDetails(
          shortcode: 'C9AlpineDrone',
          canonicalUrl: 'https://www.instagram.com/reel/C9AlpineDrone/',
          title: 'FPV Mountain Ridge Dive • HDR 4K Cinematography',
          caption:
              'Full throttle down the Dolomites ridge at sunrise! #fpv #drone #mountains #reelsinstagram #adventure',
          hashtags: [
            '#fpv',
            '#drone',
            '#mountains',
            '#reelsinstagram',
            '#adventure',
          ],
          authorUsername: '@fpv.horizon',
          authorFullName: 'FPV Horizon Media',
          authorAvatarUrl: thumb,
          mediaType: InstaMediaType.reel,
          durationSeconds: 18,
          likeCount: 91400,
          viewCount: 640000,
          audioTitle: 'FPV Horizon • Horizon Pulse (Original Audio)',
          primaryThumbnailUrl: thumb,
          mediaOptions: [
            InstaStreamOption(
              id: 'sample2_1080p',
              label: '1080p Full HD Reel (MP4 + Audio)',
              qualityBadge: 'FULL HD • HDR',
              container: 'MP4',
              resolution: '1080x1920',
              sizeBytes: 2299653,
              url:
                  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
              isVideo: true,
              thumbnailUrl: thumb,
            ),
            InstaStreamOption(
              id: 'sample2_photo',
              label: 'High-Res Still Frame (1080x1350 JPG)',
              qualityBadge: 'ORIGINAL JPG',
              container: 'JPG',
              resolution: '1080x1350',
              sizeBytes: 245000,
              url: thumb,
              isVideo: false,
              thumbnailUrl: thumb,
            ),
          ],
          coverOptions: [
            InstaCoverOption(
              id: 'sample2_cover_hd',
              label: 'Full HD Reel Cover (1080x1920)',
              resolution: '1080x1920',
              url: thumb,
            ),
          ],
        );

      case 'C7SynthStudio':
        const thumb1 =
            'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?w=1080&q=80';
        const thumb2 =
            'https://images.unsplash.com/photo-1598488035139-bdbb2231ce04?w=1080&q=80';
        return const InstaPostDetails(
          shortcode: 'C7SynthStudio',
          canonicalUrl: 'https://www.instagram.com/p/C7SynthStudio/',
          title: 'Analog Modular Synth Jam & Studio Carousel',
          caption:
              'Late night modular patch breakdown + studio snapshots. Swipe for the full rack routing! #synthwave #modularsynth #musicproducer #studiolife',
          hashtags: [
            '#synthwave',
            '#modularsynth',
            '#musicproducer',
            '#studiolife',
          ],
          authorUsername: '@synthwave.lab',
          authorFullName: 'Synthwave Sound Lab',
          authorAvatarUrl: thumb1,
          mediaType: InstaMediaType.carousel,
          durationSeconds: 12,
          likeCount: 27900,
          viewCount: 145000,
          audioTitle: 'Synthwave Lab • Arpeggio 1984 (Original Audio)',
          primaryThumbnailUrl: thumb1,
          mediaOptions: [
            InstaStreamOption(
              id: 'sample3_slide1_video',
              label: 'Slide 1 • 1080p Studio Jam Video (MP4)',
              qualityBadge: 'SLIDE 1 • VIDEO',
              container: 'MP4',
              resolution: '1080x1080',
              sizeBytes: 1570024,
              url:
                  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
              isVideo: true,
              slideIndex: 1,
              thumbnailUrl: thumb1,
            ),
            InstaStreamOption(
              id: 'sample3_slide2_photo',
              label: 'Slide 2 • Modular Patch Closeup (JPG)',
              qualityBadge: 'SLIDE 2 • PHOTO',
              container: 'JPG',
              resolution: '1080x1080',
              sizeBytes: 210000,
              url: thumb1,
              isVideo: false,
              slideIndex: 2,
              thumbnailUrl: thumb1,
            ),
            InstaStreamOption(
              id: 'sample3_slide3_photo',
              label: 'Slide 3 • Desk & Monitors Wide Shot (JPG)',
              qualityBadge: 'SLIDE 3 • PHOTO',
              container: 'JPG',
              resolution: '1080x1080',
              sizeBytes: 225000,
              url: thumb2,
              isVideo: false,
              slideIndex: 3,
              thumbnailUrl: thumb2,
            ),
          ],
          coverOptions: [
            InstaCoverOption(
              id: 'sample3_cover1',
              label: 'Slide 1 Cover (1080x1080)',
              resolution: '1080x1080',
              url: thumb1,
              slideIndex: 1,
            ),
            InstaCoverOption(
              id: 'sample3_cover2',
              label: 'Slide 2 Cover (1080x1080)',
              resolution: '1080x1080',
              url: thumb2,
              slideIndex: 2,
            ),
          ],
        );
      default:
        return null;
    }
  }
}

extension on InstaStreamOption {
  InstaStreamOption copyWithThumb(String? thumbUrl) {
    if (thumbUrl == null || thumbUrl.isEmpty) return this;
    return InstaStreamOption(
      id: id,
      label: label,
      qualityBadge: qualityBadge,
      container: container,
      resolution: resolution,
      sizeBytes: sizeBytes,
      url: url,
      isVideo: isVideo,
      slideIndex: slideIndex,
      thumbnailUrl: thumbUrl,
    );
  }
}
