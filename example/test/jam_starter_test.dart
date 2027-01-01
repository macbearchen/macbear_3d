import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math.dart';

import '../lib/jam/jam_scene.dart';

void main() {
  group('JamGameState', () {
    test('goal test accepts the green zone and rejects outside it', () {
      expect(JamGameState.isInGoal(Vector3(6, 0, 0.5)), isTrue);
      expect(JamGameState.isInGoal(Vector3(4, 3, 0.5)), isTrue);
      expect(JamGameState.isInGoal(Vector3(3.9, 0, 0.5)), isFalse);
      expect(JamGameState.isInGoal(Vector3(6, 3.1, 0.5)), isFalse);
      expect(JamGameState.isInGoal(Vector3(6, 0, 2.5)), isFalse);
    });

    test('win needs every crate, reset clears score and timer', () {
      final state = JamGameState()
        ..cratesInGoal = JamGameState.crateCount - 1
        ..elapsedSeconds = 42;
      expect(state.won, isFalse);
      state.cratesInGoal = JamGameState.crateCount;
      expect(state.won, isTrue);
      state.reset();
      expect(state.cratesInGoal, 0);
      expect(state.elapsedSeconds, 0);
      expect(state.won, isFalse);
    });
  });
}
