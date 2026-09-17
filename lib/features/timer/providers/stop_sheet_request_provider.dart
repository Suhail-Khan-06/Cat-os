import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A simple boolean flag. When the "End" button on the active-timer
/// notification is tapped, the notification callback (which has no
/// BuildContext) sets this to true. TimerScreen watches it and opens
/// the stop sheet in response -- the exact same sheet the in-app End
/// button opens.
///
/// Why a watched flag rather than a one-shot event stream:
/// - The flag is set BEFORE the app finishes foregrounding, so any
///   listener that was asleep (screen off, app backgrounded) will catch
///   it reliably on the next build() call.
/// - TimerScreen resets it to false immediately after opening the sheet,
///   so it can't fire twice.
// ignore: unintended_html_in_doc_comment
/// - A StreamController<void> or ChangeNotifier would work too, but
///   both need manual disposal; a StateProvider is one line and Riverpod
///   handles the lifecycle.
final stopSheetRequestProvider = StateProvider<bool>((ref) => false);
