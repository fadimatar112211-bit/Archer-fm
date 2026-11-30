import 'dart:math' as math;

import 'arena_map.dart';

/// Renderer-neutral world-space terrain data built from the authored arena.
///
/// Coordinates match [ArenaMap]: X points east, Z mirrors the map's north/south
/// Y coordinate, and height is the authored elevation. The four chunks meet at
/// X=0 and Z=0, so a 3D renderer can assign a separate material to each biome
/// without changing gameplay coordinates or navigation data.
class Arena3DTerrainData {
  Arena3DTerrainData._(this.chunks);

  static const int cellsPerSide = ArenaMap.size ~/ 2;
  static const int verticesPerSide = cellsPerSide + 1;

  final List<Arena3DTerrainChunk> chunks;

  factory Arena3DTerrainData.fromMap(ArenaMap map) {
    if (map.heights.length != ArenaMap.size ||
        map.heights.any((row) => row.length != ArenaMap.size)) {
      throw ArgumentError.value(
        map.heights.length,
        'map.heights',
        'Expected a ' +
            ArenaMap.size.toString() +
            'x' +
            ArenaMap.size.toString() +
            ' height map.',
      );
    }

    const origins = <ArenaBiome, (int, int)>{
      ArenaBiome.forest: (0, 0),
      ArenaBiome.snow: (cellsPerSide, 0),
      ArenaBiome.desert: (0, cellsPerSide),
      ArenaBiome.volcanic: (cellsPerSide, cellsPerSide),
    };

    final chunks = <Arena3DTerrainChunk>[];
    for (final biome in ArenaBiome.values) {
      final origin = origins[biome]!;
      final firstCol = origin.$1;
      final firstRow = origin.$2;
      final vertices = <ArenaTerrainVertex>[];

      for (var localRow = 0; localRow <= cellsPerSide; localRow++) {
        for (var localCol = 0; localCol <= cellsPerSide; localCol++) {
          final col = firstCol + localCol;
          final row = firstRow + localRow;
          vertices.add(
            ArenaTerrainVertex(
              x: col - ArenaMap.halfExtent,
              y: _heightAtGridVertex(map, col, row),
              z: ArenaMap.halfExtent - row,
            ),
          );
        }
      }

      final indices = <int>[];
      for (var row = 0; row < cellsPerSide; row++) {
        for (var col = 0; col < cellsPerSide; col++) {
          if (map.charAt(firstCol + col, firstRow + row) == '~') continue;
          final topLeft = row * verticesPerSide + col;
          final topRight = topLeft + 1;
          final bottomLeft = topLeft + verticesPerSide;
          final bottomRight = bottomLeft + 1;

          // Clockwise map rows become upward-facing triangles in X/Y/Z space.
          indices
            ..addAll([topLeft, topRight, bottomRight])
            ..addAll([topLeft, bottomRight, bottomLeft]);
        }
      }

      chunks.add(
        Arena3DTerrainChunk(
          biome: biome,
          firstCol: firstCol,
          firstRow: firstRow,
          vertices: List.unmodifiable(vertices),
          indices: List.unmodifiable(indices),
          groundLowColor: biome.ground.$1,
          groundHighColor: biome.ground.$2,
          accentColor: _accentColor(biome),
        ),
      );
    }

    return Arena3DTerrainData._(List.unmodifiable(chunks));
  }

  /// Averages adjacent authored cell heights at shared grid corners. Because
  /// every biome chunk samples the same global map, shared borders have
  /// identical heights and cannot form cracks in the 3D mesh.
  static double _heightAtGridVertex(ArenaMap map, int col, int row) {
    var total = 0.0;
    var count = 0;
    for (final cellRow in [row - 1, row]) {
      for (final cellCol in [col - 1, col]) {
        if (cellRow < 0 ||
            cellRow >= ArenaMap.size ||
            cellCol < 0 ||
            cellCol >= ArenaMap.size) {
          continue;
        }
        total += map.heights[cellRow][cellCol];
        count++;
      }
    }
    return count == 0 ? 0 : total / count;
  }

  static int _accentColor(ArenaBiome biome) => switch (biome) {
    ArenaBiome.forest => 0xFF8EBB55,
    ArenaBiome.desert => 0xFFE8C98A,
    ArenaBiome.snow => 0xFFF5FCFF,
    ArenaBiome.volcanic => 0xFFE66A3D,
  };
}

/// One 48x48 biome quadrant ready to become a GPU indexed triangle mesh.
class Arena3DTerrainChunk {
  const Arena3DTerrainChunk({
    required this.biome,
    required this.firstCol,
    required this.firstRow,
    required this.vertices,
    required this.indices,
    required this.groundLowColor,
    required this.groundHighColor,
    required this.accentColor,
  });

  final ArenaBiome biome;
  final int firstCol;
  final int firstRow;
  final List<ArenaTerrainVertex> vertices;
  final List<int> indices;
  final int groundLowColor;
  final int groundHighColor;
  final int accentColor;

  int get cellCount =>
      Arena3DTerrainData.cellsPerSide * Arena3DTerrainData.cellsPerSide;
}

/// Position in renderer-neutral 3D coordinates: X east, Y elevation, Z north.
class ArenaTerrainVertex {
  const ArenaTerrainVertex({required this.x, required this.y, required this.z});

  final double x;
  final double y;
  final double z;
}

/// Static world-space geometry for the authored arena structures and water.
/// These meshes are visual-only; all gameplay, collision and navigation still
/// use the original ArenaMap records and grid.
class Arena3DFeatureMeshes {
  const Arena3DFeatureMeshes({
    required this.water,
    required this.waterBanks,
    required this.bridges,
    required this.castles,
    required this.walls,
    required this.towers,
    required this.rocks,
    required this.crystals,
    required this.forestProps,
    required this.desertProps,
    required this.snowProps,
    required this.volcanicProps,
  });

  final Arena3DMeshData water;
  final Arena3DMeshData waterBanks;
  final Arena3DMeshData bridges;
  final Arena3DMeshData castles;
  final Arena3DMeshData walls;
  final Arena3DMeshData towers;
  final Arena3DMeshData rocks;
  final Arena3DMeshData crystals;
  final Arena3DMeshData forestProps;
  final Arena3DMeshData desertProps;
  final Arena3DMeshData snowProps;
  final Arena3DMeshData volcanicProps;

  List<Arena3DMeshData> get all => [
    water,
    waterBanks,
    bridges,
    castles,
    walls,
    towers,
    rocks,
    crystals,
    forestProps,
    desertProps,
    snowProps,
    volcanicProps,
  ].where((mesh) => mesh.indices.isNotEmpty).toList(growable: false);

  factory Arena3DFeatureMeshes.fromMap(ArenaMap map) {
    final water = _Arena3DMeshBuilder();
    final waterBanks = _Arena3DMeshBuilder();
    final bridges = _Arena3DMeshBuilder();
    final castles = _Arena3DMeshBuilder();
    final walls = _Arena3DMeshBuilder();
    final towers = _Arena3DMeshBuilder();
    final rocks = _Arena3DMeshBuilder();
    final crystals = _Arena3DMeshBuilder();
    final forest = _Arena3DMeshBuilder();
    final desert = _Arena3DMeshBuilder();
    final snow = _Arena3DMeshBuilder();
    final volcanic = _Arena3DMeshBuilder();

    final waterLevel = map.river?.waterZ ?? -0.65;
    for (var row = 0; row < ArenaMap.size; row++) {
      for (var col = 0; col < ArenaMap.size; col++) {
        if (map.charAt(col, row) != '~') continue;
        final x = col - ArenaMap.halfExtent;
        final z = ArenaMap.halfExtent - row;
        water.addQuad(
          (x, waterLevel, z),
          (x + 1, waterLevel, z),
          (x + 1, waterLevel, z - 1),
          (x, waterLevel, z - 1),
          const (0.0, 1.0, 0.0),
        );

        final neighborEdges =
            <
              (
                int,
                int,
                (double, double, double),
                (double, double, double),
                (double, double, double),
                (double, double, double),
              )
            >[
              (
                col - 1,
                row,
                (x, waterLevel, z),
                (x, 0, z),
                (x, 0, z - 1),
                (x, waterLevel, z - 1),
              ),
              (
                col + 1,
                row,
                (x + 1, waterLevel, z - 1),
                (x + 1, 0, z - 1),
                (x + 1, 0, z),
                (x + 1, waterLevel, z),
              ),
              (
                col,
                row - 1,
                (x, waterLevel, z),
                (x, 0, z),
                (x + 1, 0, z),
                (x + 1, waterLevel, z),
              ),
              (
                col,
                row + 1,
                (x + 1, waterLevel, z - 1),
                (x + 1, 0, z - 1),
                (x, 0, z - 1),
                (x, waterLevel, z - 1),
              ),
            ];
        for (final edge in neighborEdges) {
          final neighborCol = edge.$1;
          final neighborRow = edge.$2;
          if (!map.inside(neighborCol, neighborRow) ||
              map.charAt(neighborCol, neighborRow) == '~') {
            continue;
          }
          final landY = map.heights[neighborRow][neighborCol];
          waterBanks.addQuad(
            (edge.$3.$1, edge.$3.$2, edge.$3.$3),
            (edge.$4.$1, landY, edge.$4.$3),
            (edge.$5.$1, landY, edge.$5.$3),
            (edge.$6.$1, edge.$6.$2, edge.$6.$3),
            _edgeNormal(neighborCol - col, neighborRow - row),
          );
        }
      }
    }

    for (final bridge in map.bridges) {
      final length = bridge.width;
      final radialLength = math.sqrt(
        bridge.centerX * bridge.centerX + bridge.centerY * bridge.centerY,
      );
      final nx = radialLength == 0 ? 0.0 : bridge.centerX / radialLength;
      final nz = radialLength == 0 ? 1.0 : bridge.centerY / radialLength;
      final tx = -nz;
      final tz = nx;
      const halfDeckWidth = 1.55;
      final halfLength = length / 2;
      final corners = <(double, double)>[
        (
          bridge.centerX - nx * halfLength - tx * halfDeckWidth,
          bridge.centerY - nz * halfLength - tz * halfDeckWidth,
        ),
        (
          bridge.centerX - nx * halfLength + tx * halfDeckWidth,
          bridge.centerY - nz * halfLength + tz * halfDeckWidth,
        ),
        (
          bridge.centerX + nx * halfLength + tx * halfDeckWidth,
          bridge.centerY + nz * halfLength + tz * halfDeckWidth,
        ),
        (
          bridge.centerX + nx * halfLength - tx * halfDeckWidth,
          bridge.centerY + nz * halfLength - tz * halfDeckWidth,
        ),
      ];
      final deckBase =
          _groundHeight(map, bridge.centerX, bridge.centerY) + 0.18;
      bridges.addPrism(corners, deckBase, 0.32);

      // Raised timber rails on both sides of each bridge.
      for (final side in [-1.0, 1.0]) {
        bridges.addPrism(
          _orientedRectCorners(
            bridge.centerX,
            bridge.centerY,
            nx,
            nz,
            tx,
            tz,
            alongCenter: 0,
            acrossCenter: side * 1.42,
            halfLength: halfLength,
            halfWidth: 0.12,
          ),
          deckBase + 0.32,
          0.48,
        );
      }

      // Short transverse plank seams across the deck.
      for (var along = -halfLength + 0.45; along < halfLength; along += 0.85) {
        bridges.addPrism(
          _orientedRectCorners(
            bridge.centerX,
            bridge.centerY,
            nx,
            nz,
            tx,
            tz,
            alongCenter: along,
            acrossCenter: 0,
            halfLength: 0.055,
            halfWidth: 1.36,
          ),
          deckBase + 0.33,
          0.035,
        );
      }
    }

    for (final player in map.players) {
      castles.addPrism(
        _rectCorners(player.castle),
        _groundHeight(map, player.castle.centerX, player.castle.centerY),
        3.2,
      );
      final cornerOffset = 0.8;
      for (final x in [
        player.castle.left + cornerOffset,
        player.castle.right - cornerOffset,
      ]) {
        for (final z in [
          player.castle.bottom + cornerOffset,
          player.castle.top - cornerOffset,
        ]) {
          castles.addPrism(
            _rectCorners(ArenaRect(x - 0.35, z - 0.35, x + 0.35, z + 0.35)),
            _groundHeight(map, x, z) + 3.2,
            1.0,
          );
        }
      }
    }

    for (final wall in map.walls) {
      walls.addPrism(
        _rectCorners(wall.rect),
        _groundHeight(map, wall.rect.centerX, wall.rect.centerY),
        1.55,
      );
    }
    for (final tower in map.towers) {
      final baseY = _groundHeight(map, tower.rect.centerX, tower.rect.centerY);
      towers.addPrism(_rectCorners(tower.rect), baseY, 4.0);
      towers.addCone(
        tower.rect.centerX,
        baseY + 4.0,
        tower.rect.centerY,
        (math.min(tower.rect.width, tower.rect.height) * 0.72).toDouble(),
        0.9,
      );
    }
    for (final rock in map.rocks) {
      rocks.addRock(
        rock.rect,
        _groundHeight(map, rock.rect.centerX, rock.rect.centerY),
      );
    }
    for (final crystal in map.crystals) {
      crystals.addCrystal(
        crystal.footprint,
        _groundHeight(map, crystal.x, crystal.y),
        crystal.tier == 'heart' ? 3.1 : 2.0,
      );
    }

    // Existing ':' terrain cells are sparse decoration anchors. A stable hash
    // keeps props deterministic between runs and avoids every walkable cell.
    for (var row = 2; row < ArenaMap.size - 2; row += 2) {
      for (var col = 2; col < ArenaMap.size - 2; col += 2) {
        if (map.charAt(col, row) != ':' || (col * 31 + row * 17) % 13 != 0) {
          continue;
        }
        final x = col - ArenaMap.halfExtent + 0.5;
        final z = ArenaMap.halfExtent - row - 0.5;
        final biome = map.biomeAt(x, z);
        final y = _groundHeight(map, x, z);
        switch (biome) {
          case ArenaBiome.forest:
            forest.addTree(x, y, z, 1.7 + ((col + row) % 3) * 0.25);
            break;
          case ArenaBiome.desert:
            desert.addDuneRock(x, y, z, 0.65 + ((col + row) % 2) * 0.2);
            break;
          case ArenaBiome.snow:
            snow.addTree(x, y, z, 1.5 + ((col + row) % 3) * 0.2);
            break;
          case ArenaBiome.volcanic:
            volcanic.addVolcanicSpire(x, y, z, 0.8 + ((col + row) % 3) * 0.2);
            break;
        }
      }
    }

    return Arena3DFeatureMeshes(
      water: water.build('water', 0xFF287A9E),
      waterBanks: waterBanks.build('water-banks', 0xFF75634F),
      bridges: bridges.build('bridges', 0xFF9A6738),
      castles: castles.build('castles', 0xFF9B927E),
      walls: walls.build('walls', 0xFF71695E),
      towers: towers.build('towers', 0xFF65717B),
      rocks: rocks.build('rocks', 0xFF625C55),
      crystals: crystals.build('crystals', 0xFF6FE8F4),
      forestProps: forest.build('forest-props', 0xFF397B35),
      desertProps: desert.build('desert-props', 0xFFD4AD70),
      snowProps: snow.build('snow-props', 0xFFE6F4FA),
      volcanicProps: volcanic.build('volcanic-props', 0xFF8C4032),
    );
  }
}

class Arena3DMeshData {
  const Arena3DMeshData({
    required this.name,
    required this.vertices,
    required this.indices,
    required this.color,
  });

  final String name;
  final List<Arena3DMeshVertex> vertices;
  final List<int> indices;
  final int color;
}

class Arena3DMeshVertex {
  const Arena3DMeshVertex({
    required this.position,
    required this.normal,
    required this.u,
    required this.v,
  });

  final ArenaTerrainVertex position;
  final ArenaTerrainVertex normal;
  final double u;
  final double v;
}

class _Arena3DMeshBuilder {
  final List<Arena3DMeshVertex> _vertices = [];
  final List<int> _indices = [];

  void addQuad(
    (double, double, double) a,
    (double, double, double) b,
    (double, double, double) c,
    (double, double, double) d,
    (double, double, double) normal,
  ) {
    final start = _vertices.length;
    final points = [a, b, c, d];
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      _vertices.add(
        Arena3DMeshVertex(
          position: ArenaTerrainVertex(x: p.$1, y: p.$2, z: p.$3),
          normal: ArenaTerrainVertex(x: normal.$1, y: normal.$2, z: normal.$3),
          u: i == 1 || i == 2 ? 1 : 0,
          v: i >= 2 ? 1 : 0,
        ),
      );
    }
    _indices.addAll([start, start + 1, start + 2, start, start + 2, start + 3]);
  }

  void addPrism(List<(double, double)> corners, double baseY, double height) {
    if (corners.length != 4) return;
    final topY = baseY + height;
    addQuad(
      (corners[0].$1, topY, corners[0].$2),
      (corners[1].$1, topY, corners[1].$2),
      (corners[2].$1, topY, corners[2].$2),
      (corners[3].$1, topY, corners[3].$2),
      const (0, 1, 0),
    );
    for (var i = 0; i < 4; i++) {
      final a = corners[i];
      final b = corners[(i + 1) % 4];
      final dx = b.$1 - a.$1;
      final dz = b.$2 - a.$2;
      final length = math.sqrt(dx * dx + dz * dz);
      final nx = length == 0 ? 0.0 : -dz / length;
      final nz = length == 0 ? 0.0 : dx / length;
      addQuad(
        (a.$1, baseY, a.$2),
        (b.$1, baseY, b.$2),
        (b.$1, topY, b.$2),
        (a.$1, topY, a.$2),
        (nx, 0, nz),
      );
    }
  }

  void addRock(ArenaRect rect, double baseY) {
    final insetX = rect.width * 0.18;
    final insetZ = rect.height * 0.18;
    addPrism(
      _rectCorners(
        ArenaRect(
          rect.left + insetX,
          rect.bottom + insetZ,
          rect.right - insetX,
          rect.top - insetZ,
        ),
      ),
      baseY,
      math.max(0.55, math.min(rect.width, rect.height) * 0.7).toDouble(),
    );
  }

  void addCrystal(ArenaRect rect, double baseY, double height) {
    final cx = rect.centerX;
    final cz = rect.centerY;
    final rx = math.max(0.25, rect.width * 0.48).toDouble();
    final rz = math.max(0.25, rect.height * 0.48).toDouble();
    final ring = <(double, double)>[
      (cx - rx, cz),
      (cx, cz - rz),
      (cx + rx, cz),
      (cx, cz + rz),
    ];
    final tip = (cx, baseY + height, cz);
    final midY = baseY + height * 0.48;
    for (var i = 0; i < 4; i++) {
      final a = ring[i];
      final b = ring[(i + 1) % 4];
      final p0 = (a.$1, baseY, a.$2);
      final p1 = (b.$1, baseY, b.$2);
      final p2 = (b.$1, midY, b.$2);
      final p3 = (a.$1, midY, a.$2);
      _addTriangle(p0, p1, p2);
      _addTriangle(p0, p2, p3);
      _addTriangle(p3, p2, tip);
    }
  }

  void addTree(double x, double y, double z, double height) {
    addPrism(
      [
        (x - 0.12, z - 0.12),
        (x + 0.12, z - 0.12),
        (x + 0.12, z + 0.12),
        (x - 0.12, z + 0.12),
      ],
      y,
      height * 0.42,
    );
    addCone(x, y + height * 0.28, z, 0.68, height * 0.72);
    addCone(x, y + height * 0.55, z, 0.48, height * 0.58);
  }

  void addDuneRock(double x, double y, double z, double height) {
    addCone(x, y, z, 0.8, height);
  }

  void addVolcanicSpire(double x, double y, double z, double height) {
    addCone(x, y, z, 0.62, height);
    addCone(x, y + height * 0.62, z, 0.24, height * 0.5);
  }

  void addCone(double x, double baseY, double z, double radius, double height) {
    const sides = 7;
    final tip = (x, baseY + height, z);
    for (var i = 0; i < sides; i++) {
      final a = i * math.pi * 2 / sides;
      final b = (i + 1) * math.pi * 2 / sides;
      final p0 = (x + math.cos(a) * radius, baseY, z + math.sin(a) * radius);
      final p1 = (x + math.cos(b) * radius, baseY, z + math.sin(b) * radius);
      _addTriangle(p0, p1, tip);
    }
  }

  void _addTriangle(
    (double, double, double) a,
    (double, double, double) b,
    (double, double, double) c,
  ) {
    final ab = (b.$1 - a.$1, b.$2 - a.$2, b.$3 - a.$3);
    final ac = (c.$1 - a.$1, c.$2 - a.$2, c.$3 - a.$3);
    final nx = ab.$2 * ac.$3 - ab.$3 * ac.$2;
    final ny = ab.$3 * ac.$1 - ab.$1 * ac.$3;
    final nz = ab.$1 * ac.$2 - ab.$2 * ac.$1;
    final length = math.sqrt(nx * nx + ny * ny + nz * nz);
    final normal = length == 0
        ? const (0.0, 1.0, 0.0)
        : (nx / length, ny / length, nz / length);
    final start = _vertices.length;
    for (final p in [a, b, c]) {
      _vertices.add(
        Arena3DMeshVertex(
          position: ArenaTerrainVertex(x: p.$1, y: p.$2, z: p.$3),
          normal: ArenaTerrainVertex(x: normal.$1, y: normal.$2, z: normal.$3),
          u: 0,
          v: 0,
        ),
      );
    }
    _indices.addAll([start, start + 1, start + 2]);
  }

  Arena3DMeshData build(String name, int color) => Arena3DMeshData(
    name: name,
    vertices: List.unmodifiable(_vertices),
    indices: List.unmodifiable(_indices),
    color: color,
  );
}

List<(double, double)> _rectCorners(ArenaRect rect) => [
  (rect.left, rect.bottom),
  (rect.left, rect.top),
  (rect.right, rect.top),
  (rect.right, rect.bottom),
];

double _groundHeight(ArenaMap map, double x, double y) {
  final cell = map.worldToCell(x, y);
  if (!map.insideCell(cell)) return 0;
  return map.heightAtCell(cell);
}

(double, double, double) _edgeNormal(int dc, int dr) {
  if (dc < 0) return const (-1.0, 0.0, 0.0);
  if (dc > 0) return const (1.0, 0.0, 0.0);
  if (dr < 0) return const (0.0, 0.0, 1.0);
  return const (0.0, 0.0, -1.0);
}

List<(double, double)> _orientedRectCorners(
  double centerX,
  double centerZ,
  double radialX,
  double radialZ,
  double tangentX,
  double tangentZ, {
  required double alongCenter,
  required double acrossCenter,
  required double halfLength,
  required double halfWidth,
}) {
  (double, double) point(double along, double across) => (
    centerX + radialX * along + tangentX * across,
    centerZ + radialZ * along + tangentZ * across,
  );
  return [
    point(alongCenter - halfLength, acrossCenter - halfWidth),
    point(alongCenter - halfLength, acrossCenter + halfWidth),
    point(alongCenter + halfLength, acrossCenter + halfWidth),
    point(alongCenter + halfLength, acrossCenter - halfWidth),
  ];
}
