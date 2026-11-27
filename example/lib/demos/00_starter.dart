// ignore_for_file: file_names
import 'package:flutter/foundation.dart';

import 'demo_scene.dart';
import 'package:macbear_3d/macbear_3d.dart';

// ignore: camel_case_types
class StarterScene_00 extends DemoScene {
  M3TextTexture? _logo;
  M3Material? _mtr;

  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    M3AppEngine.backgroundColor = Vector3(0.1, 0.3, 0.15);

    String strLogo = kIsWeb ? 'Macbear 3D' : '麥克熊 3D';
    strLogo = 'Welcome to $strLogo';
    _logo = await M3TextTexture.createFromText(strLogo);

    final meshBox = await M3Mesh.load('glb/CompareAlphaCoverage.glb'); // testUrl
    final entityBox = addMesh(meshBox, Vector3(0, 0, 0));
    entityBox.rotation = Quaternion.euler(0, pi / 2, 0);
    entityBox.scale = Vector3.all(3.0);
    _mtr = meshBox.material;
  }

  @override
  void render2D() {
    super.render2D();

    Matrix4 mat2D = Matrix4.identity();

    M3Shape2D.drawImage(_logo!, mat2D, color: Vector4(1, 1, 1, 1));
    mat2D.setTranslation(Vector3(_logo!.texW + 6, 0, 0));

    final info = '''
Click buttons to test examples.
  1. Cube scene
  2. Skybox scene
  3. Primitives scene
  4. Obj teapot scene
  5. GLTF scene
  6. Terrain scene
  7. Physics scene
  8. Text 3D scene
  9. PBR Test scene
''';

    mat2D.setTranslation(Vector3(12, 60, 0));
    mat2D.scaleByVector3(Vector3.all(0.7));
    M3Resources.text2D.drawText(info, mat2D);
    /*
    gl.enable(WebGL.BLEND);
    gl.blendFunc(WebGL.SRC_ALPHA, WebGL.ONE_MINUS_SRC_ALPHA);
    
    double sz = .3;
    _mtr?.diffuseTexture.debugDraw(0, 0, sz, sz);
    _mtr?.normalTexture?.debugDraw(100, 100, sz, sz);
    _mtr?.ormTexture?.debugDraw(200, 200, sz, sz);
    _mtr?.emissiveTexture?.debugDraw(300, 300, sz, sz);
    gl.enable(WebGL.BLEND);
    gl.blendFunc(WebGL.ONE, WebGL.ONE_MINUS_SRC_ALPHA);
    */
  }
}
