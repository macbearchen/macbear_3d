// Macbear3D engine
import '../m3_internal.dart';

part 'directional_light.dart';
part 'point_light.dart';
part 'spot_light.dart';

/// A directional or positional light source for scene illumination.
///
/// Extends [M3Node] for scene-graph hierarchy and world matrix evaluation.
abstract class M3Light extends M3Node {
  Vector3 color = Colors.white.rgb;

  // shadow map
  bool castShadow = false;
  M3ShadowMap? shadowMap;

  M3Light() {
    position = Vector3(0, 0, 6);
  }

  /// set shadow map
  void setShadowMap(M3ShadowMap? sm) {
    shadowMap = sm;
    castShadow = sm != null;
  }

  static Vector4 blendRGBA(Vector4 a, Vector4 b) {
    return Vector4(a.x * b.x, a.y * b.y, a.z * b.z, a.w * b.w);
  }

  static Vector3 blendRGB(Vector3 a, Vector3 b) {
    return Vector3(a.x * b.x, a.y * b.y, a.z * b.z);
  }

  void drawHelper(M3Program prog, M3Camera viewer) {
    Vector4 lightColor = Vector4(color.r, color.g, color.b, 1.0);
    Matrix4 targetMatrix = Matrix4.identity();
    targetMatrix.setTranslation(worldMatrix.getTranslation());
    targetMatrix.scaleByVector3(Vector3.all(0.1));
    prog.setMatrices(viewer, targetMatrix);
    M3Resources.debugPointLight.draw(worldMatrix: targetMatrix, color: lightColor, fillMode: .wireframe);
  }
}

/// light manager
class M3PointLightManager {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  /// Maximum point lights supported per draw call (shader `uPointLights[4]`).
  static const int maxActiveLights = 8;

  /// Maximum visible point lights supported across the scene.
  static const int maxSceneLights = 32;

  // ignore: unused_field
  static const int _maxShadow = 3;
  static const int _matCount = 16; // 32 點光源, 每 mat4 兩盞點光源

  final Float32List _pointMats = Float32List(_matCount * 16);
  int get pointCount => min(_pointLights.length, maxSceneLights);

  late UniformLocation _uniformPointLights;

  List<M3PointLight> _pointLights = [];

  M3PointLightManager();

  void initLocation(Program program) {
    _uniformPointLights = gl.getUniformLocation(program, 'uPointLights');
  }

  void attachPointLights(List<M3PointLight> pointLights) {
    _pointLights = pointLights;
  }

  /// Upload up to [maxSceneLights] point lights directly to `uPointLights`.
  void uploadLights(List<M3PointLight> lights) {
    final count = min(lights.length, maxSceneLights);
    _pointMats.fillRange(0, _pointMats.length, 0.0);

    for (int i = 0; i < count; i++) {
      final packed = lights[i].packBuffer();
      final matIndex = i ~/ 2;
      final localIndex = i % 2;
      final offset = matIndex * 16 + localIndex * 8;

      _pointMats.setRange(offset, offset + 8, packed);
    }

    if (M3Program.isLocationValid(_uniformPointLights)) {
      gl.uniformMatrix4fv(_uniformPointLights, false, _pointMats);
    }
  }

  /// 每幀呼叫一次，lights 建議先經過 frustum/range culling 再傳入
  /// 內部強制排序（陰影燈優先），不信任外部呼叫端已排好順序
  void setLightUniforms() {
    final sorted = [..._pointLights];
    sorted.sort((a, b) {
      if (a.castShadow != b.castShadow) {
        return a.castShadow ? -1 : 1;
      }
      return 0;
    });

    uploadLights(sorted);
  }
}

/// Spotlight manager — packs up to 32 spotlights into `uSpotLights[32]` (1 mat4 each).
class M3SpotLightManager {
  RenderingContext get gl => M3AppEngine.instance.renderEngine.gl;

  /// Maximum spot lights supported per draw call (shader `uSpotLights[8]`).
  static const int maxActiveLights = 8;

  /// Maximum visible spot lights supported across the scene.
  static const int maxSceneLights = 32;

  final Float32List _spotMats = Float32List(maxSceneLights * 16);
  int get spotCount => min(_spotLights.length, maxSceneLights);

  late UniformLocation _uniformSpotLights;

  // Spot shadow uniforms
  late UniformLocation _uniformSamplerSpotShadowmap;
  late UniformLocation _uniformSpotShadowmapTexelSize;
  late UniformLocation _uniformMatrixSpotShadowAtlas;
  late UniformLocation _uniformSpotShadowNormalBias;

  final Float32List _spotShadowMats = Float32List(maxActiveLights * 16);

  List<M3SpotLight> _spotLights = [];

  M3SpotLightManager();

  void initLocation(Program program) {
    _uniformSpotLights = gl.getUniformLocation(program, 'uSpotLights');

    _uniformSamplerSpotShadowmap = gl.getUniformLocation(program, 'SamplerSpotShadowmap');
    _uniformSpotShadowmapTexelSize = gl.getUniformLocation(program, 'SpotShadowmapTexelSize');
    _uniformMatrixSpotShadowAtlas = gl.getUniformLocation(program, 'uMatrixSpotShadowAtlas');
    _uniformSpotShadowNormalBias = gl.getUniformLocation(program, 'SpotShadowNormalBias');

    if (M3Program.isLocationValid(_uniformSamplerSpotShadowmap)) {
      gl.uniform1i(_uniformSamplerSpotShadowmap, 4); // GL_TEXTURE4
    }
  }

  void attachSpotLights(List<M3SpotLight> spotLights) {
    _spotLights = spotLights;
  }

  /// Upload up to [maxSceneLights] spotlights directly to `uSpotLights`.
  void uploadLights(List<M3SpotLight> lights) {
    final count = min(lights.length, maxSceneLights);
    _spotMats.fillRange(0, _spotMats.length, 0.0);
    for (int i = 0; i < count; i++) {
      final packed = lights[i].packBuffer(); // 16 floats
      final offset = i * 16;
      _spotMats.setRange(offset, offset + 16, packed);
    }

    if (M3Program.isLocationValid(_uniformSpotLights)) {
      gl.uniformMatrix4fv(_uniformSpotLights, false, _spotMats);
    }
  }

  /// Upload spotlight uniforms for the current frame in World Space.
  ///
  /// [shadowIndex] on each light is pre-assigned externally (by the frustum /
  /// shadow-pass logic) and must not be modified here.
  void setLightUniforms() {
    final active = _spotLights.take(maxActiveLights).toList();

    // Pack all active lights (shadowIndex baked into buffer by packBuffer).
    uploadLights(active);
    uploadShadowUniforms(active);
  }

  /// Upload spotlight shadow atlas uniforms for shadow-casting lights in [lights].
  ///
  /// Shadow-casting lights (`castShadow && shadowIndex in 0..7`) are collected
  /// to build atlas matrices; non-shadow lights are skipped.
  void uploadShadowUniforms(List<M3SpotLight> lights) {
    M3ShadowMap? shadowMap;
    double normalBias = 0.02;

    for (final spot in lights) {
      if (!spot.castShadow || spot.shadowIndex < 0 || spot.shadowIndex > 7 || spot.shadowMap == null) {
        continue;
      }
      shadowMap ??= spot.shadowMap;
      normalBias = spot.shadowNormalBias;
    }

    // Upload shadow atlas only if at least one light casts a shadow.
    if (shadowMap == null) return;
    final sm = shadowMap;

    if (M3Program.isLocationValid(_uniformSamplerSpotShadowmap)) {
      gl.activeTexture(WebGL.TEXTURE4);
      sm.depthTex.bind();
      gl.uniform1i(_uniformSamplerSpotShadowmap, 4);
      gl.activeTexture(WebGL.TEXTURE0);
    }

    if (M3Program.isLocationValid(_uniformSpotShadowmapTexelSize)) {
      gl.uniform2f(_uniformSpotShadowmapTexelSize, 1.0 / sm.mapW, 1.0 / sm.mapH);
    }

    if (M3Program.isLocationValid(_uniformSpotShadowNormalBias)) {
      gl.uniform1f(_uniformSpotShadowNormalBias, normalBias);
    }

    if (M3Program.isLocationValid(_uniformMatrixSpotShadowAtlas)) {
      _spotShadowMats.fillRange(0, _spotShadowMats.length, 0.0);

      // Atlas has 8 vertical slots: slot i occupies Y [i/8, (i+1)/8].
      // Only upload matrices for shadow-casting lights (shadowIndex <= 7).
      const double scaleY = 0.5 / maxActiveLights; // 0.5 / 8 = 0.0625

      for (final spot in lights) {
        if (!spot.castShadow || spot.shadowIndex < 0 || spot.shadowIndex > 7 || spot.shadowMap == null) {
          continue;
        }
        final atlasSlot = spot.shadowIndex; // pre-assigned, == atlas row
        final viewer = spot.lightViewer;
        // In world space, lightMatrix = viewer.projectionMatrix * viewer.viewMatrix
        final Matrix4 lightMatrix = viewer.projectionMatrix * viewer.viewMatrix;

        // Build atlas bias matrix for this slot.
        final Matrix4 biasMatrix = Matrix4.copy(M3Constants.biasMatrix);
        final double biasY = (0.5 + atlasSlot) / maxActiveLights;
        biasMatrix.setEntry(1, 1, scaleY);
        biasMatrix.setEntry(1, 3, biasY);

        final Matrix4 shadowMatrix = biasMatrix * lightMatrix;
        final int offset = atlasSlot * 16;
        _spotShadowMats.setRange(offset, offset + 16, shadowMatrix.storage);
      }

      gl.uniformMatrix4fv(_uniformMatrixSpotShadowAtlas, false, _spotShadowMats);
    }
  }
}
