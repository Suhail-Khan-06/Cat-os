import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Predefined quick-select tags for the mock debrief form. Cheap structured
/// signal even from someone who won't type a paragraph after a draining
/// 3-hour mock.
const kMockDebriefTags = [
  'Ran out of time',
  'Silly calculation errors',
  'Guessed and got unlucky',
  "Didn't attempt enough",
];

class MockDebriefRecord {
  final List<String> tags;
  final String note;
  final String? debriefText;
  // 'ai' when generated via Gemini, 'heuristic' when generated locally with
  // no API call, null when no debrief has been generated yet.
  final String? debriefSource;

  const MockDebriefRecord({
    this.tags = const [],
    this.note = '',
    this.debriefText,
    this.debriefSource,
  });

  Map<String, dynamic> toJson() => {
        'tags': tags,
        'note': note,
        'debriefText': debriefText,
        'debriefSource': debriefSource,
      };

  factory MockDebriefRecord.fromJson(Map<String, dynamic> json) => MockDebriefRecord(
        tags: List<String>.from(json['tags'] as List? ?? []),
        note: json['note'] as String? ?? '',
        debriefText: json['debriefText'] as String?,
        debriefSource: json['debriefSource'] as String?,
      );

  MockDebriefRecord copyWith({
    List<String>? tags,
    String? note,
    String? debriefText,
    String? debriefSource,
  }) {
    return MockDebriefRecord(
      tags: tags ?? this.tags,
      note: note ?? this.note,
      debriefText: debriefText ?? this.debriefText,
      debriefSource: debriefSource ?? this.debriefSource,
    );
  }
}

/// Stored as a SharedPreferences JSON map keyed by mock ID -- same pattern
/// as SessionNotesService, and for the same reason: adding fields to the
/// MockTest model directly would be a schema-shaped change, and this keeps
/// it fully decoupled and simple.
class MockDebriefService {
  static const _key = 'mock_debriefs';

  Future<Map<String, MockDebriefRecord>> _getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return {};

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(k, MockDebriefRecord.fromJson(v as Map<String, dynamic>)),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveAll(Map<String, MockDebriefRecord> all) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(all.map((k, v) => MapEntry(k, v.toJson())));
    await prefs.setString(_key, encoded);
  }

  Future<MockDebriefRecord?> get(String mockId) async {
    final all = await _getAll();
    return all[mockId];
  }

  Future<void> setInput(String mockId, {required List<String> tags, required String note}) async {
    final all = await _getAll();
    final existing = all[mockId] ?? const MockDebriefRecord();
    all[mockId] = existing.copyWith(tags: tags, note: note);
    await _saveAll(all);
  }

  Future<void> setDebrief(String mockId, {required String text, required String source}) async {
    final all = await _getAll();
    final existing = all[mockId] ?? const MockDebriefRecord();
    all[mockId] = existing.copyWith(debriefText: text, debriefSource: source);
    await _saveAll(all);
  }

  Future<void> delete(String mockId) async {
    final all = await _getAll();
    all.remove(mockId);
    await _saveAll(all);
  }
}

final mockDebriefServiceProvider = Provider((ref) => MockDebriefService());
