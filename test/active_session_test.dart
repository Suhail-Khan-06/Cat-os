import 'package:cat_os/core/constants.dart';
import 'package:cat_os/features/timer/active_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ActiveSession fresh({int goal = 0, int at = 1000000}) => ActiveSession.start(
        id: 's1',
        subject: CatSubject.dilr,
        goalSeconds: goal,
        nowMs: at,
      );

  test('elapsed time follows the wall clock while running', () {
    final s = fresh();
    expect(s.isRunning, isTrue);
    expect(s.elapsedSeconds(1000000 + 90 * 1000), 90);
  });

  test('pause freezes the clock and resume continues from it', () {
    var s = fresh();
    s = s.pause(1000000 + 60 * 1000);
    expect(s.isPaused, isTrue);
    expect(s.elapsedSeconds(1000000 + 10 * 60 * 1000), 60);
    s = s.resume(1000000 + 10 * 60 * 1000);
    expect(s.elapsedSeconds(1000000 + 10 * 60 * 1000 + 30 * 1000), 90);
  });

  test('pause and resume are idempotent', () {
    final s = fresh();
    final p1 = s.pause(1060000);
    final p2 = p1.pause(1999999);
    expect(p2.elapsedMs(5000000), p1.elapsedMs(5000000));
    final r1 = p1.resume(2000000);
    final r2 = r1.resume(3000000);
    expect(r2.segmentStartMs, 2000000);
  });

  test('a clock moved backwards never produces negative time', () {
    final s = fresh(at: 5000000);
    expect(s.elapsedMs(4000000), 0);
    expect(s.pause(4000000).elapsedMs(9000000), 0);
  });

  test('survives encode / decode (process death)', () {
    var s = fresh(goal: 1500);
    s = s.pause(1000000 + 45 * 1000);
    final back = ActiveSession.tryDecode(s.encode());
    expect(back, isNotNull);
    expect(back!.id, 's1');
    expect(back.subject, CatSubject.dilr);
    expect(back.goalSeconds, 1500);
    expect(back.isPaused, isTrue);
    expect(back.elapsedSeconds(9999999), 45);
  });

  test('a running session restored later includes the time the app was dead',
      () {
    final s = fresh();
    final back = ActiveSession.tryDecode(s.encode())!;
    expect(back.elapsedSeconds(1000000 + 20 * 60 * 1000), 20 * 60);
  });

  test('corrupt or foreign data decodes to null instead of throwing', () {
    expect(ActiveSession.tryDecode(null), isNull);
    expect(ActiveSession.tryDecode(''), isNull);
    expect(ActiveSession.tryDecode('not json'), isNull);
    expect(ActiveSession.tryDecode('[1,2,3]'), isNull);
    expect(ActiveSession.tryDecode('{"id":"x"}'), isNull);
    expect(
      ActiveSession.tryDecode(
          '{"id":"x","goal":-5,"started":1,"banked":0,"segment":null}'),
      isNull,
    );
  });
}
