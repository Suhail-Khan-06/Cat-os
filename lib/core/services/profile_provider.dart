import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileState {
  final String name;
  final String subtitle;

  const ProfileState({required this.name, required this.subtitle});

  String get initial => name.isNotEmpty ? name[0].toUpperCase() : '?';

  ProfileState copyWith({String? name, String? subtitle}) {
    return ProfileState(
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
    );
  }
}

class ProfileNotifier extends StateNotifier<ProfileState> {
  static const _nameKey = 'profile_name';
  static const _subtitleKey = 'profile_subtitle';

  ProfileNotifier()
      : super(
          const ProfileState(
            name: 'CAT Aspirant',
            subtitle: 'CAT 2026 · IIM Dreamer',
          ),
        ) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = state.copyWith(
      name: prefs.getString(_nameKey),
      subtitle: prefs.getString(_subtitleKey),
    );
  }

  Future<void> update({required String name, required String subtitle}) async {
    state = state.copyWith(name: name, subtitle: subtitle);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, name);
    await prefs.setString(_subtitleKey, subtitle);
  }
}

final profileProvider = StateNotifierProvider<ProfileNotifier, ProfileState>(
  (ref) => ProfileNotifier(),
);
