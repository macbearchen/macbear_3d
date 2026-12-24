// ignore_for_file: unused_import
// Macbear3D engine
import '../m3_internal.dart';

class M3Resources {
  static RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  // ------------------------------
  // Textures
  // ------------------------------
  // white color for default albedo / emissive / ORM, or fill texture
  static M3Texture? _texWhite;
  static M3Texture get texWhite => _texWhite ??= M3Texture.createSolidColor(Vector4(1, 1, 1, 1));
  // black color for default emissive or other purposes
  static M3Texture? _texBlack;
  static M3Texture get texBlack => _texBlack ??= M3Texture.createSolidColor(Vector4(0, 0, 0, 1));
  // testing colors: red, green, blue, orange, purple, yellow
  static M3Texture? _texRed;
  static M3Texture get texRed => _texRed ??= M3Texture.createSolidColor(Vector4(1, 0, 0, 1));
  static M3Texture? _texGreen;
  static M3Texture get texGreen => _texGreen ??= M3Texture.createSolidColor(Vector4(0, 1, 0, 1));
  static M3Texture? _texBlue;
  static M3Texture get texBlue => _texBlue ??= M3Texture.createSolidColor(Vector4(0, 0, 1, 1));
  static M3Texture? _texOrange;
  static M3Texture get texOrange => _texOrange ??= M3Texture.createSolidColor(Vector4(1, 0.5, 0, 1));
  static M3Texture? _texPurple;
  static M3Texture get texPurple => _texPurple ??= M3Texture.createSolidColor(Vector4(0.5, 0, 1, 1));
  static M3Texture? _texYellow;
  static M3Texture get texYellow => _texYellow ??= M3Texture.createSolidColor(Vector4(1, 1, 0, 1));

  // normal map : (0.5, 0.5, 1.0) is up-direction
  static M3Texture? _texDefaultNormal;
  static M3Texture get texDefaultNormal => _texDefaultNormal ??= M3Texture.createSolidColor(Vector4(0.5, 0.5, 1, 1));
  // default IBL cubemap
  static M3Texture? _texDefaultCubemap;
  static M3Texture get texDefaultCubemap => _texDefaultCubemap ??= M3Texture.createDefaultIBLCube();
  // oclussion(R), roughness(G), metallic(B)
  static M3Texture? _texDefaultORM;
  static M3Texture get texDefaultORM => _texDefaultORM ??= M3Texture.createSolidColor(Vector4(1, 1, 1, 1));

  // axis gizmo mesh
  static M3Mesh? _axisDotMesh;
  static M3Mesh? _axisGizmoMesh;
  static M3Mesh? _frustumMesh;
  static M3Mesh get axisDotMesh => _axisDotMesh ??= M3MeshFactory.createAxisDot();
  static M3Mesh get axisGizmoMesh => _axisGizmoMesh ??= M3MeshFactory.createAxisGizmo();
  static M3Mesh get frustumMesh => _frustumMesh ??= M3MeshFactory.createFrustum();

  // ------------------------------
  // Camera: debug
  // ------------------------------
  static M3Camera? debugCamera;

  // ------------------------------
  // Geometries: debug
  // ------------------------------
  static M3Geom? _debugAxis;
  static M3Geom get debugAxis => _debugAxis ??= M3DebugAxisGeom(size: 0.5);
  static M3Geom? _debugDot;
  static M3Geom get debugDot => _debugDot ??= M3OctahedralGeom(0.25);
  static M3Geom? _debugFrustum;
  static M3Geom get debugFrustum => _debugFrustum ??= M3BoxGeom(2.0, 2.0, 2.0);
  static M3Geom? _debugPointLight;
  static M3Geom get debugPointLight => _debugPointLight ??= M3SphereGeom(1.0, widthSegments: 8, heightSegments: 4);
  static M3Geom? _debugSphere;
  static M3Geom get debugSphere => _debugSphere ??= M3DebugSphereGeom(radius: 1.0);
  static M3Geom? _debugSpotLight;
  static M3Geom get debugSpotLight =>
      _debugSpotLight ??= M3CylinderGeom(topRadius: 0.0, bottomRadius: 0.6, radiusSegments: 10, height: 1.0);
  static M3Geom? _debugView;
  static M3Geom get debugView => _debugView ??= M3PlaneGeom(1.8, 1.8, widthSegments: 6, heightSegments: 4);

  // ------------------------------
  // Unit geometries
  // ------------------------------
  static M3Geom? _unitCube;
  static M3Geom get unitCube => _unitCube ??= M3BoxGeom(1.0, 1.0, 1.0);
  static M3Geom? _unitCylinder;
  static M3Geom get unitCylinder => _unitCylinder ??= M3CylinderGeom(topRadius: 0.5, bottomRadius: 0.5, height: 1);
  static M3Geom? _unitBone;
  static M3Geom get unitBone => _unitBone ??= M3OctahedralGeom(0.5, bias: Vector3(-0.6, 0, 0));
  static M3Geom? _unitOctahedral;
  static M3Geom get unitOctahedral => _unitOctahedral ??= M3OctahedralGeom(0.5);
  static M3Geom? _unitSphere;
  static M3Geom get unitSphere => _unitSphere ??= M3SphereGeom(0.5);

  // ------------------------------
  // 2D shapes
  // ------------------------------
  // for dynamic draw: line, triangle
  static M3Shape2D? _line;
  static M3Shape2D? _triangle;

  // text2D from sprite, rectUnit for image
  static M3Text2D? _text2D;
  static M3Rectangle2D? _rectUnit;

  static M3Text2D get text2D {
    return _text2D!;
  }

  static M3Shape2D get line {
    _line ??= M3Shape2D(WebGL.LINES, 2)..createVBO(WebGL.DYNAMIC_DRAW);
    return _line!;
  }

  static M3Shape2D get triangle {
    _triangle ??= M3Shape2D(WebGL.TRIANGLES, 3)..createVBO(WebGL.DYNAMIC_DRAW);
    return _triangle!;
  }

  static M3Rectangle2D get rectUnit {
    _rectUnit ??= M3Rectangle2D()
      ..setRectangle(0, 0, 1, 1)
      ..createVBO(WebGL.STATIC_DRAW);
    return _rectUnit!;
  }

  static Future<void> init() async {
    M3Log.i('M3Resources', 'init starting...');
    // Textures
    texWhite;
    texBlack;
    texRed;
    texGreen;
    texBlue;
    texOrange;
    texPurple;
    texYellow;
    texDefaultNormal;
    texDefaultCubemap;
    texDefaultORM;
    M3Log.i('M3Resources', 'basic textures initialized');

    // debug camera for directional-light shadow map frustum only
    debugCamera = M3Camera(); // remark to disable debug camera
    debugCamera
      ?..setViewport(0, 0, 8, 5, fovy: 45, near: 1, far: 30)
      ..target.setFrom(Vector3(-10, 0, 1))
      ..setEuler(0, -pi / 5, 0, distance: 4);
    debugCamera = null;

    // Mesh
    axisDotMesh;
    axisGizmoMesh;
    frustumMesh;

    // Geometries
    debugAxis;
    debugDot;
    debugFrustum;
    debugPointLight;
    debugSphere;
    debugSpotLight;
    debugView;

    unitCube;
    unitCylinder;
    unitBone;
    unitOctahedral;
    unitSphere;
    M3Log.i('M3Resources', 'unit geometries initialized');

    // 2D
    line;
    triangle;
    rectUnit;
    _text2D = await M3Text2D.createText2D(fontSize: 30);
    M3Log.i('M3Resources', 'text2D initialized');
  }

  /// Releases shared GL resources and clears the lazy statics so a
  /// later [init] recreates them (dispose is resettable, never
  /// terminal).
  static void dispose() {
    for (final tex in [
      _texWhite,
      _texBlack,
      _texRed,
      _texGreen,
      _texBlue,
      _texOrange,
      _texPurple,
      _texYellow,
      _texDefaultNormal,
      _texDefaultCubemap,
      _texDefaultORM,
    ]) {
      tex?.dispose();
    }
    _texWhite = _texBlack = _texRed = _texGreen = _texBlue = null;
    _texOrange = _texPurple = _texYellow = null;
    _texDefaultNormal = _texDefaultCubemap = _texDefaultORM = null;
    for (final geom in [
      _debugAxis,
      _debugDot,
      _debugFrustum,
      _debugPointLight,
      _debugSphere,
      _debugSpotLight,
      _debugView,
      _unitCube,
      _unitCylinder,
      _unitBone,
      _unitOctahedral,
      _unitSphere,
    ]) {
      geom?.dispose();
    }
    _debugAxis = _debugDot = _debugFrustum = _debugPointLight = null;
    _debugSphere = _debugSpotLight = _debugView = null;
    _unitCube = _unitCylinder = _unitBone = _unitOctahedral = _unitSphere = null;
    _axisDotMesh = _axisGizmoMesh = _frustumMesh = null;
    _line?.dispose();
    _triangle?.dispose();
    _rectUnit?.dispose();
    _text2D?.dispose();
    _line = _triangle = null;
    _text2D = _rectUnit = null;
    debugCamera = null;
  }
}
