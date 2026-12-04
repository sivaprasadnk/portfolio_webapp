import 'dart:io';
import 'package:flutter/material.dart';
import 'package:insta_downloader_mobile/domain/models/insta_models.dart';
import 'package:video_player/video_player.dart';

/// Opens an in-app player/viewer dialog for a locally saved media record.
Future<void> showSavedMediaPreviewDialog({
  required BuildContext context,
  required SavedMediaRecord record,
  required Future<void> Function(SavedMediaRecord) onShare,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _LocalMediaPreviewDialog(
      record: record,
      onShare: () => onShare(record),
    ),
  );
}

bool isVideoRecord(SavedMediaRecord record) {
  final ext = record.container.trim().toLowerCase();
  return ext == 'mp4' || ext == 'mov';
}

bool isImageRecord(SavedMediaRecord record) {
  final ext = record.container.trim().toLowerCase();
  return ext == 'jpg' || ext == 'jpeg' || ext == 'png';
}

class _LocalMediaPreviewDialog extends StatefulWidget {
  const _LocalMediaPreviewDialog({
    required this.record,
    required this.onShare,
  });

  final SavedMediaRecord record;
  final Future<void> Function() onShare;

  @override
  State<_LocalMediaPreviewDialog> createState() =>
      _LocalMediaPreviewDialogState();
}

class _LocalMediaPreviewDialogState extends State<_LocalMediaPreviewDialog> {
  VideoPlayerController? _controller;
  bool _isInitializing = true;
  bool _isMuted = false;
  bool _isLooping = true;
  String? _errorText;
  String? _textContent;

  @override
  void initState() {
    super.initState();
    _initMedia();
  }

  Future<void> _initMedia() async {
    final file = File(widget.record.filePath);
    if (!await file.exists()) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorText = 'Local file not found on device.';
      });
      return;
    }

    if (isVideoRecord(widget.record)) {
      final controller = VideoPlayerController.file(file);
      _controller = controller;
      try {
        await controller.initialize();
        await controller.setLooping(_isLooping);
        await controller.setVolume(_isMuted ? 0 : 1);
        await controller.play();
        if (!mounted) return;
        setState(() => _isInitializing = false);
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isInitializing = false;
          _errorText = 'Unable to play video: $e';
        });
      }
      return;
    }

    if (isImageRecord(widget.record)) {
      if (!mounted) return;
      setState(() => _isInitializing = false);
      return;
    }

    try {
      final content = await file.readAsString();
      if (!mounted) return;
      setState(() {
        _textContent = content;
        _isInitializing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _errorText = 'Unable to read file: $e';
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _togglePlayPause() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (mounted) setState(() {});
  }

  Future<void> _toggleMute() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final nextMuted = !_isMuted;
    await controller.setVolume(nextMuted ? 0 : 1);
    if (mounted) setState(() => _isMuted = nextMuted);
  }

  Future<void> _toggleLoop() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final nextLoop = !_isLooping;
    await controller.setLooping(nextLoop);
    if (mounted) setState(() => _isLooping = nextLoop);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF14111D) : Colors.white;
    final textPrimary = isDark ? Colors.white : const Color(0xFF181124);
    final textMuted =
        isDark ? const Color(0xFFA79DB8) : const Color(0xFF6B6280);

    return Dialog(
      backgroundColor: bg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.record.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.record.author} • ${widget.record.container} • ${widget.record.formattedSize}',
                          style: TextStyle(fontSize: 12, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Share',
                    onPressed: widget.onShare,
                    icon: Icon(Icons.share_rounded, color: textPrimary),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, color: textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(child: _buildBody(textPrimary, textMuted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(Color textPrimary, Color textMuted) {
    if (_isInitializing) {
      return const SizedBox(
        height: 260,
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFFEC4899)),
        ),
      );
    }

    if (_errorText != null) {
      return SizedBox(
        height: 200,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: Color(0xFFEF4444),
                size: 40,
              ),
              const SizedBox(height: 10),
              Text(
                _errorText!,
                textAlign: TextAlign.center,
                style: TextStyle(color: textMuted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    if (isVideoRecord(widget.record) && _controller != null) {
      final controller = _controller!;
      final aspect = controller.value.aspectRatio > 0
          ? controller.value.aspectRatio
          : (9 / 16);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                color: Colors.black,
                alignment: Alignment.center,
                child: AspectRatio(
                  aspectRatio: aspect,
                  child: GestureDetector(
                    onTap: _togglePlayPause,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        VideoPlayer(controller),
                        ValueListenableBuilder<VideoPlayerValue>(
                          valueListenable: controller,
                          builder: (_, value, _) {
                            if (value.isPlaying) {
                              return const SizedBox.shrink();
                            }
                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 38,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            padding: const EdgeInsets.symmetric(vertical: 4),
            colors: VideoProgressColors(
              playedColor: const Color(0xFFEC4899),
              bufferedColor: const Color(0xFFEC4899).withValues(alpha: 0.28),
              backgroundColor: textMuted.withValues(alpha: 0.2),
            ),
          ),
          const SizedBox(height: 6),
          ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: controller,
            builder: (_, value, _) {
              return Row(
                children: [
                  IconButton(
                    tooltip: value.isPlaying ? 'Pause' : 'Play',
                    onPressed: _togglePlayPause,
                    icon: Icon(
                      value.isPlaying
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_fill_rounded,
                      color: const Color(0xFFEC4899),
                      size: 34,
                    ),
                  ),
                  Text(
                    '${_formatDuration(value.position)} / ${_formatDuration(value.duration)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: _isLooping ? 'Loop on' : 'Loop off',
                    onPressed: _toggleLoop,
                    icon: Icon(
                      Icons.repeat_rounded,
                      color: _isLooping ? const Color(0xFFEC4899) : textMuted,
                    ),
                  ),
                  IconButton(
                    tooltip: _isMuted ? 'Unmute' : 'Mute',
                    onPressed: _toggleMute,
                    icon: Icon(
                      _isMuted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      color: textPrimary,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      );
    }

    if (isImageRecord(widget.record)) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 4.0,
          child: Image.file(
            File(widget.record.filePath),
            fit: BoxFit.contain,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: SingleChildScrollView(
        child: SelectableText(
          _textContent ?? '',
          style: TextStyle(color: textPrimary, fontSize: 13, height: 1.45),
        ),
      ),
    );
  }
}

