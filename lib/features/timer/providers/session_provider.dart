import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/study_session.dart';
import '../data/repositories/session_repository.dart';

final allSessionsProvider = FutureProvider<List<StudySession>>((ref) async {
  return SessionRepository().getAllSessions();
});
