import 'row_codecs.dart';
import 'sync_models.dart';

/// A local change that has not been uploaded yet.
class PendingChange {
  const PendingChange({required this.isDelete, required this.ts});
  final bool isDelete;

  /// When the change happened (epoch ms).
  final int ts;
}

/// What [applyRemoteRecords] needs from storage. The SQLite store implements
/// it inside one transaction; tests implement it in memory, so the decision
/// logic below is exercised without a database.
abstract class ApplyTarget {
  /// `updated_at` of the local row, or null if there is none.
  Future<int?> localUpdatedAt(String table, String id);

  /// The not-yet-uploaded local change for this record, if any.
  Future<PendingChange?> pendingChange(String table, String id);

  Future<void> write(String table, Map<String, Object?> row);
  Future<void> remove(String table, String id);

  /// Queue the local row to be uploaded (the cloud copy is older).
  Future<void> queueLocal(String table, String id, int ts);

  /// Forget the pending change: the cloud copy replaced it.
  Future<void> dropPending(String table, String id);

  /// Whether another task already fills this repeating task's slot for [day].
  Future<bool> recurringSlotTaken(String recurringId, String day, String exceptId);
}

/// Applies cloud records to the local data with last-writer-wins, taking
/// not-yet-uploaded local changes into account, and validating every record.
///
/// Per record, comparing times (all epoch ms from the writing device):
///  * local deletion pending -> it stands unless the cloud copy is newer;
///  * otherwise local row vs cloud record: the newer one wins; equal = no-op;
///  * a cloud deletion removes a local row only if it is not older than it.
/// When the cloud copy wins, the local pending change (if any) is dropped, so
/// an old offline edit can never overwrite a newer edit made elsewhere.
Future<ApplyResult> applyRemoteRecords(
  List<CloudRecord> records,
  ApplyTarget target,
) async {
  var applied = 0;
  var invalid = 0;
  var keptLocal = 0;

  for (final r in records) {
    final normalize = kRowNormalizers[r.table];
    if (normalize == null || r.id.isEmpty) {
      invalid++;
      continue;
    }

    final pending = await target.pendingChange(r.table, r.id);
    if (pending != null && pending.isDelete) {
      // This phone deleted the record and has not uploaded that yet.
      if (r.deleted || r.updatedAt <= pending.ts) {
        continue; // our deletion stands (and is uploaded next)
      }
      // The cloud copy was edited after we deleted: the edit wins.
      await target.dropPending(r.table, r.id);
    }

    final local = await target.localUpdatedAt(r.table, r.id);
    final decision = pending != null && pending.isDelete
        ? (r.deleted ? RemoteDecision.skip : RemoteDecision.apply)
        : decideRemote(localUpdatedAt: local, remote: r);

    switch (decision) {
      case RemoteDecision.skip:
        break;
      case RemoteDecision.deleteLocal:
        await target.remove(r.table, r.id);
        await target.dropPending(r.table, r.id);
        applied++;
      case RemoteDecision.keepLocal:
        await target.queueLocal(r.table, r.id, local ?? r.updatedAt);
        keptLocal++;
      case RemoteDecision.apply:
        final payload = r.payload;
        if (payload == null) {
          invalid++;
          break;
        }
        final Map<String, Object?> row;
        try {
          row = normalize({...payload, 'id': r.id});
        } on FormatException {
          invalid++;
          break;
        } on TypeError {
          invalid++;
          break;
        }
        row['updated_at'] = r.updatedAt;

        // A repeating task has one instance per day (unique index). If a
        // different local row already fills that slot, keep it.
        final recurringId = row['recurring_id'];
        if (r.table == 'tasks' &&
            recurringId is String &&
            await target.recurringSlotTaken(
                recurringId, row['day']! as String, r.id)) {
          break;
        }
        await target.write(r.table, row);
        await target.dropPending(r.table, r.id);
        applied++;
    }
  }
  return ApplyResult(applied: applied, invalid: invalid, keptLocal: keptLocal);
}
