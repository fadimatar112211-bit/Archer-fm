import 'dart:math' as math;

import 'package:flutter/material.dart' hide BoxShape;
import 'package:flutter/services.dart';
import 'arena/arena_3d_terrain_data.dart';
import 'arena/arena_map.dart';
import 'package:flutter/scheduler.dart';
import 'package:stage_3d/stage_3d.dart';

const _camera = StageCamera.orbit(
  target: Vector3(0, 0.8, 0),
  yaw: -0.55,
  pitch: 0.68,
  distance: 76,
);

void main() => runApp(const Arena3DSpikeApp());

class Arena3DSpikeApp extends StatelessWidget {
  const Arena3DSpikeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(),
        home: const Arena3DSpikeScene(),
      );
}

class Arena3DSpikeScene extends StatefulWidget {
  const Arena3DSpikeScene({super.key});

  @override
  State<Arena3DSpikeScene> createState() => _Arena3DSpikeSceneState();
}

class _Arena3DSpikeSceneState extends State<Arena3DSpikeScene>
    with SingleTickerProviderStateMixin {
  late final PhysicsWorld _world;
  late final StageScene _scene;
  late final OrbitCamera _fallbackCamera;
  late final Ticker _ticker;
  late final FilamentViewportController _viewport;
  late final RenderEnvironmentController _environment;
  late final RenderLightController _lights;
  late final RenderModelController _models;
  late final PhysicsBodyComponent _rangerBody;
  late final RenderModelComponent _rangerModel;
  late List<TexturedMeshPrototype> _meshes;
  Duration? _lastTick;
  String _status = 'Preparing original arena map';
  bool _terrainReady = false;

  @override
  void initState() {
    super.initState();
    _world = createPhysicsWorld();
    _scene = StageScene();
    _fallbackCamera = OrbitCamera();
    _viewport = FilamentViewportController()..setCamera(_camera);
    _environment = RenderEnvironmentController(
      initialEnvironment: const RenderEnvironment(
        skyColor: Vector3(0.36, 0.55, 0.72),
        ambientIntensity: 38000,
        reflectionIntensity: 0.8,
      ),
    );
    _lights = RenderLightController()
      ..createLight(
        const DirectionalLight(
          direction: Vector3(-0.4, -1, -0.35),
          intensity: 105000,
        ),
      );
    _models = RenderModelController();
    _meshes = [_fallbackGroundMesh()];
    _loadArenaTerrain();

    final ground = PhysicsBodyComponent(
      _world,
      settings: const RigidBodySettings(
        shape: BoxShape(halfWidth: 48, halfHeight: 0.15, halfDepth: 48),
        motionType: MotionType.static,
        transform: PhysicsTransform(position: Vector3(0, -0.15, 0)),
      ),
    );
    _scene.add(StageObject.node('ground', components: [ground]));

    final rangerAsset = _models.loadAsset(
      const ModelAsset(
        assetPath: 'assets/ranger_animated.glb',
        verticalAnchor: ModelVerticalAnchor.bottom,
        castShadows: true,
        receiveShadows: true,
      ),
    );
    _rangerBody = PhysicsBodyComponent(
      _world,
      settings: const RigidBodySettings(
        shape: CapsuleShape(halfHeight: 0.55, radius: 0.32),
        motionType: MotionType.kinematic,
        transform: PhysicsTransform(position: Vector3(-0.8, 0, 0)),
      ),
    );
    _rangerModel = RenderModelComponent(
      controller: _models,
      asset: rangerAsset,
      visualOffset: const Vector3(0, 0, 0),
    );
    _scene.add(
      StageObject.node('archer-fm-ranger', components: [_rangerBody, _rangerModel]),
    );

    final monsterAsset = _models.loadAsset(
      const ModelAsset(
        assetPath: 'assets/stone-golem.glb',
        verticalAnchor: ModelVerticalAnchor.bottom,
        castShadows: true,
        receiveShadows: true,
      ),
    );
    final monsterBody = PhysicsBodyComponent(
      _world,
      settings: const RigidBodySettings(
        shape: CapsuleShape(halfHeight: 0.7, radius: 0.48),
        motionType: MotionType.kinematic,
        transform: PhysicsTransform(position: Vector3(1.1, 0, 0)),
      ),
    );
    _scene.add(
      StageObject.node(
        'archer-fm-stone-golem',
        components: [
          monsterBody,
          RenderModelComponent(controller: _models, asset: monsterAsset),
        ],
      ),
    );

    _ticker = createTicker(_onTick)..start();
  }

  Future<void> _onRendererReady() async {
    try {
      final animations = await _models.getAnimations(_rangerModel.requireInstance);
      if (!mounted) return;
      if (animations.isNotEmpty) {
        _models.playAnimation(
          _rangerModel.requireInstance,
          animationIndex: animations.first.index,
        );
      }
      setState(() {
        _status = animations.isEmpty
            ? 'Filament ready • GLB models loaded'
            : 'Filament ready • Ranger: ${animations.first.name}';
      });
    } catch (error) {
      if (mounted) setState(() => _status = 'Animation check failed: $error');
    }
  }

  void _onTick(Duration elapsed) {
    final previous = _lastTick;
    _lastTick = elapsed;
    if (previous == null) return;
    final delta = (elapsed - previous).inMicroseconds /
        Duration.microsecondsPerSecond;
    _world.step(delta);
    _scene.update(delta);
  }

  Future<void> _loadArenaTerrain() async {
    try {
      final source = await Future.wait([
        rootBundle.loadString('assets/maps/arena/archer_fm_map.json'),
        rootBundle.loadString('assets/maps/arena/nav_grid.txt'),
        rootBundle.loadString('assets/maps/arena/height_map.csv'),
      ]);
      final map = ArenaMap.parse(
        jsonText: source[0],
        navGridText: source[1],
        heightMapCsv: source[2],
      );
      final terrain = Arena3DTerrainData.fromMap(map);
      final features = Arena3DFeatureMeshes.fromMap(map);
      final meshes = <TexturedMeshPrototype>[
        ...terrain.chunks.map(_terrainMesh),
        ...features.all.map(_featureMesh),
      ];
      if (!mounted) return;
      setState(() {
        _meshes = meshes;
        _status = '96×96 arena • 4 biomes • ${features.all.length} structure/water groups';
        _terrainReady = true;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _status = 'Terrain loading failed • fallback active: $error';
          _terrainReady = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scene.dispose();
    _fallbackCamera.dispose();
    _world.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Stack(
          children: [
            Positioned.fill(
              child: _terrainReady
                  ? FilamentViewport(
                      cube: _rangerBody.transform,
                      fallbackCamera: _fallbackCamera,
                      controller: _viewport,
                      environmentController: _environment,
                      lightController: _lights,
                      modelController: _models,
                      meshPrototypes: _meshes,
                      onRendererReady: _onRendererReady,
                    )
                  : const Center(child: CircularProgressIndicator()),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Container(
                  margin: const EdgeInsets.all(12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xdd101820),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'ARCHER FM • 3D RENDERER SPIKE\n$_status',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}


TexturedMeshPrototype _terrainMesh(Arena3DTerrainChunk chunk) {
  const side = Arena3DTerrainData.verticesPerSide;
  const cells = Arena3DTerrainData.cellsPerSide;
  final texture = MeshTexturePrototype(
    primaryColor: Color(chunk.groundLowColor),
    secondaryColor: Color(chunk.groundHighColor),
    repeatU: 12,
    repeatV: 12,
  );
  final vertices = <MeshVertex>[];
  for (var row = 0; row < side; row++) {
    for (var col = 0; col < side; col++) {
      final current = chunk.vertices[row * side + col];
      final left = chunk.vertices[row * side + (col == 0 ? 0 : col - 1)];
      final right = chunk.vertices[row * side + (col == cells ? cells : col + 1)];
      final north = chunk.vertices[(row == 0 ? 0 : row - 1) * side + col];
      final south = chunk.vertices[(row == cells ? cells : row + 1) * side + col];
      final dx = right.x - left.x;
      final dz = north.z - south.z;
      final slopeX = dx == 0 ? 0.0 : (right.y - left.y) / dx;
      final slopeZ = dz == 0 ? 0.0 : (north.y - south.y) / dz;
      final nx = -slopeX;
      const ny = 1.0;
      final nz = -slopeZ;
      final length = math.sqrt(nx * nx + ny * ny + nz * nz);
      vertices.add(MeshVertex(
        position: Vector3(current.x, current.y, current.z),
        uv: Offset(col / cells, row / cells),
        normal: Vector3(nx / length, ny / length, nz / length),
      ));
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
  final vertices = mesh.vertices.map((vertex) => MeshVertex(
    position: Vector3(
      vertex.position.x,
      vertex.position.y,
      vertex.position.z,
    ),
    uv: Offset(vertex.u, vertex.v),
    normal: Vector3(
      vertex.normal.x,
      vertex.normal.y,
      vertex.normal.z,
    ),
  )).toList(growable: false);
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

TexturedMeshPrototype _fallbackGroundMesh() {
  const texture = MeshTexturePrototype(
    primaryColor: Color(0xff315b36),
    secondaryColor: Color(0xff6d8c45),
    repeatU: 12,
    repeatV: 12,
  );
  return TexturedMeshPrototype.plane(
    width: 96,
    depth: 96,
    texture: texture,
    material: MeshMaterialPrototype.checker(texture, roughnessFactor: 0.96),
  );
}
