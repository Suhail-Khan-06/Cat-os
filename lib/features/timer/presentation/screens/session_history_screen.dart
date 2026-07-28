import 'package:cat_os/features/timer/data/models/study_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
// ignore: unused_import
import '../../../../core/widgets/app_widgets.dart';
import '../../providers/session_provider.dart';

class SessionHistoryScreen extends ConsumerWidget {
  const SessionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionsAsync = ref.watch(allSessionsProvider);

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: const Text('Study History'),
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
            return const Center(
              child: Text('No sessions yet'),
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
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ...entry.value.map((session) {
                    return Card(
                      margin: const EdgeInsets.only(
                        bottom: AppSpacing.sm,
                      ),
                      child: ListTile(
                        title: Text(
                          session.subject,
                        ),
                        subtitle: Text(
                          _formatDuration(
                            session.durationSeconds,
                          ),
                        ),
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
