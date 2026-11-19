import 'demo_scene.dart';

enum InstancingMode {
  instancedMesh, // Mode 1: Single M3InstancedMesh entity
  multiEntities,  // Mode 2: Multiple M3Entity objects sharing M3Mesh
}

/// Demo demonstrating hardware instanced rendering (`drawInstanced`)
/// Compares:
/// 1. `M3InstancedMesh` (single entity with internal packed buffer)
/// 2. Multi `M3Entity` (individual scene entities batched dynamically via instanceBuffer)
class InstancingDemo extends DemoScene {
  static const int countX = 20;
  static const int countY = 25;
  static const int countZ = 20;
  static const int totalInstances = countX * countY * countZ; // 2,000 instances

  InstancingMode mode = InstancingMode.instancedMesh;

  late M3Material _sharedMaterial;
  late M3Mesh _sharedMesh;

  // Mode 1
  late M3InstancedMesh _instancedMesh;

  // Mode 2
  final List<M3Entity> _multiEntities = [];

  double _time = 0.0;
  double _cpuUpdateTimeMs = 0.0;

  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    camera.setEuler(0.4, -0.6, 0.0, distance: 35.0);

    _sharedMaterial = M3Material()
      ..diffuse = Vector4(1.0, 1.0, 1.0, 1.0)
      ..receiveShadow = true;

    _sharedMesh = M3Mesh(M3Resources.unitCylinder, material: _sharedMaterial);

    // Initialize Mode 1
    _instancedMesh = M3InstancedMesh(M3Resources.unitCylinder, material: _sharedMaterial, maxInstances: totalInstances);

    // Initialize Mode 2 entities and set colors for both modes
    final tempColor = Vector4(1, 1, 1, 1);
    int colorIdx = 0;
    for (int y = 0; y < countY; y++) {
      for (int z = 0; z < countZ; z++) {
        for (int x = 0; x < countX; x++) {
          final r = x / (countX - 1);
          final g = y / (countY - 1);
          final b = z / (countZ - 1);
          tempColor.setValues(r, g, b, 1.0);

          // Set color for M3InstancedMesh (Mode 1)
          _instancedMesh.setColorAt(colorIdx, tempColor);

          // Set color for M3Entity (Mode 2)
          final entity = M3Entity(mesh: _sharedMesh)
            ..color = Vector4(r, g, b, 1.0);
          _multiEntities.add(entity);

          colorIdx++;
        }
      }
    }

    _applyMode(mode);
  }

  void _applyMode(InstancingMode newMode) {
    mode = newMode;
    removeAllEntities();

    if (mode == InstancingMode.instancedMesh) {
      addEntity(_instancedMesh);
    } else {
      for (final entity in _multiEntities) {
        addEntity(entity);
      }
    }
    _updateCubeTransforms(_time);
  }

  void toggleMode() {
    final next = mode == InstancingMode.instancedMesh
        ? InstancingMode.multiEntities
        : InstancingMode.instancedMesh;
    _applyMode(next);
  }

  void _updateCubeTransforms(double t) {
    final stopwatch = Stopwatch()..start();

    final tempMat = Matrix4.identity();
    final translation = Vector3.zero();
    final rotation = Quaternion.identity();
    final scaleVec = Vector3.zero();

    const double spacing = 1.6;
    final double offsetX = (countX - 1) * spacing * 0.5;
    final double offsetY = (countY - 1) * spacing * 0.5;
    final double offsetZ = (countZ - 1) * spacing * 0.5;

    final isInstanced = mode == InstancingMode.instancedMesh;
    int idx = 0;

    for (int y = 0; y < countY; y++) {
      for (int z = 0; z < countZ; z++) {
        for (int x = 0; x < countX; x++) {
          final double px = x * spacing - offsetX;
          final double py = y * spacing - offsetY + sin(t * 2.0 + (x + z) * 0.3) * 0.8;
          final double pz = z * spacing - offsetZ;

          final double rot = t * 1.5 + (x * 0.2 + z * 0.1);
          final double s = 0.45 + 0.1 * sin(t * 3.0 + (x ^ z) * 0.5);

          if (isInstanced) {
            translation.setValues(px, py, pz);
            rotation.setEuler(rot, rot * 0.5, 0.0);
            scaleVec.setValues(s, s, s);
            tempMat.setFromTranslationRotationScale(translation, rotation, scaleVec);
            _instancedMesh.setMatrixAt(idx, tempMat);
          } else {
            final entity = _multiEntities[idx];
            entity.position.setValues(px, py, pz);
            entity.rotation.setEuler(rot, rot * 0.5, 0.0);
            entity.scale.setValues(s, s, s);
            entity.markDirty();
          }
          idx++;
        }
      }
    }

    stopwatch.stop();
    _cpuUpdateTimeMs = stopwatch.elapsedMicroseconds / 1000.0;
  }

  @override
  void update(double delta) {
    super.update(delta);
    _time += delta;
    _updateCubeTransforms(_time);
  }

  @override
  Widget buildUI(BuildContext context) {
    return Positioned(
      left: 16,
      top: 16,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Instancing Demo ($totalInstances instances)',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: mode == InstancingMode.instancedMesh ? Colors.green : Colors.grey.shade800,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    onPressed: () => _applyMode(InstancingMode.instancedMesh),
                    child: const Text('1. M3InstancedMesh', style: TextStyle(fontSize: 11)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: mode == InstancingMode.multiEntities ? Colors.green : Colors.grey.shade800,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    onPressed: () => _applyMode(InstancingMode.multiEntities),
                    child: const Text('2. Multi Entities', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Mode: ${mode == InstancingMode.instancedMesh ? "M3InstancedMesh (1 entity)" : "Multi M3Entity ($totalInstances entities)"}',
                style: TextStyle(color: Colors.cyanAccent.shade100, fontSize: 11),
              ),
              Text(
                'Scene Update CPU: ${_cpuUpdateTimeMs.toStringAsFixed(2)} ms',
                style: const TextStyle(color: Colors.yellowAccent, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
