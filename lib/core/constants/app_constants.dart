import 'package:flutter/material.dart';

// ─── Navigation Indices ──────────────────────────────────────────────────────

abstract class NavIndex {
  static const dashboard = 0;
  static const timer = 1;
  static const goals = 2;
  static const analytics = 3;
  static const more = 4;
}

// ─── CAT Subjects ─────────────────────────────────────────────────────────────

enum CatSubject {
  quantitative('QA', 'Quantitative Aptitude', Color(0xFF6C63FF)),
  verbal('VARC', 'Verbal Ability & RC', Color(0xFF22C55E)),
  logical('DILR', 'Data Interpretation & LR', Color(0xFFF59E0B)),
  general('General', 'General Preparation', Color(0xFFA1A1AA));

  final String shortName;
  final String fullName;
  final Color color;

  const CatSubject(this.shortName, this.fullName, this.color);
}

// ─── Day Names ────────────────────────────────────────────────────────────────

abstract class AppConstants {
  static const List<String> dayAbbreviations = [
    'M', 'T', 'W', 'T', 'F', 'S', 'S'
  ];

  static const List<String> monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  // Default daily study target in seconds (3 hours).
  // This is only the fallback default — the live value the app uses lives in
  // appSettingsProvider (core/services/app_settings_provider.dart), which
  // persists any user override to SharedPreferences.
  static const int defaultDailyTargetSeconds = 3 * 60 * 60;

  // Default CAT exam date. This is only the fallback default — the live
  // value lives in appSettingsProvider. Fixes the Nov 23 2025 / Nov 29 2026
  // inconsistency by giving the whole app a single source of truth.
  static final DateTime defaultExamDate = DateTime(2026, 11, 29);

  // Streak freeze days per month
  static const int streakFreezesPerMonth = 2;

  // App name
  static const String appName = 'CAT OS';
}
