part of '../program.dart';

/// lighting shader in program
mixin M3LightingShader {
  RenderingContext gl = M3AppEngine.instance.renderEngine.gl;

  // directional light related:
  late UniformLocation uniformLightDirection; // light direction "uLightDir" (per object-space)
  late UniformLocation uniformLightColor; // light color "uLightColor"

  // light counts: x=point, y=spot
  late UniformLocation _uniformLightCounts;
  final Int32List _counts = Int32List.fromList([0, 0]);

  M3PointLightManager pointLightManager = M3PointLightManager();
  M3SpotLightManager spotLightManager = M3SpotLightManager();

  // scene lights:
  M3DirectionalLight? _dirLight; // directional light
  Vector3 _ambient = Vector3.all(0.3); // scene ambient

  void initLightingLocation(Program prog) {
    uniformLightDirection = gl.getUniformLocation(prog, "uLightDir");
    uniformLightColor = gl.getUniformLocation(prog, "uLightColor");

    _uniformLightCounts = gl.getUniformLocation(prog, "uLightCounts");

    // light managers
    pointLightManager.initLocation(prog);
    spotLightManager.initLocation(prog);
  }

  /// attach scene lights: directional light, point lights, spot lights
  void attachSceneLights(M3Scene scene) {
    _dirLight = scene.dirLight;
    _ambient = scene.ambient;
    pointLightManager.attachPointLights(scene.pointLights);
    spotLightManager.attachSpotLights(scene.spotLights);
  }

  /// set light uniforms. When [uploadPointSpot] is false, skips point/spot light
  /// uniform uploads (used when [setVisibleLights] uploads them separately).
  void setLightUniforms({bool uploadPointSpot = true}) {
    // directional light in world space:
    if (_dirLight != null && M3Program.isLocationValid(uniformLightDirection)) {
      Vector3 lightDir = _dirLight!.getDirection();
      gl.uniform3fv(uniformLightDirection, lightDir.storage);
    }

    // directional light color: RGB (black when the scene has no
    // directional light, so diffuse/specular terms drop out)
    if (M3Program.isLocationValid(uniformLightColor)) {
      gl.uniform3fv(uniformLightColor, (_dirLight?.color ?? Vector3.zero()).storage);
    }

    if (!uploadPointSpot) return;

    if (M3Program.isLocationValid(_uniformLightCounts)) {
      _counts[0] = pointLightManager.pointCount;
      _counts[1] = spotLightManager.spotCount;
      // Macbear note: why use uniform2iv not uniform2i or uniform2ui?
      // because flutter 0.4.2: wrapper_wasm.dart not support them, so walk around by using uniform2iv
      gl.uniform2iv(_uniformLightCounts, _counts);
    }

    // point lights
    pointLightManager.setLightUniforms();

    // spot lights
    spotLightManager.setLightUniforms();
  }

  /// Upload visible point and spot lights (up to 32 each).
  void setVisibleLights(List<M3PointLight> pointLights, List<M3SpotLight> spotLights) {
    if (M3Program.isLocationValid(_uniformLightCounts)) {
      _counts[0] = min(pointLights.length, M3PointLightManager.maxSceneLights);
      _counts[1] = min(spotLights.length, M3SpotLightManager.maxSceneLights);
      gl.uniform2iv(_uniformLightCounts, _counts);
    }

    pointLightManager.uploadLights(pointLights);
    spotLightManager.uploadLights(spotLights);
    spotLightManager.uploadShadowUniforms(spotLights);
  }
}
