import 'package:google_generative_ai/google_generative_ai.dart';

import 'mock_test_repository.dart';

class DebriefResult {
  final String text;
  final String source; // 'ai' or 'heuristic'
  const DebriefResult({required this.text, required this.source});
}

/// Generates a mock-test debrief. Zero-cost and zero-setup by default (the
/// heuristic path): no API key needed, ever, for this to produce something
/// useful. If the user has *optionally* pasted a free-tier Gemini key into
/// Settings, this instead calls Gemini for a genuinely reasoned debrief --
/// and if that call fails for any reason (no network, bad/expired key,
/// quota, a model name that's changed since this was written), it silently
/// falls back to the heuristic rather than showing an error. The person
/// using the app should never see a broken feature just because the
/// optional upgrade didn't work.
class MockDebriefGenerator {
  Future<DebriefResult> generate({
    required MockTest current,
    MockTest? previous,
    required List<String> tags,
    required String note,
    String? geminiApiKey,
  }) async {
    if (geminiApiKey != null && geminiApiKey.isNotEmpty) {
      try {
        final aiText = await _generateWithGemini(
          current: current,
          previous: previous,
          tags: tags,
          note: note,
          apiKey: geminiApiKey,
        ).timeout(const Duration(seconds: 20));

        if (aiText != null && aiText.trim().isNotEmpty) {
          return DebriefResult(text: aiText.trim(), source: 'ai');
        }
      } catch (_) {
        // Fall through to the heuristic path below -- never surface an
        // error for an optional feature.
      }
    }

    return DebriefResult(
      text: _generateHeuristic(current: current, previous: previous, tags: tags),
      source: 'heuristic',
    );
  }

  Future<String?> _generateWithGemini({
    required MockTest current,
    MockTest? previous,
    required List<String> tags,
    required String note,
    required String apiKey,
  }) async {
    final model = GenerativeModel(model: 'gemini-1.5-flash', apiKey: apiKey);

    final prompt = StringBuffer()
      ..writeln('You are a blunt, specific CAT (MBA entrance exam) prep coach.')
      ..writeln('Give a short debrief (3-4 sentences max) of this mock test, '
          'calling out the single most useful, specific insight -- not generic encouragement.')
      ..writeln('Mock scores -- QA: ${current.qaScore}, VARC: ${current.varcScore}, '
          'DILR: ${current.dilrScore}, Overall: ${current.overallScore} '
          '(${current.overallPercentile}%ile).');

    if (previous != null) {
      prompt.writeln('Previous mock -- QA: ${previous.qaScore}, VARC: ${previous.varcScore}, '
          'DILR: ${previous.dilrScore}, Overall: ${previous.overallScore} '
          '(${previous.overallPercentile}%ile).');
    }

    if (tags.isNotEmpty) {
      prompt.writeln('The student tagged this attempt with: ${tags.join(', ')}.');
    }

    if (note.trim().isNotEmpty) {
      prompt.writeln('The student\'s own notes on what happened: "${note.trim()}"');
    }

    prompt.writeln(
        'Be direct and actionable. Do not just restate the numbers back -- '
        'interpret them.');

    final response = await model.generateContent([Content.text(prompt.toString())]);
    return response.text;
  }

  String _generateHeuristic({
    required MockTest current,
    MockTest? previous,
    required List<String> tags,
  }) {
    final lines = <String>[];

    final sectionScores = {
      'QA': current.qaScore,
      'VARC': current.varcScore,
      'DILR': current.dilrScore,
    };
    final hasSectionalData = sectionScores.values.any((v) => v > 0);

    if (hasSectionalData) {
      final weakest = sectionScores.entries.reduce((a, b) => a.value < b.value ? a : b);
      lines.add('${weakest.key} was your weakest section this mock (${weakest.value} marks).');

      if (previous != null) {
        final prevScores = {
          'QA': previous.qaScore,
          'VARC': previous.varcScore,
          'DILR': previous.dilrScore,
        };
        final delta = sectionScores[weakest.key]! - (prevScores[weakest.key] ?? 0);
        if (delta < 0) {
          lines.add('That\'s down ${-delta} marks from your last mock in the same section.');
        } else if (delta > 0) {
          lines.add('That\'s still up $delta marks from last time, so it\'s improving.');
        }
      }
    }

    // Map tags to canned, still-somewhat-specific pattern insights. This is
    // pattern-matching on structured input, not real reasoning over your
    // notes -- that part needs the optional Gemini upgrade.
    const tagInsights = {
      'Ran out of time': 'Tagged as a time-pressure issue -- worth practicing '
          'with a stricter per-set/per-passage timer rather than more untimed practice.',
      'Silly calculation errors': 'Tagged as calculation slips -- these usually '
          'mean going slightly slower on the sections you\'re already fast in, not more formula revision.',
      'Guessed and got unlucky': 'Tagged as variance, not a real skill gap -- '
          'don\'t overreact to this mock\'s score in that section.',
      "Didn't attempt enough": 'Tagged as an attempt-count issue -- worth '
          'reviewing whether question selection (which ones to skip) was the '
          'actual bottleneck, not speed.',
    };

    for (final tag in tags) {
      final insight = tagInsights[tag];
      if (insight != null) lines.add(insight);
    }

    if (lines.isEmpty) {
      lines.add('Not enough detail logged for a specific insight this time -- '
          'try adding a tag or a quick note on what happened next time.');
    }

    if (tags.isEmpty) {
      lines.add(
          'Add an optional free-tier Gemini key in Settings for a debrief that '
          'actually reasons over your notes, not just tags.');
    }

    return lines.join(' ');
  }
}
