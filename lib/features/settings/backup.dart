import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/platform/blocker.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

/// Creates a backup file and opens the share sheet (save to Drive, Files, WhatsApp, email...).
Future<void> shareBackup(BuildContext context, WidgetRef ref) async {
  final c = ref.read(appControllerProvider);
  try {
    final bytes = Uint8List.fromList(utf8.encode(c.backupJson()));
    final name = c.backupFileName();
    await Share.shareXFiles(
      [XFile.fromData(bytes, name: name, mimeType: 'application/json')],
      fileNameOverrides: [name],
      subject: 'FocusLock backup',
      text: 'FocusLock backup – keep this file safe. Restore it from FocusLock › Settings › Restore from backup.',
    );
  } catch (e) {
    if (context.mounted) toast(context, 'Could not create the backup: $e');
  }
}

/// Lets the user pick a backup file, shows what is inside, and restores after confirmation.
/// Returns true when data was restored.
Future<bool> pickAndRestore(BuildContext context, WidgetRef ref) async {
  final c = ref.read(appControllerProvider);
  if (c.hasPin && !await requireParentPin(context, ref)) return false;
  final String? raw;
  if (Blocker.instance.isSupported) {
    raw = await Blocker.instance.pickBackupText();
  } else {
    if (!context.mounted) return false;
    raw = await _pasteBackup(context); // iPhone / web: paste the backup text
  }
  if (raw == null || raw.trim().isEmpty) return false;
  final (int, int, int) counts;
  try {
    counts = c.inspectBackup(raw);
  } on FormatException catch (e) {
    if (context.mounted) toast(context, e.message);
    return false;
  }
  if (!context.mounted) return false;
  final ok = await confirm(
    context,
    'Restore this backup?',
    'It has ${counts.$1} profile(s), ${counts.$2} focus sessions and ${counts.$3} tasks. '
        'Everything currently on this device will be replaced.',
    ok: 'Restore',
  );
  if (!ok) return false;
  await c.restoreBackup(raw);
  if (context.mounted) toast(context, 'Backup restored');
  return true;
}

Future<String?> _pasteBackup(BuildContext context) {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Restore from backup'),
      content: TextField(
        controller: ctrl,
        maxLines: 8,
        decoration: const InputDecoration(hintText: 'Open the backup file, copy all its text and paste it here'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Continue')),
      ],
    ),
  );
}
