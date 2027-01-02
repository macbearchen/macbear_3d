// ignore_for_file: file_names
import 'demo_scene.dart';

// ignore: camel_case_types
class Text3DScene_08 extends DemoScene {
  final TextEditingController _textController = TextEditingController();
  M3TrueTypeParser? _font;
  M3Entity? _textEntity;
  M3Entity? _textMacBear3D;

  @override
  Future<void> load() async {
    if (isLoaded) return;
    await super.load();

    camera.setEuler(pi / 9, -pi / 6, 0, distance: 11);

    // Lighting (ambient not supported directly on scene, handled by light setup or shaders)
    // light.color = Vector4(1, 1, 1, 1);
    // light.setEuler(0, 0, 0, distance: 20); // standard light

    // NotoSansMonoCJKtc-VF.ttf,
    // https://github.com/googlefonts/noto-cjk/raw/main/Sans/Variable/OTF/NotoSansCJKtc-VF.otf
    // final fontPath = 'https://github.com/googlefonts/noto-cjk/raw/main/Sans/Variable/OTF/NotoSansCJKtc-VF.otf';
    final isLocalFont = true; // (M3Package.name == null);
    // final fontPath = 'https://github.com/googlefonts/noto-cjk/raw/main/Sans/Variable/TTF/NotoSansCJKtc-VF.ttf';
    final serverPath = 'https://github.com/googlefonts/noto-cjk/raw/main/Sans/Variable/TTF/Subset/NotoSansTC-VF.ttf';
    var localPath = 'assets/fonts/RobotoMono/RobotoMono-Regular.ttf';
    if (M3Package.name != null) {
      localPath = 'packages/${M3Package.name}/assets/fonts/RobotoMono/RobotoMono-Regular.ttf';
    }
    localPath = 'assets/notofonts/NotoSansTC-VF.ttf';

    final fontPath = isLocalFont ? localPath : serverPath; // ignore: dead_code
    final text = isLocalFont ? "OpenGL ES3 麥克熊" : "麥克熊"; // ignore: dead_code

    M3Log.i('font', fontPath);
    M3ResourceManager resManager = M3AppEngine.instance.resourceManager;

    _font = await resManager.loadFont(fontPath);
    _textController.text = text;
    // Create Text Geometry
    final textGeom2 = M3TextGeom('Macbear 3D', _font!, size: 1.6, depth: 0.5, curveSubdivisions: 3, creaseAngle: 40);

    // Create Material
    final mtr = M3Material();
    mtr.diffuse = Vector4(0.1, 0.6, 1.0, 1.0); // Blue
    mtr.shininess = 32;

    final mtr2 = M3Material();
    mtr2.diffuse = Vector4(0.8, 1.0, 0.1, 1.0); // yellow
    // 08-1: text geometry (per-character submeshes)
    final mesh = M3Mesh.fromText(
      text,
      _font!,
      size: 1.2,
      depth: 0.3,
      curveSubdivisions: 3,
      creaseAngle: 40,
      material: mtr,
    );
    _textEntity = addMesh(mesh, Vector3(-6, 0, 2)); // OpenGL ES
    _textEntity!.setEuler(0, pi * 0.45, 0);

    final mesh2 = M3Mesh(textGeom2);
    final entity2 = addMesh(mesh2, Vector3(-4, -1, 1)); // Macbear 3D
    entity2.setEuler(0, 0, pi / 5);

    final mesh3 = M3Mesh(textGeom2, material: mtr2);
    final center = textGeom2.localBounding.aabb.center;
    mesh3.initMatrix = Matrix4.translation(-center);
    _textMacBear3D = addMesh(mesh3, Vector3(-3, 0, 0.3) + center); // Macbear 3D

    final groundZ = -0.3;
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

    // 08-3: Apply mirror shader to ground
    renderEngine.planarReflection.clipPlane.setFromComponents(0, 0, 1, -groundZ);
    renderEngine.renderTargets.get('mirror').setRenderScale(0.5);
  }

  @override
  void update(double delta) {
    super.update(delta);

    double sec = totalTime;
    _textMacBear3D!.setEuler(0, 0, sec * pi * 0.01);
  }

  void _updateText() {
    final font = _font;
    final entity = _textEntity;
    if (font == null || entity == null) return;

    final text = _textController.text;
    if (text.isEmpty) return;

    // Dispose old geometries
    final mtr = entity.mesh.material;
    for (final sub in entity.mesh.subMeshes) {
      sub.geom.dispose();
    }

    // Create new per-character text mesh
    final newMesh = M3Mesh.fromText(
      text,
      font,
      size: 1.2,
      depth: 0.2,
      curveSubdivisions: 3,
      creaseAngle: 40,
      material: mtr,
    );
    entity.mesh.subMeshes
      ..clear()
      ..addAll(newMesh.subMeshes);
    entity.markDirty();

    M3AppEngine.instance.refresh();
  }

  @override
  Widget buildUI(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black87,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white24, width: 1.5),
          boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              "Edit 3D Text",
              style: TextStyle(color: Colors.lightGreenAccent, fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _textController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white10,
                hintText: "Enter 3D Text",
                hintStyle: const TextStyle(color: Colors.white30),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Colors.white24),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Colors.lightGreenAccent),
                ),
              ),
              onSubmitted: (_) => _updateText(),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.lightGreen,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              onPressed: _updateText,
              child: const Text("Update", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }
}
