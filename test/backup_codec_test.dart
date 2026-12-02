import 'dart:convert';

import 'package:cat_os/core/constants.dart';
import 'package:cat_os/features/backup/backup_codec.dart';
import 'package:cat_os/features/mocks/mock_test.dart';
import 'package:cat_os/features/sessions/session_record.dart';
import 'package:cat_os/features/syllabus/topic_progress.dart';
import 'package:cat_os/features/tasks/task_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime.fromMillisecondsSinceEpoch(1780000000000);

  BackupData sample() => BackupData(
        sessions: [
          SessionRecord(
            id: 's1',
            subject: CatSubject.varc,
            startedAt: t0,
            endedAt: t0.add(const Duration(minutes: 50)),
            durationSeconds: 2700,
            note: 'RC set',
            createdAt: t0,
            updatedAt: t0,
          ),
        ],
        tasks: [
          TaskItem(
            id: 't1',
            title: 'DILR set',
            day: DateTime(2026, 6, 10),
            done: true,
            createdAt: t0,
            updatedAt: t0,
          ),
        ],
        recurring: [
          RecurringTask(
              id: 'r1', title: 'Vocab', createdAt: t0, updatedAt: t0),
        ],
        mocks: [
          MockTest(
            id: 'm1',
            name: 'Mock 1',
            takenOn: DateTime(2026, 6, 7),
            totalScore: -4.5,
            percentile: 81.25,
            qaScore: 20,
            tags: const ['Silly mistakes'],
            createdAt: t0,
            updatedAt: t0,
          ),
        ],
        topicProgress: [
          TopicProgress(
            topicId: 'qa.percentages',
            step: 2,
            lastStudiedOn: DateTime(2027, 3, 10),
            nextDueOn: DateTime(2027, 3, 24),
            createdAt: t0,
            updatedAt: t0,
          ),
        ],
        settings: const {'name': 'Asha', 'examDay': '2026-11-29'},
      );

  test('round-trips every record type', () {
    final json = BackupCodec.encode(sample(), now: t0);
    final result = BackupCodec.decode(json);
    expect(result.skipped, 0);
    final d = result.data;
    expect(d.sessions.single.id, 's1');
    expect(d.sessions.single.durationSeconds, 2700);
    expect(d.sessions.single.note, 'RC set');
    expect(d.tasks.single.done, isTrue);
    expect(d.tasks.single.day, DateTime(2026, 6, 10));
    expect(d.recurring.single.title, 'Vocab');
    expect(d.mocks.single.totalScore, -4.5);
    expect(d.mocks.single.percentile, 81.25);
    expect(d.mocks.single.tags, ['Silly mistakes']);
    expect(d.settings['name'], 'Asha');
    expect(d.topicProgress.single.topicId, 'qa.percentages');
    expect(d.topicProgress.single.step, 2);
    expect(d.topicProgress.single.nextDueOn, DateTime(2027, 3, 24));
  });

  test('backups made before topic progress existed still import', () {
    final map = jsonDecode(BackupCodec.encode(sample(), now: t0))
        as Map<String, dynamic>;
    map.remove('topicProgress');
    final result = BackupCodec.decode(jsonEncode(map));
    expect(result.data.topicProgress, isEmpty);
    expect(result.data.sessions.length, 1);
    expect(result.skipped, 0);
  });

  test('rejects non-JSON, wrong format and newer versions', () {
    expect(() => BackupCodec.decode('nope'),
        throwsA(isA<BackupFormatException>()));
    expect(() => BackupCodec.decode('{"format":"other","version":1}'),
        throwsA(isA<BackupFormatException>()));
    expect(() => BackupCodec.decode('[]'),
        throwsA(isA<BackupFormatException>()));
    expect(
      () => BackupCodec.decode(
          '{"format":"$kBackupFormat","version":${kBackupVersion + 1}}'),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('skips invalid rows but keeps valid ones, and counts them', () {
    final map = jsonDecode(BackupCodec.encode(sample(), now: t0))
        as Map<String, dynamic>;
    (map['sessions'] as List).add({'id': 'bad', 'duration': 'x'});
    (map['sessions'] as List).add('garbage');
    (map['mockTests'] as List).add({'id': 'm2', 'name': ''});
    final result = BackupCodec.decode(jsonEncode(map));
    expect(result.data.sessions.length, 1);
    expect(result.data.mocks.length, 1);
    expect(result.skipped, 3);
  });

  test('a list of the wrong shape is rejected, not half-applied', () {
    final map = jsonDecode(BackupCodec.encode(sample(), now: t0))
        as Map<String, dynamic>;
    map['sessions'] = {'oops': true};
    expect(() => BackupCodec.decode(jsonEncode(map)),
        throwsA(isA<BackupFormatException>()));
  });

  test('empty backup is valid', () {
    final result = BackupCodec.decode(
        BackupCodec.encode(const BackupData(), now: t0));
    expect(result.data.sessions, isEmpty);
    expect(result.skipped, 0);
  });
}
