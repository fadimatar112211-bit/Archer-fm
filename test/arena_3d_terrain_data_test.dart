import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:archer_fm/arena/arena_3d_terrain_data.dart';
import 'package:archer_fm/arena/arena_map.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ArenaMap map;
  late Arena3DTerrainData terrain;
  late Arena3DFeatureMeshes features;

  setUpAll(() async {
    final jsonText = await rootBundle.loadString(
      'assets/maps/arena/archer_fm_map.json',
    );
    final gridText = await rootBundle.loadString(
      'assets/maps/arena/nav_grid.txt',
    );
    final heightText = await rootBundle.loadString(
      'assets/maps/arena/height_map.csv',
    );
    map = ArenaMap.parse(
      jsonText: jsonText,
      navGridText: gridText,
      heightMapCsv: heightText,
    );
    terrain = Arena3DTerrainData.fromMap(map);
    features = Arena3DFeatureMeshes.fromMap(map);
  });

  test('builds four independent 48x48 biome meshes from the source map', () {
    expect(
      terrain.chunks.map((chunk) => chunk.biome).toSet(),
      ArenaBiome.values.toSet(),
    );

    for (final chunk in terrain.chunks) {
      expect(chunk.vertices, hasLength(49 * 49));
      expect(chunk.indices.length, lessThanOrEqualTo(48 * 48 * 6));
      expect(chunk.indices.length % 6, 0);
      expect(chunk.cellCount, 48 * 48);
      expect(
        chunk.indices.every(
          (index) => index >= 0 && index < chunk.vertices.length,
        ),
        isTrue,
      );
      expect(
        chunk.vertices.every(
          (vertex) =>
              vertex.x.isFinite && vertex.y.isFinite && vertex.z.isFinite,
        ),
        isTrue,
      );
    }
  });

  test('keeps quadrant boundaries continuous with no height seams', () {
    final byBiome = {for (final chunk in terrain.chunks) chunk.biome: chunk};
    final forest = byBiome[ArenaBiome.forest]!;
    final snow = byBiome[ArenaBiome.snow]!;
    final desert = byBiome[ArenaBiome.desert]!;
    final volcanic = byBiome[ArenaBiome.volcanic]!;

    for (var row = 0; row <= 48; row++) {
      final forestEast = forest.vertices[row * 49 + 48];
      final snowWest = snow.vertices[row * 49];
      expect(forestEast.x, snowWest.x);
      expect(forestEast.z, snowWest.z);
      expect(forestEast.y, snowWest.y);

      final desertEast = desert.vertices[row * 49 + 48];
      final volcanicWest = volcanic.vertices[row * 49];
      expect(desertEast.x, volcanicWest.x);
      expect(desertEast.z, volcanicWest.z);
      expect(desertEast.y, volcanicWest.y);
    }

    for (var col = 0; col <= 48; col++) {
      final forestSouth = forest.vertices[48 * 49 + col];
      final desertNorth = desert.vertices[col];
      expect(forestSouth.x, desertNorth.x);
      expect(forestSouth.z, desertNorth.z);
      expect(forestSouth.y, desertNorth.y);

      final snowSouth = snow.vertices[48 * 49 + col];
      final volcanicNorth = volcanic.vertices[col];
      expect(snowSouth.x, volcanicNorth.x);
      expect(snowSouth.z, volcanicNorth.z);
      expect(snowSouth.y, volcanicNorth.y);
    }
  });

  test('gives each biome a separate material palette', () {
    final palettes = terrain.chunks
        .map(
          (chunk) =>
              (chunk.groundLowColor, chunk.groundHighColor, chunk.accentColor),
        )
        .toSet();
    expect(palettes, hasLength(4));
  });

  test(
    'cuts river cells out of land and rebuilds them as a lowered water mesh',
    () {
      final waterCells = map.grid
          .expand((row) => row)
          .where((cell) => cell == '~')
          .length;
      expect(waterCells, greaterThan(0));
      expect(features.water.vertices, hasLength(waterCells * 4));
      expect(features.water.indices, hasLength(waterCells * 6));
      expect(features.waterBanks.vertices, isNotEmpty);
      expect(features.waterBanks.indices, isNotEmpty);
      expect(
        features.water.vertices.every(
          (vertex) => vertex.position.y == map.river!.waterZ,
        ),
        isTrue,
      );
      expect(
        terrain.chunks.fold<int>(0, (sum, chunk) => sum + chunk.indices.length),
        (ArenaMap.size * ArenaMap.size - waterCells) * 6,
      );
    },
  );

  test(
    'creates 3D meshes for authored bridges, castles, defenses and crystals',
    () {
      expect(map.bridges, hasLength(8));
      expect(map.players, hasLength(4));
      expect(map.walls, hasLength(24));
      expect(map.towers, hasLength(8));
      expect(map.rocks, hasLength(16));
      expect(map.crystals, hasLength(28));

      for (final mesh in [
        features.waterBanks,
        features.bridges,
        features.castles,
        features.walls,
        features.towers,
        features.rocks,
        features.crystals,
      ]) {
        expect(mesh.vertices, isNotEmpty, reason: mesh.name);
        expect(mesh.indices, isNotEmpty, reason: mesh.name);
        expect(mesh.indices.length % 3, 0, reason: mesh.name);
        expect(
          mesh.indices.every(
            (index) => index >= 0 && index < mesh.vertices.length,
          ),
          isTrue,
        );
      }
    },
  );

  test('adds deterministic biome-specific 3D environmental props', () {
    for (final mesh in [
      features.forestProps,
      features.desertProps,
      features.snowProps,
      features.volcanicProps,
    ]) {
      expect(mesh.vertices, isNotEmpty, reason: mesh.name);
      expect(mesh.indices, isNotEmpty, reason: mesh.name);
      expect(
        mesh.vertices.every(
          (vertex) =>
              vertex.position.x.isFinite &&
              vertex.position.y.isFinite &&
              vertex.position.z.isFinite &&
              vertex.normal.x.isFinite &&
              vertex.normal.y.isFinite &&
              vertex.normal.z.isFinite,
        ),
        isTrue,
      );
    }
  });

  test(
    'does not alter the authoritative 96x96 navigation and height grids',
    () {
      expect(map.grid, hasLength(96));
      expect(map.heights, hasLength(96));
      expect(map.grid.every((row) => row.length == 96), isTrue);
      expect(map.heights.every((row) => row.length == 96), isTrue);
    },
  );
}
