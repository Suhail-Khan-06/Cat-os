import 'package:cat_os/features/timer/data/models/study_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/constants/app_constants.dart';
import '../../providers/session_provider.dart';
import '../../../../core/services/session_notes_service.dart';

class SessionHistoryScreen extends ConsumerWidget {
  const SessionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionsAsync = ref.watch(allSessionsProvider);
    final notesAsync = ref.watch(sessionNotesProvider);
    final notes = notesAsync.valueOrNull ?? {};

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: Text('Study History', style: GoogleFonts.dmSans(fontWeight: FontWeight.w700)),
      ),
      body: sessionsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (e, _) => Center(
          child: Text(e.toString()),
        ),
        data: (sessions) {
          if (sessions.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.history_rounded,
              title: 'No sessions yet',
              subtitle: 'Sessions you log from the timer\nwill show up here.',
            );
          }

          final sorted = [...sessions]..sort(
              (a, b) => b.startedAt.compareTo(
                a.startedAt,
              ),
            );

          final grouped = <String, List<StudySession>>{};

          for (final session in sorted) {
            final key = _formatDateHeader(session.startedAt);

            grouped.putIfAbsent(
              key,
              () => [],
            );

            grouped[key]!.add(session);
          }

          return ListView(
            padding: const EdgeInsets.all(
              AppSpacing.base,
            ),
            children: grouped.entries.map((entry) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(
                      top: AppSpacing.md,
                      bottom: AppSpacing.sm,
                    ),
                    child: Text(
                      entry.key,
                      style: GoogleFonts.dmSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  ...entry.value.map((session) {
                    final note = notes[session.id];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _SessionCard(
                        session: session,
                        note: note,
                        onLongPress: () => _confirmDelete(context, ref, session),
                      ),
                    );
                  }),
                ],
              );
            }).toList(),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, StudySession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete session?', style: GoogleFonts.dmSans(fontWeight: FontWeight.w700)),
        content: Text(
          'This removes this ${_formatDuration(session.durationSeconds)} '
          '${session.subject} session permanently.',
          style: GoogleFonts.dmSans(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete', style: GoogleFonts.dmSans(color: AppColors.danger)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      // Bug fix: previously there was no way to correct a bad session (e.g.
      // the timer left running overnight by accident) anywhere in the app.
      await ref.read(sessionRepositoryProvider).deleteSession(session.id);
      await ref.read(sessionNotesServiceProvider).setNote(session.id, '');
      ref.invalidate(allSessionsProvider);
      ref.invalidate(sessionNotesProvider);
    }
  }

  // Deliberately no edit path: a session's duration/subject can't be
  // rewritten after the fact. Streaks, analytics, and the weak-area
  // suggestion all depend on this data being honest, not just self-
  // reported and then freely adjustable. Delete remains available above,
  // for removing a genuinely bad entry (e.g. the timer left running
  // overnight) -- that's honest correction; editing the number to
  // whatever you want isn't.

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }

    if (minutes > 0) {
      return '${minutes}m';
    }

    return '${seconds}s';
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final sessionDay = DateTime(
      date.year,
      date.month,
      date.day,
    );

    final difference = today.difference(sessionDay).inDays;

    if (difference == 0) {
      return 'Today';
    }

    if (difference == 1) {
      return 'Yesterday';
    }

    return DateFormat(
      'MMM d, yyyy',
    ).format(date);
  }
}

class _SessionCard extends StatelessWidget {
  final StudySession session;
  final String? note;
  final VoidCallback onLongPress;

  const _SessionCard({
    required this.session,
    required this.note,
    required this.onLongPress,
  });

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;

    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m';
    return '${seconds}s';
  }

  @override
  Widget build(BuildContext context) {
    final subject = CatSubject.values.firstWhere(
      (s) => s.shortName == session.subject,
      orElse: () => CatSubject.general,
    );

    return AppCard(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: IntrinsicHeight(
            child: Row(
              children: [
              // Subject-color accent bar, matching the timer/dashboard's
              // per-subject color language (bug 3: history previously had
              // no subject accent at all).
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: subject.color,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(AppRadius.lg),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.base),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: subject.color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Center(
                          child: Text(
                            subject.shortName,
                            style: GoogleFonts.dmSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: subject.color,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              subject.fullName,
                              style: GoogleFonts.dmSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              _formatDuration(session.durationSeconds),
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (note != null && note!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                note!,
                                style: GoogleFonts.dmSans(
                                  fontStyle: FontStyle.italic,
                                  color: AppColors.textTertiary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
