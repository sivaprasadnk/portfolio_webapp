import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:spnk/utils/string_constants.dart';
import 'package:spnk/views/screens/projects/showcase_project_model.dart';
import 'package:url_launcher/url_launcher.dart';

class ProjectsShowcaseScreen extends StatefulWidget {
  const ProjectsShowcaseScreen({super.key});

  static const String routeName = '/projects';

  @override
  State<ProjectsShowcaseScreen> createState() => _ProjectsShowcaseScreenState();
}

class _ProjectsShowcaseScreenState extends State<ProjectsShowcaseScreen> {
  ShowcaseCategory _selectedCategory = ShowcaseCategory.all;
  Map<String, String> _livePlayStoreInstalls = const {};

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _loadPlayStoreStats();
    }
  }

  Future<void> _loadPlayStoreStats() async {
    try {
      final uri = Uri.base.resolve('projects/play_stats.json');
      final response = await http
          .get(uri)
          .timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return;
      final apps = decoded['apps'];
      if (apps is! Map<String, dynamic>) return;

      final parsed = <String, String>{};
      apps.forEach((key, value) {
        if (value is String && value.trim().isNotEmpty) {
          parsed[key] = value.trim();
        } else if (value is Map<String, dynamic>) {
          final installs = value['installs'];
          if (installs is String && installs.trim().isNotEmpty) {
            parsed[key] = installs.trim();
          }
        }
      });

      if (!mounted || parsed.isEmpty) return;
      setState(() {
        _livePlayStoreInstalls = parsed;
      });
    } catch (_) {
      // Fall back silently to bundled playStoreInstalls values.
    }
  }

  String? _installsFor(ShowcaseProject project) {
    final byId = _livePlayStoreInstalls[project.id];
    if (byId != null && byId.isNotEmpty) return byId;
    final pkg = project.playStorePackageId;
    if (pkg != null) {
      final byPkg = _livePlayStoreInstalls[pkg];
      if (byPkg != null && byPkg.isNotEmpty) return byPkg;
    }
    return project.playStoreInstalls;
  }

  List<ShowcaseProject> get _filteredProjects => showcaseProjects
      .where((p) => p.matchesFilter(_selectedCategory))
      .toList();

  Future<void> _launchExternalUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _openWebApp(ShowcaseProject project) {
    if (project.internalWebRoute != null &&
        project.internalWebRoute!.isNotEmpty) {
      Navigator.of(context).pushNamed(project.internalWebRoute!);
      return;
    }
    if (project.webUrl != null && project.webUrl!.isNotEmpty) {
      _launchExternalUrl(project.webUrl!);
    }
  }

  void _goHome() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacementNamed('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final liveCount =
        showcaseProjects.where((p) => p.isPlayStoreLive).length;
    final webCount = showcaseProjects
        .where((p) => p.platforms.contains('Web'))
        .length;

    return Scaffold(
      backgroundColor: const Color(0xFF060913),
      body: Stack(
        children: [
          // Ambient background radial glows
          const Positioned.fill(
            child: IgnorePointer(
              child: _AmbientBackground(),
            ),
          ),
          SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _TopNavBar(
                              onBackHome: _goHome,
                              onOpenGithub: () =>
                                  _launchExternalUrl(githubLink),
                              onOpenLinkedIn: () =>
                                  _launchExternalUrl(linkedInLink),
                            ),
                            const SizedBox(height: 36),
                            _HeroHeader(
                              totalApps: showcaseProjects.length,
                              livePlayStoreCount: liveCount,
                              webAppsCount: webCount,
                            ),
                            const SizedBox(height: 28),
                            _CategoryFilterBar(
                              selected: _selectedCategory,
                              onSelected: (cat) {
                                setState(() {
                                  _selectedCategory = cat;
                                });
                              },
                            ),
                            const SizedBox(height: 28),
                            _ProjectsGrid(
                              projects: _filteredProjects,
                              installsFor: _installsFor,
                              onOpenPlayStore: (project) =>
                                  _launchExternalUrl(project.playStoreUrl),
                              onOpenWebApp: _openWebApp,
                              onOpenPrivacyPolicy: (url) =>
                                  _launchExternalUrl(url),
                            ),
                            const SizedBox(height: 56),
                            _PageFooter(
                              onBackHome: _goHome,
                              onOpenGithub: () =>
                                  _launchExternalUrl(githubLink),
                              onOpenLinkedIn: () =>
                                  _launchExternalUrl(linkedInLink),
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AmbientBackground extends StatelessWidget {
  const _AmbientBackground();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -180,
          left: -120,
          child: Container(
            width: 520,
            height: 520,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF6366F1).withValues(alpha: 0.16),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 220,
          right: -160,
          child: Container(
            width: 480,
            height: 480,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF38BDF8).withValues(alpha: 0.12),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -160,
          left: 160,
          child: Container(
            width: 460,
            height: 460,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFC084FC).withValues(alpha: 0.10),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TopNavBar extends StatelessWidget {
  const _TopNavBar({
    required this.onBackHome,
    required this.onOpenGithub,
    required this.onOpenLinkedIn,
  });

  final VoidCallback onBackHome;
  final VoidCallback onOpenGithub;
  final VoidCallback onOpenLinkedIn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1728).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF1E293B),
        ),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onBackHome,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.arrow_back_rounded,
                    size: 18,
                    color: Color(0xFF94A3B8),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'sivaprasadnk.dev',
                    style: TextStyle(
                      fontFamily: kRajdhaniFontFamily,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: Colors.white,
                    ),
                  ),
                  const Text(
                    ' / projects',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF38BDF8),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'GitHub',
            onPressed: onOpenGithub,
            icon: const FaIcon(
              FontAwesomeIcons.github,
              size: 18,
              color: Color(0xFFCBD5E1),
            ),
          ),
          IconButton(
            tooltip: 'LinkedIn',
            onPressed: onOpenLinkedIn,
            icon: const FaIcon(
              FontAwesomeIcons.linkedinIn,
              size: 18,
              color: Color(0xFFCBD5E1),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({
    required this.totalApps,
    required this.livePlayStoreCount,
    required this.webAppsCount,
  });

  final int totalApps;
  final int livePlayStoreCount;
  final int webAppsCount;

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 640;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF38BDF8).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
            ),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.rocket_launch_rounded,
                size: 14,
                color: Color(0xFF38BDF8),
              ),
              SizedBox(width: 6),
              Text(
                'SPNK LABS • PUBLISHED APPS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: Color(0xFF38BDF8),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Apps & Projects',
          style: TextStyle(
            fontFamily: kPlayfairDisplayFontFamily,
            fontSize: isCompact ? 34 : 46,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: const Text(
            'A curated showcase of mobile & web apps crafted with Flutter — spanning utilities, media tools, atmospheric weather, and arcade games.',
            style: TextStyle(
              fontSize: 16,
              height: 1.6,
              color: Color(0xFF94A3B8),
            ),
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            _StatChip(
              icon: Icons.apps_rounded,
              label: '$totalApps Featured Apps',
              color: const Color(0xFF818CF8),
            ),
            _StatChip(
              icon: Icons.shop_rounded,
              label: '$livePlayStoreCount Live on Google Play',
              color: const Color(0xFF34D399),
            ),
            _StatChip(
              icon: Icons.language_rounded,
              label: '$webAppsCount Web App',
              color: const Color(0xFF38BDF8),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1728),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFFE2E8F0),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryFilterBar extends StatelessWidget {
  const _CategoryFilterBar({
    required this.selected,
    required this.onSelected,
  });

  final ShowcaseCategory selected;
  final ValueChanged<ShowcaseCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: ShowcaseCategory.values.map((category) {
        final isSelected = category == selected;
        final count = showcaseProjects
            .where((p) => p.matchesFilter(category))
            .length;
        return InkWell(
          onTap: () => onSelected(category),
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF38BDF8).withValues(alpha: 0.18)
                  : const Color(0xFF0E1728),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: isSelected
                    ? const Color(0xFF38BDF8)
                    : const Color(0xFF1E293B),
              ),
            ),
            child: Text(
              '${category.label} ($count)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : const Color(0xFF94A3B8),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _ProjectsGrid extends StatelessWidget {
  const _ProjectsGrid({
    required this.projects,
    required this.installsFor,
    required this.onOpenPlayStore,
    required this.onOpenWebApp,
    required this.onOpenPrivacyPolicy,
  });

  final List<ShowcaseProject> projects;
  final String? Function(ShowcaseProject) installsFor;
  final ValueChanged<ShowcaseProject> onOpenPlayStore;
  final ValueChanged<ShowcaseProject> onOpenWebApp;
  final ValueChanged<String> onOpenPrivacyPolicy;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final int crossAxisCount;
        if (width >= 1060) {
          crossAxisCount = 3;
        } else if (width >= 680) {
          crossAxisCount = 2;
        } else {
          crossAxisCount = 1;
        }

        const spacing = 20.0;
        final itemWidth =
            (width - (crossAxisCount - 1) * spacing) / crossAxisCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: projects.map((project) {
            return SizedBox(
              width: itemWidth,
              child: _ProjectCard(
                project: project,
                playStoreInstalls: installsFor(project),
                onOpenPlayStore: () => onOpenPlayStore(project),
                onOpenWebApp: () => onOpenWebApp(project),
                onOpenPrivacyPolicy: project.privacyPolicyUrl != null
                    ? () => onOpenPrivacyPolicy(project.privacyPolicyUrl!)
                    : null,
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _ProjectCard extends StatefulWidget {
  const _ProjectCard({
    required this.project,
    this.playStoreInstalls,
    required this.onOpenPlayStore,
    required this.onOpenWebApp,
    this.onOpenPrivacyPolicy,
  });

  final ShowcaseProject project;
  final String? playStoreInstalls;
  final VoidCallback onOpenPlayStore;
  final VoidCallback onOpenWebApp;
  final VoidCallback? onOpenPrivacyPolicy;

  @override
  State<_ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends State<_ProjectCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final project = widget.project;
    final hasWebApp =
        (project.webUrl != null && project.webUrl!.isNotEmpty) ||
        (project.internalWebRoute != null &&
            project.internalWebRoute!.isNotEmpty);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -4 : 0, 0),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xFF0E1728),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _hovered
                ? project.accentColor.withValues(alpha: 0.75)
                : const Color(0xFF1E293B),
            width: _hovered ? 1.4 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: _hovered
                  ? project.accentColor.withValues(alpha: 0.16)
                  : Colors.black.withValues(alpha: 0.35),
              blurRadius: _hovered ? 28 : 18,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Icon badge + Platform pills
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        project.accentColor,
                        project.secondaryAccent,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: project.accentColor.withValues(alpha: 0.32),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    project.icon,
                    color: Colors.white,
                    size: 27,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ...project.platforms.map(
                        (platform) => _PlatformBadge(
                          platform: platform,
                          accentColor: project.accentColor,
                        ),
                      ),
                      if (project.isPlayStoreLive &&
                          widget.playStoreInstalls != null &&
                          widget.playStoreInstalls!.isNotEmpty)
                        _DownloadsBadge(
                          installs: widget.playStoreInstalls!,
                        ),
                      if (!project.isPlayStoreLive)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B)
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0xFFF59E0B)
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Text(
                            'Coming Soon',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFBBF24),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Title & tagline
            Text(
              project.name,
              style: const TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              project.tagline,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: project.secondaryAccent,
              ),
            ),
            const SizedBox(height: 12),

            // Description
            Text(
              project.description,
              style: const TextStyle(
                fontSize: 14,
                height: 1.55,
                color: Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 14),

            // Feature highlights
            ...project.highlights.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: project.accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        item,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: Color(0xFFCBD5E1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Tech stack chips
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: project.techStack.map((tech) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF162033),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: const Color(0xFF263449),
                    ),
                  ),
                  child: Text(
                    tech,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // Action buttons
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (project.isPlayStoreLive)
                  ElevatedButton.icon(
                    onPressed: widget.onOpenPlayStore,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: project.accentColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    icon: const FaIcon(
                      FontAwesomeIcons.googlePlay,
                      size: 14,
                    ),
                    label: const Text(
                      'Google Play',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B).withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: const Color(0xFF334155),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 15,
                          color: Color(0xFFFBBF24),
                        ),
                        SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            'Coming Soon on Play Store',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFCBD5E1),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (hasWebApp)
                  OutlinedButton.icon(
                    onPressed: widget.onOpenWebApp,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: project.secondaryAccent.withValues(alpha: 0.7),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 15),
                    label: const Text(
                      'Open Web App',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),

            if (widget.onOpenPrivacyPolicy != null) ...[
              const SizedBox(height: 14),
              const Divider(color: Color(0xFF1E293B), height: 1),
              const SizedBox(height: 10),
              InkWell(
                onTap: widget.onOpenPrivacyPolicy,
                borderRadius: BorderRadius.circular(6),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.privacy_tip_outlined,
                        size: 13,
                        color: Color(0xFF64748B),
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Privacy Policy',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DownloadsBadge extends StatelessWidget {
  const _DownloadsBadge({required this.installs});

  final String installs;

  @override
  Widget build(BuildContext context) {
    const badgeColor = Color(0xFF34D399);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.38),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.download_rounded,
            size: 12,
            color: badgeColor,
          ),
          const SizedBox(width: 4),
          Text(
            '$installs downloads',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: badgeColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlatformBadge extends StatelessWidget {
  const _PlatformBadge({
    required this.platform,
    required this.accentColor,
  });

  final String platform;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final isWeb = platform.toLowerCase() == 'web';
    final badgeColor = isWeb ? const Color(0xFF38BDF8) : accentColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.38),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isWeb ? Icons.language_rounded : Icons.android_rounded,
            size: 12,
            color: badgeColor,
          ),
          const SizedBox(width: 4),
          Text(
            platform,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: badgeColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _PageFooter extends StatelessWidget {
  const _PageFooter({
    required this.onBackHome,
    required this.onOpenGithub,
    required this.onOpenLinkedIn,
  });

  final VoidCallback onBackHome;
  final VoidCallback onOpenGithub;
  final VoidCallback onOpenLinkedIn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1728).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF1E293B)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          const Text(
            'Built with Flutter by Sivaprasad NK',
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF94A3B8),
            ),
          ),
          Wrap(
            spacing: 14,
            children: [
              TextButton(
                onPressed: onBackHome,
                child: const Text(
                  'Portfolio',
                  style: TextStyle(color: Color(0xFF38BDF8)),
                ),
              ),
              TextButton(
                onPressed: onOpenGithub,
                child: const Text(
                  'GitHub',
                  style: TextStyle(color: Color(0xFFCBD5E1)),
                ),
              ),
              TextButton(
                onPressed: onOpenLinkedIn,
                child: const Text(
                  'LinkedIn',
                  style: TextStyle(color: Color(0xFFCBD5E1)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
