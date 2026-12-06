import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/platform/blocker.dart';
import '../core/theme/app_theme.dart';
import '../shared/providers/app_controller.dart';
import 'router.dart';

class FocusLockApp extends ConsumerStatefulWidget {
  const FocusLockApp({super.key});

  @override
  ConsumerState<FocusLockApp> createState() => _FocusLockAppState();
}

class _FocusLockAppState extends ConsumerState<FocusLockApp> with WidgetsBindingObserver {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    final c = ref.read(appControllerProvider);
    _router = buildRouter(c);
    WidgetsBinding.instance.addObserver(this);
    Blocker.instance.onBlocked = _showBlocked;
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkPending());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _showBlocked(String pkg) {
    _router.go('/blocked?pkg=${Uri.encodeComponent(pkg)}');
    ref.read(appControllerProvider).refreshBlockStats();
  }

  Future<void> _checkPending() async {
    final pkg = await Blocker.instance.pendingBlock();
    if (pkg != null) _showBlocked(pkg);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      ref.read(appControllerProvider).lockParent(); // parent area locks again when the app leaves the screen
    }
    if (state == AppLifecycleState.resumed) {
      final c = ref.read(appControllerProvider);
      c.refreshPermission();
      c.refreshBlockStats();
      c.syncBlocker();
      _checkPending();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = ref.watch(appControllerProvider.select((c) => c.darkMode));
    return MaterialApp.router(
      title: 'FocusLock',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: _router,
    );
  }
}
