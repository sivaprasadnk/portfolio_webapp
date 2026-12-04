import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yte;

import '../../domain/models/yt_models.dart';

class YtCancelToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  void addListener(void Function() listener) {
    if (_cancelled) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final listener in List<void Function()>.of(_listeners)) {
      listener();
    }
    _listeners.clear();
  }
}

class YtDownloadCancelledException implements Exception {
  const YtDownloadCancelledException();

  @override
  String toString() => 'Download cancelled';
}

class YtExtractorService {
  YtExtractorService({
    http.Client? httpClient,
    yte.YoutubeExplode? youtubeExplode,
  })  : _http = httpClient ?? http.Client(),
        _yt = youtubeExplode ?? yte.YoutubeExplode();

  final http.Client _http;
  final yte.YoutubeExplode _yt;

  static const int _defaultVideoChunkSize = 512 * 1024;
  static const int _defaultAudioChunkSize = 256 * 1024;

  static const List<String> _fallbackInvidiousNodes = [
    'https://yt.chocolatemoo53.com',
    'https://inv.nadeko.net',
    'https://yewtu.be',
    'https://invidious.nerdvpn.de',
  ];

  List<String>? _cachedDiscoveredNodes;

  Future<YtVideoInfo> extractVideo(
    ParsedYoutubeTarget target, {
    String customEndpoint = '',
    bool allowAv1Mux = true,
  }) async {
    final trimmedCustom = customEndpoint.trim();
    final votesFuture = _fetchVotes(target.videoId);

    // 1. Honor explicit user-configured custom Invidious / Cobalt endpoint first
    if (trimmedCustom.isNotEmpty) {
      final customResult = await _tryCustomNode(
        trimmedCustom,
        target,
        allowAv1Mux: allowAv1Mux,
      );
      if (customResult != null) {
        final votes = await votesFuture;
        return _mergeVotes(customResult, votes);
      }
    }

    // 2. Engine 1: Native On-Device YoutubeExplode (Direct YouTube InnerTube API)
    try {
      final nativeInfo = await _extractWithYoutubeExplode(
        target,
        allowAv1Mux: allowAv1Mux,
      );
      final votes = await votesFuture;
      return _mergeVotes(nativeInfo, votes);
    } catch (_) {
      // Fall through seamlessly to Engine 2 (Invidious + Companion Direct Nodes)
    }

    // 3. Engine 2: Invidious + Companion /videoplayback + oEmbed fallback
    final oembedFuture = _fetchOEmbed(target.videoId);
    final nodes = await _getCandidateInvidiousNodes();
    for (final node in nodes) {
      final info = await _tryInvidiousNode(
        node,
        target,
        allowAv1Mux: allowAv1Mux,
      );
      if (info != null && info.hasMediaStreams) {
        final votes = await votesFuture;
        return _mergeVotes(info, votes);
      }
    }

    final oembed = await oembedFuture;
    final votes = await votesFuture;
    if (oembed != null) {
      return YtVideoInfo(
        videoId: target.videoId,
        title: (oembed['title'] as String?)?.trim().isNotEmpty == true
            ? (oembed['title'] as String).trim()
            : 'YouTube Video (${target.videoId})',
        author: (oembed['author_name'] as String?)?.trim() ?? 'YouTube Creator',
        authorUrl: (oembed['author_url'] as String?)?.trim() ?? '',
        urlKind: target.kind,
        viewCount: votes?['viewCount'] as int?,
        likeCount: votes?['likes'] as int?,
        dislikeCount: votes?['dislikes'] as int?,
        rating: (votes?['rating'] as num?)?.toDouble(),
        thumbnails: YtThumbnailOption.buildForVideo(target.videoId),
        activeProviderNode: 'YouTube oEmbed Metadata',
        streamWarning:
            'Direct video/audio streams were restricted for this clip, '
            'but HD thumbnails and metadata are ready to save.',
      );
    }

    throw Exception(
      'Unable to extract media streams for ${target.videoId}. '
      'Check your internet connection or verify the video is public.',
    );
  }

  Future<YtVideoInfo> _extractWithYoutubeExplode(
    ParsedYoutubeTarget target, {
    required bool allowAv1Mux,
  }) async {
    final metaFuture = _fetchInnerTubePlayerMeta(target.videoId);
    final manifestBundleFuture = _fetchBestStreamManifest(target.videoId);

    final (manifest, manifestHeaders) = await manifestBundleFuture;
    var meta = await metaFuture;

    if (meta == null) {
      final oembed = await _fetchOEmbed(target.videoId);
      if (oembed != null) {
        meta = _InnerTubeVideoMeta(
          title: (oembed['title'] as String?)?.trim() ??
              'YouTube Video (${target.videoId})',
          author: (oembed['author_name'] as String?)?.trim() ??
              'YouTube Creator',
          authorUrl: (oembed['author_url'] as String?)?.trim() ?? '',
        );
      } else {
        final video = await _yt.videos
            .get(target.videoId)
            .timeout(const Duration(seconds: 10));
        final publishDate = video.publishDate ?? video.uploadDate;
        final publishedText = (video.uploadDateRaw?.trim().isNotEmpty ?? false)
            ? video.uploadDateRaw!.trim()
            : (publishDate != null
                ? '${publishDate.year}-'
                    '${publishDate.month.toString().padLeft(2, '0')}-'
                    '${publishDate.day.toString().padLeft(2, '0')}'
                : '');
        meta = _InnerTubeVideoMeta(
          title: video.title,
          author: video.author,
          authorUrl: 'https://www.youtube.com/channel/${video.channelId.value}',
          description: video.description,
          publishedText: publishedText,
          lengthSeconds: video.duration?.inSeconds ?? 0,
          viewCount: video.engagement.viewCount,
          likeCount: video.engagement.likeCount,
          dislikeCount: video.engagement.dislikeCount,
          rating: video.engagement.avgRating >= 0
              ? video.engagement.avgRating.toDouble()
              : null,
          isLive: video.isLive,
        );
      }
    }

    final orderedAudioOnly = manifest.audioOnly.toList()
      ..sort((a, b) {
        final aDrc = a.url.toString().toLowerCase().contains('drc');
        final bDrc = b.url.toString().toLowerCase().contains('drc');
        if (aDrc != bDrc) return aDrc ? 1 : -1;
        return 0;
      });

    final audioStreams = <YtStreamOption>[];
    final seenAudioTags = <int>{};
    for (final s in orderedAudioOnly) {
      if (!seenAudioTags.add(s.tag)) continue;
      final bps = s.bitrate.bitsPerSecond;
      final kbps = (bps / 1000).round();
      final container = s.container.name == 'mp4' ? 'm4a' : s.container.name;

      audioStreams.add(
        YtStreamOption(
          itag: '${s.tag}',
          qualityLabel: kbps > 0 ? '$kbps kbps' : 'Audio Track',
          container: container,
          codecs: s.codec.parameters['codecs'] ?? s.audioCodec,
          mimeType: s.codec.mimeType,
          downloadUrl: s.url.toString(),
          isAudioOnly: true,
          isCombined: false,
          bitrate: bps,
          contentLengthBytes: s.size.totalBytes > 0 ? s.size.totalBytes : null,
          nativeStreamInfo: s,
          requestHeaders: manifestHeaders,
          videoId: target.videoId,
          durationSeconds: meta.lengthSeconds,
        ),
      );
    }
    audioStreams.sort(_compareAudioStreams);

    final rawVideoStreams = <YtStreamOption>[];
    final seenVideoKeys = <String>{};
    final muxedMp4Heights = <int>{};

    for (final s in manifest.muxed) {
      final height = s.videoResolution.height;
      final fps = s.framerate.framesPerSecond.round();
      final label = s.qualityLabel.trim().isNotEmpty
          ? s.qualityLabel.trim()
          : '${height}p';
      final parsedLabelHeight = _parseHeight(label, null);
      final tierHeight = parsedLabelHeight > 0 ? parsedLabelHeight : height;
      final key = 'tag_${s.tag}_${s.container.name}';
      if (!seenVideoKeys.add(key)) continue;
      if (s.container.name == 'mp4' && tierHeight > 0) {
        muxedMp4Heights.add(tierHeight);
      }

      rawVideoStreams.add(
        YtStreamOption(
          itag: '${s.tag}',
          qualityLabel: label,
          container: s.container.name,
          codecs:
              s.codec.parameters['codecs'] ?? '${s.videoCodec}, ${s.audioCodec}',
          mimeType: s.codec.mimeType,
          downloadUrl: s.url.toString(),
          isAudioOnly: false,
          isCombined: true,
          resolutionHeight: tierHeight,
          fps: fps > 0 ? fps : 30,
          bitrate: s.bitrate.bitsPerSecond,
          contentLengthBytes: s.size.totalBytes > 0 ? s.size.totalBytes : null,
          nativeStreamInfo: s,
          requestHeaders: manifestHeaders,
          videoId: target.videoId,
          durationSeconds: meta.lengthSeconds,
        ),
      );
    }

    for (final s in manifest.videoOnly) {
      final height = s.videoResolution.height;
      if (height <= 0) continue;
      final fps = s.framerate.framesPerSecond.round();
      final label = s.qualityLabel.trim().isNotEmpty
          ? s.qualityLabel.trim()
          : '${height}p';
      final parsedLabelHeight = _parseHeight(label, null);
      final tierHeight = parsedLabelHeight > 0 ? parsedLabelHeight : height;
      // Skip duplicate video-only MP4 at the exact same resolution if a direct muxed MP4 exists
      if (s.container.name == 'mp4' &&
          fps <= 30 &&
          muxedMp4Heights.contains(tierHeight)) {
        continue;
      }
      final codecShort = s.videoCodec.split('.').first;
      final dedupKey = 'vo_${tierHeight}_${fps}_${s.container.name}_$codecShort';
      final tagKey = 'tag_${s.tag}_${s.container.name}';
      if (!seenVideoKeys.add(dedupKey) || !seenVideoKeys.add(tagKey)) continue;

      rawVideoStreams.add(
        YtStreamOption(
          itag: '${s.tag}',
          qualityLabel: label,
          container: s.container.name,
          codecs: s.codec.parameters['codecs'] ?? s.videoCodec,
          mimeType: s.codec.mimeType,
          downloadUrl: s.url.toString(),
          isAudioOnly: false,
          isCombined: false,
          resolutionHeight: tierHeight,
          fps: fps > 0 ? fps : 30,
          bitrate: s.bitrate.bitsPerSecond,
          contentLengthBytes: s.size.totalBytes > 0 ? s.size.totalBytes : null,
          nativeStreamInfo: s,
          requestHeaders: manifestHeaders,
          videoId: target.videoId,
          durationSeconds: meta.lengthSeconds,
        ),
      );
    }

    final videoStreams = _pairVideoWithAudioStreams(
      rawVideoStreams,
      audioStreams,
      allowAv1Mux: allowAv1Mux,
    )..sort(_compareVideoStreams);

    if (videoStreams.isEmpty && audioStreams.isEmpty) {
      throw Exception('No playable streams exposed by InnerTube manifest.');
    }

    final resolvedKind = meta.isLive && target.kind == YtUrlKind.watch
        ? YtUrlKind.live
        : target.kind;

    return YtVideoInfo(
      videoId: target.videoId,
      title: meta.title,
      author: meta.author,
      authorUrl: meta.authorUrl,
      urlKind: resolvedKind,
      description: meta.description,
      publishedText: meta.publishedText,
      lengthSeconds: meta.lengthSeconds,
      viewCount: meta.viewCount,
      likeCount: meta.likeCount,
      dislikeCount: meta.dislikeCount,
      rating: meta.rating,
      videoStreams: videoStreams,
      audioStreams: audioStreams,
      captions: meta.captions,
      thumbnails: YtThumbnailOption.buildForVideo(target.videoId),
      activeProviderNode: 'On-Device YouTube Engine',
    );
  }

  static Map<String, String> _extractClientHeaders(yte.YoutubeApiClient client) {
    final headers = <String, String>{
      ...client.headers.map((k, v) => MapEntry(k, '$v')),
    };
    final hasUa = headers.keys.any((k) => k.toLowerCase() == 'user-agent');
    if (!hasUa) {
      final ctx = client.payload['context'];
      final clientMap = ctx is Map ? ctx['client'] : null;
      final ua = clientMap is Map ? clientMap['userAgent'] as String? : null;
      final clientName =
          clientMap is Map ? clientMap['clientName'] as String? : null;
      if (ua != null && ua.trim().isNotEmpty) {
        headers['User-Agent'] = ua.trim();
      } else if (clientName == 'ANDROID_VR') {
        headers['User-Agent'] =
            'com.google.android.apps.youtube.vr.oculus/1.56.21 (Linux; U; Android 12; Quest 3) gzip';
      } else if (clientName == 'ANDROID') {
        headers['User-Agent'] =
            'com.google.android.youtube/20.10.38 (Linux; U; Android 11) gzip';
      } else if (clientName == 'IOS') {
        headers['User-Agent'] =
            'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)';
      }
    }
    return headers;
  }

  Future<(yte.StreamManifest, Map<String, String>)> _fetchBestStreamManifest(
    String videoId,
  ) async {
    final clients = <yte.YoutubeApiClient>[
      yte.YoutubeApiClient.androidSdkless,
      yte.YoutubeApiClient.androidVr,
      yte.YoutubeApiClient.android,
      yte.YoutubeApiClient.ios,
    ];
    Object? lastError;
    for (final client in clients) {
      try {
        final manifest = await _yt.videos.streamsClient
            .getManifest(
              videoId,
              ytClients: [client],
              requireWatchPage: false,
            )
            .timeout(const Duration(seconds: 12));
        if (manifest.muxed.isNotEmpty ||
            manifest.videoOnly.isNotEmpty ||
            manifest.audioOnly.isNotEmpty) {
          return (manifest, _extractClientHeaders(client));
        }
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ??
        Exception('Unable to obtain InnerTube stream manifest for $videoId');
  }

  Future<_InnerTubeVideoMeta?> _fetchInnerTubePlayerMeta(String videoId) async {
    final clients = <yte.YoutubeApiClient>[
      yte.YoutubeApiClient.androidSdkless,
      yte.YoutubeApiClient.android,
      yte.YoutubeApiClient.ios,
      yte.YoutubeApiClient.androidVr,
    ];

    for (final client in clients) {
      try {
        final payload =
            jsonDecode(jsonEncode(client.payload)) as Map<String, dynamic>;
        payload['videoId'] = videoId;
        final headers = <String, String>{
          'Content-Type': 'application/json',
          ..._extractClientHeaders(client),
        };

        final res = await _http
            .post(
              Uri.parse(
                'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
              ),
              headers: headers,
              body: jsonEncode(payload),
            )
            .timeout(const Duration(seconds: 8));
        if (res.statusCode != 200) continue;

        final json = jsonDecode(res.body);
        if (json is! Map<String, dynamic>) continue;

        final playability = json['playabilityStatus'] as Map<String, dynamic>?;
        final status = playability?['status'] as String?;
        final vd = json['videoDetails'] as Map<String, dynamic>?;
        final title = (vd?['title'] as String?)?.trim() ?? '';
        if (status != 'OK' || title.isEmpty) continue;

        final micro = (json['microformat'] as Map<String, dynamic>?)?[
            'playerMicroformatRenderer'] as Map<String, dynamic>?;

        final channelId = (vd?['channelId'] as String?)?.trim() ?? '';
        final author = (vd?['author'] as String?)?.trim() ?? 'YouTube Creator';
        final description = (vd?['shortDescription'] as String?) ??
            ((micro?['description'] as Map<String, dynamic>?)?['simpleText']
                as String?) ??
            '';
        final publishedText = ((micro?['publishDate'] as String?) ??
                (micro?['uploadDate'] as String?) ??
                '')
            .trim();
        final lengthSeconds = _parseInt(vd?['lengthSeconds']);
        final viewCount = _parseInt(vd?['viewCount']);
        final likeCount = _parseInt(micro?['likeCount']);
        final isLive = vd?['isLiveContent'] == true;

        final captions = <YtCaptionOption>[];
        final seenLangs = <String>{};
        final trackList = ((json['captions'] as Map<String, dynamic>?)?[
                'playerCaptionsTracklistRenderer']
            as Map<String, dynamic>?)?['captionTracks'] as List<dynamic>?;
        if (trackList != null) {
          for (final rawTrack in trackList) {
            if (rawTrack is! Map<String, dynamic>) continue;
            final baseUrl = (rawTrack['baseUrl'] as String?)?.trim() ?? '';
            if (baseUrl.isEmpty) continue;
            final langCode =
                (rawTrack['languageCode'] as String?)?.trim() ?? 'en';
            final kind = (rawTrack['kind'] as String?) ?? '';
            final vssId = (rawTrack['vssId'] as String?) ?? '';
            final isAuto = kind == 'asr' || vssId.startsWith('a.');
            final dedup = '${langCode}_$isAuto';
            if (!seenLangs.add(dedup)) continue;

            final label = _extractCaptionLabel(rawTrack, langCode, isAuto);
            final vttUrl = _toVttCaptionUrl(baseUrl);
            captions.add(
              YtCaptionOption(
                label: label,
                languageCode: langCode,
                downloadUrl: vttUrl,
              ),
            );
          }
        }

        return _InnerTubeVideoMeta(
          title: title,
          author: author,
          authorUrl: channelId.isNotEmpty
              ? 'https://www.youtube.com/channel/$channelId'
              : '',
          description: description,
          publishedText: publishedText,
          lengthSeconds: lengthSeconds,
          viewCount: viewCount > 0 ? viewCount : null,
          likeCount: likeCount > 0 ? likeCount : null,
          isLive: isLive,
          captions: captions,
        );
      } catch (_) {
        // Try next client profile
      }
    }
    return null;
  }

  static String _extractCaptionLabel(
    Map<String, dynamic> rawTrack,
    String langCode,
    bool isAuto,
  ) {
    final nameObj = rawTrack['name'];
    var text = '';
    if (nameObj is Map<String, dynamic>) {
      if (nameObj['simpleText'] is String) {
        text = (nameObj['simpleText'] as String).trim();
      } else if (nameObj['runs'] is List) {
        text = (nameObj['runs'] as List)
            .whereType<Map<String, dynamic>>()
            .map((r) => (r['text'] as String?) ?? '')
            .join()
            .trim();
      }
    }
    if (text.isEmpty) {
      text = isAuto ? '$langCode (Auto)' : langCode.toUpperCase();
    } else if (isAuto && !text.toLowerCase().contains('auto')) {
      text = '$text (Auto)';
    }
    return text;
  }

  static String _toVttCaptionUrl(String baseUrl) {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null) return '$baseUrl&fmt=vtt';
    final nextParams = Map<String, String>.from(uri.queryParameters);
    nextParams['fmt'] = 'vtt';
    return uri.replace(queryParameters: nextParams).toString();
  }

  static List<YtStreamOption> _pairVideoWithAudioStreams(
    List<YtStreamOption> videoStreams,
    List<YtStreamOption> audioStreams, {
    bool allowAv1Mux = true,
  }) {
    if (audioStreams.isEmpty) return videoStreams;

    YtStreamOption? bestM4a;
    YtStreamOption? bestWebm;

    for (final a in audioStreams) {
      if (a.fileExtension == 'm4a') {
        bestM4a ??= a;
      } else if (a.fileExtension == 'webm') {
        bestWebm ??= a;
      }
    }

    return videoStreams.map((v) {
      if (v.isCombined || v.isAudioOnly) return v;
      if (!allowAv1Mux && v.codecShortLabel == 'AV1') return v;
      if (v.fileExtension == 'mp4' && bestM4a != null) {
        return v.copyWith(pairedAudioStream: bestM4a);
      }
      if (v.fileExtension == 'webm' && bestWebm != null) {
        return v.copyWith(pairedAudioStream: bestWebm);
      }
      return v;
    }).toList();
  }

  Future<void> downloadStreamToFile(
    YtStreamOption stream,
    String destPath, {
    required YtCancelToken cancelToken,
    void Function(int received, int? total)? onProgress,
  }) async {
    if (cancelToken.isCancelled) {
      throw const YtDownloadCancelledException();
    }

    final resolvedUrl = stream.downloadUrl.isNotEmpty
        ? stream.downloadUrl
        : (stream.nativeStreamInfo?.url.toString() ?? '');
    if (resolvedUrl.isEmpty) {
      throw Exception('Stream download URL is empty.');
    }

    final effectiveHeaders = stream.requestHeaders.isNotEmpty
        ? stream.requestHeaders
        : _inferHeadersForStreamUrl(resolvedUrl);

    final parsedUri = Uri.tryParse(resolvedUrl);
    final clenFromUrl = int.tryParse(parsedUri?.queryParameters['clen'] ?? '');
    final effectiveExpectedBytes =
        (stream.contentLengthBytes != null && stream.contentLengthBytes! > 0)
            ? stream.contentLengthBytes
            : ((clenFromUrl != null && clenFromUrl > 0) ? clenFromUrl : null);

    final durFromUrl =
        double.tryParse(parsedUri?.queryParameters['dur'] ?? '')?.round() ?? 0;
    final effectiveDurationSecs =
        stream.durationSeconds > 0 ? stream.durationSeconds : durFromUrl;

    int initialChunkSize;
    if (effectiveExpectedBytes != null &&
        effectiveExpectedBytes > 0 &&
        effectiveDurationSecs > 0) {
      final bytesPerSec =
          (effectiveExpectedBytes / effectiveDurationSecs).ceil();
      // ~25s of media per Range chunk stays well inside YouTube's ~60s epbp window
      initialChunkSize = (bytesPerSec * 25).clamp(128 * 1024, 1024 * 1024);
    } else {
      initialChunkSize =
          stream.isAudioOnly ? _defaultAudioChunkSize : _defaultVideoChunkSize;
    }

    final resolvedItag = int.tryParse(stream.itag) ??
        int.tryParse(parsedUri?.queryParameters['itag'] ?? '');
    final resolvedVideoId = stream.videoId;

    await downloadUrlToFile(
      resolvedUrl,
      destPath,
      headers: effectiveHeaders,
      expectedBytes: effectiveExpectedBytes,
      durationSeconds: effectiveDurationSecs,
      initialChunkSize: initialChunkSize,
      cancelToken: cancelToken,
      onProgress: onProgress,
      refreshStreamUriOn403: (resolvedVideoId.isNotEmpty && resolvedItag != null)
          ? (seekSecs) => _fetchFreshStreamUriAtTime(
                videoId: resolvedVideoId,
                itag: resolvedItag,
                startTimeSecs: seekSecs,
                cancelToken: cancelToken,
              )
          : null,
    );
  }

  static Map<String, String> _inferHeadersForStreamUrl(String url) {
    final uri = Uri.tryParse(url);
    final clientParam = (uri?.queryParameters['c'] ?? '').toUpperCase();
    if (clientParam == 'ANDROID') {
      return _extractClientHeaders(yte.YoutubeApiClient.androidSdkless);
    }
    if (clientParam == 'ANDROID_VR') {
      return _extractClientHeaders(yte.YoutubeApiClient.androidVr);
    }
    if (clientParam == 'IOS') {
      return _extractClientHeaders(yte.YoutubeApiClient.ios);
    }
    return const {};
  }

  Future<Uri?> _fetchFreshStreamUriAtTime({
    required String videoId,
    required int itag,
    required int startTimeSecs,
    required YtCancelToken cancelToken,
  }) async {
    if (cancelToken.isCancelled) {
      throw const YtDownloadCancelledException();
    }

    final clients = <yte.YoutubeApiClient>[
      yte.YoutubeApiClient.androidSdkless,
      yte.YoutubeApiClient.androidVr,
    ];

    final ioClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..idleTimeout = const Duration(seconds: 8);
    cancelToken.addListener(() {
      try {
        ioClient.close(force: true);
      } catch (_) {}
    });

    try {
      for (final client in clients) {
        if (cancelToken.isCancelled) {
          throw const YtDownloadCancelledException();
        }
        try {
          final clientHeaders = _extractClientHeaders(client);
          ioClient.userAgent =
              clientHeaders['User-Agent'] ?? clientHeaders['user-agent'];

          final payload =
              jsonDecode(jsonEncode(client.payload)) as Map<String, dynamic>;
          payload['videoId'] = videoId;
          if (startTimeSecs > 0) {
            payload['startTimeSecs'] = startTimeSecs;
          }

          final req = await ioClient
              .postUrl(Uri.parse(client.apiUrl))
              .timeout(const Duration(seconds: 8));
          req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
          clientHeaders.forEach((k, v) {
            if (k.toLowerCase() != 'user-agent') {
              req.headers.set(k, v);
            }
          });
          req.add(utf8.encode(jsonEncode(payload)));

          final res = await req.close().timeout(const Duration(seconds: 8));
          if (res.statusCode != 200) {
            await res.drain<void>();
            continue;
          }

          final body =
              await utf8.decodeStream(res).timeout(const Duration(seconds: 8));
          final decoded = jsonDecode(body);
          if (decoded is! Map<String, dynamic>) continue;
          final sd = decoded['streamingData'];
          if (sd is! Map<String, dynamic>) continue;

          final allFormats = <Map<String, dynamic>>[
            ...(sd['formats'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>(),
            ...(sd['adaptiveFormats'] as List<dynamic>? ?? const [])
                .whereType<Map<String, dynamic>>(),
          ];

          Map<String, dynamic>? match;
          for (final fmt in allFormats) {
            if (_parseInt(fmt['itag']) == itag && fmt['isDrc'] != true) {
              match = fmt;
              break;
            }
          }
          match ??= allFormats
              .where((fmt) => _parseInt(fmt['itag']) == itag)
              .firstOrNull;

          final rawUrl = match?['url'] as String?;
          if (rawUrl != null && rawUrl.isNotEmpty) {
            final uri = Uri.tryParse(rawUrl);
            if (uri != null) return uri;
          }
        } catch (e) {
          if (cancelToken.isCancelled || e is YtDownloadCancelledException) {
            throw const YtDownloadCancelledException();
          }
        }
      }
      return null;
    } finally {
      try {
        ioClient.close(force: true);
      } catch (_) {}
    }
  }

  Future<void> downloadUrlToFile(
    String url,
    String destPath, {
    Map<String, String> headers = const {},
    int? expectedBytes,
    int durationSeconds = 0,
    int initialChunkSize = _defaultVideoChunkSize,
    required YtCancelToken cancelToken,
    void Function(int received, int? total)? onProgress,
    Future<Uri?> Function(int seekSecs)? refreshStreamUriOn403,
  }) async {
    if (cancelToken.isCancelled) {
      throw const YtDownloadCancelledException();
    }

    var currentUri = Uri.parse(url);
    final file = File(destPath);
    await file.parent.create(recursive: true);
    final sink = file.openWrite();

    final ioClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12)
      ..idleTimeout = const Duration(seconds: 15)
      ..autoUncompress = false;

    final uaHeader = headers['User-Agent'] ?? headers['user-agent'];
    if (uaHeader != null && uaHeader.isNotEmpty) {
      ioClient.userAgent = uaHeader;
    } else if (headers.isNotEmpty) {
      ioClient.userAgent = null;
    }

    // Immediately destroy active TCP/TLS sockets when Cancel is pressed
    cancelToken.addListener(() {
      try {
        ioClient.close(force: true);
      } catch (_) {}
    });

    void applyHeaders(HttpClientRequest req) {
      headers.forEach((key, value) {
        if (key.toLowerCase() != 'user-agent') {
          req.headers.set(key, value);
        }
      });
    }

    try {
      var resolvedTotal =
          (expectedBytes != null && expectedBytes > 0) ? expectedBytes : null;
      var chunkSize = initialChunkSize.clamp(64 * 1024, 2 * 1024 * 1024);
      var offset = 0;
      var transientRetries = 0;
      var last403Offset = -1;
      var consecutive403AtSameOffset = 0;
      var emittedInitialProgress = false;

      final headerBuf = BytesBuilder(copy: false);
      var parsedIndex = false;
      List<(int offset, int timeSec)> segmentIndex = const [];

      while (resolvedTotal == null || offset < resolvedTotal) {
        if (cancelToken.isCancelled) {
          throw const YtDownloadCancelledException();
        }

        final end = resolvedTotal != null
            ? ((offset + chunkSize - 1 < resolvedTotal)
                ? offset + chunkSize - 1
                : resolvedTotal - 1)
            : (offset + chunkSize - 1);

        try {
          final req = await ioClient
              .getUrl(currentUri)
              .timeout(const Duration(seconds: 12));
          applyHeaders(req);
          req.headers.set(HttpHeaders.rangeHeader, 'bytes=$offset-$end');
          final res = await req.close().timeout(const Duration(seconds: 12));

          if (res.statusCode == 403) {
            try {
              await res.drain<void>().timeout(const Duration(seconds: 2));
            } catch (_) {}
            if (cancelToken.isCancelled) {
              throw const YtDownloadCancelledException();
            }

            if (offset == last403Offset) {
              consecutive403AtSameOffset++;
            } else {
              last403Offset = offset;
              consecutive403AtSameOffset = 1;
            }

            if (consecutive403AtSameOffset > 5) {
              throw Exception('Stream returned HTTP 403 at ${(offset / (1024 * 1024)).toStringAsFixed(1)} MB');
            }

            if (consecutive403AtSameOffset > 1 ||
                (offset == 0 && chunkSize > 128 * 1024)) {
              chunkSize = (chunkSize ~/ 2).clamp(128 * 1024, 1024 * 1024);
            }

            if (refreshStreamUriOn403 != null) {
              int seekSecs = 0;
              if (offset > 0) {
                if (segmentIndex.isNotEmpty) {
                  final baseSec = segmentIndex
                      .lastWhere((e) => e.$1 <= offset, orElse: () => (0, 0))
                      .$2;
                  final bump = (consecutive403AtSameOffset - 1) * 15;
                  final candidate = baseSec + bump;
                  seekSecs = candidate > 1 ? candidate - 1 : 0;
                } else if (resolvedTotal != null &&
                    resolvedTotal > 0 &&
                    durationSeconds > 0) {
                  final linear =
                      ((offset / resolvedTotal) * durationSeconds).floor() +
                          ((consecutive403AtSameOffset - 1) * 15);
                  final maxSeek =
                      durationSeconds > 2 ? durationSeconds - 2 : 0;
                  seekSecs = (linear > 1 ? linear - 1 : 0).clamp(0, maxSeek);
                }
              }

              final refreshedUri = await refreshStreamUriOn403(seekSecs);
              if (refreshedUri != null) {
                currentUri = refreshedUri;
                continue;
              }
            }

            if (offset == 0 && consecutive403AtSameOffset == 1) {
              continue;
            }
            throw Exception('Stream returned HTTP 403');
          }

          final isFullBodyFromStart = res.statusCode == 200 && offset == 0;
          if (res.statusCode != 206 && !isFullBodyFromStart) {
            try {
              await res.drain<void>().timeout(const Duration(seconds: 2));
            } catch (_) {}
            throw Exception('Stream returned HTTP ${res.statusCode}');
          }

          if (resolvedTotal == null) {
            final contentRange =
                res.headers.value(HttpHeaders.contentRangeHeader);
            if (contentRange != null) {
              final slashIdx = contentRange.lastIndexOf('/');
              if (slashIdx >= 0) {
                final parsedTotal =
                    int.tryParse(contentRange.substring(slashIdx + 1).trim());
                if (parsedTotal != null && parsedTotal > 0) {
                  resolvedTotal = parsedTotal;
                }
              }
            }
            if (resolvedTotal == null &&
                isFullBodyFromStart &&
                res.contentLength > 0) {
              resolvedTotal = res.contentLength;
            }
          }

          if (!emittedInitialProgress) {
            emittedInitialProgress = true;
            onProgress?.call(offset, resolvedTotal);
          }

          var chunkBytesRead = 0;
          await for (final chunk in res.timeout(const Duration(seconds: 15))) {
            if (cancelToken.isCancelled) {
              throw const YtDownloadCancelledException();
            }
            if (!parsedIndex && headerBuf.length < 65536) {
              headerBuf.add(chunk);
            }
            sink.add(chunk);
            offset += chunk.length;
            chunkBytesRead += chunk.length;
            onProgress?.call(offset, resolvedTotal);
          }

          if (!parsedIndex &&
              (headerBuf.length >= 32768 ||
                  isFullBodyFromStart ||
                  (resolvedTotal != null && offset >= resolvedTotal))) {
            parsedIndex = true;
            final headerBytes = headerBuf.takeBytes();
            final mp4Idx = _parseMp4Sidx(headerBytes);
            segmentIndex =
                mp4Idx.isNotEmpty ? mp4Idx : _parseWebmCues(headerBytes);
          }

          transientRetries = 0;
          if (isFullBodyFromStart) break;
          if (chunkBytesRead == 0) {
            if (resolvedTotal == null && offset > 0) break;
            throw Exception('Connection closed before reading range bytes.');
          }
          if (resolvedTotal == null && chunkBytesRead < chunkSize) {
            break;
          }
        } catch (e) {
          if (cancelToken.isCancelled || e is YtDownloadCancelledException) {
            throw const YtDownloadCancelledException();
          }
          transientRetries++;
          if (transientRetries > 2) rethrow;
        }
      }

      await sink.flush();
    } catch (e) {
      try {
        await sink.close();
      } catch (_) {}
      await _safeDelete(file);
      if (cancelToken.isCancelled || e is YtDownloadCancelledException) {
        throw const YtDownloadCancelledException();
      }
      rethrow;
    } finally {
      try {
        await sink.close();
      } catch (_) {}
      try {
        ioClient.close(force: true);
      } catch (_) {}
    }
  }

  /// Parses MP4 DASH `sidx` box from initial header bytes -> list of `(byteOffset, startTimeSec)`.
  static List<(int offset, int timeSec)> _parseMp4Sidx(Uint8List data) {
    try {
      var pos = 0;
      while (pos + 8 <= data.length) {
        final bd = ByteData.sublistView(data, pos);
        final boxSize = bd.getUint32(0);
        if (boxSize < 8 || pos + boxSize > data.length) break;
        final type = String.fromCharCodes(data.sublist(pos + 4, pos + 8));
        if (type == 'sidx') {
          final version = data[pos + 8];
          var p = pos + 12 + 4;
          if (p + 4 > pos + boxSize) return const [];
          final timescale = ByteData.sublistView(data, p).getUint32(0);
          p += 4;
          int earliestPts;
          int firstOffset;
          if (version == 0) {
            if (p + 8 > pos + boxSize) return const [];
            earliestPts = ByteData.sublistView(data, p).getUint32(0);
            firstOffset = ByteData.sublistView(data, p + 4).getUint32(0);
            p += 8;
          } else {
            if (p + 16 > pos + boxSize) return const [];
            earliestPts = ByteData.sublistView(data, p).getUint64(0);
            firstOffset = ByteData.sublistView(data, p + 8).getUint64(0);
            p += 16;
          }
          p += 2; // reserved
          if (p + 2 > pos + boxSize) return const [];
          final refCount = ByteData.sublistView(data, p).getUint16(0);
          p += 2;
          var curByte = pos + boxSize + firstOffset;
          var curPts = earliestPts;
          final out = <(int, int)>[];
          for (var i = 0; i < refCount && p + 12 <= pos + boxSize; i++) {
            final refSize =
                ByteData.sublistView(data, p).getUint32(0) & 0x7FFFFFFF;
            final subDur = ByteData.sublistView(data, p + 4).getUint32(0);
            out.add((curByte, timescale > 0 ? (curPts ~/ timescale) : 0));
            curByte += refSize;
            curPts += subDur;
            p += 12;
          }
          return out;
        }
        pos += boxSize;
      }
    } catch (_) {}
    return const [];
  }

  /// Parses WebM Matroska `Cues` (`0x1C53BB6B`) from initial header bytes -> list of `(byteOffset, startTimeSec)`.
  static List<(int offset, int timeSec)> _parseWebmCues(Uint8List data) {
    try {
      int readVintLen(int b) {
        for (var len = 1; len <= 8; len++) {
          if ((b & (0x80 >> (len - 1))) != 0) return len;
        }
        return 1;
      }

      (int val, int nextPos) readVint(int p, {bool stripMarker = true}) {
        if (p >= data.length) return (0, p);
        final len = readVintLen(data[p]);
        if (p + len > data.length) return (0, data.length);
        var v = stripMarker ? (data[p] & ((1 << (8 - len)) - 1)) : data[p];
        for (var i = 1; i < len; i++) {
          v = (v << 8) | data[p + i];
        }
        return (v, p + len);
      }

      int readUint(int p, int len) {
        var v = 0;
        for (var i = 0; i < len && p + i < data.length; i++) {
          v = (v << 8) | data[p + i];
        }
        return v;
      }

      var segmentDataStart = 0;
      for (var i = 0; i + 12 < data.length; i++) {
        if (data[i] == 0x18 &&
            data[i + 1] == 0x53 &&
            data[i + 2] == 0x80 &&
            data[i + 3] == 0x67) {
          final (_, afterSize) = readVint(i + 4);
          segmentDataStart = afterSize;
          break;
        }
      }
      if (segmentDataStart == 0) return const [];

      for (var i = segmentDataStart; i + 8 < data.length; i++) {
        if (data[i] == 0x1C &&
            data[i + 1] == 0x53 &&
            data[i + 2] == 0xBB &&
            data[i + 3] == 0x6B) {
          final (cuesSize, cuesStart) = readVint(i + 4);
          final cuesEnd = (cuesStart + cuesSize <= data.length)
              ? cuesStart + cuesSize
              : data.length;
          final out = <(int, int)>[];
          var p = cuesStart;
          while (p < cuesEnd) {
            final (childId, afterChildId) = readVint(p, stripMarker: false);
            final (childSize, childStart) = readVint(afterChildId);
            final childEnd = childStart + childSize;
            if (childEnd > cuesEnd || childSize < 0) break;
            if (childId == 0xBB) {
              var q = childStart;
              var cueTimeMs = 0;
              var clusterPos = 0;
              while (q < childEnd) {
                final (id, afterId) = readVint(q, stripMarker: false);
                final (elSize, elStart) = readVint(afterId);
                if (elStart + elSize > childEnd) break;
                if (id == 0xB3) {
                  cueTimeMs = readUint(elStart, elSize);
                } else if (id == 0xB7) {
                  var r = elStart;
                  final rEnd = elStart + elSize;
                  while (r < rEnd) {
                    final (subId, afterSubId) = readVint(r, stripMarker: false);
                    final (subSize, subStart) = readVint(afterSubId);
                    if (subStart + subSize > rEnd) break;
                    if (subId == 0xF1) {
                      clusterPos = readUint(subStart, subSize);
                    }
                    r = subStart + subSize;
                  }
                }
                q = elStart + elSize;
              }
              out.add((segmentDataStart + clusterPos, cueTimeMs ~/ 1000));
            }
            p = childEnd;
          }
          return out;
        }
      }
    } catch (_) {}
    return const [];
  }

  Future<void> downloadThumbnailToFile(
    YtThumbnailOption option,
    String videoId,
    String destPath, {
    required YtCancelToken cancelToken,
    void Function(int received, int? total)? onProgress,
  }) async {
    final candidates = <String>{
      option.url,
      'https://i.ytimg.com/vi/$videoId/sddefault.jpg',
      'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
      'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
    };

    final ioClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..idleTimeout = const Duration(seconds: 10);
    cancelToken.addListener(() {
      try {
        ioClient.close(force: true);
      } catch (_) {}
    });

    try {
      for (final candidateUrl in candidates) {
        if (cancelToken.isCancelled) {
          throw const YtDownloadCancelledException();
        }
        try {
          final req = await ioClient
              .getUrl(Uri.parse(candidateUrl))
              .timeout(const Duration(seconds: 10));
          final res = await req.close().timeout(const Duration(seconds: 10));
          if (res.statusCode == 200) {
            final builder = BytesBuilder(copy: false);
            final total = res.contentLength > 0 ? res.contentLength : null;
            await for (final chunk in res.timeout(const Duration(seconds: 10))) {
              if (cancelToken.isCancelled) {
                throw const YtDownloadCancelledException();
              }
              builder.add(chunk);
              onProgress?.call(builder.length, total);
            }
            final bytes = builder.takeBytes();
            if (bytes.length > 1200) {
              final file = File(destPath);
              await file.parent.create(recursive: true);
              await file.writeAsBytes(bytes, flush: true);
              onProgress?.call(bytes.length, bytes.length);
              return;
            }
          }
        } on YtDownloadCancelledException {
          rethrow;
        } catch (_) {
          if (cancelToken.isCancelled) {
            throw const YtDownloadCancelledException();
          }
        }
      }
    } finally {
      try {
        ioClient.close(force: true);
      } catch (_) {}
    }

    throw Exception('Could not fetch thumbnail image for $videoId.');
  }

  Future<void> downloadCaptionToFile(
    YtCaptionOption caption,
    String destPath,
  ) async {
    String content = '';
    if (caption.nativeTrackInfo != null) {
      try {
        content =
            await _yt.videos.closedCaptions.getSubTitles(caption.nativeTrackInfo!);
      } catch (_) {
        content = '';
      }
    }

    if (content.trim().isEmpty && caption.downloadUrl.isNotEmpty) {
      final headers = _extractClientHeaders(yte.YoutubeApiClient.androidSdkless);
      final res = await _http
          .get(Uri.parse(caption.downloadUrl), headers: headers)
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200) {
        content = utf8.decode(res.bodyBytes, allowMalformed: true);
      }
    }

    if (content.trim().isEmpty) {
      throw Exception('Subtitle track was empty or unavailable.');
    }

    final file = File(destPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(content, flush: true);
  }

  Future<YtVideoInfo?> _tryCustomNode(
    String rawEndpoint,
    ParsedYoutubeTarget target, {
    bool allowAv1Mux = true,
  }) async {
    final cleanBase = rawEndpoint.endsWith('/')
        ? rawEndpoint.substring(0, rawEndpoint.length - 1)
        : rawEndpoint;

    // Try as Invidious API first
    final invResult = await _tryInvidiousNode(
      cleanBase,
      target,
      allowAv1Mux: allowAv1Mux,
    );
    if (invResult != null) return invResult;

    // Try as Cobalt v7/v10 style POST JSON API
    try {
      final res = await _http
          .post(
            Uri.parse(cleanBase),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'url': target.canonicalWatchUrl}),
          )
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final directUrl = (data['url'] as String?) ?? '';
        if (directUrl.isNotEmpty) {
          final oembed = await _fetchOEmbed(target.videoId);
          return YtVideoInfo(
            videoId: target.videoId,
            title: (data['filename'] as String?) ??
                (oembed?['title'] as String?) ??
                'YouTube Video (${target.videoId})',
            author: (oembed?['author_name'] as String?) ?? 'YouTube Creator',
            urlKind: target.kind,
            videoStreams: [
              YtStreamOption(
                itag: 'cobalt',
                qualityLabel: 'HD MP4',
                container: 'mp4',
                codecs: 'avc1, mp4a',
                mimeType: 'video/mp4',
                downloadUrl: directUrl,
                isAudioOnly: false,
                isCombined: true,
                resolutionHeight: 1080,
                videoId: target.videoId,
              ),
            ],
            thumbnails: YtThumbnailOption.buildForVideo(target.videoId),
            activeProviderNode: Uri.parse(cleanBase).host,
          );
        }
      }
    } catch (_) {
      // Ignore custom Cobalt parse errors
    }
    return null;
  }

  Future<List<String>> _getCandidateInvidiousNodes() async {
    if (_cachedDiscoveredNodes != null) return _cachedDiscoveredNodes!;
    final result = <String>[..._fallbackInvidiousNodes];
    try {
      final res = await _http
          .get(Uri.parse('https://api.invidious.io/instances.json?sort_by=health'))
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as List<dynamic>;
        for (final entry in decoded) {
          if (entry is List && entry.length >= 2 && entry[1] is Map) {
            final meta = entry[1] as Map<String, dynamic>;
            final type = meta['type'] as String?;
            final api = meta['api'] == true;
            final uri = meta['uri'] as String?;
            if (type == 'https' && api && uri != null && uri.isNotEmpty) {
              final clean = uri.endsWith('/')
                  ? uri.substring(0, uri.length - 1)
                  : uri;
              if (!result.contains(clean)) {
                result.add(clean);
              }
            }
          }
        }
      }
    } catch (_) {
      // Fall back to static list
    }
    _cachedDiscoveredNodes = result.take(6).toList();
    return _cachedDiscoveredNodes!;
  }

  Future<YtVideoInfo?> _tryInvidiousNode(
    String baseUrl,
    ParsedYoutubeTarget target, {
    bool allowAv1Mux = true,
  }) async {
    try {
      final uri = Uri.parse(
        '$baseUrl/api/v1/videos/${target.videoId}?local=true',
      );
      final res = await _http.get(uri).timeout(const Duration(seconds: 9));
      if (res.statusCode != 200) return null;

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final title = (data['title'] as String?)?.trim();
      if (title == null || title.isEmpty) return null;
      final lengthSeconds = (data['lengthSeconds'] as num?)?.toInt() ?? 0;

      final rawVideoStreams = <YtStreamOption>[];
      final audioStreams = <YtStreamOption>[];
      final seenVideoTags = <String>{};
      final seenAudioTags = <String>{};

      final formatStreams = data['formatStreams'] as List<dynamic>? ?? const [];
      for (final raw in formatStreams) {
        if (raw is! Map<String, dynamic>) continue;
        final url = _resolveDirectStreamUrl(baseUrl, raw);
        if (url.isEmpty) continue;
        final type = (raw['type'] as String?) ?? 'video/mp4';
        final container = (raw['container'] as String?) ??
            (type.contains('webm') ? 'webm' : 'mp4');
        final itag = '${raw['itag'] ?? '18'}';
        if (!seenVideoTags.add('${itag}_$container')) continue;
        final qualityLabel =
            (raw['qualityLabel'] as String?) ?? (raw['quality'] as String?) ?? '360p';
        final height = _parseHeight(qualityLabel, raw['resolution'] as String?);
        final clen = _parseContentLength(raw['clen'], url);

        rawVideoStreams.add(
          YtStreamOption(
            itag: itag,
            qualityLabel: qualityLabel,
            container: container,
            codecs: (raw['encoding'] as String?) ?? type,
            mimeType: type.split(';').first,
            downloadUrl: url,
            isAudioOnly: false,
            isCombined: true,
            resolutionHeight: height,
            fps: (raw['fps'] as num?)?.toInt() ?? 30,
            bitrate: _parseInt(raw['bitrate']),
            contentLengthBytes: clen,
            videoId: target.videoId,
            durationSeconds: lengthSeconds,
          ),
        );
      }

      final adaptive = data['adaptiveFormats'] as List<dynamic>? ?? const [];
      for (final raw in adaptive) {
        if (raw is! Map<String, dynamic>) continue;
        final url = _resolveDirectStreamUrl(baseUrl, raw);
        if (url.isEmpty) continue;
        final type = (raw['type'] as String?) ?? '';
        final isAudio = type.startsWith('audio/');
        final container = (raw['container'] as String?) ??
            (type.contains('webm')
                ? 'webm'
                : (isAudio ? 'm4a' : 'mp4'));
        final bitrate = _parseInt(raw['bitrate']);
        final clen = _parseContentLength(raw['clen'], url);

        if (isAudio) {
          final normContainer = container == 'mp4' ? 'm4a' : container;
          final itag = '${raw['itag'] ?? '140'}';
          if (!seenAudioTags.add('${itag}_$normContainer')) continue;
          final kbps = bitrate > 0 ? '${(bitrate / 1000).round()} kbps' : 'Audio';
          audioStreams.add(
            YtStreamOption(
              itag: itag,
              qualityLabel: kbps,
              container: normContainer,
              codecs: (raw['encoding'] as String?) ?? type,
              mimeType: type.split(';').first,
              downloadUrl: url,
              isAudioOnly: true,
              isCombined: false,
              bitrate: bitrate,
              contentLengthBytes: clen,
              videoId: target.videoId,
              durationSeconds: lengthSeconds,
            ),
          );
        } else {
          final itag = '${raw['itag'] ?? '137'}';
          if (!seenVideoTags.add('${itag}_$container')) continue;
          final qualityLabel = (raw['qualityLabel'] as String?) ?? 'HD';
          final height =
              _parseHeight(qualityLabel, raw['resolution'] as String?);
          rawVideoStreams.add(
            YtStreamOption(
              itag: itag,
              qualityLabel: qualityLabel,
              container: container,
              codecs: (raw['encoding'] as String?) ?? type,
              mimeType: type.split(';').first,
              downloadUrl: url,
              isAudioOnly: false,
              isCombined: false,
              resolutionHeight: height,
              fps: (raw['fps'] as num?)?.toInt() ?? 30,
              bitrate: bitrate,
              contentLengthBytes: clen,
              videoId: target.videoId,
              durationSeconds: lengthSeconds,
            ),
          );
        }
      }

      audioStreams.sort(_compareAudioStreams);
      final videoStreams = _pairVideoWithAudioStreams(
        rawVideoStreams,
        audioStreams,
        allowAv1Mux: allowAv1Mux,
      )..sort(_compareVideoStreams);

      final captions = <YtCaptionOption>[];
      final rawCaptions = data['captions'] as List<dynamic>? ?? const [];
      for (final c in rawCaptions) {
        if (c is! Map<String, dynamic>) continue;
        final relUrl = (c['url'] as String?) ?? '';
        if (relUrl.isEmpty) continue;
        final fullUrl = relUrl.startsWith('http') ? relUrl : '$baseUrl$relUrl';
        captions.add(
          YtCaptionOption(
            label: (c['label'] as String?) ?? 'Subtitles',
            languageCode: (c['language_code'] as String?) ?? 'en',
            downloadUrl: fullUrl,
          ),
        );
      }

      return YtVideoInfo(
        videoId: target.videoId,
        title: title,
        author: (data['author'] as String?) ?? 'YouTube Creator',
        authorUrl: (data['authorUrl'] as String?) != null
            ? 'https://www.youtube.com${data['authorUrl']}'
            : '',
        urlKind: target.kind,
        description: (data['description'] as String?) ?? '',
        publishedText: (data['publishedText'] as String?) ?? '',
        lengthSeconds: (data['lengthSeconds'] as num?)?.toInt() ?? 0,
        viewCount: (data['viewCount'] as num?)?.toInt(),
        likeCount: (data['likeCount'] as num?)?.toInt(),
        videoStreams: videoStreams,
        audioStreams: audioStreams,
        captions: captions,
        thumbnails: YtThumbnailOption.buildForVideo(target.videoId),
        activeProviderNode: Uri.parse(baseUrl).host,
      );
    } catch (_) {
      return null;
    }
  }

  String _resolveDirectStreamUrl(String baseUrl, Map<String, dynamic> raw) {
    final rawUrl = (raw['url'] as String?)?.trim() ?? '';
    if (rawUrl.isEmpty) return '';

    final fullUrl = rawUrl.startsWith('http://') || rawUrl.startsWith('https://')
        ? rawUrl
        : '$baseUrl${rawUrl.startsWith('/') ? '' : '/'}$rawUrl';

    final parsed = Uri.tryParse(fullUrl);
    if (parsed == null) return fullUrl;

    // Rewrite companion issuer redirect directly to /videoplayback to avoid 302 hops
    final issuer = parsed.queryParameters['issuer'];
    if (issuer != null &&
        issuer.isNotEmpty &&
        parsed.path.contains('videoplayback')) {
      final cleanParams = Map<String, String>.from(parsed.queryParameters)
        ..remove('issuer');
      return Uri(
        scheme: 'https',
        host: issuer,
        path: '/videoplayback',
        queryParameters: cleanParams,
      ).toString();
    }

    if (parsed.host.endsWith('googlevideo.com')) {
      final itag = '${raw['itag'] ?? parsed.queryParameters['itag'] ?? ''}';
      final id = parsed.queryParameters['id'];
      if (itag.isNotEmpty && id != null) {
        return '$baseUrl/latest_version?id=$id&itag=$itag&local=true';
      }
    }

    return fullUrl;
  }

  Future<Map<String, dynamic>?> _fetchVotes(String videoId) async {
    try {
      final res = await _http
          .get(
            Uri.parse(
              'https://returnyoutubedislikeapi.com/votes?videoId=$videoId',
            ),
          )
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> _fetchOEmbed(String videoId) async {
    final watchUrl =
        Uri.encodeComponent('https://www.youtube.com/watch?v=$videoId');
    final endpoints = [
      'https://www.youtube.com/oembed?url=$watchUrl&format=json',
      'https://noembed.com/embed?url=$watchUrl',
    ];
    for (final ep in endpoints) {
      try {
        final res =
            await _http.get(Uri.parse(ep)).timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) {
          return jsonDecode(res.body) as Map<String, dynamic>;
        }
      } catch (_) {}
    }
    return null;
  }

  YtVideoInfo _mergeVotes(YtVideoInfo info, Map<String, dynamic>? votes) {
    if (votes == null) return info;
    return YtVideoInfo(
      videoId: info.videoId,
      title: info.title,
      author: info.author,
      authorUrl: info.authorUrl,
      urlKind: info.urlKind,
      description: info.description,
      publishedText: info.publishedText,
      lengthSeconds: info.lengthSeconds,
      viewCount: info.viewCount ?? (votes['viewCount'] as num?)?.toInt(),
      likeCount: info.likeCount ?? (votes['likes'] as num?)?.toInt(),
      dislikeCount: info.dislikeCount ?? (votes['dislikes'] as num?)?.toInt(),
      rating: info.rating ?? (votes['rating'] as num?)?.toDouble(),
      videoStreams: info.videoStreams,
      audioStreams: info.audioStreams,
      captions: info.captions,
      thumbnails: info.thumbnails,
      activeProviderNode: info.activeProviderNode,
      streamWarning: info.streamWarning,
    );
  }

  static int _compareVideoStreams(YtStreamOption a, YtStreamOption b) {
    if (a.hasAudio != b.hasAudio) {
      return a.hasAudio ? -1 : 1;
    }
    final resCmp = b.resolutionHeight.compareTo(a.resolutionHeight);
    if (resCmp != 0) return resCmp;
    if (a.isCombined != b.isCombined) {
      return a.isCombined ? -1 : 1;
    }
    final aMp4 = a.container == 'mp4';
    final bMp4 = b.container == 'mp4';
    if (aMp4 != bMp4) return aMp4 ? -1 : 1;
    final aH264 = a.codecShortLabel == 'H.264';
    final bH264 = b.codecShortLabel == 'H.264';
    if (aH264 != bH264) return aH264 ? -1 : 1;
    final fpsCmp = b.fps.compareTo(a.fps);
    if (fpsCmp != 0) return fpsCmp;
    return b.bitrate.compareTo(a.bitrate);
  }

  static int _compareAudioStreams(YtStreamOption a, YtStreamOption b) {
    final aStdM4a = a.container == 'm4a' && a.bitrate >= 100000;
    final bStdM4a = b.container == 'm4a' && b.bitrate >= 100000;
    if (aStdM4a != bStdM4a) return aStdM4a ? -1 : 1;
    return b.bitrate.compareTo(a.bitrate);
  }

  static int _parseHeight(String label, String? res) {
    final m1 = RegExp(r'(\d{3,4})p').firstMatch(label);
    if (m1 != null) return int.tryParse(m1.group(1)!) ?? 0;
    if (res != null) {
      final parts = res.split('x');
      if (parts.length == 2) return int.tryParse(parts[1]) ?? 0;
    }
    return 0;
  }

  static int _parseInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw) ?? 0;
    return 0;
  }

  static int? _parseContentLength(Object? clen, String url) {
    final direct = _parseInt(clen);
    if (direct > 0) return direct;
    final uri = Uri.tryParse(url);
    final qClen = _parseInt(uri?.queryParameters['clen']);
    return qClen > 0 ? qClen : null;
  }

  static Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  void dispose() {
    _yt.close();
    _http.close();
  }
}

class _InnerTubeVideoMeta {
  const _InnerTubeVideoMeta({
    required this.title,
    required this.author,
    this.authorUrl = '',
    this.description = '',
    this.publishedText = '',
    this.lengthSeconds = 0,
    this.viewCount,
    this.likeCount,
    this.dislikeCount,
    this.rating,
    this.isLive = false,
    this.captions = const [],
  });

  final String title;
  final String author;
  final String authorUrl;
  final String description;
  final String publishedText;
  final int lengthSeconds;
  final int? viewCount;
  final int? likeCount;
  final int? dislikeCount;
  final double? rating;
  final bool isLive;
  final List<YtCaptionOption> captions;
}


