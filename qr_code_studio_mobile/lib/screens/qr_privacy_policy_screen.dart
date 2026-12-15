import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_code_studio_mobile/models/qr_studio_models.dart';
import 'package:qr_code_studio_mobile/widgets/dynamic_background.dart';

class QrPrivacyPolicyScreen extends StatelessWidget {
  const QrPrivacyPolicyScreen({
    super.key,
    required this.prefsListenable,
  });

  final ValueListenable<QrStudioPreferences> prefsListenable;

  static const String _contactEmail = 'sivaprasadnk123@gmail.com';
  static const String _policyReferenceUrl =
      'https://sivaprasadnk.dev/qrcode/privacy-policy';

  void _copyToClipboard(
    BuildContext context,
    QrStudioTheme theme, {
    required String value,
    required String label,
  }) {
    Clipboard.setData(ClipboardData(text: value));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        theme.buildSnackBar(
          '$label copied to clipboard',
          icon: Icons.copy_rounded,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<QrStudioPreferences>(
      valueListenable: prefsListenable,
      builder: (context, prefs, _) {
        final theme = QrStudioTheme(prefs);
        final isDark = theme.isDark;
        final accent = theme.accent;
        final primaryText = theme.primaryText;

        return DynamicAppBackground(
          bgStyle: prefs.bgStyle,
          isDark: isDark,
          scaffoldBg: theme.scaffoldBg,
          accent: accent,
          secondaryAccent: theme.secondaryAccent,
          child: Scaffold(
            key: const ValueKey('privacy_policy_screen'),
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              centerTitle: true,
              iconTheme: IconThemeData(color: primaryText),
              title: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.privacy_tip_rounded,
                      size: 20,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Privacy Policy',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: primaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: SelectionArea(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Hero / Overview Card
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: theme.cardSurface,
                              borderRadius:
                                  BorderRadius.circular(theme.cardRadius),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.42),
                                width: 1.2,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accent.withValues(
                                      alpha: isDark ? 0.16 : 0.11,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: accent.withValues(alpha: 0.38),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.shield_outlined,
                                        size: 13.5,
                                        color: accent,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          '100% ON-DEVICE • NO CLOUD TRACKING',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.6,
                                            color: accent,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Privacy Policy for QR Code Studio',
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.bold,
                                    height: 1.2,
                                    color: primaryText,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Last updated: November 2, 2026',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: primaryText.withValues(alpha: 0.62),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'This Privacy Policy describes Our policies and procedures on the collection, use, and disclosure of Your information when You use the QR Code Studio application (the "Application" or "Service") and tells You about Your privacy rights and how the law protects You.\n\n'
                                  'QR Code Studio is a QR code generator, customizer, and scanner utility application developed and published by Sivaprasad NK. We respect Your privacy and are committed to protecting it. By using the Application, You agree to the practices described in this Privacy Policy.',
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.48,
                                    color: primaryText.withValues(alpha: 0.86),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          _PolicySectionCard(
                            theme: theme,
                            icon: Icons.menu_book_rounded,
                            title: '1. INTERPRETATION & DEFINITIONS',
                            bullets: const [
                              _PolicyBullet(
                                label: 'Application',
                                body:
                                    'Refers to QR Code Studio (dev.sivaprasadnk.qr_code_studio_mobile), the QR code generator and scanner software program provided by the Developer.',
                              ),
                              _PolicyBullet(
                                label: 'Developer / We / Us / Our',
                                body:
                                    'Refers to Sivaprasad NK, Kerala, India.',
                              ),
                              _PolicyBullet(
                                label: 'Device',
                                body:
                                    'Means any device that can access the Service such as a smartphone, digital tablet, or computer.',
                              ),
                              _PolicyBullet(
                                label: 'Personal Data',
                                body:
                                    'Any information that relates to an identified or identifiable individual.',
                              ),
                              _PolicyBullet(
                                label: 'Usage Data',
                                body:
                                    'Diagnostic or crash data collected automatically by standard platform services when using the Application.',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          _PolicySectionCard(
                            theme: theme,
                            icon: Icons.phonelink_lock_rounded,
                            title: '2. COLLECTING & USING YOUR DATA',
                            bullets: const [
                              _PolicyBullet(
                                label: 'No Personal Data Collected',
                                body:
                                    'QR Code Studio does not require You to create an account and does not collect, store, sell, or share any personally identifiable information (such as Your name, phone number, email address, contacts, or precise GPS location) on external servers.',
                              ),
                              _PolicyBullet(
                                label: '100% On-Device QR Generation & Scanning',
                                body:
                                    'All QR codes You generate (including text, URLs, Wi-Fi, UPI, contacts, custom patterns, corner eye styles, and color palettes) and all QR codes You scan (via live camera or uploaded images) are processed 100% locally on Your Device. None of the text, links, or images You enter or scan are ever uploaded or transmitted to any external server.',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          _PolicySectionCard(
                            theme: theme,
                            icon: Icons.verified_user_outlined,
                            title: '3. DEVICE PERMISSIONS USED',
                            intro:
                                'To function reliably as a QR code generator and scanner utility, QR Code Studio may request the following standard Android/iOS permissions:',
                            bullets: const [
                              _PolicyBullet(
                                label:
                                    'Camera (android.permission.CAMERA / NSCameraUsageDescription)',
                                body:
                                    'Used strictly to scan QR codes and barcodes in real time through the in-app camera viewfinder and to control the camera torch/flashlight during scanning. Camera frames are analyzed locally in memory and are never recorded, stored, or transmitted.',
                              ),
                              _PolicyBullet(
                                label: 'Photo Library / Media Storage',
                                body:
                                    'Used only when You explicitly tap Save to Gallery to save a generated PNG QR image to Your Device, or when You tap Upload Image to decode a QR code from an image You select.',
                              ),
                            ],
                            footer:
                                'None of these permissions are used to collect personal information or track Your behavior.',
                          ),
                          const SizedBox(height: 12),

                          _PolicySectionCard(
                            theme: theme,
                            icon: Icons.analytics_outlined,
                            title: '4. DIAGNOSTIC & USAGE DATA',
                            intro:
                                'When You access the Application installed via Google Play, standard platform services (such as Google Play Services) may automatically collect basic, anonymized diagnostic and crash logs (such as device model, operating system version, and crash stack traces) solely to help Us fix bugs and improve app stability.',
                          ),
                          const SizedBox(height: 12),

                          _PolicySectionCard(
                            theme: theme,
                            icon: Icons.checklist_rounded,
                            title: '5. USE OF INFORMATION',
                            intro:
                                'Any locally stored preferences, local QR history, or anonymized diagnostic logs are used strictly for:',
                            bullets: const [
                              _PolicyBullet(
                                label: 'Providing & Maintaining the Service',
                                body:
                                    'Generating high-resolution custom QR codes, saving PNG files to Your gallery, maintaining Your optional local history/favorites on Your Device, and decoding QR codes via camera or image selection.',
                              ),
                              _PolicyBullet(
                                label: 'Improving Stability & Performance',
                                body:
                                    'Identifying and resolving crashes, camera compatibility issues, or layout problems across Android and iOS versions.',
                              ),
                              _PolicyBullet(
                                label: 'Responding to Support Requests',
                                body:
                                    'If You contact Us directly via email, We use Your email address only to reply to Your inquiry.',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          _PolicySectionCard(
                            theme: theme,
                            icon: Icons.block_rounded,
                            title: '6. DATA SHARING, RETENTION & DELETION',
                            bullets: const [
                              _PolicyBullet(
                                label: 'No Third-Party Sharing or Ads',
                                body:
                                    'We do not sell, trade, rent, or share Your personal data with third parties or advertisers. The Application contains no third-party advertising SDKs and no user-tracking SDKs. We may disclose information only if required by law.',
                              ),
                              _PolicyBullet(
                                label: 'Full Local Control & Deletion',
                                body:
                                    'Because QR Code Studio does not maintain cloud accounts or remote databases, no personal data or QR history is retained on Our servers. Any local QR history items can be deleted directly inside the History tab, and any saved QR images remain in Your Device gallery under Your full control or can be removed by uninstalling the Application.',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          _PolicySectionCard(
                            theme: theme,
                            icon: Icons.lock_outline_rounded,
                            title: '7. SECURITY & CHILDREN\'S PRIVACY',
                            bullets: const [
                              _PolicyBullet(
                                label: 'Sandboxed On-Device Security',
                                body:
                                    'Since all QR encoding, decoding, and preference storage happen locally within the operating system\'s application sandbox on Your Device, unauthorized external access to Your QR content is prevented by design.',
                              ),
                              _PolicyBullet(
                                label: 'Children\'s Privacy',
                                body:
                                    'Our Service is a general-audience utility application and does not knowingly collect personally identifiable information from anyone, including children under the age of 13.',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          _PolicySectionCard(
                            theme: theme,
                            icon: Icons.link_rounded,
                            title: '8. EXTERNAL LINKS & POLICY UPDATES',
                            bullets: const [
                              _PolicyBullet(
                                label: 'External Links in Scanned QR Codes',
                                body:
                                    'When You scan a QR code containing a web URL and explicitly tap Open URL, the link opens at Your direction. We advise You to review the URL and Privacy Policy of any third-party website You choose to visit.',
                              ),
                              _PolicyBullet(
                                label: 'Changes to This Privacy Policy',
                                body:
                                    'We may update Our Privacy Policy from time to time. Changes are reflected in the "Last updated" date at the top of this screen.',
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // Contact Us Card (In-App Copyable Details — No Browser Launch)
                          _PolicySectionCard(
                            theme: theme,
                            icon: Icons.mail_outline_rounded,
                            title: '9. CONTACT US',
                            intro:
                                'If You have any questions or suggestions about this Privacy Policy or QR Code Studio, You can reach out using the details below:',
                            customChild: Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _CopyableContactTile(
                                    tileKey: const ValueKey(
                                      'privacy_copy_email_tile',
                                    ),
                                    theme: theme,
                                    icon: Icons.alternate_email_rounded,
                                    label: 'Developer Email',
                                    value: _contactEmail,
                                    onCopy: () => _copyToClipboard(
                                      context,
                                      theme,
                                      value: _contactEmail,
                                      label: 'Email address',
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _CopyableContactTile(
                                    tileKey: const ValueKey(
                                      'privacy_copy_url_tile',
                                    ),
                                    theme: theme,
                                    icon: Icons.policy_outlined,
                                    label: 'Web Policy Reference',
                                    value: _policyReferenceUrl,
                                    onCopy: () => _copyToClipboard(
                                      context,
                                      theme,
                                      value: _policyReferenceUrl,
                                      label: 'Policy URL',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          Center(
                            child: Text(
                              '© 2026 QR Code Studio • Developed by Sivaprasad NK',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: primaryText.withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PolicyBullet {
  const _PolicyBullet({
    required this.label,
    required this.body,
  });

  final String label;
  final String body;
}

class _PolicySectionCard extends StatelessWidget {
  const _PolicySectionCard({
    required this.theme,
    required this.icon,
    required this.title,
    this.intro,
    this.bullets = const [],
    this.footer,
    this.customChild,
  });

  final QrStudioTheme theme;
  final IconData icon;
  final String title;
  final String? intro;
  final List<_PolicyBullet> bullets;
  final String? footer;
  final Widget? customChild;

  @override
  Widget build(BuildContext context) {
    final primaryText = theme.primaryText;
    final accent = theme.accent;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(theme.cardRadius),
        border: Border.all(color: theme.cardBorder, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: primaryText.withValues(alpha: 0.72),
                  ),
                ),
              ),
            ],
          ),
          if (intro != null) ...[
            const SizedBox(height: 10),
            Text(
              intro!,
              style: TextStyle(
                fontSize: 13.8,
                height: 1.46,
                color: primaryText.withValues(alpha: 0.86),
              ),
            ),
          ],
          if (bullets.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (int i = 0; i < bullets.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontFamily: 'Rajdhani',
                          fontSize: 13.8,
                          height: 1.45,
                          color: primaryText.withValues(alpha: 0.85),
                        ),
                        children: [
                          TextSpan(
                            text: '${bullets[i].label}: ',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: primaryText,
                            ),
                          ),
                          TextSpan(text: bullets[i].body),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
          if (footer != null) ...[
            const SizedBox(height: 10),
            Text(
              footer!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: accent,
              ),
            ),
          ],
          ?customChild,
        ],
      ),
    );
  }
}

class _CopyableContactTile extends StatelessWidget {
  const _CopyableContactTile({
    required this.tileKey,
    required this.theme,
    required this.icon,
    required this.label,
    required this.value,
    required this.onCopy,
  });

  final Key tileKey;
  final QrStudioTheme theme;
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final accent = theme.accent;
    final primaryText = theme.primaryText;

    return InkWell(
      key: tileKey,
      onTap: onCopy,
      borderRadius: BorderRadius.circular(theme.buttonRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: primaryText.withValues(alpha: theme.isDark ? 0.04 : 0.03),
          borderRadius: BorderRadius.circular(theme.buttonRadius),
          border: Border.all(color: theme.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 16, color: accent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: primaryText.withValues(alpha: 0.62),
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: primaryText,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.copy_rounded,
              size: 16,
              color: accent,
            ),
          ],
        ),
      ),
    );
  }
}
