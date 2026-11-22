// ignore_for_file: file_names
import 'demo_scene.dart';

// ignore: camel_case_types
class PrimitivesScene_03 extends DemoScene {
  M3Entity? _pyramid;

  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    M3Texture texGrid = M3Texture.createCheckerboard(size: 5);
    final mtrGrid = M3Material()..diffuseTexture = texGrid;

    M3Texture texGrid2 = M3Texture.createCheckerboard(size: 6);
    final mtrGrid2 = M3Material()..diffuseTexture = texGrid2;

    // ASTC image
    final texName = "example/test_8x8.astc";
    M3Texture texTest = await M3Texture.fromPath(texName, isSrgb: true);
    final mtrTest = M3Material()..diffuseTexture = texTest;

    // 01: add box geometry
    addMesh(M3Mesh(M3BoxGeom(1.0, 1.0, 1.0), material: mtrGrid), Vector3.zero());

    // 02: sample cubemap
    // skybox = await createCubemapLobby(); // nvlobby cubemap
    skybox = M3Skybox(M3Texture.createSampleCubemap());

    // 03-1: plane geometry
    addMesh(M3Mesh(M3PlaneGeom(20, 20, uvScale: Vector2.all(5.0)), material: mtrTest), Vector3(0, 0, -1));
    M3Texture texGround = M3Texture.createCheckerboard(
      size: 2,
      lightColor: Vector4(.7, 1, .7, 1),
      darkColor: Vector4(.6, 0.8, .7, 1),
    );

    // 03-2: sphere geometry
    addMesh(M3Mesh(M3SphereGeom(0.5), material: mtrGrid2), Vector3(2, 0, 0));

    // 03-3: cylinder geometry
    addMesh(
      M3Mesh(M3CylinderGeom(topRadius: 0.2, bottomRadius: 0.5, height: 1, heightSegments: 2), material: mtrGrid),
      Vector3(0, 2, 0),
    );
    addMesh(
      M3Mesh(
        M3CylinderGeom(topRadius: 0.2, bottomRadius: 0.5, height: 1, heightSegments: 2, axis: M3Axis.x),
        material: mtrGrid,
      ),
      Vector3(0, 2, 2),
    );

    addMesh(
      M3Mesh(
        M3CylinderGeom(topRadius: 0.2, bottomRadius: 0.5, height: 1, heightSegments: 2, creaseAngle: 1),
        material: mtrGrid,
      ),
      Vector3(-1, 2, 0),
    );

    // 03-4: torus geometry
    addMesh(M3Mesh(M3TorusGeom(0.5, 0.2), material: mtrGrid2), Vector3(-2, 0, 0));
    addMesh(M3Mesh(M3TorusGeom(0.5, 0.2, axis: M3Axis.y), material: mtrGrid2), Vector3(-3.5, 0, 0));
    addMesh(M3Mesh(M3TorusGeom(0.5, 0.2, axis: M3Axis.x), material: mtrGrid2), Vector3(-5, 0, 0));

    // 03-5: pyramid geometry
    _pyramid = addMesh(M3Mesh(M3PyramidGeom(1, 1, 1), material: mtrGrid2), Vector3(0, -2, 0));
    addMesh(M3Mesh(M3PyramidGeom(0.6, 0.6, 1, axis: M3Axis.y), material: mtrGrid2), Vector3(0, -2, 1));
    addMesh(M3Mesh(M3PyramidGeom(0.6, 0.6, 1, axis: M3Axis.x), material: mtrGrid2), Vector3(0, -2, 2));

    // 03-6: ellipsoid geometry
    addMesh(M3Mesh(M3EllipsoidGeom(0.9, 0.6, 0.3), material: mtrGrid2), Vector3(2, 2, 0));

    // 03-7: capsule geometry
    addMesh(M3Mesh(M3CapsuleGeom(radius: 0.3, height: 1), material: mtrGrid2), Vector3(-2, 2.5, 0));
    addMesh(M3Mesh(M3CapsuleGeom(radius: 0.3, height: 1, axis: M3Axis.y), material: mtrGrid2), Vector3(-2, 2.5, 1.5));
    addMesh(M3Mesh(M3CapsuleGeom(radius: 0.3, height: 1, axis: M3Axis.x), material: mtrGrid2), Vector3(-2, 2.5, 2.5));

    // 03-8: octahedral geometry
    addMesh(M3Mesh(M3OctahedralGeom(0.5), material: mtrGrid2), Vector3(0, 0, 1.5));

    // 03-9: axis gizmo
    addMesh(M3Resources.axisGizmoMesh, Vector3.zero());

    // 03-10: Create a terrain-like plane with smooth shading
    double scaleA = 1, scaleH = 1.0;
    final mtrTerrainSmooth = M3Material()
      ..diffuseTexture = texGround
      ..doubleSided = true;
    final smoothPlane = M3Mesh(
      M3PlaneGeom(
        6,
        6,
        widthSegments: 16,
        heightSegments: 16,
        uvScale: Vector2.all(4.0),
        shading: M3ShadingMode.smooth,
        onVertex: (x, y) {
          return sin(x * scaleA) * cos(y * scaleA) * scaleH;
        },
      ),
      material: mtrTerrainSmooth,
    );
    addMesh(smoothPlane, Vector3(-4.1, 9, 1.2));

    // 03-11: Create a terrain-like plane with flat shading
    final mtrTerrainFlat = M3Material()
      ..diffuseTexture = texGround
      ..doubleSided = true;
    final flatPlane = M3Mesh(
      M3PlaneGeom(
        6,
        6,
        widthSegments: 16,
        heightSegments: 16,
        uvScale: Vector2.all(4.0),
        shading: M3ShadingMode.flat,
        onVertex: (x, y) {
          return sin(x * scaleA) * cos(y * scaleA) * scaleH;
        },
      ),
      material: mtrTerrainFlat,
    );
    addMesh(flatPlane, Vector3(4.1, 9, 1.2));
  }

  @override
  void update(double delta) {
    super.update(delta);

    double sec = totalTime;

    if (_pyramid != null) {
      // final quatYPos90 = Quaternion.euler(0, pi / 2, 0);
      _pyramid!.rotation = Quaternion.euler(0, 0, sec * pi / 8);
    }
  }
}
