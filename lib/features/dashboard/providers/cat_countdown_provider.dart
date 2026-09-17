import 'dart:async';
// ignore: unnecessary_import
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

// Assuming these are your core imports
import 'package:cat_os/core/theme/app_theme.dart';
import 'package:cat_os/core/widgets/app_widgets.dart';
import 'package:cat_os/core/services/app_settings_provider.dart';

final catCountdownProvider = StreamProvider<Duration>((ref) async* {
  // Watching appSettingsProvider means the countdown re-derives itself the
  // moment the user edits their exam date from Settings -- no more stale
  // hardcoded date baked into this file (bug 1.2).
  final examDate = ref.watch(appSettingsProvider).examDate;

  while (true) {
    yield examDate.difference(DateTime.now());

    await Future.delayed(
      const Duration(seconds: 1),
    );
  }
});

class CatCountdownCard extends ConsumerWidget {
  const CatCountdownCard({super.key});

  double _calculateExamProgress(DateTime examDate) {
    // Preparation window is treated as starting 12 months before the exam.
    final startDate = DateTime(
      examDate.year - 1,
      examDate.month,
      examDate.day,
    );

    final now = DateTime.now();

    final total = examDate.difference(startDate).inDays;
    final elapsed = now.difference(startDate).inDays;

    if (total <= 0) return 1.0;

    return (elapsed / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final countdownAsync = ref.watch(catCountdownProvider);
    final examDate = ref.watch(appSettingsProvider).examDate;

    return countdownAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (remaining) {
        final days = remaining.inDays;
        final hours = remaining.inHours.remainder(24);
        final minutes = remaining.inMinutes.remainder(60);
        final seconds = remaining.inSeconds.remainder(60);

        return ColorCard(
          color: AppColors.cardPurple,
          padding: const EdgeInsets.all(
            AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center, // Centered vertically
            children: [
              Text(
                '\u{1F3AF} CAT ${DateFormat('yyyy').format(examDate)}',
                style: GoogleFonts.dmSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accentPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${days}d '
                '${hours.toString().padLeft(2, '0')}h '
                '${minutes.toString().padLeft(2, '0')}m '
                '${seconds.toString().padLeft(2, '0')}s',
                style: GoogleFonts.dmSans(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()], // Stops Jitter
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Every session counts.',
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  AppRadius.full,
                ),
                child: LinearProgressIndicator(
                  value: _calculateExamProgress(examDate),
                  minHeight: 8,
                  backgroundColor: Colors.white.withValues(alpha: 0.4),
                  valueColor:  AlwaysStoppedAnimation(
                    AppColors.accentPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${(_calculateExamProgress(examDate) * 100).toStringAsFixed(0)}% of preparation window completed',
                style: GoogleFonts.dmSans(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
