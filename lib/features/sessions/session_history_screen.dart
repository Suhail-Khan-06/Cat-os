import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/time/day_utils.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import 'session_record.dart';
import 'sessions_provider.dart';

/// Every saved session, grouped by day. Sessions are honest records: the
/// duration cannot be edited afterwards, only the note. A wrong session is
/// deleted (with undo) and, if needed, logged again.
class SessionHistoryScreen extends ConsumerWidget {
  const SessionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(sessionsProvider);
    final today = ref.watch(todayProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('All sessions')),
      body: SafeArea(
        child: ContentColumn(
          child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => const LoadError('your sessions'),
          data: (sessions) {
            if (sessions.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(Gap.screen),
                child: EmptyState(
                  title: 'No sessions yet',
                  message: 'Finished focus sessions will appear here.',
                ),
              );
            }
            final rows = _buildRows(sessions, today);
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, Gap.xxl),
              itemCount: rows.length,
              itemBuilder: (context, i) {
                final row = rows[i];
                return row.session == null
                    ? _DayHeader(label: row.label!, seconds: row.seconds)
                    : _SessionTile(session: row.session!);
              },
            );
          },
        ),
        ),
      ),
    );
  }

  List<_Row> _buildRows(List<SessionRecord> sessions, DateTime today) {
    final rows = <_Row>[];
    DateTime? currentDay;
    var headerIndex = -1;
    var dayTotal = 0;
    for (final s in sessions) {
      final day = dayOf(s.startedAt);
      if (currentDay == null || !isSameDay(currentDay, day)) {
        if (headerIndex >= 0) rows[headerIndex] = rows[headerIndex].withSeconds(dayTotal);
        currentDay = day;
        dayTotal = 0;
        headerIndex = rows.length;
        rows.add(_Row.header(_labelFor(day, today)));
      }
      dayTotal += s.durationSeconds;
      rows.add(_Row.session(s));
    }
    if (headerIndex >= 0) rows[headerIndex] = rows[headerIndex].withSeconds(dayTotal);
    return rows;
  }

  String _labelFor(DateTime day, DateTime today) {
    final diff = daysBetween(day, today);
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat('EEE, d MMM yyyy').format(day);
  }
}

class _Row {
  const _Row._(this.label, this.session, this.seconds);
  factory _Row.header(String label) => _Row._(label, null, 0);
  factory _Row.session(SessionRecord s) => _Row._(null, s, 0);

  final String? label;
  final SessionRecord? session;
  final int seconds;

  _Row withSeconds(int s) => _Row._(label, session, s);
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label, required this.seconds});
  final String label;
  final int seconds;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: Gap.xl, bottom: Gap.xs),
      child: Semantics(
        header: true,
        child: Row(
          children: [
            Expanded(child: Text(label, style: context.text.headlineSmall)),
            Text(formatDuration(seconds), style: numberStyle(context, size: 22)),
          ],
        ),
      ),
    );
  }
}

class _SessionTile extends ConsumerWidget {
  const _SessionTile({required this.session});
  final SessionRecord session;

  Future<void> _editNote(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: session.note ?? '');
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            Gap.screen, 0, Gap.screen, Gap.xl + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Session note', style: ctx.text.headlineMedium),
            const SizedBox(height: Gap.md),
            TextField(
              controller: controller,
              autofocus: true,
              maxLength: 200,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'What did you cover?'),
            ),
            const SizedBox(height: Gap.sm),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Save note'),
            ),
          ],
        ),
      ),
    );
    // Not disposed here: the sheet is still animating out and may rebuild.
    if (result != null) {
      await ref.read(sessionsProvider.notifier).setNote(session.id, result);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final start = DateFormat.jm().format(session.startedAt);
    return Dismissible(
      key: ValueKey(session.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: p.danger.withValues(alpha: 0.18),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Gap.xl),
        child: Icon(Icons.delete_outline, color: p.danger),
      ),
      onDismissed: (_) async {
        final messenger = ScaffoldMessenger.of(context);
        // Held now: this row (and its ref) is gone when Undo is tapped.
        final notifier = ref.read(sessionsProvider.notifier);
        await notifier.remove(session.id);
        showMessageOn(
          messenger,
          'Session deleted',
          actionLabel: 'Undo',
          onAction: () => notifier.add(session.copyWith()),
        );
      },
      child: ListRow(
        title: DateFormat.jm().format(session.startedAt),
        titleStyle: context.text.bodyMedium,
        subtitle: session.note,
        subtitleStyle: context.text.bodySmall!.copyWith(color: p.textMuted),
        leading: SizedBox(width: 72, child: SubjectTag(session.subject)),
        trailing: Text(formatDuration(session.durationSeconds),
            style: rowValueStyle(context)),
        onTap: () => _editNote(context, ref),
        semanticLabel: '${session.subject.fullName}, $start, '
            '${formatDuration(session.durationSeconds)}'
            '${session.note == null ? '' : '. Note: ${session.note}'}. '
            'Tap to edit the note, swipe to delete.',
      ),
    );
  }
}
