import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../shared/models/models.dart';
import 'capabilities.dart';

/// Bridge to the native app-blocking engine.
/// Android: AccessibilityService (Kotlin, fully offline).
/// iOS / Web: not available yet - every call is a safe no-op (see PlatformCapabilities).
class Blocker {
  Blocker._();
  static final Blocker instance = Blocker._();

  static const _channel = MethodChannel('focuslock/blocker');

  bool get isSupported => PlatformCapabilities.current.appBlocking;

  /// Called with the package name when the user opened a blocked app.
  void Function(String package)? onBlocked;

  void init() {
    if (!isSupported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onBlocked' && call.arguments is String) {
        onBlocked?.call(call.arguments as String);
      }
      return null;
    });
  }

  Future<bool> isPermissionGranted() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('isAccessibilityEnabled') ?? false;
    } catch (e) {
      debugPrint('isPermissionGranted failed: $e');
      return false;
    }
  }

  Future<void> openPermissionSettings() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('openAccessibilitySettings');
    } catch (e) {
      debugPrint('openPermissionSettings failed: $e');
    }
  }

  Future<void> saveConfig(Map<String, dynamic> config) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod('saveConfig', {'json': jsonEncode(config)});
    } catch (e) {
      debugPrint('saveConfig failed: $e');
    }
  }

  Future<String?> pendingBlock() async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<String>('getPendingBlock');
    } catch (_) {
      return null;
    }
  }

  /// Measured on device: {"2026-12-06": {"com.instagram.android": 3, "com.instagram.android#reels": 1}}
  Future<Map<String, Map<String, int>>> blockStats() async {
    if (!isSupported) return {};
    try {
      final raw = await _channel.invokeMethod<String>('getBlockStats') ?? '{}';
      final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return decoded.map((day, v) => MapEntry(
            day,
            Map<String, dynamic>.from(v as Map).map((k, n) => MapEntry(k, (n as num).toInt())),
          ));
    } catch (_) {
      return {};
    }
  }

  Future<List<InstalledApp>> installedApps() async {
    if (!isSupported) return [];
    try {
      final list = await _channel.invokeMethod<List<dynamic>>('getInstalledApps') ?? [];
      return list.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        final icon = m['icon'];
        return InstalledApp(
          package: m['package'] as String,
          name: m['name'] as String,
          icon: icon is Uint8List ? icon : null,
        );
      }).toList();
    } catch (e) {
      debugPrint('installedApps failed: $e');
      return [];
    }
  }
}
