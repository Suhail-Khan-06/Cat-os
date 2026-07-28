import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AnalyticsPeriod {
  week,
  month,
  allTime,
}

final analyticsPeriodProvider = StateProvider<AnalyticsPeriod>((ref) {
  return AnalyticsPeriod.week;
});
