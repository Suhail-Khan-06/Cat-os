import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/study_session.dart';
import '../data/repositories/session_repository.dart';

final sessionRepositoryProvider = Provider((ref) => SessionRepository());

final allSessionsProvider = FutureProvider<List<StudySession>>((ref) async {
  return ref.watch(sessionRepositoryProvider).getAllSessions();
});
