import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qr_code_studio_mobile/models/qr_studio_models.dart';
import 'package:qr_code_studio_mobile/widgets/dynamic_background.dart';

class QrThemeSettingsScreen extends StatelessWidget {
  const QrThemeSettingsScreen({
    super.key,
    required this.prefsListenable,
    required this.onUpdatePrefs,
  });

  final ValueListenable<QrStudioPreferences> prefsListenable;
  final ValueChanged<QrStudioPreferences> onUpdatePrefs;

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
            key: const ValueKey('theme_settings_screen'),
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
                      Icons.palette_rounded,
                      size: 20,
                      color: accent,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Theme & Settings',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: primaryText,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                IconButton(
                  key: const ValueKey('reset_theme_settings_btn'),
                  tooltip: 'Reset to Default Theme',
                  onPressed: () {
                    const defaultPrefs = QrStudioPreferences();
                    const defaultTheme = QrStudioTheme(defaultPrefs);
                    onUpdatePrefs(defaultPrefs);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        defaultTheme.buildSnackBar(
                          'Reset theme & settings to defaults',
                          icon: Icons.restart_alt_rounded,
                        ),
                      );
                  },
                  icon: Icon(
                    Icons.restart_alt_rounded,
                    size: 21,
                    color: primaryText.withValues(alpha: 0.78),
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Appearance Mode (Dark / Light)
                        _SettingsCard(
                          theme: theme,
                          title: 'APPEARANCE MODE',
                          icon: isDark
                              ? Icons.dark_mode_rounded
                              : Icons.light_mode_rounded,
                          child: Row(
                            children: [
                              Expanded(
                                child: _AppearanceModeButton(
                                  key: const ValueKey('settings_mode_dark'),
                                  label: 'Dark Studio',
                                  icon: Icons.dark_mode_rounded,
                                  selected: isDark,
                                  accent: accent,
                                  primaryText: primaryText,
                                  borderColor: theme.cardBorder,
                                  isDark: isDark,
                                  onTap: () => onUpdatePrefs(
                                    prefs.copyWith(isDark: true),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _AppearanceModeButton(
                                  key: const ValueKey('settings_mode_light'),
                                  label: 'Clean Light',
                                  icon: Icons.light_mode_rounded,
                                  selected: !isDark,
                                  accent: accent,
                                  primaryText: primaryText,
                                  borderColor: theme.cardBorder,
                                  isDark: isDark,
                                  onTap: () => onUpdatePrefs(
                                    prefs.copyWith(isDark: false),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 2. Visual UI Style (Glass / Bento / Cyber)
                        _SettingsCard(
                          theme: theme,
                          title: 'UI VISUAL STYLE',
                          icon: Icons.auto_awesome_rounded,
                          child: Row(
                            children: AppVisualStyle.values.map((style) {
                              final isSelected = prefs.visualStyle == style;
                              return Expanded(
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    right: style != AppVisualStyle.values.last
                                        ? 8
                                        : 0,
                                  ),
                                  child: InkWell(
                                    key: ValueKey(
                                      'settings_visual_style_${style.name}',
                                    ),
                                    onTap: () => onUpdatePrefs(
                                      prefs.copyWith(visualStyle: style),
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 11,
                                        horizontal: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? accent.withValues(
                                                alpha: isDark ? 0.22 : 0.14,
                                              )
                                            : primaryText.withValues(
                                                alpha: isDark ? 0.04 : 0.03,
                                              ),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isSelected
                                              ? accent
                                              : theme.cardBorder,
                                          width: isSelected ? 1.4 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            style.icon,
                                            size: 16,
                                            color: isSelected
                                                ? accent
                                                : primaryText.withValues(
                                                    alpha: 0.65,
                                                  ),
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              style.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: isSelected
                                                    ? FontWeight.bold
                                                    : FontWeight.w600,
                                                color: isSelected
                                                    ? (isDark
                                                        ? Colors.white
                                                        : accent)
                                                    : primaryText.withValues(
                                                        alpha: 0.78,
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 3. Dynamic Backgrounds
                        _SettingsCard(
                          theme: theme,
                          title: 'DYNAMIC BACKGROUND',
                          icon: Icons.wallpaper_rounded,
                          child: GridView.count(
                            crossAxisCount: 2,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 2.9,
                            children: DynamicBackgroundStyle.values.map((bg) {
                              final selected = prefs.bgStyle == bg;
                              return InkWell(
                                key: ValueKey('settings_bg_style_${bg.name}'),
                                onTap: () => onUpdatePrefs(
                                  prefs.copyWith(bgStyle: bg),
                                ),
                                borderRadius: BorderRadius.circular(12),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? accent.withValues(
                                            alpha: isDark ? 0.20 : 0.14,
                                          )
                                        : primaryText.withValues(
                                            alpha: isDark ? 0.04 : 0.03,
                                          ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color:
                                          selected ? accent : theme.cardBorder,
                                      width: selected ? 1.4 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        bg.icon,
                                        size: 17,
                                        color: selected
                                            ? accent
                                            : primaryText.withValues(
                                                alpha: 0.65,
                                              ),
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          bg.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: selected
                                                ? FontWeight.bold
                                                : FontWeight.w600,
                                            color: selected
                                                ? (isDark
                                                    ? Colors.white
                                                    : accent)
                                                : primaryText.withValues(
                                                    alpha: 0.8,
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 4. Background Color Mood
                        _SettingsCard(
                          theme: theme,
                          title: 'BACKGROUND COLOR MOOD',
                          icon: Icons.color_lens_outlined,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: BackgroundPalette.values.map((palette) {
                              final selected = prefs.bgPalette == palette;
                              return InkWell(
                                key: ValueKey(
                                  'settings_bg_palette_${palette.name}',
                                ),
                                onTap: () => onUpdatePrefs(
                                  prefs.copyWith(bgPalette: palette),
                                ),
                                borderRadius: BorderRadius.circular(999),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 7,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? palette.primaryGlow
                                            .withValues(alpha: 0.18)
                                        : primaryText.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: selected
                                          ? palette.primaryGlow
                                          : theme.cardBorder,
                                      width: selected ? 1.4 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 13,
                                        height: 13,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: LinearGradient(
                                            colors: [
                                              palette.primaryGlow,
                                              palette.secondaryGlow,
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        palette.label,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: selected
                                              ? FontWeight.bold
                                              : FontWeight.w600,
                                          color: primaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 5. Scanner Preferences
                        _SettingsCard(
                          theme: theme,
                          title: 'SCANNER SETTINGS',
                          icon: Icons.qr_code_scanner_rounded,
                          child: Column(
                            children: [
                              _SettingsSwitchTile(
                                switchKey: const ValueKey(
                                  'settings_scan_all_barcodes',
                                ),
                                icon: Icons.view_week_rounded,
                                title: 'Scan All Barcode Formats',
                                subtitle:
                                    'Detect EAN, UPC, Code 128, PDF417 & Aztec alongside QR codes',
                                value: prefs.scanAllBarcodes,
                                accent: accent,
                                primaryText: primaryText,
                                onChanged: (val) => onUpdatePrefs(
                                  prefs.copyWith(scanAllBarcodes: val),
                                ),
                              ),
                              Divider(color: theme.cardBorder, height: 16),
                              _SettingsSwitchTile(
                                switchKey: const ValueKey(
                                  'settings_haptic_on_scan',
                                ),
                                icon: Icons.vibration_rounded,
                                title: 'Haptic Feedback on Scan',
                                subtitle:
                                    'Vibrate gently when a code is detected',
                                value: prefs.hapticOnScan,
                                accent: accent,
                                primaryText: primaryText,
                                onChanged: (val) => onUpdatePrefs(
                                  prefs.copyWith(hapticOnScan: val),
                                ),
                              ),
                              Divider(color: theme.cardBorder, height: 16),
                              _SettingsSwitchTile(
                                switchKey: const ValueKey(
                                  'settings_auto_copy_on_scan',
                                ),
                                icon: Icons.copy_all_rounded,
                                title: 'Auto-Copy Scanned Code',
                                subtitle:
                                    'Automatically copy decoded text to clipboard',
                                value: prefs.autoCopyOnScan,
                                accent: accent,
                                primaryText: primaryText,
                                onChanged: (val) => onUpdatePrefs(
                                  prefs.copyWith(autoCopyOnScan: val),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.theme,
    required this.title,
    required this.icon,
    required this.child,
  });

  final QrStudioTheme theme;
  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardSurface,
        borderRadius: BorderRadius.circular(theme.cardRadius),
        border: Border.all(color: theme.cardBorder, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: theme.accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: theme.primaryText.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _AppearanceModeButton extends StatelessWidget {
  const _AppearanceModeButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.primaryText,
    required this.borderColor,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final Color primaryText;
  final Color borderColor;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: isDark ? 0.22 : 0.14)
              : primaryText.withValues(alpha: isDark ? 0.04 : 0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? accent : borderColor,
            width: selected ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected
                  ? const Color(0xFFF59E0B)
                  : primaryText.withValues(alpha: 0.65),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                  color: selected
                      ? (isDark ? Colors.white : accent)
                      : primaryText.withValues(alpha: 0.8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  const _SettingsSwitchTile({
    required this.switchKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.accent,
    required this.primaryText,
    required this.onChanged,
  });

  final Key switchKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final Color accent;
  final Color primaryText;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: switchKey,
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 17, color: accent),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: primaryText,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: primaryText.withValues(alpha: 0.62),
                    ),
                  ),
                ],
              ),
            ),
            Switch.adaptive(
              value: value,
              activeThumbColor: accent,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}
