import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'backup_service.dart';

/// Writes a JSON export of all data and opens the system share sheet.
/// Used by Settings and by the Account screen ("Export my data").
Future<void> shareBackup(WidgetRef ref) async {
  final file = await ref.read(backupServiceProvider).writeExportFile();
  await Share.shareXFiles(
    [XFile(file.path, mimeType: 'application/json')],
    subject: 'CAT OS backup',
  );
}
