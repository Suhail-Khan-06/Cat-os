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

  // Default daily study target in seconds (3 hours)
  static const int defaultDailyTargetSeconds = 3 * 60 * 60;

  // Streak freeze days per month
  static const int streakFreezesPerMonth = 2;

  // App name
  static const String appName = 'CAT OS';
}
