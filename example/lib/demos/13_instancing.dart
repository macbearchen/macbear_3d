import 'demo_scene.dart';

/// Demo demonstrating hardware instanced rendering (`drawInstanced`)
/// Rendering 1,000+ moving objects in a single draw call.
class InstancingDemo extends DemoScene {
  static const int countX = 20;
  static const int countY = 25;
  static const int countZ = 20;
  static const int totalInstances = countX * countY * countZ; // 2,000 instances

  late M3InstancedMesh instancedCubes;
  double _time = 0.0;

  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    camera.setEuler(0.4, -0.6, 0.0, distance: 35.0);
    // dirLight.direction = Vector3(0.5, 1.0, 0.3).normalized();

    final mtr = M3Material()
      // ..diffuseTexture = M3Resources.texCheckerboard
      ..diffuse = Vector4(0.9, 0.8, 1.0, 1.0)
      ..receiveShadow = true;

    instancedCubes = M3InstancedMesh(
      M3Resources.unitCube,
      material: mtr,
      maxInstances: totalInstances,
    );

    // Initial grid arrangement
    _updateCubeTransforms(0.0);
    addEntity(instancedCubes);
  }

  void _updateCubeTransforms(double t) {
    final tempMat = Matrix4.identity();
    final translation = Vector3.zero();
    final rotation = Quaternion.identity();
    final scaleVec = Vector3.zero();

    const double spacing = 1.6;
    final double offsetX = (countX - 1) * spacing * 0.5;
    final double offsetY = (countY - 1) * spacing * 0.5;
    final double offsetZ = (countZ - 1) * spacing * 0.5;

    int idx = 0;
    for (int y = 0; y < countY; y++) {
      for (int z = 0; z < countZ; z++) {
        for (int x = 0; x < countX; x++) {
          final double px = x * spacing - offsetX;
          final double py = y * spacing - offsetY + sin(t * 2.0 + (x + z) * 0.3) * 0.8;
          final double pz = z * spacing - offsetZ;
          translation.setValues(px, py, pz);

          final double rot = t * 1.5 + (x * 0.2 + z * 0.1);
          rotation.setEuler(rot, rot * 0.5, 0.0);

          final double s = 0.45 + 0.1 * sin(t * 3.0 + (x ^ z) * 0.5);
          scaleVec.setValues(s, s, s);

          tempMat.setFromTranslationRotationScale(translation, rotation, scaleVec);

          instancedCubes.setMatrixAt(idx++, tempMat);
        }
      }
    }
  }

  @override
  void update(double delta) {
    super.update(delta);
    _time += delta;
    _updateCubeTransforms(_time);
  }
}
