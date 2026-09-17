import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A single mock test attempt. Stored as JSON in SharedPreferences rather
/// than as an Isar collection: adding a new Isar collection requires
/// regenerating its `.g.dart` file via build_runner, which needs a
/// Flutter/Dart toolchain this environment doesn't have. This keeps the
/// feature fully functional without touching the Isar schema.
class MockTest {
  final String id;
  final DateTime date;
  final double overallPercentile;
  final int overallScore;
  final int qaScore;
  final int varcScore;
  final int dilrScore;

  const MockTest({
    required this.id,
    required this.date,
    required this.overallPercentile,
    required this.overallScore,
    required this.qaScore,
    required this.varcScore,
    required this.dilrScore,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'overallPercentile': overallPercentile,
        'overallScore': overallScore,
        'qaScore': qaScore,
        'varcScore': varcScore,
        'dilrScore': dilrScore,
      };

  factory MockTest.fromJson(Map<String, dynamic> json) => MockTest(
        id: json['id'] as String,
        date: DateTime.parse(json['date'] as String),
        overallPercentile: (json['overallPercentile'] as num).toDouble(),
        overallScore: json['overallScore'] as int,
        qaScore: json['qaScore'] as int,
        varcScore: json['varcScore'] as int,
        dilrScore: json['dilrScore'] as int,
      );
}

class MockTestRepository {
  static const _key = 'mock_tests';

  /// Bug fix: this used to be a bare `.map(jsonDecode).toList()` -- if a
  /// single stored entry was ever malformed (e.g. the app was killed
  /// mid-write, or an older/newer app version wrote a slightly different
  /// shape), the whole list failed to parse and every mock test became
  /// unreachable from the UI, not just the bad one. Corrupted entries are
  /// now skipped individually instead of taking the whole list down with
  /// them.
  Future<List<MockTest>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];

    final tests = <MockTest>[];
    for (final entry in raw) {
      try {
        tests.add(MockTest.fromJson(jsonDecode(entry) as Map<String, dynamic>));
      } catch (_) {
        // Skip this one corrupted entry; everything else still loads.
      }
    }

    tests.sort((a, b) => b.date.compareTo(a.date));
    return tests;
  }

  Future<void> add(MockTest test) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    raw.add(jsonEncode(test.toJson()));
    await prefs.setStringList(_key, raw);
  }

  Future<void> delete(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    raw.removeWhere((s) {
      try {
        final json = jsonDecode(s) as Map<String, dynamic>;
        return json['id'] == id;
      } catch (_) {
        return false;
      }
    });
    await prefs.setStringList(_key, raw);
  }
}

final mockTestRepositoryProvider = Provider((ref) => MockTestRepository());

final mockTestsProvider = FutureProvider<List<MockTest>>((ref) async {
  return ref.watch(mockTestRepositoryProvider).getAll();
});
