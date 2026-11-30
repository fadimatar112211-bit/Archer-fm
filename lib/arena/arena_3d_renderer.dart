import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:stage_3d/stage_3d.dart';

import '../hero/hero3d.dart';
import '../monsters/monster3d.dart';
import '../monsters/monster_assets.dart';
import '../monsters/monster_models.dart';
import 'arena_3d_terrain_data.dart';
import 'arena_camera.dart';
import 'arena_map.dart';
import 'arena_match.dart';

/// Android Filament renderer for the authoritative four-biome ArenaMap.
///
/// Gameplay remains owned by ArenaMatch. This widget only mirrors its actor
/// transforms and animation states into a visual 3D scene.
class Arena3DRenderer extends StatefulWidget {
  const Arena3DRenderer({
    super.key,
    required this.map,
    required this.match,
    required this.camera,
    required this.heroes,
    required this.monsters,
    this.onReady,
    this.onError,
  });

  final ArenaMap map;
  final ArenaMatch match;
  final ArenaCamera camera;
  final Map<String, Hero3D> heroes;
  final Map<String, Monster3D> monsters;
  final VoidCallback? onReady;
  final ValueChanged<String>? onError;

  @override
  State<Arena3DRenderer> createState() => _Arena3DRendererState();
}

class _Arena3DActor {
  const _Arena3DActor({
    required this.instance,
    required this.assetKey,
    this.animation,
  });

  final RenderModelInstance instance;
  final String assetKey;
  final String? animation;
}

class _Arena3DRendererState extends State<Arena3DRenderer>
    with SingleTickerProviderStateMixin {
  late final OrbitCamera _fallbackCamera;
  late final FilamentViewportController _viewport;
  late final RenderEnvironmentController _environment;
  late final RenderLightController _lights;
  late final RenderModelController _models;
  late final List<TexturedMeshPrototype> _meshes;
  final Map<String, RenderModelAsset> _assets = {};
  final Map<String, List<ModelAnimation>> _clips = {};
  final Map<String, _Arena3DActor> _actors = {};
  bool _rendererReady = false;
  String? _error;
  late final Ticker _syncTicker;
  Duration _lastSync = Duration.zero;
  double? _lastCameraX;
  double? _lastCameraY;
  double? _lastCameraZoom;

  @override
  void initState() {
    super.initState();
    _fallbackCamera = OrbitCamera();
    _viewport = FilamentViewportController();
    _environment = RenderEnvironmentController(
      initialEnvironment: const RenderEnvironment(
        skyColor: Vector3(0.35, 0.58, 0.78),
        ambientIntensity: 42000,
        reflectionIntensity: 0.85,
      ),
    );
    _lights = RenderLightController()
      ..createLight(
        const DirectionalLight(
          direction: Vector3(-0.45, -1.0, -0.35),
          intensity: 115000,
        ),
      );
    _models = RenderModelController();
    _syncTicker = createTicker(_onSyncTick);
    final terrain = Arena3DTerrainData.fromMap(widget.map);
    final features = Arena3DFeatureMeshes.fromMap(widget.map);
    _meshes = [
      ...terrain.chunks.map(_terrainMesh),
      ...features.all.map(_featureMesh),
    ];
    _updateCamera();
  }

  void _onSyncTick(Duration elapsed) {
    if (!_rendererReady ||
        elapsed - _lastSync < const Duration(milliseconds: 33)) {
      return;
    }
    _lastSync = elapsed;
    _updateCamera();
    _syncActors();
  }

  void _updateCamera() {
    final x = widget.camera.targetX;
    final z = widget.camera.targetY;
    final zoom = widget.camera.zoom;
    if (_lastCameraX == x && _lastCameraY == z && _lastCameraZoom == zoom) {
      return;
    }
    _lastCameraX = x;
    _lastCameraY = z;
    _lastCameraZoom = zoom;
    final y = widget.map.heightAtWorld(x, z) + 1.1;
    final distance = (1400 / widget.camera.zoom).clamp(48.0, 155.0).toDouble();
    _viewport.setCamera(
      StageCamera.orbit(
        target: Vector3(x, y, z),
        yaw: -0.55,
        pitch: 0.68,
        distance: distance,
      ),
    );
  }

  Future<void> _onRendererReady() async {
    if (_rendererReady) return;
    try {
      for (final heroId in const ['ranger', 'flame', 'shadow', 'storm']) {
        _registerAsset(
          'hero:$heroId',
          'assets/heroes/$heroId/model/${heroId}_animated.glb',
        );
      }
      for (final type in MonsterType.values) {
        final asset = MonsterAssetCatalog.forType3D(type);
        _registerAsset('monster:${type.name}', asset.glb);
      }
      _rendererReady = true;
      _updateCamera();
      _syncActors();
      _lastSync = Duration.zero;
      _syncTicker.start();
      widget.onReady?.call();
      if (mounted) setState(() {});
    } catch (error) {
      widget.onError?.call(error.toString());
      if (mounted) setState(() => _error = error.toString());
    }
  }

  void _registerAsset(String key, String path) {
    final asset = _models.loadAsset(
      ModelAsset(
        assetPath: path,
        normalizedScale: 1.65,
        verticalAnchor: ModelVerticalAnchor.bottom,
        castShadows: true,
        receiveShadows: true,
      ),
    );
    _assets[key] = asset;
  }

  void _syncActors() {
    if (!_rendererReady) return;
    final active = <String>{};

    for (final hero in widget.match.heroes) {
      final id = hero.id;
      active.add(id);
      final view = widget.heroes[id];
      final key = 'hero:${hero.heroId}';
      final direction = Offset(hero.facingX, hero.facingY);
      final yaw = direction.distance > 0.01
          ? math.atan2(direction.dx, direction.dy)
          : 0.0;
      final animation = !hero.isAlive
          ? 'death'
          : (view?.anim ?? 'idle').toLowerCase();
      _syncActor(
        id: id,
        assetKey: key,
        x: hero.x,
        z: hero.y,
        yaw: yaw,
        // Include the strike serial so every buffered combo hit restarts the
        // GLB attack clip, even when two adjacent hits use the same clip.
        animation: _heroClip(animation, view?.attackSerial ?? 0),
      );
    }

    for (final unit in [
      ...widget.match.liveMonsters,
      ...widget.match.dyingMonsters,
    ]) {
      final id = unit.id;
      active.add(id);
      final view = widget.monsters[id];
      final aim = view?.aim ?? Offset(0, 1);
      final worldAim = ArenaCamera.screenVectorToWorld(aim);
      final yaw = worldAim.distance > 0.01
          ? math.atan2(worldAim.dx, worldAim.dy)
          : 0.0;
      final animation = view?.anim ?? (unit.isAlive ? 'Idle' : 'Die');
      _syncActor(
        id: id,
        assetKey: 'monster:${unit.type.name}',
        x: unit.positionX,
        z: unit.positionY,
        yaw: yaw,
        animation: _monsterClip(animation),
        visible:
            unit.ownerId == widget.match.localHero.ownerId ||
            widget.match.visibleToLocal(unit.positionX, unit.positionY),
      );
    }

    for (final id in _actors.keys.toList(growable: false)) {
      if (active.contains(id)) continue;
      final actor = _actors.remove(id)!;
      _models.destroyInstance(actor.instance);
    }
  }

  void _syncActor({
    required String id,
    required String assetKey,
    required double x,
    required double z,
    required double yaw,
    required String animation,
    bool visible = true,
  }) {
    final asset = _assets[assetKey];
    if (asset == null) return;
    final mapHeight = widget.map.heightAtWorld(x, z);
    final position = visible
        ? Vector3(x, mapHeight + 0.04, z)
        : Vector3(x, -1000, z);
    final halfYaw = yaw / 2;
    final transform = PhysicsTransform(
      position: position,
      rotation: Quaternion(0, math.sin(halfYaw), 0, math.cos(halfYaw)),
    );
    var actor = _actors[id];
    if (actor == null || actor.assetKey != assetKey) {
      if (actor != null) _models.destroyInstance(actor.instance);
      final instance = _models.createInstance(asset, transform: transform);
      actor = _Arena3DActor(instance: instance, assetKey: assetKey);
      _actors[id] = actor;
      _loadAnimations(id, actor, animation);
    } else {
      _models.setTransform(actor.instance, transform);
      if (actor.animation != animation) {
        _playAnimation(id, actor, animation);
      }
    }
  }

  Future<void> _loadAnimations(
    String id,
    _Arena3DActor actor,
    String desired,
  ) async {
    try {
      final clips = await _models.getAnimations(actor.instance);
      if (!mounted || !_actors.containsKey(id)) return;
      _clips[actor.assetKey] = clips;
      _playAnimation(id, actor, desired);
    } catch (error) {
      debugPrint('3D actor animation discovery failed ($id): $error');
    }
  }

  void _playAnimation(String id, _Arena3DActor actor, String desired) {
    final clips = _clips[actor.assetKey];
    if (clips == null || clips.isEmpty) return;
    // GLBs currently expose one attack and one skill clip each. Keep
    // the logical combo/ultimate slot in actor.animation so every hit/slot
    // restarts the corresponding GLB clip, while resolving its shared clip name.
    final wanted = desired.startsWith('attack:')
        ? 'attack'
        : (desired.startsWith('skill:') ? 'skill' : desired.toLowerCase());
    ModelAnimation? selected;
    for (final item in clips) {
      if (item.name.toLowerCase() == wanted) {
        selected = item;
        break;
      }
    }
    if (selected == null) {
      for (final item in clips) {
        if (item.name.toLowerCase().contains(wanted)) {
          selected = item;
          break;
        }
      }
    }
    final clip = selected ?? clips.first;
    _models.playAnimation(
      actor.instance,
      animationIndex: clip.index,
      loop: wanted == 'idle' || wanted == 'run' || wanted == 'walk',
    );
    _actors[id] = _Arena3DActor(
      instance: actor.instance,
      assetKey: actor.assetKey,
      animation: desired,
    );
  }

  String _heroClip(String animation, int attackSerial) {
    if (animation.startsWith('attack')) return 'attack:$attackSerial';
    if (animation.startsWith('ult')) return 'skill:${animation.substring(3)}';
    if (animation == 'skill') return 'skill:1';
    if (animation == 'dash') return 'dodge';
    if (animation == 'hurt') return 'hit';
    if (animation == 'death') return 'death';
    if (animation == 'run' || animation == 'walk') return animation;
    return 'idle';
  }

  String _monsterClip(String animation) {
    switch (animation.toLowerCase()) {
      case 'walk':
        return 'Walk';
      case 'run':
        return 'Run';
      case 'attack':
        return 'Attack';
      case 'roar':
        return 'Roar';
      case 'hit':
        return 'Hit';
      case 'die':
        return 'Die';
      default:
        return 'Idle';
    }
  }

  @override
  void dispose() {
    _syncTicker.dispose();
    for (final actor in _actors.values) {
      _models.destroyInstance(actor.instance);
    }
    for (final asset in _assets.values) {
      _models.unloadAsset(asset);
    }
    _actors.clear();
    _assets.clear();
    _models.detach();
    _fallbackCamera.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      FilamentViewport(
        cube: const PhysicsTransform(position: Vector3(0, 0, 0)),
        fallbackCamera: _fallbackCamera,
        controller: _viewport,
        environmentController: _environment,
        lightController: _lights,
        modelController: _models,
        meshPrototypes: _meshes,
        onRendererReady: _onRendererReady,
      ),
      if (_error != null)
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              '3D renderer: $_error',
              style: const TextStyle(color: Colors.orangeAccent),
            ),
          ),
        ),
    ],
  );
}

TexturedMeshPrototype _terrainMesh(Arena3DTerrainChunk chunk) {
  const side = Arena3DTerrainData.verticesPerSide;
  const cells = Arena3DTerrainData.cellsPerSide;
  // The checker preview texture was repeating twelve times per chunk,
  // making the battlefield read as a tiled grid instead of natural terrain.
  // Keep the biome's authored palette but use one blended ground tone; the
  // height mesh, lighting and biome props provide the terrain variation.
  final groundColor = Color.lerp(
    Color(chunk.groundLowColor),
    Color(chunk.groundHighColor),
    0.52,
  )!;
  final texture = MeshTexturePrototype(
    primaryColor: groundColor,
    secondaryColor: groundColor,
    repeatU: 1,
    repeatV: 1,
  );
  final vertices = <MeshVertex>[];
  for (var row = 0; row < side; row++) {
    for (var col = 0; col < side; col++) {
      final current = chunk.vertices[row * side + col];
      final left = chunk.vertices[row * side + (col == 0 ? 0 : col - 1)];
      final right =
          chunk.vertices[row * side + (col == cells ? cells : col + 1)];
      final north = chunk.vertices[(row == 0 ? 0 : row - 1) * side + col];
      final south =
          chunk.vertices[(row == cells ? cells : row + 1) * side + col];
      final dx = right.x - left.x;
      final dz = north.z - south.z;
      final slopeX = dx == 0 ? 0.0 : (right.y - left.y) / dx;
      final slopeZ = dz == 0 ? 0.0 : (north.y - south.y) / dz;
      final nx = -slopeX;
      const ny = 1.0;
      final nz = -slopeZ;
      final length = math.sqrt(nx * nx + ny * ny + nz * nz);
      vertices.add(
        MeshVertex(
          position: Vector3(current.x, current.y, current.z),
          uv: Offset(col / cells, row / cells),
          normal: Vector3(nx / length, ny / length, nz / length),
        ),
      );
    }
  }
  return TexturedMeshPrototype(
    vertices: vertices,
    indices: chunk.indices,
    material: MeshMaterialPrototype.checker(
      texture,
      roughnessFactor: 0.96,
      doubleSided: true,
    ),
  );
}

TexturedMeshPrototype _featureMesh(Arena3DMeshData mesh) {
  final base = Color(mesh.color);
  final texture = MeshTexturePrototype(
    primaryColor: base,
    secondaryColor: Color.lerp(base, Colors.white, 0.12)!,
    repeatU: 2,
    repeatV: 2,
  );
  final vertices = mesh.vertices
      .map(
        (vertex) => MeshVertex(
          position: Vector3(
            vertex.position.x,
            vertex.position.y,
            vertex.position.z,
          ),
          uv: Offset(vertex.u, vertex.v),
          normal: Vector3(vertex.normal.x, vertex.normal.y, vertex.normal.z),
        ),
      )
      .toList(growable: false);
  final isWater = mesh.name == 'water';
  final isCrystal = mesh.name == 'crystals';
  return TexturedMeshPrototype(
    vertices: vertices,
    indices: mesh.indices,
    material: MeshMaterialPrototype.checker(
      texture,
      metallicFactor: isCrystal ? 0.28 : (isWater ? 0.12 : 0.0),
      roughnessFactor: isWater ? 0.24 : (isCrystal ? 0.32 : 0.88),
      doubleSided: true,
    ),
  );
}
