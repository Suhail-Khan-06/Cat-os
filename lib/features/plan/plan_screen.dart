import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_palette.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/controls.dart';
import '../shell/shell_provider.dart';
import '../syllabus/syllabus_view.dart';
import '../tasks/tasks_screen.dart';

/// "What is on my plan?" Two views of the same question: today's tasks and
/// the syllabus with its revision queue.
class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(planViewProvider);
    return SafeArea(
      bottom: false,
      child: ContentColumn(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: Gap.screen),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ScreenTitle('Plan'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.screen),
              child: SegmentBar<PlanView>(
                options: const [
                  (PlanView.tasks, 'Tasks'),
                  (PlanView.syllabus, 'Syllabus'),
                ],
                value: view,
                onChanged: (v) => ref.read(planViewProvider.notifier).show(v),
              ),
            ),
            Expanded(
              child: view == PlanView.tasks
                  ? const TasksView()
                  : const SyllabusView(),
            ),
          ],
        ),
      ),
    );
  }
}
