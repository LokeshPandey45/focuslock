import 'package:flutter/foundation.dart';

/// Reports honestly what each platform can do. UI reads this instead of guessing.
class PlatformCapabilities {
  final String platformName;
  final bool appBlocking; // block other native apps
  final bool reelsBlocking; // block only Reels/Shorts screens
  final bool installedAppList;
  final bool blockAttemptStats; // measured on device
  final bool websiteBlocking; // via browser extension
  final String blockingNote;

  const PlatformCapabilities({
    required this.platformName,
    required this.appBlocking,
    required this.reelsBlocking,
    required this.installedAppList,
    required this.blockAttemptStats,
    required this.websiteBlocking,
    required this.blockingNote,
  });

  static PlatformCapabilities get current {
    if (kIsWeb) {
      return const PlatformCapabilities(
        platformName: 'Web',
        appBlocking: false,
        reelsBlocking: false,
        installedAppList: false,
        blockAttemptStats: false,
        websiteBlocking: true,
        blockingNote:
            'A browser cannot block other apps. Install the FocusLock Chrome/Edge extension to block '
            'websites, and use the Android app to block phone apps.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return const PlatformCapabilities(
          platformName: 'Android',
          appBlocking: true,
          reelsBlocking: true,
          installedAppList: true,
          blockAttemptStats: true,
          websiteBlocking: false,
          blockingNote: 'Real app blocking using Android Accessibility Service. Works offline.',
        );
      case TargetPlatform.iOS:
        return const PlatformCapabilities(
          platformName: 'iOS',
          appBlocking: false,
          reelsBlocking: false,
          installedAppList: false,
          blockAttemptStats: false,
          websiteBlocking: false,
          blockingNote:
              'iPhone blocking uses Apple Screen Time (FamilyControls). It needs Apple\'s Family Controls '
              'entitlement and is not enabled in this build yet. Planner, goals and focus timer work fully.',
        );
      default:
        return const PlatformCapabilities(
          platformName: 'Desktop',
          appBlocking: false,
          reelsBlocking: false,
          installedAppList: false,
          blockAttemptStats: false,
          websiteBlocking: true,
          blockingNote: 'Use the Chrome/Edge extension for website blocking on desktop.',
        );
    }
  }
}
