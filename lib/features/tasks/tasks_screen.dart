import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/controls.dart';
import 'task_models.dart';
import 'tasks_provider.dart';

/// Today's tasks as plain rows with a composer pinned to the bottom. Lives
/// inside the Plan tab.
class TasksView extends ConsumerStatefulWidget {
  const TasksView({super.key});

  @override
  ConsumerState<TasksView> createState() => _TasksViewState();
}

class _TasksViewState extends ConsumerState<TasksView> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _repeat = false;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_busy) return; // repeated taps
    final text = _controller.text;
    if (text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final ok = await ref
          .read(tasksProvider.notifier)
          .add(text, repeatDaily: _repeat);
      if (ok) {
        _controller.clear();
        setState(() => _repeat = false);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(TaskItem task) async {
    // Held now: Undo may be tapped after this view is gone.
    final notifier = ref.read(tasksProvider.notifier);
    await notifier.remove(task);
    if (!mounted) return;
    showMessage(
      context,
      'Task deleted',
      actionLabel: 'Undo',
      onAction: () => notifier.undoRemove(task),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final async = ref.watch(tasksProvider);

    return Column(
      children: [
        Expanded(
          child: async.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => const LoadError('tasks'),
            data: (state) => ListView(
              padding: const EdgeInsets.fromLTRB(
                  Gap.screen, Gap.lg, Gap.screen, Gap.xl),
              children: [
                if (state.today.isEmpty)
                  const EmptyState(
                    title: 'Nothing planned for today',
                    message: 'Write down what you will finish today, for '
                        'example "2 DILR sets" or "3 RC passages". Add the '
                        'first task below.',
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text('Today', style: context.text.headlineSmall),
                      ),
                      Text('${state.doneCount} of ${state.today.length} done',
                          style: context.text.bodySmall),
                    ],
                  ),
                  const SizedBox(height: Gap.sm),
                  for (final t in state.today)
                    Dismissible(
                      key: ValueKey(t.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: p.danger.withValues(alpha: 0.18),
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: Gap.xl),
                        child: Icon(Icons.delete_outline, color: p.danger),
                      ),
                      onDismissed: (_) => _remove(t),
                      child: ListRow(
                        title: t.title,
                        titleStyle: context.text.titleMedium!.copyWith(
                          decoration:
                              t.done ? TextDecoration.lineThrough : null,
                          color: t.done ? p.textFaint : null,
                        ),
                        subtitle: t.recurringId != null ? 'Repeats daily' : null,
                        leading: SquareCheck(
                          value: t.done,
                          label: t.title,
                          onChanged: () =>
                              ref.read(tasksProvider.notifier).toggle(t),
                        ),
                      ),
                    ),
                  const SizedBox(height: Gap.sm),
                  Text('Swipe a task left to delete it.',
                      style: context.text.bodySmall),
                ],
                if (state.recurring.isNotEmpty) ...[
                  const SectionTitle('Repeating daily'),
                  for (final r in state.recurring)
                    ListRow(
                      title: r.title,
                      trailing: IconButton(
                        tooltip: 'Stop repeating "${r.title}"',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () async {
                          final ok = await confirmDialog(
                            context,
                            title: 'Stop repeating?',
                            message: '"${r.title}" will no longer be added '
                                'each day. Past days are not changed.',
                            confirmLabel: 'Stop repeating',
                          );
                          if (ok) {
                            await ref
                                .read(tasksProvider.notifier)
                                .stopRepeating(r);
                          }
                        },
                      ),
                    ),
                ],
                if (state.recent.isNotEmpty) ...[
                  const SectionTitle('Previous days'),
                  for (final d in state.recent)
                    ListRow(
                      title: DateFormat('EEE d MMM').format(d.day),
                      titleStyle: context.text.bodyLarge,
                      trailing: Text(
                        '${d.done}/${d.total}',
                        style: rowValueStyle(
                          context,
                          color: d.done == d.total ? p.success : p.textMuted,
                        ),
                      ),
                      semanticLabel:
                          '${DateFormat('EEEE d MMMM').format(d.day)}: '
                          '${d.done} of ${d.total} tasks done',
                    ),
                ],
              ],
            ),
          ),
        ),
        _Composer(
          controller: _controller,
          focus: _focus,
          repeat: _repeat,
          busy: _busy,
          onToggleRepeat: () => setState(() => _repeat = !_repeat),
          onAdd: _add,
        ),
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.focus,
    required this.repeat,
    required this.busy,
    required this.onToggleRepeat,
    required this.onAdd,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool repeat;
  final bool busy;
  final VoidCallback onToggleRepeat;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(top: BorderSide(color: p.line)),
      ),
      padding: const EdgeInsets.fromLTRB(Gap.screen, Gap.md, Gap.screen, Gap.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focus,
                  maxLength: 120,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => onAdd(),
                  decoration: const InputDecoration(
                    hintText: 'Add a task for today',
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(width: Gap.sm),
              IconButton.filled(
                tooltip: 'Add task',
                onPressed: busy ? null : onAdd,
                icon: const Icon(Icons.add_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: p.onPrimary,
                  minimumSize: const Size(52, 52),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Radii.md)),
                ),
              ),
            ],
          ),
          Row(
            children: [
              SquareCheck(
                value: repeat,
                label: 'Repeat every day',
                onChanged: onToggleRepeat,
              ),
              Flexible(
                child: Text('Repeat every day', style: context.text.bodyMedium),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
