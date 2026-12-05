import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/platform/blocker.dart';
import 'shared/providers/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Blocker.instance.init();
  final controller = AppController();
  await controller.init();
  runApp(ProviderScope(
    overrides: [appControllerProvider.overrideWith((ref) => controller)],
    child: const FocusLockApp(),
  ));
}
