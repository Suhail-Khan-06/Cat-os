import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract class AppTab {
  static const today = 0;
  static const focus = 1;
  static const plan = 2;
  static const mocks = 3;
  static const stats = 4;
}

final shellIndexProvider =
    NotifierProvider<ShellIndexNotifier, int>(ShellIndexNotifier.new);

class ShellIndexNotifier extends Notifier<int> {
  @override
  int build() => AppTab.today;
  void go(int index) => state = index;
}

/// Which view of the Plan tab is showing.
enum PlanView { tasks, syllabus }

final planViewProvider =
    NotifierProvider<PlanViewNotifier, PlanView>(PlanViewNotifier.new);

class PlanViewNotifier extends Notifier<PlanView> {
  @override
  PlanView build() => PlanView.tasks;
  void show(PlanView view) => state = view;
}

/// Opens the Plan tab on the syllabus view (used by the revision shortcuts).
void openSyllabus(WidgetRef ref) {
  ref.read(planViewProvider.notifier).show(PlanView.syllabus);
  ref.read(shellIndexProvider.notifier).go(AppTab.plan);
}
