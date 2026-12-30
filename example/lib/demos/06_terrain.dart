// ignore_for_file: file_names
import 'package:image/image.dart' as img;
import 'demo_scene.dart';

// ignore: camel_case_types
class TerrainScene_06 extends DemoScene {
  M3TiledTerrain? _tiledTerrain;
  final _terrainSize = 512.0;

  M3Entity? _terrainEntity;
  M3Texture? _terrainTexture; // owned diffuse texture of heightmap terrain
  Future<void> _setupQueue = Future.value(); // serializes terrain rebuilds
  M3HeightField? _heightField; // stored for height sampling
  double _terrainZOffset = 0.0; // world-Z offset applied to terrain mesh
  bool _useHeightmap = true;
  bool _useTiled = true;
  bool _useLod = true;
  double _waterHeight = 0.0;

  double get _minWaterHeight => -8.0;
  double get _maxWaterHeight => 8.0;

  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();
    initDemoLighting();

    renderEngine.options.debug.showLight = false;
    renderEngine.options.debug.lightBulb = false;
    renderEngine.options.shader.fog = true;
    fog.planeHeight = 6.0;
    fog.start = 700;
    fog.depth = 70;

    camera.farClip = 800;
    camera.refreshProjectionMatrix();
    camera.setEuler(pi * 0.8, -pi / 9, 0, distance: 80);
    M3Log.i('TerrainScene', 'Camera: $camera');
    // 2. Add Skybox
    skybox = M3Skybox(M3Texture.createDefaultIBLCube());

    // 3. Load Heightmap & Diffuse Texture, then Setup Terrain
    final buffer = await M3ResourceManager.loadBuffer('assets/example/Height16.png');
    final image = img.decodeImage(buffer.asUint8List());
    if (image == null) throw Exception('Failed to decode heightmap');
    _terrainTexture = await M3Texture.fromPath('example/HeightDiffuse.jpg');
    _heightField = M3HeightField.fromHeightmap(
      image,
      _terrainSize,
      _terrainSize,
      widthSegments: 512,
      heightSegments: 512,
      maxHeight: 1500.0,
    );
    await _setupTerrain();

    // 4. Add Water
    await addWater(_terrainSize, _terrainSize, _waterHeight);

    // 5. Add Mesh List
    _initMeshList();

    for (int i = 0; i < 1; i++) {
      final axisMesh = M3Resources.axisGizmoMesh.clone();
      addMesh(axisMesh, Vector3(0, 100.0 * i, 10));
    }
  }

  void _initMeshList() {
    M3Texture texGrid = M3Texture.createCheckerboard(size: 5);
    M3Texture texGrid2 = M3Texture.createCheckerboard(size: 6);

    final geomBox = M3BoxGeom(2, 3, 6);
    final geomSphere = M3SphereGeom(2.5);
    final geomCylinder = M3CylinderGeom(topRadius: 0.5, bottomRadius: 1.5, height: 6, heightSegments: 2);
    final geomTorus = M3TorusGeom(2, 0.6);

    // 06-3: cylinder geometry
    final mtrCylinder = M3Material()
      ..setMatte()
      ..diffuseTexture = texGrid;

    final mtrBox = M3Material()..diffuseTexture = texGrid;
    final mtrTorus = M3Material()..diffuseTexture = texGrid2;

    for (int i = 0; i <= 10; i++) {
      final double posX = i * 10 - 50;
      final double posY = 5;
      // Place objects 5 units above the terrain surface at (posX, posY)
      final double posZ = _terrainSurfaceZ(posX, posY) + 10;
      final rot = i * pi / 15;
      // 06-2: sphere geometry
      final mtrSphere = M3Material()
        ..diffuse = Vector4(1, 0.3, 0, 1)
        ..specular = Vector3.all(0.6)
        ..shininess = i * 10 + 8
        // ..reflection = i * 0.1
        // ..metallic = i * 0.1
        // ..roughness = 1.0 - i * 0.1
        ..diffuseTexture = texGrid2;
      final meshSphere = M3Mesh(geomSphere, material: mtrSphere);
      meshSphere.name = 'SphereMesh';

      addMesh(meshSphere, Vector3(posX, posY, posZ));

      final meshCylinder = M3Mesh(geomCylinder, material: mtrCylinder);
      meshCylinder.name = 'CylinderMesh';
      final cylinder = addMesh(meshCylinder, Vector3(posX, posY + 5, posZ + 3))..color = Vector4(1, 1, 0, 1);
      cylinder.rotation.setEuler(rot, 0, 0);

      // 06-3: box geometry
      final box = addMesh(M3Mesh(geomBox, material: mtrBox), Vector3(posX / 2, posY + 10, posZ + 2));
      box.mesh.name = 'BoxMesh';
      box.rotation.setEuler(0, 0, rot);

      // 06-4: torus geometry
      final torus = addMesh(M3Mesh(geomTorus, material: mtrTorus), Vector3(posX, posY + 15, posZ + 1));
      torus.mesh.name = 'TorusMesh';
      torus.rotation.setEuler(0, rot, 0);
    }
  }

  /// Returns the terrain surface Z at the given world XY position.
  /// Falls back to [_terrainZOffset] if no height field is available.
  double _terrainSurfaceZ(double x, double y) {
    if (!_useHeightmap) return _terrainZOffset;
    final hf = _heightField;
    if (hf == null) return _terrainZOffset;
    return hf.heightAt(x, y) + _terrainZOffset;
  }

  void _disposeTerrain() {
    if (_terrainEntity != null) {
      entities.remove(_terrainEntity);
      if (_tiledTerrain != null) {
        _tiledTerrain!.dispose();
        _tiledTerrain = null;
      } else {
        for (final subMesh in _terrainEntity!.mesh.subMeshes) {
          subMesh.geom.dispose();
        }
      }
      _terrainEntity = null;
    }
  }

  @override
  void dispose() {
    _disposeTerrain();
    _terrainTexture?.dispose();
    _terrainTexture = null;
    super.dispose();
  }

  /// Rebuilds are queued so overlapping UI toggles cannot interleave across
  /// the awaits below (which would orphan the earlier terrain's GL resources).
  Future<void> _setupTerrain() {
    final next = _setupQueue.then((_) => _setupTerrainImpl());
    _setupQueue = next.catchError((Object _) {});
    return next;
  }

  Future<void> _setupTerrainImpl() async {
    final wasPaused = M3AppEngine.instance.isPaused;
    if (!wasPaused) {
      M3AppEngine.instance.pause();
    }

    _disposeTerrain();

    final mtrTerrain = M3Material()..setMatte();
    M3Mesh terrainMesh;

    final terrainSegments = 512;
    final tileSegments = 32;
    final maxHeight = 1500.0;

    if (_useHeightmap) {
      mtrTerrain.diffuseTexture = _terrainTexture!;
      final hf = _heightField!;
      if (_useTiled) {
        // Mode 1: Tiled + Heightmap

        _tiledTerrain = M3TiledTerrain.fromHeightField(
          hf,
          _terrainSize,
          _terrainSize,
          tileWidthSegments: tileSegments,
          tileHeightSegments: tileSegments,
          maxHeight: maxHeight,
          material: mtrTerrain,
        );
        terrainMesh = _tiledTerrain!.mesh;
      } else {
        // Mode 2: Single Mesh + Heightmap
        _tiledTerrain = null;
        final terrainGeom = M3TerrainGeom.fromHeightField(hf, _terrainSize, _terrainSize, maxHeight: maxHeight);
        terrainMesh = M3Mesh(terrainGeom, material: mtrTerrain);
      }
    } else {
      mtrTerrain.diffuse = Vector4(0.4, 0.6, 0.3, 1.0); // Grass green

      if (_useTiled) {
        // Mode 3: Tiled + Procedural Noise
        _tiledTerrain = M3TiledTerrain.build(
          _terrainSize,
          _terrainSize,
          widthSegments: terrainSegments,
          heightSegments: terrainSegments,
          tileWidthSegments: tileSegments,
          tileHeightSegments: tileSegments,
          maxHeight: 16.0,
          noiseScale: 0.08,
          mtrTile: mtrTerrain,
        );
        terrainMesh = _tiledTerrain!.mesh;
      } else {
        // Mode 4: Single Mesh + Procedural Noise
        _tiledTerrain = null;
        final terrainGeom = M3TerrainGeom(
          _terrainSize,
          _terrainSize,
          widthSegments: terrainSegments,
          heightSegments: terrainSegments,
          maxHeight: 16.0,
          noiseScale: 0.08,
        );
        terrainMesh = M3Mesh(terrainGeom, material: mtrTerrain);
      }
    }

    if (_tiledTerrain != null) {
      _tiledTerrain!.enableLod = _useLod;
    }

    double terrainZ = _useHeightmap ? -36 : -12;
    _terrainZOffset = terrainZ;
    _terrainEntity = addMesh(terrainMesh, Vector3(0, 0, terrainZ));
    if (!wasPaused) {
      M3AppEngine.instance.resume();
    }
  }

  @override
  void update(double delta) {
    super.update(delta);

    const double rot = pi / 15;
    int indexBox = 0;
    int indexTorus = 0;
    int indexCylinder = 0;
    for (final e in entities) {
      if (e.mesh.name == 'BoxMesh') {
        e.setEuler(0, 0, totalTime + rot * indexBox * 0.3);
        indexBox++;
      }

      if (e.mesh.name == 'TorusMesh') {
        e.setEuler(0, totalTime + rot * indexTorus, 0);
        indexTorus++;
      }

      if (e.mesh.name == 'CylinderMesh') {
        e.setEuler(totalTime + rot * indexCylinder * 0.6, 0, 0);
        indexCylinder++;
      }
    }

    // update Lod by camera position every frame
    if (_tiledTerrain != null) {
      _tiledTerrain!.updateLod(camera.position, worldMatrix: _terrainEntity?.worldMatrix);
    }
  }

  @override
  Widget buildUI(BuildContext context) {
    return StatefulBuilder(
      builder: (context, setUIState) {
        return SafeArea(
          bottom: false,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(12)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.lightGreen,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: () async {
                        _useHeightmap = !_useHeightmap;
                        await _setupTerrain();
                        _waterHeight = _waterHeight.clamp(_minWaterHeight, _maxWaterHeight);
                        water?.setSurfacePlane(constant: -_waterHeight);
                        setUIState(() {});
                      },
                      child: Text(
                        _useHeightmap ? "HtMap" : "Noise",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 6),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: !_useTiled ? Colors.cyan : (_useLod ? Colors.orangeAccent : Colors.grey),
                        foregroundColor: Colors.black,
                      ),
                      onPressed: () async {
                        if (!_useTiled) {
                          // Single -> Tile LOD on
                          _useTiled = true;
                          _useLod = true;
                          await _setupTerrain();
                        } else if (_useLod) {
                          // Tile LOD on -> Tile LOD off
                          _useLod = false;
                          _tiledTerrain?.enableLod = false;
                        } else {
                          // Tile LOD off -> Single
                          _useTiled = false;
                          await _setupTerrain();
                        }
                        _waterHeight = _waterHeight.clamp(_minWaterHeight, _maxWaterHeight);
                        water?.setSurfacePlane(constant: -_waterHeight);
                        setUIState(() {});
                      },
                      child: Text(
                        !_useTiled ? "Single" : (_useLod ? "Tile LOD on" : "Tile LOD off"),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 200,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Water",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      Switch(
                        value: water?.visible ?? true,
                        activeThumbColor: Colors.lightGreen,
                        onChanged: (value) {
                          if (water != null) {
                            water!.visible = value;
                            setUIState(() {});
                          }
                        },
                      ),
                    ],
                  ),
                ),
                if (water?.visible ?? true) ...[
                  const SizedBox(height: 4),
                  SizedBox(
                    width: 200,
                    child: Row(
                      children: [
                        Text(
                          "Height=${_waterHeight.toStringAsFixed(1)}",
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                            ),
                            child: Slider(
                              value: _waterHeight.clamp(_minWaterHeight, _maxWaterHeight),
                              min: _minWaterHeight,
                              max: _maxWaterHeight,
                              activeColor: Colors.lightGreen,
                              inactiveColor: Colors.white24,
                              onChanged: (value) {
                                _waterHeight = value;
                                water?.setSurfacePlane(constant: -_waterHeight);
                                setUIState(() {});
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    child: Row(
                      children: [
                        Text(
                          "Distort=${(water?.waveDistortion ?? 3.0).toStringAsFixed(1)}",
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                            ),
                            child: Slider(
                              value: (water?.waveDistortion ?? 3.0).clamp(0.0, 20.0),
                              min: 0.0,
                              max: 20.0,
                              activeColor: Colors.lightGreen,
                              inactiveColor: Colors.white24,
                              onChanged: (value) {
                                if (water != null) {
                                  water!.waveDistortion = value;
                                  setUIState(() {});
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Reflection",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Switch(
                          value: water?.reflectionEnabled ?? false,
                          activeThumbColor: Colors.lightGreen,
                          onChanged: (value) {
                            if (water != null) {
                              water!.reflectionEnabled = value;
                              setUIState(() {});
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Refraction",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Switch(
                          value: water?.refractionEnabled ?? false,
                          activeThumbColor: Colors.lightGreen,
                          onChanged: (value) {
                            if (water != null) {
                              water!.refractionEnabled = value;
                              setUIState(() {});
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Foam",
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Switch(
                          value: water?.enableFoam ?? false,
                          activeThumbColor: Colors.lightGreen,
                          onChanged: (value) {
                            if (water != null) {
                              water!.enableFoam = value;
                              setUIState(() {});
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  if (water?.enableFoam ?? false) ...[
                    const SizedBox(height: 2),
                    SizedBox(
                      width: 200,
                      child: Row(
                        children: [
                          Text(
                            "Dist=${(water?.foamDistance ?? 1.2).toStringAsFixed(1)}",
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 4,
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                              ),
                              child: Slider(
                                value: (water?.foamDistance ?? 1.2).clamp(0.1, 10.0),
                                min: 0.1,
                                max: 10.0,
                                activeColor: Colors.lightGreen,
                                inactiveColor: Colors.white24,
                                onChanged: (value) {
                                  if (water != null) {
                                    water!.foamDistance = value;
                                    setUIState(() {});
                                  }
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: Row(
                        children: [
                          Text(
                            "Intensity=${(water?.foamIntensity ?? 0.85).toStringAsFixed(2)}",
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 4,
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                              ),
                              child: Slider(
                                value: (water?.foamIntensity ?? 0.85).clamp(0.0, 1.0),
                                min: 0.0,
                                max: 1.0,
                                activeColor: Colors.lightGreen,
                                inactiveColor: Colors.white24,
                                onChanged: (value) {
                                  if (water != null) {
                                    water!.foamIntensity = value;
                                    setUIState(() {});
                                  }
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 2),
                  SizedBox(
                    width: 200,
                    child: Row(
                      children: [
                        Text(
                          "Edge=${(water?.edgeDistortionDistance ?? 2.5).toStringAsFixed(1)}",
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                            ),
                            child: Slider(
                              value: (water?.edgeDistortionDistance ?? 2.5).clamp(0.1, 10.0),
                              min: 0.1,
                              max: 10.0,
                              activeColor: Colors.lightGreen,
                              inactiveColor: Colors.white24,
                              onChanged: (value) {
                                if (water != null) {
                                  water!.edgeDistortionDistance = value;
                                  setUIState(() {});
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
