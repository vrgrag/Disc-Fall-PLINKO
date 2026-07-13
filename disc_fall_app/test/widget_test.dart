import 'package:flutter_test/flutter_test.dart';

import 'package:discfallgame/game/puzzle_engine.dart';

void main() {
  test('Puzzle engine starts unsolved', () {
    final PuzzleEngine engine = PuzzleEngine.random(
      ringCount: 3,
      slotsPerRing: 8,
      colorCount: 4,
      seed: 42,
    );
    expect(engine.ringCount, 3);
    expect(engine.isSolved(), isFalse);
  });

  test('Puzzle engine can be solved by rotation', () {
    final PuzzleEngine engine = PuzzleEngine.random(
      ringCount: 2,
      slotsPerRing: 8,
      colorCount: 4,
      seed: 7,
    );

    for (int r = 0; r < engine.ringCount; r++) {
      for (int i = 0; i < engine.slotsPerRing; i++) {
        if (engine.topSlotColor(r).toARGB32() ==
            engine.target[r].toARGB32()) {
          break;
        }
        engine.rotateRing(r, 1);
      }
    }
    expect(engine.isSolved(), isTrue);
  });
}
