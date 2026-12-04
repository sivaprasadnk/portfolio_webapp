import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:irctc_booking_mobile/domain/models/irctc_models.dart';
import 'package:url_launcher/url_launcher.dart';

class IrctcAutofillHandoffCard extends StatelessWidget {
  const IrctcAutofillHandoffCard({
    super.key,
    required this.handoff,
  });

  final IrctcAutofillHandoffPayload handoff;

  Future<void> _launchExternalUrl(BuildContext context, String urlStr) async {
    final uri = Uri.parse(urlStr);
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not launch $urlStr')),
      );
    }
  }

  Future<void> _copyScriptAndLaunchIrctc(BuildContext context) async {
    await Clipboard.setData(
      ClipboardData(text: handoff.angularAutofillScript),
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Copied MCP Autofill Script to clipboard! Launching official irctc.co.in...',
          ),
          duration: Duration(seconds: 4),
        ),
      );
      await _launchExternalUrl(context, handoff.officialIrctcUrl);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final draft = handoff.draft;

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF3B82F6),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'REAL IRCTC HANDOFF • ${handoff.handoffId}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${draft.trainNumber} — ${draft.trainName}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFF59E0B).withValues(alpha: 0.5),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.security, size: 18, color: Color(0xFFF59E0B)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Assisted Autofill Mode: Route, class, quota & passenger master list fields are mapped automatically. You complete IRCTC Login, CAPTCHA, and official payment manually.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Mapped Official IRCTC Angular (nget) Fields:',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 6),
          ...handoff.domFieldMappings.map((m) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 15,
                    color: Color(0xFF10B981),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurface,
                        ),
                        children: [
                          TextSpan(
                            text: '${m['step']}: ',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          TextSpan(
                            text: '${m['value']} ',
                            style: const TextStyle(
                              color: Color(0xFF3B82F6),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          TextSpan(
                            text: '(${m['selector']})',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => _copyScriptAndLaunchIrctc(context),
                icon: const Icon(Icons.open_in_new, size: 17),
                label: const Text(
                  'Open Official IRCTC + Copy Autofill',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () =>
                    _launchExternalUrl(context, handoff.confirmTktDeepLinkUrl),
                icon: const Icon(Icons.train_outlined, size: 17),
                label: const Text('Open Pre-Filled Route (ConfirmTkt)'),
              ),
              OutlinedButton.icon(
                onPressed: () =>
                    _launchExternalUrl(context, handoff.ixigoDeepLinkUrl),
                icon: const Icon(Icons.flight_takeoff, size: 16),
                label: const Text('Open Route on Ixigo'),
              ),
              TextButton.icon(
                onPressed: () => _showAutofillScriptDialog(context),
                icon: const Icon(Icons.code, size: 16),
                label: const Text('Inspect Autofill JS'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showAutofillScriptDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.code, color: Color(0xFF3B82F6)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'IRCTC Angular (nget) Autofill Script',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Generated by MCP tool `prepare_irctc_autofill_handoff`. Paste in DevTools Console on irctc.co.in/nget to auto-populate route & passenger forms up to CAPTCHA/payment:',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    handoff.angularAutofillScript,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: Color(0xFF86EFAC),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(
                ClipboardData(text: handoff.angularAutofillScript),
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Copied IRCTC Autofill Script to clipboard!'),
                ),
              );
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy Script'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}
