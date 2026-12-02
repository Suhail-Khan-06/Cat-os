import 'package:flutter/foundation.dart';

import '../../core/constants.dart';
import '../../core/time/day_utils.dart';

/// Quick-select mistake tags for the mock log. Cheap structured signal that
/// feeds the "what went wrong" insight without typing a paragraph.
const List<String> kMockTags = [
  'Ran out of time',
  'Silly mistakes',
  'Guessed too much',
  'Low attempts',
  'Weak on a topic',
  'Poor set selection',
];

@immutable
class MockTest {
  const MockTest({
    required this.id,
    required this.name,
    required this.takenOn,
    this.totalScore,
    this.percentile,
    this.qaScore,
    this.varcScore,
    this.dilrScore,
    this.tags = const [],
    this.note,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final DateTime takenOn;

  /// All scores are optional: `null` means "not entered", never 0. CAT has
  /// negative marking, so scores themselves may be zero or negative.
  final double? totalScore;
  final double? percentile;
  final double? qaScore;
  final double? varcScore;
  final double? dilrScore;
  final List<String> tags;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;

  double? sectionScore(CatSubject s) {
    switch (s) {
      case CatSubject.qa:
        return qaScore;
      case CatSubject.varc:
        return varcScore;
      case CatSubject.dilr:
        return dilrScore;
      case CatSubject.general:
        return null;
    }
  }

  /// Total if entered, otherwise the sum of whichever sections were entered.
  double? get effectiveTotal {
    if (totalScore != null) return totalScore;
    final parts = [qaScore, varcScore, dilrScore].whereType<double>();
    if (parts.isEmpty) return null;
    return parts.fold<double>(0, (a, b) => a + b);
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'taken_on': dayKey(takenOn),
        'total_score': totalScore,
        'percentile': percentile,
        'qa_score': qaScore,
        'varc_score': varcScore,
        'dilr_score': dilrScore,
        'tags': tags.join(','),
        'note': note,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory MockTest.fromMap(Map<String, Object?> m) {
    final id = m['id'];
    final name = m['name'];
    final takenOn = tryParseDayKey(m['taken_on'] as String?);
    if (id is! String || id.isEmpty) {
      throw const FormatException('mock: missing id');
    }
    if (name is! String || name.trim().isEmpty) {
      throw const FormatException('mock: missing name');
    }
    if (takenOn == null) throw const FormatException('mock: bad date');

    double? readNum(String key, {double? min, double? max}) {
      final v = m[key];
      if (v == null) return null;
      if (v is! num) throw FormatException('mock: $key is not a number');
      final d = v.toDouble();
      if (d.isNaN || d.isInfinite) {
        throw FormatException('mock: $key is not finite');
      }
      if (min != null && d < min) throw FormatException('mock: $key too low');
      if (max != null && d > max) throw FormatException('mock: $key too high');
      return d;
    }

    final rawTags = m['tags'];
    final tags = rawTags is String && rawTags.isNotEmpty
        ? rawTags.split(',').where((t) => t.trim().isNotEmpty).toList()
        : <String>[];
    final created = m['created_at'];
    final updated = m['updated_at'];
    final now = DateTime.now().millisecondsSinceEpoch;
    final note = m['note'];

    return MockTest(
      id: id,
      name: name.trim(),
      takenOn: takenOn,
      totalScore: readNum('total_score', min: -1000, max: 1000),
      percentile: readNum('percentile', min: 0, max: 100),
      qaScore: readNum('qa_score', min: -1000, max: 1000),
      varcScore: readNum('varc_score', min: -1000, max: 1000),
      dilrScore: readNum('dilr_score', min: -1000, max: 1000),
      tags: tags,
      note: note is String && note.trim().isNotEmpty ? note.trim() : null,
      createdAt:
          DateTime.fromMillisecondsSinceEpoch(created is int ? created : now),
      updatedAt:
          DateTime.fromMillisecondsSinceEpoch(updated is int ? updated : now),
    );
  }
}
