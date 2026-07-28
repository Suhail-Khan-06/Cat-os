import 'package:flutter_riverpod/flutter_riverpod.dart';

final dashboardFilterProvider = StateProvider<String>((ref) {
  return 'All';
});
