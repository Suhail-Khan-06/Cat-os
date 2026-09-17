import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The root ProviderContainer that main() creates via ProviderScope.
///
/// Notification action callbacks (Pause/Resume/End buttons on the active-
/// timer notification) run on the main isolate AFTER the app is foregrounded,
/// but outside the widget tree -- there's no BuildContext or WidgetRef
/// available. This reference lets those callbacks reach the same Riverpod
/// state the widget tree uses, without needing a global navigator key or
/// duplicating state.
///
/// Set once in main() before runApp(). Never reassigned.
late ProviderContainer appProviderContainer;
