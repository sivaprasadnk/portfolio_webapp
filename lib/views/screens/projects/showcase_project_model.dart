import 'package:flutter/material.dart';
import 'package:spnk/utils/string_constants.dart';

enum ShowcaseCategory {
  all('All'),
  android('Android'),
  web('Web'),
  utilities('Utilities'),
  entertainment('Entertainment & Games');

  const ShowcaseCategory(this.label);
  final String label;
}

class ShowcaseProject {
  const ShowcaseProject({
    required this.id,
    required this.name,
    required this.tagline,
    required this.description,
    required this.highlights,
    required this.platforms,
    required this.techStack,
    required this.categories,
    required this.playStoreUrl,
    required this.accentColor,
    required this.secondaryAccent,
    required this.icon,
    this.isPlayStoreLive = true,
    this.playStoreInstalls,
    this.webUrl,
    this.internalWebRoute,
    this.privacyPolicyUrl,
  });

  final String id;
  final String name;
  final String tagline;
  final String description;
  final List<String> highlights;
  final List<String> platforms;
  final List<String> techStack;
  final Set<ShowcaseCategory> categories;
  final String playStoreUrl;
  final bool isPlayStoreLive;
  final String? playStoreInstalls;
  final String? webUrl;
  final String? internalWebRoute;
  final String? privacyPolicyUrl;
  final Color accentColor;
  final Color secondaryAccent;
  final IconData icon;

  String? get playStorePackageId => Uri.tryParse(playStoreUrl)?.queryParameters['id'];

  bool matchesFilter(ShowcaseCategory filter) {
    if (filter == ShowcaseCategory.all) return true;
    return categories.contains(filter);
  }
}

const List<ShowcaseProject> showcaseProjects = [
  ShowcaseProject(
    id: 'moviezapp',
    name: 'MoviezApp',
    tagline: 'Discover trending movies, trailers & watchlists',
    description:
        'A sleek movie discovery companion for browsing trending titles, exploring cast & ratings, and keeping track of what to watch next.',
    highlights: [
      'Trending, popular & top-rated movie discovery',
      'Rich movie details with ratings, genres & trailers',
      'Fast search and curated personal watchlist',
    ],
    platforms: ['Android'],
    techStack: ['Flutter', 'REST API', 'Android'],
    categories: {
      ShowcaseCategory.android,
      ShowcaseCategory.entertainment,
    },
    playStoreUrl: moviezAppPlayStoreLink,
    playStoreInstalls: '500+',
    privacyPolicyUrl: 'https://sivaprasadnk.dev/moviez-app/privacy-policy/',
    accentColor: Color(0xFFF43F5E),
    secondaryAccent: Color(0xFFFB7185),
    icon: Icons.movie_creation_rounded,
  ),
  ShowcaseProject(
    id: 'qr_code_studio',
    name: 'QR Code Studio',
    tagline: 'Cross-platform QR generator & scanner for Android & Web',
    description:
        'Create custom-styled QR codes with smart templates, custom eye shapes, gradients, and scan codes instantly from camera or images.',
    highlights: [
      'Smart templates for URLs, Wi-Fi, UPI, vCard & WhatsApp',
      'Custom module styles, corner eyes, colors & PNG export',
      'Live camera & image scanner with local history',
    ],
    platforms: ['Android', 'Web'],
    techStack: ['Flutter', 'Android', 'Web'],
    categories: {
      ShowcaseCategory.android,
      ShowcaseCategory.web,
      ShowcaseCategory.utilities,
    },
    playStoreUrl: qrCodePlayStoreLink,
    playStoreInstalls: '5+',
    webUrl: qrCodeToolLink,
    internalWebRoute: '/qrcode',
    privacyPolicyUrl: 'https://sivaprasadnk.dev/qrcode/privacy-policy',
    accentColor: Color(0xFF6366F1),
    secondaryAccent: Color(0xFF38BDF8),
    icon: Icons.qr_code_2_rounded,
  ),
  ShowcaseProject(
    id: 'sp_video_downloader',
    name: 'SP Video Downloader',
    tagline: 'Fast, lightweight universal video & media saver',
    description:
        'Save videos quickly in multiple resolutions with a clean, distraction-free interface and built-in download management.',
    highlights: [
      'Multi-format & resolution video saving',
      'Built-in download queue with progress tracking',
      'One-tap share & local gallery management',
    ],
    platforms: ['Android'],
    techStack: ['Flutter', 'Android', 'Media Engine'],
    categories: {
      ShowcaseCategory.android,
      ShowcaseCategory.utilities,
    },
    playStoreUrl: spVideoDownloaderPlayStoreLink,
    playStoreInstalls: '10+',
    privacyPolicyUrl: 'https://sivaprasadnk.dev/sp-video-saver/privacy-policy/',
    accentColor: Color(0xFF10B981),
    secondaryAccent: Color(0xFF34D399),
    icon: Icons.download_for_offline_rounded,
  ),
  ShowcaseProject(
    id: 'pdf_studio',
    name: 'PDF Studio',
    tagline: 'Create, convert & organize PDF documents on the go',
    description:
        'Turn images and documents into crisp, shareable PDF files right from your phone with simple page ordering and export tools.',
    highlights: [
      'Convert gallery & camera images to PDF in seconds',
      'Clean document preview, rename & sharing workflow',
      'Offline-first processing with zero cloud lock-in',
    ],
    platforms: ['Android'],
    techStack: ['Flutter', 'PDF Engine', 'Android'],
    categories: {
      ShowcaseCategory.android,
      ShowcaseCategory.utilities,
    },
    playStoreUrl: pdfCreatorPlayStoreLink,
    playStoreInstalls: '100+',
    privacyPolicyUrl: 'https://sivaprasadnk.dev/pdf-creator/privacy-policy/',
    accentColor: Color(0xFFF59E0B),
    secondaryAccent: Color(0xFFFBBF24),
    icon: Icons.picture_as_pdf_rounded,
  ),
  ShowcaseProject(
    id: 'starry_weather',
    name: 'Starry Weather',
    tagline: 'Atmospheric forecasts with live sky visuals & widgets',
    description:
        'A serene, starry-sky weather app delivering real-time local conditions, hourly & weekly forecasts, and Android home screen widgets.',
    highlights: [
      'Real-time GPS weather with hourly & multi-day outlooks',
      'Dynamic celestial UI tailored to day & night skies',
      'Native Android home screen widget support',
    ],
    platforms: ['Android'],
    techStack: ['Flutter', 'Geolocator', 'Home Widget'],
    categories: {
      ShowcaseCategory.android,
      ShowcaseCategory.utilities,
    },
    playStoreUrl: starryWeatherPlayStoreLink,
    playStoreInstalls: '1+',
    privacyPolicyUrl: 'https://sivaprasadnk.dev/starry-weather/privacy-policy/',
    accentColor: Color(0xFF38BDF8),
    secondaryAccent: Color(0xFF818CF8),
    icon: Icons.nights_stay_rounded,
  ),
  ShowcaseProject(
    id: 'feed_the_monster',
    name: 'Feed the Monster',
    tagline: 'Playful arcade game packed with sound & charm',
    description:
        'An upbeat, tactile arcade experience where you keep a hungry little monster happy with quick reflexes, combos, and lively audio feedback.',
    highlights: [
      'Responsive arcade gameplay built for quick sessions',
      'Custom sound effects & playful monster animations',
      'Smooth 60fps Flutter rendering on Android devices',
    ],
    platforms: ['Android'],
    techStack: ['Flutter', 'Arcade Game', 'Audio'],
    categories: {
      ShowcaseCategory.android,
      ShowcaseCategory.entertainment,
    },
    playStoreUrl: feedTheMonsterPlayStoreLink,
    isPlayStoreLive: false,
    privacyPolicyUrl:
        'https://sivaprasadnk.dev/feed-the-monster/privacy-policy/',
    accentColor: Color(0xFFC084FC),
    secondaryAccent: Color(0xFFE879F9),
    icon: Icons.sports_esports_rounded,
  ),
];
