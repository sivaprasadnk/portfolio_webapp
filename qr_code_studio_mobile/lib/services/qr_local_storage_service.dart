import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_code_studio_mobile/models/qr_studio_models.dart';

/// Persists QR history/favorites and user theme/scanner preferences locally on device.
class QrLocalStorageService {
  QrLocalStorageService({Directory? customDirectory})
      : _customDirectory = customDirectory;

  final Directory? _customDirectory;
  static const String _historyFileName = 'qr_studio_history.json';
  static const String _prefsFileName = 'qr_studio_prefs.json';
  static const int maxHistoryItems = 200;

  Future<Directory?> _resolveDir() async {
    if (_customDirectory != null) return _customDirectory;
    if (kIsWeb) return null;
    try {
      final base = await getApplicationDocumentsDirectory();
      final sub = Directory('${base.path}/qr_code_studio');
      if (!await sub.exists()) {
        await sub.create(recursive: true);
      }
      return sub;
    } catch (_) {
      return null;
    }
  }

  Future<QrStudioPreferences> loadPreferences() async {
    try {
      final dir = await _resolveDir();
      if (dir == null) return const QrStudioPreferences();
      final file = File('${dir.path}/$_prefsFileName');
      if (!await file.exists()) return const QrStudioPreferences();
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map<String, dynamic>) {
        return QrStudioPreferences.fromJson(decoded);
      }
    } catch (_) {}
    return const QrStudioPreferences();
  }

  Future<void> savePreferences(QrStudioPreferences prefs) async {
    try {
      final dir = await _resolveDir();
      if (dir == null) return;
      final file = File('${dir.path}/$_prefsFileName');
      await file.writeAsString(jsonEncode(prefs.toJson()));
    } catch (_) {}
  }

  Future<List<QrHistoryEntry>> loadHistory() async {
    try {
      final dir = await _resolveDir();
      if (dir == null) return const [];
      final file = File('${dir.path}/$_historyFileName');
      if (!await file.exists()) return const [];
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! List) return const [];
      final entries = <QrHistoryEntry>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          final parsed = QrHistoryEntry.fromJson(item);
          if (parsed.data.isNotEmpty) {
            entries.add(parsed);
          }
        }
      }
      return entries;
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveHistory(List<QrHistoryEntry> entries) async {
    try {
      final dir = await _resolveDir();
      if (dir == null) return;
      final file = File('${dir.path}/$_historyFileName');
      final trimmed = entries.length > maxHistoryItems
          ? entries.sublist(0, maxHistoryItems)
          : entries;
      await file.writeAsString(
        jsonEncode(trimmed.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }
}
