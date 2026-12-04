import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:insta_downloader_mobile/data/services/app_update_service.dart';
import 'package:insta_downloader_mobile/data/services/insta_extractor_service.dart';
import 'package:insta_downloader_mobile/domain/models/insta_models.dart';
import 'package:insta_downloader_mobile/ui/view_models/insta_downloader_view_model.dart';
import 'package:insta_downloader_mobile/ui/views/media_preview_dialog.dart';
import 'package:share_plus/share_plus.dart';

class InstaBrandLogo extends StatelessWidget {
  const InstaBrandLogo({super.key, this.size = 38});

  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.26);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEC4899), Color(0xFF8B5CF6), Color(0xFFF97316)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEC4899).withValues(alpha: 0.32),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/icons/app_icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Icon(
            Icons.slow_motion_video_rounded,
            color: Colors.white,
            size: size * 0.56,
          ),
        ),
      ),
    );
  }
}

class InstaHomeScreen extends StatefulWidget {
  const InstaHomeScreen({
    super.key,
    required this.viewModel,
    this.enableLaunchSideEffects = true,
  });

  final InstaDownloaderViewModel viewModel;
  final bool enableLaunchSideEffects;

  @override
  State<InstaHomeScreen> createState() => _InstaHomeScreenState();
}

class _InstaHomeScreenState extends State<InstaHomeScreen> {
  static const MethodChannel _shareChannel = MethodChannel(
    'dev.sivaprasadnk.insta_downloader_mobile/share_intent',
  );

  final TextEditingController _urlController = TextEditingController();
  int _selectedNavIndex = 0;
  int _selectedDetailTab = 0;

  @override
  void initState() {
    super.initState();
    widget.viewModel.initialize();
    if (widget.enableLaunchSideEffects) {
      _setupExternalShareListener();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkLaunchUpdatesAndSharedIntent();
      });
    }
  }

  void _setupExternalShareListener() {
    _shareChannel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedText') {
        final raw = call.arguments as String?;
        if (raw != null && raw.trim().isNotEmpty) {
          _handleIncomingSharedText(raw);
        }
      }
    });
  }

  Future<void> _checkLaunchUpdatesAndSharedIntent() async {
    try {
      final initialShared = await _shareChannel
          .invokeMethod<String>('getInitialSharedText')
          .timeout(const Duration(seconds: 2));
      if (initialShared != null && initialShared.trim().isNotEmpty) {
        _handleIncomingSharedText(initialShared);
      }
    } catch (_) {}

    if (!mounted) return;
    final candidate = await widget.viewModel.checkForUpdates(silent: true);
    if (mounted && candidate != null) {
      _showUpdateAvailableDialog(candidate);
    }
  }

  void _handleIncomingSharedText(String raw) {
    final extractedUrl =
        InstaExtractorService.extractInstagramUrlFromText(raw) ?? raw.trim();
    if (extractedUrl.isEmpty) return;

    setState(() {
      _selectedNavIndex = 0;
      _urlController.text = extractedUrl;
    });
    widget.viewModel.extractFromUrl(extractedUrl);
  }

  void _showUpdateAvailableDialog(AppUpdateCandidate candidate) {
    final isDark = widget.viewModel.isDarkMode;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF131124) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const InstaBrandLogo(size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Update Available (v${candidate.latestVersion})',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ),
          ],
        ),
        content: Text(
          candidate.releaseNotes,
          style: TextStyle(
            color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Later'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFEC4899),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.viewModel.downloadAvailableUpdate(candidate);
            },
            icon: const Icon(Icons.system_update_alt_rounded, size: 18),
            label: const Text('Download Update'),
          ),
        ],
      ),
    );
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clipboard is empty.')),
      );
      return;
    }
    final clean = InstaExtractorService.extractInstagramUrlFromText(text) ?? text;
    setState(() {
      _urlController.text = clean;
    });
    await widget.viewModel.extractFromUrl(clean);
  }

  Future<void> _shareCurrentLink() async {
    final currentPost = widget.viewModel.currentPost;
    final link = _urlController.text.trim().isNotEmpty
        ? _urlController.text.trim()
        : (currentPost?.canonicalUrl ?? '');
    if (link.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter or extract an Instagram link first.')),
      );
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        text: currentPost != null
            ? '${currentPost.title} (${currentPost.authorUsername})\n$link'
            : link,
      ),
    );
  }

  void _openSettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) {
            final vm = widget.viewModel;
            final isDark = vm.isDarkMode;
            final cardBg = isDark ? const Color(0xFF131124) : Colors.white;
            final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
            final textMuted =
                isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
            final update = vm.availableUpdate;

            return Container(
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 32),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(26),
                ),
                border: Border.all(
                  color: const Color(0xFFEC4899).withValues(alpha: 0.28),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: textMuted.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      const InstaBrandLogo(size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Insta Downloader',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              vm.versionInfo.displayLabel,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFEC4899),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF1C1933)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF2E294E)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.verified_outlined,
                              size: 18,
                              color: Color(0xFF38BDF8),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'App Version & Updates',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          vm.updateStatusMessage ??
                              'Current build: ${vm.versionInfo.displayLabel}',
                          style: TextStyle(fontSize: 13, color: textMuted),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: vm.isCheckingForUpdate
                                    ? null
                                    : () => vm.checkForUpdates(silent: false),
                                icon: vm.isCheckingForUpdate
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.refresh_rounded, size: 18),
                                label: Text(
                                  vm.isCheckingForUpdate
                                      ? 'Checking...'
                                      : 'Check for Update',
                                ),
                              ),
                            ),
                            if (update != null) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFEC4899),
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: vm.isDownloadingUpdate
                                      ? null
                                      : () => vm.downloadAvailableUpdate(update),
                                  icon: const Icon(
                                    Icons.download_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    vm.isDownloadingUpdate
                                        ? 'Downloading...'
                                        : 'Download v${update.latestVersion}',
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final isDark = vm.isDarkMode;
        final scaffoldBg =
            isDark ? const Color(0xFF0B0A14) : const Color(0xFFF8FAFC);
        final cardBg =
            isDark ? const Color(0xFF151226) : const Color(0xFFFFFFFF);
        final borderCol =
            isDark ? const Color(0xFF292344) : const Color(0xFFE2E8F0);
        final textPrimary =
            isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
        final textMuted =
            isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

        return Scaffold(
          backgroundColor: scaffoldBg,
          appBar: AppBar(
            backgroundColor: scaffoldBg,
            elevation: 0,
            titleSpacing: 16,
            title: Row(
              children: [
                const InstaBrandLogo(size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Insta Downloader',
                        style: TextStyle(
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      Text(
                        'Reels, HD Videos, Carousels & Covers',
                        style: TextStyle(fontSize: 11.5, color: textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                onPressed: vm.toggleTheme,
                icon: Icon(
                  isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                  color: textPrimary,
                ),
              ),
              IconButton(
                tooltip: 'Settings & Updates',
                onPressed: _openSettingsSheet,
                icon: Icon(Icons.tune_rounded, color: textPrimary),
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: SafeArea(
            child: _selectedNavIndex == 0
                ? _buildDownloaderBody(
                    vm: vm,
                    isDark: isDark,
                    cardBg: cardBg,
                    borderCol: borderCol,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                  )
                : _buildLibraryBody(
                    vm: vm,
                    isDark: isDark,
                    cardBg: cardBg,
                    borderCol: borderCol,
                    textPrimary: textPrimary,
                    textMuted: textMuted,
                  ),
          ),
          bottomNavigationBar: NavigationBar(
            backgroundColor: cardBg,
            selectedIndex: _selectedNavIndex,
            onDestinationSelected: (idx) {
              setState(() => _selectedNavIndex = idx);
            },
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.bolt_rounded),
                selectedIcon: Icon(Icons.bolt_rounded, color: Color(0xFFEC4899)),
                label: 'Reels Studio',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: vm.savedRecords.isNotEmpty,
                  label: Text('${vm.savedRecords.length}'),
                  child: const Icon(Icons.video_library_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: vm.savedRecords.isNotEmpty,
                  label: Text('${vm.savedRecords.length}'),
                  child: const Icon(
                    Icons.video_library_rounded,
                    color: Color(0xFFEC4899),
                  ),
                ),
                label: 'Saved Library',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDownloaderBody({
    required InstaDownloaderViewModel vm,
    required bool isDark,
    required Color cardBg,
    required Color borderCol,
    required Color textPrimary,
    required Color textMuted,
  }) {
    final post = vm.currentPost;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // URL Input & Quick Actions Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderCol),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEC4899).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      'INSTAGRAM REELS • POSTS • IGTV',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFEC4899),
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Share from Instagram App',
                    style: TextStyle(fontSize: 11.5, color: textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _urlController,
                style: TextStyle(color: textPrimary, fontSize: 14.5),
                decoration: InputDecoration(
                  hintText:
                      'Paste Instagram Reel or Post link (instagram.com/reel/...)',
                  hintStyle: TextStyle(color: textMuted, fontSize: 13.5),
                  prefixIcon: const Icon(
                    Icons.link_rounded,
                    color: Color(0xFFEC4899),
                  ),
                  suffixIcon: _urlController.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear link',
                          onPressed: () {
                            setState(() => _urlController.clear());
                          },
                          icon: Icon(Icons.clear_rounded, color: textMuted),
                        )
                      : null,
                  filled: true,
                  fillColor: isDark
                      ? const Color(0xFF0E0C1A)
                      : const Color(0xFFF1F5F9),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: borderCol),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: borderCol),
                  ),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (val) => vm.extractFromUrl(val),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _pasteFromClipboard,
                    icon: const Icon(Icons.content_paste_rounded, size: 17),
                    label: const Text('Paste'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _shareCurrentLink,
                    icon: const Icon(Icons.share_rounded, size: 17),
                    label: const Text('Share'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFEC4899),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: vm.isExtracting
                          ? null
                          : () => vm.extractFromUrl(_urlController.text),
                      icon: vm.isExtracting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: Text(
                        vm.isExtracting ? 'Extracting...' : 'Extract Reel',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Quick Sample Reels & Carousels:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: InstaExtractorService.sampleReels.map((sample) {
                  return ActionChip(
                    avatar: const Icon(
                      Icons.play_circle_fill_rounded,
                      size: 16,
                      color: Color(0xFFEC4899),
                    ),
                    label: Text(
                      '${sample.author} (${sample.badge})',
                      style: TextStyle(fontSize: 12, color: textPrimary),
                    ),
                    backgroundColor: isDark
                        ? const Color(0xFF1D1836)
                        : const Color(0xFFF1F5F9),
                    onPressed: () {
                      setState(() => _urlController.text = sample.url);
                      vm.extractFromUrl(sample.url);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        if (vm.errorMessage != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFFEF4444).withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Color(0xFFEF4444),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    vm.errorMessage!,
                    style: TextStyle(color: textPrimary, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],

        if (vm.statusMessage != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFF10B981).withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  color: Color(0xFF10B981),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    vm.statusMessage!,
                    style: TextStyle(color: textPrimary, fontSize: 13),
                  ),
                ),
                if (vm.lastSavedRecord != null) ...[
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => showSavedMediaPreviewDialog(
                      context: context,
                      record: vm.lastSavedRecord!,
                      onShare: vm.shareSavedRecord,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFEC4899),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Icon(
                      isVideoRecord(vm.lastSavedRecord!)
                          ? Icons.play_arrow_rounded
                          : Icons.visibility_rounded,
                      size: 18,
                    ),
                    label: Text(
                      isVideoRecord(vm.lastSavedRecord!) ? 'Play' : 'View',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        if (post != null) ...[
          const SizedBox(height: 16),
          _buildPostOverviewCard(
            post: post,
            isDark: isDark,
            cardBg: cardBg,
            borderCol: borderCol,
            textPrimary: textPrimary,
            textMuted: textMuted,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: Text(
                    'Reels & Media (${post.mediaOptions.length})',
                  ),
                  selected: _selectedDetailTab == 0,
                  onSelected: (_) => setState(() => _selectedDetailTab = 0),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChoiceChip(
                  label: Text(
                    'Covers & Captions (${post.coverOptions.length + 2})',
                  ),
                  selected: _selectedDetailTab == 1,
                  onSelected: (_) => setState(() => _selectedDetailTab = 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_selectedDetailTab == 0)
            ...post.mediaOptions.map(
              (option) => _buildStreamOptionCard(
                vm: vm,
                option: option,
                isDark: isDark,
                cardBg: cardBg,
                borderCol: borderCol,
                textPrimary: textPrimary,
                textMuted: textMuted,
              ),
            )
          else
            _buildCoversAndCaptionsSection(
              vm: vm,
              post: post,
              isDark: isDark,
              cardBg: cardBg,
              borderCol: borderCol,
              textPrimary: textPrimary,
              textMuted: textMuted,
            ),
        ],
      ],
    );
  }

  Widget _buildPostOverviewCard({
    required InstaPostDetails post,
    required bool isDark,
    required Color cardBg,
    required Color borderCol,
    required Color textPrimary,
    required Color textMuted,
  }) {
    final cleanFullName = InstaExtractorService.sanitizeMetadataText(
      post.authorFullName,
    );
    final cleanHandle = InstaExtractorService.sanitizeAuthor(
      post.authorUsername,
    );
    final authorLabel = cleanFullName.isNotEmpty &&
            cleanHandle.isNotEmpty &&
            cleanFullName != cleanHandle
        ? '$cleanFullName ($cleanHandle)'
        : (cleanFullName.isNotEmpty ? cleanFullName : cleanHandle);
    final cleanTitle = InstaExtractorService.sanitizeMetadataText(post.title);
    final cleanAudio = InstaExtractorService.sanitizeMetadataText(
      post.audioTitle,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  post.mediaType.badge,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFC084FC),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (authorLabel.isNotEmpty)
                Expanded(
                  child: Text(
                    authorLabel,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              else
                const Spacer(),
              Text(
                post.formattedDuration,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF38BDF8),
                ),
              ),
            ],
          ),
          if (cleanTitle.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              cleanTitle,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
          ],
          if (cleanAudio.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.music_note_rounded,
                  size: 15,
                  color: Color(0xFFEC4899),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    cleanAudio,
                    style: TextStyle(fontSize: 12.5, color: textMuted),
                    overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          ],
        ],
      ),
    );
  }

  Widget _buildStreamOptionCard({
    required InstaDownloaderViewModel vm,
    required InstaStreamOption option,
    required bool isDark,
    required Color cardBg,
    required Color borderCol,
    required Color textPrimary,
    required Color textMuted,
  }) {
    final active = vm.activeTask;
    final isThisActive = active != null && active.optionId == option.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isThisActive ? const Color(0xFFEC4899) : borderCol,
          width: isThisActive ? 1.6 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: (option.isVideo
                          ? const Color(0xFFEC4899)
                          : const Color(0xFF38BDF8))
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  option.isVideo
                      ? Icons.movie_creation_outlined
                      : Icons.image_outlined,
                  color: option.isVideo
                      ? const Color(0xFFEC4899)
                      : const Color(0xFF38BDF8),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            option.label,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            option.qualityBadge,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${option.container} • ${option.resolution} • ${option.formattedSize}',
                      style: TextStyle(fontSize: 12, color: textMuted),
                    ),
                  ],
                ),
              ),
              if (!isThisActive)
                FilledButton.tonalIcon(
                  onPressed: vm.isBusyWithDownload
                      ? null
                      : () => vm.downloadStreamOption(option),
                  icon: const Icon(Icons.download_rounded, size: 17),
                  label: const Text('Save'),
                ),
            ],
          ),
          if (isThisActive) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E1736)
                    : const Color(0xFFFCE7F3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Color(0xFFEC4899),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          active.statusText,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: vm.cancelActiveDownload,
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: Color(0xFFEF4444),
                        ),
                        label: const Text(
                          'Cancel',
                          style: TextStyle(
                            color: Color(0xFFEF4444),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: active.progress,
                      minHeight: 6,
                      backgroundColor: Colors.white12,
                      color: const Color(0xFFEC4899),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCoversAndCaptionsSection({
    required InstaDownloaderViewModel vm,
    required InstaPostDetails post,
    required bool isDark,
    required Color cardBg,
    required Color borderCol,
    required Color textPrimary,
    required Color textMuted,
  }) {
    final cleanCaption = InstaExtractorService.sanitizeMetadataText(
      post.caption,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...post.coverOptions.map(
          (cover) => Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: Row(
              children: [
                const Icon(Icons.wallpaper_rounded, color: Color(0xFF38BDF8)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cover.label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      Text(
                        'JPG • ${cover.resolution}',
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: vm.isBusyWithDownload
                      ? null
                      : () => vm.downloadCoverOption(cover),
                  icon: const Icon(Icons.download_rounded, size: 17),
                  label: const Text('Save Cover'),
                ),
              ],
            ),
          ),
        ),
        if (cleanCaption.isNotEmpty || post.hashtags.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Caption & Hashtags Studio',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                if (cleanCaption.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    cleanCaption,
                    style: TextStyle(fontSize: 13, color: textMuted),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (cleanCaption.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: cleanCaption));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Caption copied!')),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Copy Caption'),
                      ),
                    if (post.hashtags.isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: post.hashtags.join(' ')),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Hashtags copied!')),
                          );
                        },
                        icon: const Icon(Icons.tag_rounded, size: 16),
                        label: Text('Copy Hashtags (${post.hashtags.length})'),
                      ),
                    if (cleanCaption.isNotEmpty)
                      FilledButton.tonalIcon(
                        onPressed: vm.exportCaptionAndHashtags,
                        icon: const Icon(Icons.description_outlined, size: 16),
                        label: const Text('Save .TXT'),
                      ),
                    FilledButton.tonalIcon(
                      onPressed: vm.exportMetadataJson,
                      icon: const Icon(Icons.data_object_rounded, size: 16),
                      label: const Text('Save .JSON'),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildLibraryBody({
    required InstaDownloaderViewModel vm,
    required bool isDark,
    required Color cardBg,
    required Color borderCol,
    required Color textPrimary,
    required Color textMuted,
  }) {
    final records = vm.savedRecords;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Text(
                'Saved Reels & Media (${records.length})',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: vm.openSystemDownloads,
                icon: const Icon(Icons.folder_open_rounded, size: 17),
                label: const Text('Downloads'),
              ),
              if (records.isNotEmpty)
                TextButton.icon(
                  onPressed: vm.clearSavedLibrary,
                  icon: const Icon(
                    Icons.delete_sweep_outlined,
                    size: 17,
                    color: Color(0xFFEF4444),
                  ),
                  label: const Text(
                    'Clear All',
                    style: TextStyle(color: Color(0xFFEF4444)),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: records.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.video_collection_outlined,
                        size: 52,
                        color: textMuted.withValues(alpha: 0.5),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No saved Instagram Reels or photos yet.',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: textMuted,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: records.length,
                  itemBuilder: (context, index) {
                    final rec = records[index];
                    final isVideo = isVideoRecord(rec);
                    final isImage = isImageRecord(rec);
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => showSavedMediaPreviewDialog(
                          context: context,
                          record: rec,
                          onShare: vm.shareSavedRecord,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: borderCol),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFEC4899,
                                  ).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  isVideo
                                      ? Icons.movie_rounded
                                      : isImage
                                      ? Icons.image_rounded
                                      : Icons.description_rounded,
                                  color: const Color(0xFFEC4899),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      rec.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${rec.author} • ${rec.container} • ${rec.formattedSize}${rec.savedToGallery ? " • In Gallery" : ""}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: isVideo ? 'Play video' : 'View file',
                                onPressed: () => showSavedMediaPreviewDialog(
                                  context: context,
                                  record: rec,
                                  onShare: vm.shareSavedRecord,
                                ),
                                icon: Icon(
                                  isVideo
                                      ? Icons.play_circle_fill_rounded
                                      : Icons.visibility_rounded,
                                  color: const Color(0xFFEC4899),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Share file',
                                onPressed: () => vm.shareSavedRecord(rec),
                                icon: Icon(
                                  Icons.share_rounded,
                                  color: textPrimary,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Delete file',
                                onPressed: () => vm.deleteSavedRecord(rec),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: Color(0xFFEF4444),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
