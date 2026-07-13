import 'dart:math' as math;
import 'dart:ui' show Color;

class PuzzleEngine {
  PuzzleEngine({
    required this.rings,
    required this.slotsPerRing,
    required this.palette,
    required this.target,
    required this.rotations,
  }) : ringCount = rings.length,
       colorCount = palette.length;

  factory PuzzleEngine.random({
    required int ringCount,
    required int slotsPerRing,
    required int colorCount,
    int? seed,
  }) {
    final math.Random rng = math.Random(seed ?? DateTime.now().millisecondsSinceEpoch);
    final List<Color> palette = _defaultPalette.take(colorCount).toList();

    final List<Color> target = List<Color>.generate(
      ringCount,
      (int _) => palette[rng.nextInt(palette.length)],
    );

    final List<List<Color>> rings = <List<Color>>[];
    for (int r = 0; r < ringCount; r++) {
      final List<Color> ring = List<Color>.generate(
        slotsPerRing,
        (int i) => palette[rng.nextInt(palette.length)],
      );
      final int wrongIndex = 1 + rng.nextInt(slotsPerRing - 1);
      ring[wrongIndex] = target[r];
      if (ring[0].toARGB32() == target[r].toARGB32()) {
        final List<Color> others = palette
            .where((Color c) => c.toARGB32() != target[r].toARGB32())
            .toList();
        if (others.isNotEmpty) {
          ring[0] = others[rng.nextInt(others.length)];
        }
      }
      rings.add(ring);
    }

    final List<int> rotations = List<int>.filled(ringCount, 0);

    return PuzzleEngine(
      rings: rings,
      slotsPerRing: slotsPerRing,
      palette: palette,
      target: target,
      rotations: rotations,
    );
  }

  final List<List<Color>> rings;
  final int slotsPerRing;
  final List<Color> palette;
  final List<Color> target;

  /// rotations[i] = number of slots ring i is rotated clockwise.
  final List<int> rotations;

  final int ringCount;
  final int colorCount;

  /// Returns the color at the "target zone" (slot 0 = top) of ring [ringIndex].
  Color topSlotColor(int ringIndex) {
    final List<Color> ring = rings[ringIndex];
    final int rotation = rotations[ringIndex] % slotsPerRing;
    final int index = (0 - rotation) % slotsPerRing;
    final int normalized = (index + slotsPerRing) % slotsPerRing;
    return ring[normalized];
  }

  /// Returns the color at [slotIndex] taking rotation into account.
  Color slotColor(int ringIndex, int slotIndex) {
    final int rotation = rotations[ringIndex] % slotsPerRing;
    final int index = (slotIndex - rotation) % slotsPerRing;
    final int normalized = (index + slotsPerRing) % slotsPerRing;
    return rings[ringIndex][normalized];
  }

  void rotateRing(int ringIndex, int delta) {
    rotations[ringIndex] =
        ((rotations[ringIndex] + delta) % slotsPerRing + slotsPerRing) %
            slotsPerRing;
  }

  bool isSolved() {
    for (int i = 0; i < ringCount; i++) {
      if (topSlotColor(i).toARGB32() != target[i].toARGB32()) return false;
    }
    return true;
  }

  static const List<Color> _defaultPalette = <Color>[
    Color(0xFFFF3D9A), // pink
    Color(0xFF00E5FF), // cyan
    Color(0xFFFFD400), // yellow
    Color(0xFF7CFC00), // green
    Color(0xFF7B1FA2), // purple
    Color(0xFFFF6D00), // orange
  ];
}
