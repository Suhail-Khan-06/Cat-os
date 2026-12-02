import 'package:flutter/foundation.dart';

import '../../core/constants.dart';

/// One completed focus session. [durationSeconds] is focus time only (pauses
/// excluded); [startedAt]..[endedAt] is the wall-clock span, which can be
/// longer than the duration when the session was paused.
@immutable
class SessionRecord {
  const SessionRecord({
    required this.id,
    required this.subject,
    required this.startedAt,
    required this.endedAt,
    required this.durationSeconds,
    this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final CatSubject subject;
  final DateTime startedAt;
  final DateTime endedAt;
  final int durationSeconds;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Same shape is used for the database row and the JSON backup.
  Map<String, Object?> toMap() => {
        'id': id,
        'subject': subject.id,
        'started_at': startedAt.millisecondsSinceEpoch,
        'ended_at': endedAt.millisecondsSinceEpoch,
        'duration_sec': durationSeconds,
        'note': note,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  /// Throws [FormatException] when the row is not a valid session.
  factory SessionRecord.fromMap(Map<String, Object?> m) {
    final id = m['id'];
    final started = m['started_at'];
    final ended = m['ended_at'];
    final duration = m['duration_sec'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('session: missing id');
    }
    if (started is! int || ended is! int || duration is! int) {
      throw const FormatException('session: bad numeric field');
    }
    if (ended < started) {
      throw const FormatException('session: ends before it starts');
    }
    if (duration < 0 || duration > kMaxSessionSeconds) {
      throw const FormatException('session: duration out of range');
    }
    final created = m['created_at'];
    final updated = m['updated_at'];
    final note = m['note'];
    return SessionRecord(
      id: id,
      subject: CatSubject.fromId(m['subject'] as String?),
      startedAt: DateTime.fromMillisecondsSinceEpoch(started),
      endedAt: DateTime.fromMillisecondsSinceEpoch(ended),
      durationSeconds: duration,
      note: note is String && note.trim().isNotEmpty ? note : null,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
          created is int ? created : started),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
          updated is int ? updated : ended),
    );
  }

  SessionRecord copyWith({String? note, bool clearNote = false}) {
    return SessionRecord(
      id: id,
      subject: subject,
      startedAt: startedAt,
      endedAt: endedAt,
      durationSeconds: durationSeconds,
      note: clearNote ? null : (note ?? this.note),
      createdAt: createdAt,
      updatedAt: DateTime.now(),
    );
  }
}
