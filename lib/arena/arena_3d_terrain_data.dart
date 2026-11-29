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
        'Expected a ' + ArenaMap.size.toString() + 'x' + ArenaMap.size.toString() + ' height map.',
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
          vertices.add(ArenaTerrainVertex(
            x: col - ArenaMap.halfExtent,
            y: _heightAtGridVertex(map, col, row),
            z: ArenaMap.halfExtent - row,
          ));
        }
      }

      final indices = <int>[];
      for (var row = 0; row < cellsPerSide; row++) {
        for (var col = 0; col < cellsPerSide; col++) {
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

      chunks.add(Arena3DTerrainChunk(
        biome: biome,
        firstCol: firstCol,
        firstRow: firstRow,
        vertices: List.unmodifiable(vertices),
        indices: List.unmodifiable(indices),
        groundLowColor: biome.ground.$1,
        groundHighColor: biome.ground.$2,
        accentColor: _accentColor(biome),
      ));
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

  int get cellCount => Arena3DTerrainData.cellsPerSide *
      Arena3DTerrainData.cellsPerSide;
}

/// Position in renderer-neutral 3D coordinates: X east, Y elevation, Z north.
class ArenaTerrainVertex {
  const ArenaTerrainVertex({
    required this.x,
    required this.y,
    required this.z,
  });

  final double x;
  final double y;
  final double z;
}
