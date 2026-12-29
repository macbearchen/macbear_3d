part of 'program.dart';

/// lighting program: lighting + fog
class M3ProgramLighting extends M3ProgramEye with M3LightingShader, M3MaterialShader, M3FogShader {
  M3ProgramLighting(super.strVert, super.strFrag, {super.reflectionType});

  @override
  void initLocation() {
    super.initLocation();

    initLightingLocation(program);
    initMaterialLocation(program);
    initFogLocation(program);
  }

  @override
  void applyFrameUniforms(M3Camera cam, {bool uploadPointSpot = true}) {
    super.applyFrameUniforms(cam);

    setLightUniforms(uploadPointSpot: uploadPointSpot);
    setFogPlane();
  }

  void setLightTBN(Vector3 tangent, Vector3 binormal, Vector3 normal) {
    if (_dirLight != null) {
      Vector3 lightDir = _dirLight!.getDirection();
      Vector3 tbnDir = Vector3(lightDir.dot(tangent), lightDir.dot(binormal), lightDir.dot(normal));
      gl.uniform3fv(uniformLightDirection, tbnDir.storage);
    }
  }

  @override
  void setMaterial(M3Material mtr, Vector4 color) {
    super.setMaterial(mtr, color);

    setMaterialShader(mtr);

    // ambient: RGB (pure ambient light; material diffuse is pre-multiplied into instance color)
    if (M3Program.isLocationValid(uniformAmbient)) {
      gl.uniform3fv(uniformAmbient, _ambient.storage);
    }

    // specular: RGB
    if (M3Program.isLocationValid(uniformSpecular)) {
      Vector3 outSpecular = M3Light.blendRGB(mtr.specular, color.rgb);
      outSpecular = M3Light.blendRGB(_dirLight?.color ?? Vector3.zero(), outSpecular);

      // Pass as vec4: RGB, w = Shininess
      gl.uniform4f(uniformSpecular, outSpecular.x, outSpecular.y, outSpecular.z, mtr.shininess);
    }
  }
}
