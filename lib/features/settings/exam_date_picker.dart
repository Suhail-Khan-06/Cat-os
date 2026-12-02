import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/time/day_utils.dart';
import 'settings_provider.dart';

/// Lets the user choose their own CAT date. Nothing is pre-filled from a
/// hard-coded year: the app works for any exam cycle. The official date is
/// published at iimcat.ac.in each year.
Future<void> pickExamDate(BuildContext context, WidgetRef ref) async {
  final today = ref.read(todayProvider);
  final current = ref.read(settingsProvider).examDate;
  final first = today;
  final last = DateTime(today.year + 3, today.month, today.day);
  final initial = current != null && !current.isBefore(first) && !current.isAfter(last)
      ? current
      : addDays(today, 90);

  final picked = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: first,
    lastDate: last,
    helpText: 'Your CAT exam date',
  );
  if (picked != null) {
    await ref.read(settingsProvider.notifier).setExamDate(picked);
  }
}
