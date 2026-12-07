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

  Future<BlockerHealth> health() async {
    if (!isSupported) return const BlockerHealth();
    try {
      final m = Map<String, dynamic>.from(await _channel.invokeMethod<Map>('getHealth') ?? {});
      return BlockerHealth(
        enabled: m['enabled'] == true,
        running: m['running'] == true,
        batteryUnrestricted: m['batteryUnrestricted'] == true,
        notificationsAllowed: m['notificationsAllowed'] != false,
        manufacturer: (m['manufacturer'] ?? '').toString(),
        usageAccess: m['usageAccess'] == true,
        overlay: m['overlay'] == true,
      );
    } catch (_) {
      return const BlockerHealth();
    }
  }

  Future<void> _call(String method) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod(method);
    } catch (e) {
      debugPrint('$method failed: $e');
    }
  }

  /// Opens the Android file picker and returns the chosen file's text (null if cancelled).
  Future<String?> pickBackupText() async {
    if (!isSupported) return null;
    try {
      return await _channel.invokeMethod<String>('pickBackupText');
    } catch (e) {
      debugPrint('pickBackupText failed: $e');
      return null;
    }
  }

  Future<void> requestIgnoreBattery() => _call('requestIgnoreBattery');
  Future<void> openAutostart() => _call('openAutostart');
  Future<void> openAppSettings() => _call('openAppSettings');
  Future<void> requestNotifications() => _call('requestNotifications');
  Future<void> openUsageAccess() => _call('openUsageAccess');
  Future<void> openOverlay() => _call('openOverlay');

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

class BlockerHealth {
  final bool enabled; // switched on in Accessibility settings
  final bool running; // service actually alive right now
  final bool batteryUnrestricted;
  final bool notificationsAllowed;
  final String manufacturer;
  final bool usageAccess; // Bank-safe engine
  final bool overlay; // Bank-safe engine
  const BlockerHealth({
    this.enabled = false,
    this.running = false,
    this.batteryUnrestricted = false,
    this.notificationsAllowed = true,
    this.manufacturer = '',
    this.usageAccess = false,
    this.overlay = false,
  });

  bool get bankSafeReady => usageAccess && overlay;

  /// Turned on but killed by the phone (common after "clear all" on Xiaomi/Oppo/Vivo/Realme).
  bool get killed => enabled && !running;

  /// Phones known to kill background apps aggressively.
  bool get aggressiveOem => const ['xiaomi', 'redmi', 'poco', 'oppo', 'realme', 'vivo', 'iqoo', 'oneplus', 'huawei', 'honor', 'samsung', 'tecno', 'infinix', 'itel']
      .any((b) => manufacturer.contains(b));
}
