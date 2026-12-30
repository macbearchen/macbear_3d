import 'dart:ui';

// dart format off
enum M3HelperType {
  none,
  entity,
  subMesh,
  both,
}
// dart format on

enum M3TonemapMode {
  none(0),
  reinhard(1),
  aces(2),
  filmic(3),
  grayscale(4),
  khrPbrNeutral(5);

  final int id;
  const M3TonemapMode(this.id);
}

/// Rendering options for the engine (wireframe, helpers, shadows, FPS display).
class M3RenderOptions {
  // debug options
  M3DebugOptions debug = M3DebugOptions();
  // shader options
  M3ShaderOptions shader = M3ShaderOptions();
  bool useShadow = true; // shadow map
  bool useNormalMap = true; // normal map
  bool useOcclusion = true; // ambient occlusion (ORM R-channel)
  bool useTransmission = true; // screen-space transmission (KHR_materials_transmission)
  bool usePlanarReflection = true; // planar reflection
  // post process
  bool useFxaa = true; // FXAA post-processing
  bool useBloom = false; // bloom post-processing
  double bloomIntensity = 0.8; // Bloom additive intensity
  bool useDof = false; // depth of field (DOF) post-processing
  double dofFocusDistance = 15.0; // Distance to focus plane (eye-space units)
  double dofFocusRange = 5.0; // Sharp depth range around focus distance
  double dofBokehRadius = 8.0; // Max blur radius (in pixels)
  M3TonemapMode tonemapMode = M3TonemapMode.khrPbrNeutral; // Tonemapping mode
  double exposure = 1.0; // Global exposure scalar
  double dprScale = 1.0; // (0 ~ 1): 0 mean dpr = 1.0, 1 mean dpr = deviceDpr, in the middle is 0.5
  double getDpr(double deviceDpr) {
    return lerpDouble(1.0, deviceDpr, dprScale.clamp(0.0, 1.0))!;
  }
}

class M3DebugOptions {
  bool wireframe = false;
  M3HelperType showHelpers = M3HelperType.none;
  bool showCamera = false; // camera frustum
  bool showLight = false; // light helper
  bool showMaps = false; // texture maps
  bool showStats = true;
  bool showPhysicsStats = false;

  bool lightBulb = true; // point light bulb
}

// GLSL options
class M3ShaderOptions {
  bool _perPixel = true; // per-pixel lighting
  bool _cartoon = false; // cartoon shading
  bool _pbr = true; // physics based rendering
  bool _ibl = true; // image based lighting
  int _pcf = 1; // shadow PCF: 0:none, 1:default(4-tap), 2:3x3, 3:5x5
  bool _fog = false;
  bool _pointLights = true; // point lights
  bool _spotLights = true; // spot lights

  bool isDirty = false;

  // --- pointLights ---
  bool get pointLights => _pointLights;
  set pointLights(bool v) {
    if (_pointLights == v) return;
    _pointLights = v;
    isDirty = true;

    // pointLights 開啟時，自動強制 perPixel
    if (_pointLights) {
      if (!_perPixel) perPixel = true;
    }
  }

  // --- spotLights ---
  bool get spotLights => _spotLights;
  set spotLights(bool v) {
    if (_spotLights == v) return;
    _spotLights = v;
    isDirty = true;

    // spotLights 開啟時，自動強制 perPixel
    if (_spotLights) {
      if (!_perPixel) perPixel = true;
    }
  }

  // --- fog ---
  bool get fog => _fog;
  set fog(bool v) {
    if (_fog == v) return;
    _fog = v;
    isDirty = true;
  }

  // --- perPixel ---
  bool get perPixel => _perPixel;
  set perPixel(bool v) {
    if (_perPixel == v) return;
    _perPixel = v;
    isDirty = true;

    // perPixel 關閉時，cartoon, pbr, pointLights, spotLights, normalMap 一定要關
    if (!_perPixel) {
      if (_cartoon) _cartoon = false;
      if (pbr) pbr = false; // 這也會自動連動關閉 ibl
      if (_pointLights) _pointLights = false;
      if (_spotLights) _spotLights = false;
    }
  }

  // --- cartoon ---
  bool get cartoon => _cartoon;
  set cartoon(bool v) {
    if (_cartoon == v) return;
    _cartoon = v;
    isDirty = true;

    // cartoon 開啟時，自動強制 perPixel, 並關閉 pbr
    if (_cartoon) {
      if (!_perPixel) perPixel = true;
      if (pbr) pbr = false;
    }
  }

  // --- pbr ---
  bool get pbr => _pbr;
  set pbr(bool v) {
    if (_pbr == v) return;
    _pbr = v;
    isDirty = true;

    // pbr 開啟時，自動強制 perPixel, 並關閉 cartoon
    if (_pbr) {
      if (!_perPixel) perPixel = true;
      if (cartoon) _cartoon = false;
    } else {
      // pbr 關閉時，ibl 也要關閉
      _ibl = false;
    }
  }

  // --- ibl ---
  bool get ibl => _ibl;
  set ibl(bool v) {
    if (_ibl == v) return;
    _ibl = v;
    isDirty = true;

    // ibl 開啟時，自動強制 pbr
    if (_ibl) {
      if (!pbr) pbr = true;
    }
  }

  // --- pcf ---
  int get pcf => _pcf;
  set pcf(int v) {
    if (_pcf == v) return;
    _pcf = v;
    isDirty = true;
  }

  // --- csmOnFS ---
  bool _csmOnFS = false; // true: ENABLE_SHADOW_CSM_FS, false: ENABLE_SHADOW_CSM_VS
  bool get csmOnFS => _csmOnFS;
  set csmOnFS(bool v) {
    if (_csmOnFS == v) return;
    _csmOnFS = v;
    isDirty = true;
  }

  // --- csmCount ---
  int _csmCount = 4; // 0: single shadowmap, 1~4: cascade shadow map
  int get csmCount => _csmCount;
  set csmCount(int v) {
    if (_csmCount == v) return;
    _csmCount = v;
    isDirty = true;
  }
}

/// Rendering statistics
class M3RenderStats {
  bool enabled = true;
  int frames = 0;
  int vertices = 0;
  int triangles = 0;
  int entities = 0;
  int totalEntities = 0;
  int submeshes = 0;
  int totalSubmeshes = 0;
  int maskedSubmeshes = 0;
  int normalmapSubmeshes = 0;
  int occlusionSubmeshes = 0;
  int batchDrawCalls = 0;
  int reflection = 0;

  // light counts: visible (frustum-culled, ≤ 8 active) / total in scene
  int visiblePointLights = 0;
  int totalPointLights = 0;
  int visibleSpotLights = 0;
  int totalSpotLights = 0;

  void reset() {
    if (!enabled) return;
    vertices = 0;
    triangles = 0;
    entities = 0;
    totalEntities = 0;
    submeshes = 0;
    totalSubmeshes = 0;
    maskedSubmeshes = 0;
    normalmapSubmeshes = 0;
    occlusionSubmeshes = 0;
    batchDrawCalls = 0;
    reflection = 0;
    visiblePointLights = 0;
    totalPointLights = 0;
    visibleSpotLights = 0;
    totalSpotLights = 0;
  }

  @override
  String toString() {
    return '''
frame${frames.toString().padLeft(6)}
ecs:$entities/$totalEntities
sub:$submeshes/$totalSubmeshes
batch:$batchDrawCalls
mask:$maskedSubmeshes nrm:$normalmapSubmeshes
refl:$reflection ao:$occlusionSubmeshes
 pt:$visiblePointLights/$totalPointLights
 sp:$visibleSpotLights/$totalSpotLights
 tri:$triangles
vert:$vertices''';
  }
}
