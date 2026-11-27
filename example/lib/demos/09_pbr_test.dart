// ignore_for_file: file_names
import 'demo_scene.dart';

// ignore: camel_case_types
class PbrTestScene_09 extends DemoScene {
  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    // pointLights.clear();
    // spotLights.clear();

    camera.setEuler(-pi / 12, -pi / 8, 0, distance: 30);

    skybox = await createCubemapLobby(); // nvlobby cubemap

    final sphereGeom = M3Resources.unitSphere;

    int rows = 6;
    int cols = 6;
    double spacing = 3.5;

    for (int i = 0; i < rows; i++) {
      double metallic = i / (rows - 1);
      for (int j = 0; j < cols; j++) {
        double roughness = j / (cols - 1);

        final mtr = M3Material()
          ..diffuse = Vector4(1.0, 1.0, 0.8, 1.0)
          ..reflection = metallic
          ..metallic = metallic
          ..roughness = max(roughness, 0.05); // Avoid zero roughness for GGX
        final mesh = M3Mesh(sphereGeom, material: mtr);

        double x = (i - (rows - 1) / 2) * spacing;
        double y = (j - (cols - 1) / 2) * spacing;

        final ball = addMesh(mesh, Vector3(x, y, 0));
        ball.rotation.setEuler(i * pi / 10, j * pi / 20, 0);
        ball.scale = Vector3.all((i + 40) * 0.05);
      }
    }

    final groundZ = -2.2;
    // Add a ground plane
    // final planeMesh = M3Mesh(M3PlaneGeom(30, 30));
    final planeMesh = M3TiledPlaneMesh(tilesX: 5, tilesY: 5, tileWidth: 5, tileHeight: 5);
    final plane = addMesh(planeMesh, Vector3(0, 0, groundZ));
    int i = 0;
    for (M3SubMesh sub in plane.mesh.subMeshes) {
      sub.mtr
        ..diffuse = Vector4(0.6, 0.9, 0.7, 1.0)
        ..reflection = 0.3
        ..metallic = 0.3
        ..roughness = 0.0
        ..planarReflection = (i % 2 == 0) ? null : renderEngine.planarReflection;
      i++;
    }

    // axis gizmo
    // addMesh(M3Resources.axisGizmoMesh, Vector3(0, 0, 0));

    // 09-3: Apply mirror shader to ground
    renderEngine.planarReflection.clipPlane.setFromComponents(0, 0, 1, -groundZ);
    renderEngine.renderTargets.get('mirror').setRenderScale(0.5);

    const prefixUrl = 'https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Assets/main/Models/';
    final glassUrl = '${prefixUrl}GlassBrokenWindow/glTF-Binary/GlassBrokenWindow.glb';
    const glassPath = 'glb/GlassBrokenWindow.glb';
    /*
    // 09-1: GLTF model - using M3Mesh.load()
    final meshGlass = await M3Mesh.load(glassPath); // glassPath, glassUrl
    final glass = addMesh(meshGlass, Vector3(-1, 4, 0.6));
    glass.rotation = Quaternion.euler(0, pi / 4, 0);
    glass.scale = Vector3.all(3.0);
*/
    // 00-1: GLTF model - using M3Mesh.load()
    final testUrl = '${prefixUrl}AlphaBlendModeTest/glTF-Binary/AlphaBlendModeTest.glb';
    final testPath = 'glb/AlphaBlendModeTest.glb';
    final testPath2 = 'glb/NormalTangentTest.glb';
    final testPath3 = 'glb/NormalTangentMirrorTest.glb';
    final testPathM = 'glb/CompareMetallic.glb';
    final testPathR = 'glb/CompareRoughness.glb';
    final testPathAO = 'glb/CompareAmbientOcclusion.glb';
    final testPath7 = 'glb/WaterBottle.glb';
    final testPathN = 'glb/CompareNormal.glb';
    final testPathBox = 'glb/BoxTextured.gltf';
    final testPathHelmet = 'glb/DamagedHelmet.glb';
    final testPathAlphaCoverage = 'glb/CompareAlphaCoverage.glb';

    final entityZ = 6.0;
    final meshNormalTest = await M3Mesh.load(testPath2); // testUrl
    final entityNTest = addMesh(meshNormalTest, Vector3(5, 12, entityZ));
    entityNTest.rotation = Quaternion.euler(0, pi * 0.25, 0);
    entityNTest.scale = Vector3.all(6.0);

    final meshBox = await M3Mesh.load(testPathAlphaCoverage); // testUrl
    final entityBox = addMesh(meshBox, Vector3(5, -2, 5));
    entityBox.rotation = Quaternion.euler(0, pi / 2, 0);
    entityBox.scale = Vector3.all(3.0);

    final meshNormal = await M3Mesh.load(testPathN); // testUrl
    final entityN = addMesh(meshNormal, Vector3(-2, 2, entityZ));
    entityN.rotation = Quaternion.euler(0, pi / 3, 0);
    entityN.scale = Vector3.all(3.0);

    final meshMetallic = await M3Mesh.load(testPathM);
    final entityM = addMesh(meshMetallic, Vector3(-2, 5, entityZ));
    entityM.rotation = Quaternion.euler(0, pi / 3, 0);
    entityM.scale = Vector3.all(2.0);

    final meshRoughness = await M3Mesh.load(testPathR);
    final entityR = addMesh(meshRoughness, Vector3(-2, 8, entityZ));
    entityR.rotation = Quaternion.euler(0, pi / 3, 0);
    entityR.scale = Vector3.all(2.0);
  }

  @override
  void update(double delta) {
    super.update(delta);

    // Rotate camera slowly
    final euler = camera.euler;
    // camera.setEuler(euler.yaw + delta * 0.1, euler.pitch, 0, distance: camera.distanceToTarget);
  }
}
