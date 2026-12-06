import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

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
  FilePickerResult? result;
  try {
    result = await FilePicker.platform.pickFiles(type: FileType.any, withData: true);
  } catch (e) {
    if (context.mounted) toast(context, 'Could not open files: $e');
    return false;
  }
  final bytes = result?.files.single.bytes;
  if (bytes == null) return false;
  final raw = utf8.decode(bytes, allowMalformed: true);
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
