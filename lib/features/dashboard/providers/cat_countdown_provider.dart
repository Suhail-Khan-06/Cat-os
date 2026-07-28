import 'dart:async';
import 'dart:ui'; // Required for FontFeature
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

// Assuming these are your core imports
import 'package:cat_os/core/theme/app_theme.dart';
import 'package:cat_os/core/widgets/app_widgets.dart';

final catCountdownProvider = StreamProvider<Duration>((ref) async* {
  final catDate = DateTime(
    2026,
    11,
    29,
  );

  while (true) {
    yield catDate.difference(DateTime.now());

    await Future.delayed(
      const Duration(seconds: 1),
    );
  }
});

class CatCountdownCard extends ConsumerWidget {
  const CatCountdownCard({super.key});

  double _calculateExamProgress() {
    final startDate = DateTime(
      2025,
      12,
      1,
    );

    final examDate = DateTime(
      2026,
      11,
      29,
    );

    final now = DateTime.now();

    final total = examDate.difference(startDate).inDays;
    final elapsed = now.difference(startDate).inDays;

    return (elapsed / total).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final countdownAsync = ref.watch(catCountdownProvider);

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
                '🎯 CAT 2026',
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
                  value: _calculateExamProgress(),
                  minHeight: 8,
                  backgroundColor: Colors.white.withOpacity(0.4),
                  valueColor: const AlwaysStoppedAnimation(
                    AppColors.accentPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${(_calculateExamProgress() * 100).toStringAsFixed(0)}% of preparation window completed',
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