import 'package:flutter/material.dart';
import 'package:flutter_heatmap_calendar/flutter_heatmap_calendar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../providers/heatmap_provider.dart';

class StudyHeatmap extends ConsumerWidget {
  const StudyHeatmap({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heatmapAsync = ref.watch(
      heatmapProvider,
    );

    return heatmapAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (data) {
        final now = DateTime.now();
        return HeatMap(
          startDate: DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(
            const Duration(days: 90),
          ),
          endDate: DateTime(
            now.year,
            now.month,
            now.day,
          ),
          datasets: data,
          // 1. CRITICAL: Use ColorMode.color so it doesn't auto-blend your thresholds
          colorMode: ColorMode.color,
          // 2. Make empty days slightly lighter so the lowest green pops out
          defaultColor: Colors.grey.shade100,
          textColor: AppColors.textSecondary,
          showColorTip: false,
          showText: true,
          scrollable: true,
          colorsets: const {
            // Level 1: Under 5 minutes (Micro sessions)
            // June 9 (48s) will get this color
            1: Color(0xFF9BE9A8),

            // Level 2: 5 to 30 minutes (Solid quick session)
            // June 10 (486s) will get this color
            300: Color(0xFF40C463),

            // Level 3: 30 minutes to 2 hours (Deep work)
            1800: Color(0xFF30A14E),

            // Level 4: 2+ hours (Beast mode)
            7200: Color(0xFF216E39),
          },
        );
      },
    );
  }
}
