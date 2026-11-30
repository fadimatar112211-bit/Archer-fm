import 'package:flutter_test/flutter_test.dart';

import 'package:archer_fm/arena/arena_camera.dart';

void main() {
  test('screen-space joystick directions invert the isometric projection', () {
    const directions = <Offset>[
      Offset(1, 0),
      Offset(-1, 0),
      Offset(0, 1),
      Offset(0, -1),
      Offset(1, 1),
      Offset(-1, 1),
      Offset(1, -1),
      Offset(-1, -1),
    ];

    for (final screenDirection in directions) {
      final worldDirection = ArenaCamera.screenVectorToWorld(screenDirection);
      final projected = ArenaCamera.project(
        worldDirection.dx,
        worldDirection.dy,
        0,
      );

      expect(projected.dx, closeTo(screenDirection.dx * 10, 1e-8));
      expect(projected.dy, closeTo(screenDirection.dy * 10, 1e-8));
    }
  });

  test(
    'world facing vectors project back to the intended screen direction',
    () {
      const directions = <Offset>[
        Offset(1, 0),
        Offset(-1, 0),
        Offset(0, 1),
        Offset(0, -1),
        Offset(1, 1),
        Offset(-1, 1),
        Offset(1, -1),
        Offset(-1, -1),
      ];
      for (final screenDirection in directions) {
        final worldDirection = ArenaCamera.screenVectorToWorld(screenDirection);
        final projected = ArenaCamera.worldVectorToScreen(worldDirection);
        expect(projected.dx, closeTo(screenDirection.dx * 10, 1e-8));
        expect(projected.dy, closeTo(screenDirection.dy * 10, 1e-8));
      }
    },
  );

  test('default camera starts at the intended zoom for mobile combat', () {
    expect(ArenaCamera().zoom, 25.0);
  });

  test('moving down on screen maps to down, not up', () {
    final worldDown = ArenaCamera.screenVectorToWorld(const Offset(0, 1));
    final projected = ArenaCamera.project(worldDown.dx, worldDown.dy, 0);
    expect(projected.dy, greaterThan(0));
  });
}
