import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';

const themeIdPrefsKey = 'app_theme_id';

/// The active theme id, persisted across launches. Mutating AppColors
/// doesn't by itself repaint anything -- the actual repaint mechanism is in
/// main.dart, which watches this id and re-keys ShellScreen when it
/// changes, forcing a full subtree rebuild.
final activeThemeIdProvider =
    StateNotifierProvider<ActiveThemeNotifier, String>(
  (ref) => ActiveThemeNotifier(),
);

class ActiveThemeNotifier extends StateNotifier<String> {
  // Fix: this constructor used to always start at the hardcoded default
  // (matiksGreen), then asynchronously correct itself via _load() once the
  // real saved id was read from SharedPreferences. main() already does
  // that same read *before* runApp() (so first-frame colors are always
  // correct), but this notifier had no way to know that result -- so on
  // every cold launch where the saved theme wasn't the default, this
  // notifier's state flipped from wrong to right a frame or two after
  // first paint, triggering one redundant ShellScreen teardown/rebuild via
  // main.dart's re-keying.
  //
  // main() now passes the id it already resolved in via a ProviderScope
  // override (see main.dart), so this starts correct from the very first
  // build and _load() never has anything to correct. The old behavior
  // (start at default, self-correct via _load()) remains as a fallback for
  // any code path that constructs this without that override -- tests, for
  // instance.
  ActiveThemeNotifier({String? initialId})
      : super(initialId ?? AppThemes.matiksGreen.id) {
    if (initialId == null) {
      _load();
    }
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getString(themeIdPrefsKey);
    final palette = savedId != null ? AppThemes.byId(savedId) : AppThemes.matiksGreen;

    // Mutate AppColors before the first paint of anything that reads it.
    applyThemePalette(palette);
    state = palette.id;
  }

  Future<void> select(ThemePalette palette) async {
    if (state == palette.id) return; // already active, nothing to do

    applyThemePalette(palette);
    state = palette.id;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(themeIdPrefsKey, palette.id);
  }
}
