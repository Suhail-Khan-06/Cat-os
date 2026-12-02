import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'mock_repository.dart';
import 'mock_test.dart';

final mocksProvider =
    AsyncNotifierProvider<MocksNotifier, List<MockTest>>(MocksNotifier.new);

class MocksNotifier extends AsyncNotifier<List<MockTest>> {
  MockRepository get _repo => ref.read(mockRepositoryProvider);

  @override
  Future<List<MockTest>> build() => _repo.all();

  Future<void> save(MockTest m) async {
    await _repo.upsert(m);
    state = AsyncData(await _repo.all());
  }

  /// Undo of [remove]: stamped as a new change, so a deletion that already
  /// synced loses to it.
  Future<void> restore(MockTest m) => save(MockTest.fromMap({
        ...m.toMap(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      }));

  Future<void> remove(String id) async {
    await _repo.delete(id);
    state = AsyncData(await _repo.all());
  }

  Future<void> reload() async {
    state = AsyncData(await _repo.all());
  }
}
