/// App-wide constants. Nothing in here depends on a specific CAT year.
library;

/// Keep in sync with `version:` in pubspec.yaml.
const String kAppVersion = '0.5.0';
const String kAppName = 'CAT OS';

/// A session shorter than this cannot be saved (accidental taps).
const int kMinSessionSeconds = 60;

/// A calendar day counts towards the study streak once the total focus time
/// for that day reaches this many seconds.
const int kStreakMinSeconds = 10 * 60;

/// Upper bound accepted for a single stored session (import validation and the
/// duration editor). A day has 86 400 s; sessions can span midnight, so allow
/// up to 24 h.
const int kMaxSessionSeconds = 24 * 3600;

const int kDefaultDailyTargetMinutes = 180;
const int kMinDailyTargetMinutes = 30;
const int kMaxDailyTargetMinutes = 12 * 60;

/// Focus-timer goal presets in minutes. 0 means "no goal" (open stopwatch).
const List<int> kGoalPresetMinutes = [0, 25, 45, 60, 90];

enum CatSubject {
  qa('qa', 'QA', 'Quantitative Aptitude'),
  varc('varc', 'VARC', 'Verbal Ability & Reading Comprehension'),
  dilr('dilr', 'DILR', 'Data Interpretation & Logical Reasoning'),
  general('general', 'General', 'General preparation');

  const CatSubject(this.id, this.shortName, this.fullName);

  /// Stable identifier stored in the database and in backups. Never rename.
  final String id;
  final String shortName;
  final String fullName;

  /// The three scored CAT sections.
  static const List<CatSubject> sections = [qa, varc, dilr];

  static CatSubject fromId(String? id) {
    for (final s in values) {
      if (s.id == id) return s;
    }
    return general;
  }
}
