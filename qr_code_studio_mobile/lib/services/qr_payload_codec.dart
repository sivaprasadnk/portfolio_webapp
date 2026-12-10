import 'package:qr_code_studio_mobile/models/qr_studio_models.dart';

/// Pure encoders for structured QR templates and smart decoders for scanned QR/Barcodes.
class QrPayloadCodec {
  const QrPayloadCodec._();

  // ---------------------------------------------------------------------------
  // Structured QR Template Builders
  // ---------------------------------------------------------------------------

  static String escapeWifiField(String raw) {
    return raw
        .replaceAll(r'\', r'\\')
        .replaceAll(';', r'\;')
        .replaceAll(',', r'\,')
        .replaceAll(':', r'\:')
        .replaceAll('"', r'\"');
  }

  static String buildWifiPayload({
    required String ssid,
    String password = '',
    String security = 'WPA',
    bool hidden = false,
  }) {
    final cleanSsid = ssid.trim();
    if (cleanSsid.isEmpty) return '';
    final auth = security.trim().toUpperCase();
    final effectiveAuth =
        (auth == 'NONE' || auth == 'NOPASS' || password.isEmpty && auth == 'NOPASS')
            ? 'nopass'
            : auth;
    final buf = StringBuffer('WIFI:T:$effectiveAuth;S:${escapeWifiField(cleanSsid)};');
    if (effectiveAuth != 'nopass' && password.isNotEmpty) {
      buf.write('P:${escapeWifiField(password)};');
    }
    if (hidden) {
      buf.write('H:true;');
    }
    buf.write(';');
    return buf.toString();
  }

  static String buildUpiPayload({
    required String upiId,
    String payeeName = '',
    String amount = '',
    String note = '',
  }) {
    final pa = upiId.trim();
    if (pa.isEmpty) return '';
    final params = <String, String>{'pa': pa};
    if (payeeName.trim().isNotEmpty) {
      params['pn'] = payeeName.trim();
    }
    final cleanAmt = amount.trim();
    if (cleanAmt.isNotEmpty) {
      final parsed = double.tryParse(cleanAmt);
      if (parsed != null && parsed > 0) {
        params['am'] = parsed.toStringAsFixed(2);
      } else {
        params['am'] = cleanAmt;
      }
    }
    params['cu'] = 'INR';
    if (note.trim().isNotEmpty) {
      params['tn'] = note.trim();
    }

    final query = params.entries
        .map(
          (e) =>
              '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
        )
        .join('&');
    return 'upi://pay?$query';
  }

  static String buildVCardPayload({
    required String fullName,
    String phone = '',
    String email = '',
    String organization = '',
    String title = '',
    String website = '',
  }) {
    final name = fullName.trim();
    if (name.isEmpty && phone.trim().isEmpty && email.trim().isEmpty) {
      return '';
    }
    final lines = <String>[
      'BEGIN:VCARD',
      'VERSION:3.0',
      if (name.isNotEmpty) 'FN:$name',
      if (name.isNotEmpty) 'N:$name;;;;',
      if (organization.trim().isNotEmpty) 'ORG:${organization.trim()}',
      if (title.trim().isNotEmpty) 'TITLE:${title.trim()}',
      if (phone.trim().isNotEmpty) 'TEL;TYPE=CELL:${phone.trim()}',
      if (email.trim().isNotEmpty) 'EMAIL:${email.trim()}',
      if (website.trim().isNotEmpty) 'URL:${website.trim()}',
      'END:VCARD',
    ];
    return lines.join('\n');
  }

  static String buildWhatsAppPayload({
    required String phone,
    String message = '',
  }) {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    final msg = message.trim();
    if (msg.isEmpty) return 'https://wa.me/$digits';
    return 'https://wa.me/$digits?text=${Uri.encodeQueryComponent(msg)}';
  }

  static String buildEmailPayload({
    required String email,
    String subject = '',
    String body = '',
  }) {
    final to = email.trim();
    if (to.isEmpty) return '';
    final queryParts = <String>[];
    if (subject.trim().isNotEmpty) {
      queryParts.add('subject=${Uri.encodeComponent(subject.trim())}');
    }
    if (body.trim().isNotEmpty) {
      queryParts.add('body=${Uri.encodeComponent(body.trim())}');
    }
    if (queryParts.isEmpty) return 'mailto:$to';
    return 'mailto:$to?${queryParts.join('&')}';
  }

  static String buildPhonePayload(String phone) {
    final cleaned = phone.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return '';
    return 'tel:$cleaned';
  }

  static String buildSmsPayload({
    required String phone,
    String message = '',
  }) {
    final cleaned = phone.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return '';
    final msg = message.trim();
    if (msg.isEmpty) return 'SMSTO:$cleaned';
    return 'SMSTO:$cleaned:$msg';
  }

  static String buildLocationPayload({
    required String latitude,
    required String longitude,
    String label = '',
  }) {
    final lat = latitude.trim();
    final lng = longitude.trim();
    if (lat.isEmpty || lng.isEmpty) return '';
    final cleanLabel = label.trim();
    if (cleanLabel.isEmpty) return 'geo:$lat,$lng';
    return 'geo:$lat,$lng?q=$lat,$lng(${Uri.encodeComponent(cleanLabel)})';
  }

  // ---------------------------------------------------------------------------
  // Smart Scanned QR / Barcode Parser
  // ---------------------------------------------------------------------------

  static ParsedQrContent parse(
    String rawValue, {
    bool isNonQrBarcode = false,
    String formatLabel = 'QR Code',
  }) {
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) {
      return const ParsedQrContent(
        kind: QrDetectedKind.text,
        raw: '',
        summaryTitle: 'Empty',
      );
    }

    // 1. Wi-Fi QR: WIFI:T:WPA;S:MyNet;P:secret;;
    if (trimmed.toUpperCase().startsWith('WIFI:')) {
      return _parseWifi(trimmed);
    }

    // 2. UPI Payment QR: upi://pay?pa=...&pn=...&am=...
    if (trimmed.toLowerCase().startsWith('upi://')) {
      return _parseUpi(trimmed);
    }

    // 3. Contact vCard / MECARD
    if (trimmed.toUpperCase().startsWith('BEGIN:VCARD') ||
        trimmed.toUpperCase().startsWith('MECARD:')) {
      return _parseContact(trimmed);
    }

    // 4. WhatsApp deep link / wa.me
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('whatsapp://') ||
        lower.startsWith('https://wa.me/') ||
        lower.startsWith('http://wa.me/') ||
        lower.contains('api.whatsapp.com/send')) {
      return _parseWhatsApp(trimmed);
    }

    // 5. Email (mailto: or MATMSG:)
    if (lower.startsWith('mailto:') ||
        trimmed.toUpperCase().startsWith('MATMSG:')) {
      return _parseEmail(trimmed);
    }

    // 6. Phone (tel:)
    if (lower.startsWith('tel:')) {
      final number = trimmed.substring(4).trim();
      return ParsedQrContent(
        kind: QrDetectedKind.phone,
        raw: trimmed,
        summaryTitle: number.isNotEmpty ? number : trimmed,
        fields: [if (number.isNotEmpty) ParsedQrField('Phone', number)],
        primaryActionUrl: trimmed,
        primaryActionLabel: 'Call Number',
      );
    }

    // 7. SMS (smsto: or sms:)
    if (lower.startsWith('smsto:') || lower.startsWith('sms:')) {
      return _parseSms(trimmed);
    }

    // 8. Geographic Location (geo:)
    if (lower.startsWith('geo:')) {
      return _parseGeo(trimmed);
    }

    // 9. Website URL (http/https or bare domain)
    final uri = Uri.tryParse(trimmed);
    if (uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty) {
      return ParsedQrContent(
        kind: QrDetectedKind.url,
        raw: trimmed,
        summaryTitle: uri.host + (uri.path.length > 1 ? uri.path : ''),
        fields: [
          ParsedQrField('Domain', uri.host),
          ParsedQrField('URL', trimmed),
        ],
        primaryActionUrl: trimmed,
        primaryActionLabel: 'Open Website',
      );
    }

    final domainRegex = RegExp(
      r'^(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}(?:/[^\s]*)?$',
    );
    if (!trimmed.contains(' ') && domainRegex.hasMatch(trimmed)) {
      return ParsedQrContent(
        kind: QrDetectedKind.url,
        raw: trimmed,
        summaryTitle: trimmed,
        fields: [ParsedQrField('Website', trimmed)],
        primaryActionUrl: 'https://$trimmed',
        primaryActionLabel: 'Open Website',
      );
    }

    // 10. 1D / 2D Product Barcode (EAN-13, UPC, Code-128, etc.)
    if (isNonQrBarcode || RegExp(r'^\d{8,14}$').hasMatch(trimmed)) {
      return ParsedQrContent(
        kind: QrDetectedKind.barcode,
        raw: trimmed,
        summaryTitle: '$formatLabel • $trimmed',
        fields: [
          ParsedQrField('Format', formatLabel),
          ParsedQrField('Code', trimmed),
        ],
        primaryActionUrl:
            'https://www.google.com/search?q=${Uri.encodeComponent(trimmed)}',
        primaryActionLabel: 'Search Product',
      );
    }

    // 11. Generic Text
    final firstLine = trimmed.split('\n').first.trim();
    final shortSummary = firstLine.length > 48
        ? '${firstLine.substring(0, 48)}...'
        : firstLine;
    return ParsedQrContent(
      kind: QrDetectedKind.text,
      raw: trimmed,
      summaryTitle: shortSummary,
      primaryActionUrl:
          'https://www.google.com/search?q=${Uri.encodeComponent(trimmed)}',
      primaryActionLabel: 'Search Web',
    );
  }

  static ParsedQrContent _parseWifi(String raw) {
    final body = raw.substring(5);
    final tokens = <String, String>{};
    final currentKey = StringBuffer();
    final currentVal = StringBuffer();
    var readingVal = false;
    var escaped = false;

    for (var i = 0; i < body.length; i++) {
      final ch = body[i];
      if (escaped) {
        if (readingVal) {
          currentVal.write(ch);
        } else {
          currentKey.write(ch);
        }
        escaped = false;
        continue;
      }
      if (ch == r'\') {
        escaped = true;
        continue;
      }
      if (!readingVal && ch == ':') {
        readingVal = true;
        continue;
      }
      if (ch == ';') {
        final k = currentKey.toString().trim().toUpperCase();
        if (k.isNotEmpty) {
          tokens[k] = currentVal.toString();
        }
        currentKey.clear();
        currentVal.clear();
        readingVal = false;
        continue;
      }
      if (readingVal) {
        currentVal.write(ch);
      } else {
        currentKey.write(ch);
      }
    }

    final ssid = tokens['S'] ?? '';
    final password = tokens['P'] ?? '';
    final security = (tokens['T'] ?? 'WPA').toUpperCase();
    final hidden = (tokens['H'] ?? '').toLowerCase() == 'true';

    return ParsedQrContent(
      kind: QrDetectedKind.wifi,
      raw: raw,
      summaryTitle: ssid.isNotEmpty ? 'Wi-Fi: $ssid' : 'Wi-Fi Network',
      fields: [
        if (ssid.isNotEmpty) ParsedQrField('Network (SSID)', ssid),
        ParsedQrField(
          'Security',
          security == 'NOPASS' ? 'Open (No Password)' : security,
        ),
        if (password.isNotEmpty)
          ParsedQrField('Password', password, isSecret: true),
        if (hidden) const ParsedQrField('Hidden', 'Yes'),
      ],
      copyableSecret: password.isNotEmpty ? password : null,
      copyableSecretLabel: password.isNotEmpty ? 'Copy Wi-Fi Password' : null,
    );
  }

  static ParsedQrContent _parseUpi(String raw) {
    final uri = Uri.tryParse(raw);
    final params = uri?.queryParameters ?? const <String, String>{};
    final pa = params['pa'] ?? '';
    final pn = params['pn'] ?? '';
    final am = params['am'] ?? '';
    final tn = params['tn'] ?? '';
    final cu = params['cu'] ?? 'INR';

    final titleParts = <String>[
      if (pn.isNotEmpty) pn else if (pa.isNotEmpty) pa else 'UPI Payment',
      if (am.isNotEmpty) '₹$am',
    ];

    return ParsedQrContent(
      kind: QrDetectedKind.upi,
      raw: raw,
      summaryTitle: titleParts.join(' • '),
      fields: [
        if (pn.isNotEmpty) ParsedQrField('Payee Name', pn),
        if (pa.isNotEmpty) ParsedQrField('UPI ID', pa),
        if (am.isNotEmpty) ParsedQrField('Amount', '$cu $am'),
        if (tn.isNotEmpty) ParsedQrField('Note', tn),
      ],
      primaryActionUrl: raw,
      primaryActionLabel: 'Open UPI App',
      copyableSecret: pa.isNotEmpty ? pa : null,
      copyableSecretLabel: pa.isNotEmpty ? 'Copy UPI ID' : null,
    );
  }

  static ParsedQrContent _parseContact(String raw) {
    String name = '';
    String phone = '';
    String email = '';
    String org = '';
    String url = '';

    if (raw.toUpperCase().startsWith('MECARD:')) {
      final parts = raw.substring(7).split(';');
      for (final p in parts) {
        final idx = p.indexOf(':');
        if (idx <= 0) continue;
        final k = p.substring(0, idx).toUpperCase();
        final v = p.substring(idx + 1).trim();
        if (k == 'N' && name.isEmpty) name = v;
        if (k == 'TEL' && phone.isEmpty) phone = v;
        if (k == 'EMAIL' && email.isEmpty) email = v;
        if (k == 'ORG' && org.isEmpty) org = v;
        if (k == 'URL' && url.isEmpty) url = v;
      }
    } else {
      for (final rawLine in raw.split(RegExp(r'\r?\n'))) {
        final line = rawLine.trim();
        final idx = line.indexOf(':');
        if (idx <= 0) continue;
        final keyPart = line.substring(0, idx).toUpperCase();
        final valPart = line.substring(idx + 1).trim();
        if (valPart.isEmpty) continue;
        if (keyPart.startsWith('FN') && name.isEmpty) {
          name = valPart;
        } else if ((keyPart == 'N' || keyPart.startsWith('N;')) &&
            name.isEmpty) {
          name = valPart
              .split(';')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .join(' ');
        } else if (keyPart.startsWith('TEL') && phone.isEmpty) {
          phone = valPart;
        } else if (keyPart.startsWith('EMAIL') && email.isEmpty) {
          email = valPart;
        } else if (keyPart.startsWith('ORG') && org.isEmpty) {
          org = valPart;
        } else if (keyPart.startsWith('URL') && url.isEmpty) {
          url = valPart;
        }
      }
    }

    return ParsedQrContent(
      kind: QrDetectedKind.vcard,
      raw: raw,
      summaryTitle: name.isNotEmpty
          ? name
          : (phone.isNotEmpty ? phone : 'Contact Card'),
      fields: [
        if (name.isNotEmpty) ParsedQrField('Name', name),
        if (org.isNotEmpty) ParsedQrField('Organization', org),
        if (phone.isNotEmpty) ParsedQrField('Phone', phone),
        if (email.isNotEmpty) ParsedQrField('Email', email),
        if (url.isNotEmpty) ParsedQrField('Website', url),
      ],
      primaryActionUrl: phone.isNotEmpty
          ? 'tel:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}'
          : (email.isNotEmpty ? 'mailto:$email' : (url.isNotEmpty ? url : null)),
      primaryActionLabel: phone.isNotEmpty
          ? 'Call Contact'
          : (email.isNotEmpty
              ? 'Email Contact'
              : (url.isNotEmpty ? 'Open Website' : null)),
      copyableSecret: phone.isNotEmpty ? phone : (email.isNotEmpty ? email : null),
      copyableSecretLabel:
          phone.isNotEmpty ? 'Copy Phone' : (email.isNotEmpty ? 'Copy Email' : null),
    );
  }

  static ParsedQrContent _parseWhatsApp(String raw) {
    final uri = Uri.tryParse(raw);
    var phone = '';
    var text = '';
    if (uri != null) {
      if (uri.host.toLowerCase() == 'wa.me' && uri.pathSegments.isNotEmpty) {
        phone = uri.pathSegments.first;
      } else {
        phone = uri.queryParameters['phone'] ?? '';
      }
      text = uri.queryParameters['text'] ?? '';
    }
    return ParsedQrContent(
      kind: QrDetectedKind.whatsapp,
      raw: raw,
      summaryTitle:
          phone.isNotEmpty ? 'WhatsApp: +$phone' : 'WhatsApp Chat Link',
      fields: [
        if (phone.isNotEmpty) ParsedQrField('Phone', '+$phone'),
        if (text.isNotEmpty) ParsedQrField('Message', text),
      ],
      primaryActionUrl: raw,
      primaryActionLabel: 'Open WhatsApp',
    );
  }

  static ParsedQrContent _parseEmail(String raw) {
    var to = '';
    var subject = '';
    var body = '';

    if (raw.toUpperCase().startsWith('MATMSG:')) {
      for (final part in raw.substring(7).split(';')) {
        final idx = part.indexOf(':');
        if (idx <= 0) continue;
        final k = part.substring(0, idx).toUpperCase();
        final v = part.substring(idx + 1).trim();
        if (k == 'TO') to = v;
        if (k == 'SUB') subject = v;
        if (k == 'BODY') body = v;
      }
    } else {
      final uri = Uri.tryParse(raw);
      to = uri?.path ?? raw.substring(7);
      subject = uri?.queryParameters['subject'] ?? '';
      body = uri?.queryParameters['body'] ?? '';
    }

    final actionUrl = buildEmailPayload(email: to, subject: subject, body: body);
    return ParsedQrContent(
      kind: QrDetectedKind.email,
      raw: raw,
      summaryTitle: to.isNotEmpty ? to : 'Email Message',
      fields: [
        if (to.isNotEmpty) ParsedQrField('To', to),
        if (subject.isNotEmpty) ParsedQrField('Subject', subject),
        if (body.isNotEmpty) ParsedQrField('Message', body),
      ],
      primaryActionUrl: actionUrl.isNotEmpty ? actionUrl : raw,
      primaryActionLabel: 'Send Email',
    );
  }

  static ParsedQrContent _parseSms(String raw) {
    final rest = raw.replaceFirst(RegExp(r'^smsto:|^sms:', caseSensitive: false), '');
    final colonIdx = rest.indexOf(':');
    final phone = colonIdx >= 0 ? rest.substring(0, colonIdx).trim() : rest.trim();
    final msg = colonIdx >= 0 ? rest.substring(colonIdx + 1).trim() : '';
    final smsUri = phone.isNotEmpty
        ? (msg.isNotEmpty
            ? 'sms:$phone?body=${Uri.encodeComponent(msg)}'
            : 'sms:$phone')
        : raw;

    return ParsedQrContent(
      kind: QrDetectedKind.sms,
      raw: raw,
      summaryTitle: phone.isNotEmpty ? 'SMS to $phone' : 'SMS Message',
      fields: [
        if (phone.isNotEmpty) ParsedQrField('Recipient', phone),
        if (msg.isNotEmpty) ParsedQrField('Message', msg),
      ],
      primaryActionUrl: smsUri,
      primaryActionLabel: 'Send SMS',
    );
  }

  static ParsedQrContent _parseGeo(String raw) {
    final withoutScheme = raw.substring(4);
    final qIdx = withoutScheme.indexOf('?');
    final coords = qIdx >= 0 ? withoutScheme.substring(0, qIdx) : withoutScheme;
    return ParsedQrContent(
      kind: QrDetectedKind.geo,
      raw: raw,
      summaryTitle: 'Location: $coords',
      fields: [ParsedQrField('Coordinates', coords)],
      primaryActionUrl: raw,
      primaryActionLabel: 'Open in Maps',
    );
  }
}
