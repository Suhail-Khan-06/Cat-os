import '../sync/sync_controller.dart';
import 'auth_service.dart';

/// "just now", "5 min ago", "3 h ago", "2 d ago".
String relativeTime(int ms, {DateTime? now}) {
  final diff = (now ?? DateTime.now())
      .difference(DateTime.fromMillisecondsSinceEpoch(ms));
  if (diff.inSeconds < 45) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  return '${diff.inDays} d ago';
}

/// Sync phase as a short sentence: "Synced 5 min ago", "Waiting for a connection".
String describeSync(SyncState sync, {DateTime? now}) {
  if (sync.ownerConflict) return 'Choose what to do with this phone\'s data';
  switch (sync.phase) {
    case SyncPhase.syncing:
      return 'Syncing';
    case SyncPhase.waiting:
      return 'Waiting for a connection';
    case SyncPhase.error:
      return 'Sync problem';
    case SyncPhase.signedOut:
    case SyncPhase.idle:
      final last = sync.lastSyncMs;
      return last == null ? 'Not synced yet' : 'Synced ${relativeTime(last, now: now)}';
  }
}

/// One-line account status for the Settings row.
String describeAccount({
  required bool configured,
  required AuthUser? user,
  required SyncState sync,
  DateTime? now,
}) {
  if (!configured) return 'Cloud sync is not set up in this build';
  if (user == null) return 'Guest: data stays on this phone';
  return '${user.label}: ${describeSync(sync, now: now).toLowerCase()}';
}
